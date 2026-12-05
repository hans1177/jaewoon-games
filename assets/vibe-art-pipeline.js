// 파일명: assets/vibe-art-pipeline.js
// 역할: 자연어 요구를 게임 그래픽·애니메이션·VFX·사운드 제작 사양으로 변환
// 규칙: 게임 판정과 표현을 분리하고 기존 규칙/세이브를 보존하며, V3에서는 권리 확인된 기존 에셋을 비파괴 후보 변형 후 경쟁 선택한다.

import {planVibeStyleAwareGraphicsAutopilot,planVibeVisualAutopilot} from './vibe-visual-autopilot.js';
import {planVibePresentationAutopilot} from './vibe-presentation-director.js';
import {auditVibeRuntimeVisualEvidence,auditVibeRuntimeBeforeAfterComparison,auditVibeHighEndTargetFrameEvidence} from './vibe-visual-quality-gate.js';
import {createMotionDirectorPlan,resolveCommonMotionGenre,COMMON_CAREER_MOTION_HIERARCHY,COMMON_MONSTER_ACTION_SPECIES,MOTION_COMPOSITION_CHANNELS,MOTION_DNA_FIELDS,MOTION_LIBRARY_GRAPH_NODES,MOTION_GRAMMARS} from './vibe-motion-director.js';
import {planVibeMotionEffectsAutopilot} from './vibe-motion-effects-director.js';
import {createStudioAssetUniversePlan,STUDIO_ASSET_UNIVERSE_TARGET,STUDIO_ASSET_FAMILIES,CREATURE_BODY_PLANS,CREATURE_SPECIES,CLOTHING_LAYER_SLOTS,BIOME_FAMILIES,BUILDING_THEMES} from './vibe-studio-asset-universe.js';
import {createVibeReferenceImageStudyRequest,bindVibeReferenceImageObservation,createVibeMapDetailReconstruction} from './vibe-environment-director.js';
import {planVibeCharacterIdentityAutopilot} from './vibe-character-identity-director.js';

const QUALITY_WORDS = Object.freeze({
  art: ['그래픽', '그림', '비주얼', '캐릭터', '곤충', '배경', '에셋', '퀄리티', '고퀄'],
  animation: ['애니', '애니메이션', '모션', '움직임', '동작', '걷기', '공격모션', '피격', '사망'],
  vfx: ['이펙트', '효과', 'vfx', '파티클', '폭발', '빛', '피격효과', '스킬연출'],
  audio: ['소리', '사운드', '음악', 'bgm', '효과음', '공격음', '피격음'],
});
const ASSET_TRANSFORMS = Object.freeze(['crop','scale','rotate','recolor','contrast','lighting','material','silhouette','part-separation','part-recomposition','layering','tile-repeat','shadow','outline','animation-rig','vfx-derivative','mobile-simplification','kitbash','proportion-variation','region-variant','elite-boss-derivative','lod-optimization','set-dressing']);
const V3_VARIANT_PROFILES = Object.freeze([
  Object.freeze({id:'style-normalize',transforms:Object.freeze(['recolor','contrast','lighting','material','outline','shadow'])}),
  Object.freeze({id:'silhouette-remix',transforms:Object.freeze(['silhouette','part-separation','part-recomposition','layering','rotate','scale'])}),
  Object.freeze({id:'mobile-performance',transforms:Object.freeze(['crop','scale','outline','shadow','mobile-simplification'])}),
]);



export const GRAPHICS_PRODUCTION_INTERNAL_MODULES=Object.freeze({
  coordinator:'assets/vibe-art-pipeline.js',
  inputPlanner:'tools/vibe2-asset-production-plan.mjs',
  visualDirection:'assets/vibe-visual-autopilot.js',
  presentation:'assets/vibe-presentation-director.js',
  runtimeQuality:'assets/vibe-visual-quality-gate.js',
  motionDirector:'assets/vibe-motion-director.js',
  motionEffects:'assets/vibe-motion-effects-director.js',
  studioAssetUniverse:'assets/vibe-studio-asset-universe.js',
  environmentDirector:'assets/vibe-environment-director.js',
  characterIdentity:'assets/vibe-character-identity-director.js'
});
export const GRAPHICS_PRODUCTION_STAGES=Object.freeze([
  'ART_DIRECTION_AND_VISUAL_TARGET_LOCK',
  'ASSET_INVENTORY_ACQUISITION_AND_MUTATION',
  'HERO_CHARACTER_CREATURE_AND_SIGNATURE_ASSETS',
  'ENVIRONMENT_BACKGROUND_LANDMARK_AND_SET_DRESSING',
  'MATERIAL_LIGHTING_AND_PLATFORM_REAUTHORING',
  'ANIMATION_AND_MOTION_IDENTITY',
  'VFX_UI_AND_PRESENTATION_BINDING',
  'RUNTIME_VISUAL_QA_AND_BEFORE_AFTER_REGRESSION',
  'PLATFORM_PERFORMANCE_AND_COHESION_FAN_IN'
]);

// [바이브 엔진 8개 전문팀] 하나의 GitHub main을 공유하고 기존 바이브 담당 흐름만 사용한다.
// 팀별 GitHub Organization/개별 main/새 CI·큐·승인 파이프라인을 추가하지 않는다.
export const VIBE_ENGINE_TEAMS=Object.freeze([
  Object.freeze({id:'vibe-core',name:'바이브 엔진·자동 코딩',specialists:Object.freeze([]),owner:'VIBE2_VIBE3',existingScope:'NATIVE_ENGINE_AND_SOURCE_REFACTOR',module:'tools/vibe2-v59-autonomy.mjs',learningDomains:Object.freeze(["DEBUGGING","PERFORMANCE","SECURITY"]),practiceChecks:Object.freeze(["EXACT_SOURCE_CONTRACT","SOURCE_PRESERVING_FUNCTION_REWRITE","COUNTEREXAMPLE_REPLAY","SAVE_AND_NETWORK_REGRESSION"]),requiredProof:Object.freeze(["SOURCE_SHA","DIFF_REVIEW","EXACT_CANDIDATE_TEST","INDEPENDENT_QA"])}),
  Object.freeze({id:'vibe-graphics',name:'캐릭터·의상·아이콘·재질',specialists:Object.freeze(["GRAPHICS","CREATURE","ICON","UI","MATERIAL"]),owner:'GRAPHICS',existingScope:'GRAPHICS_PRODUCTION_ROOT',module:'assets/vibe-visual-autopilot.js',learningDomains:Object.freeze(["VISUAL_IDENTITY","ASSET_ADAPTATION","UI_STATE"]),practiceChecks:Object.freeze(["SILHOUETTE_AND_TEXTURE_COMPARE","ICON_AND_HUD_TOUCH_READABILITY","MATERIAL_STORY_AND_LOD","SAME_CAMERA_BEFORE_AFTER"]),requiredProof:Object.freeze(["LICENSE_AND_SOURCE_HASH","NATIVE_RENDER_CAPTURE","MOBILE_LAYOUT","FRAME_BUDGET"])}),
  Object.freeze({id:'vibe-world',name:'건축·시설·배경·지형',specialists:Object.freeze(["BUILDING","ENVIRONMENT"]),owner:'GRAPHICS',existingScope:'ENVIRONMENT_AND_WORLD_DIRECTOR',module:'assets/vibe-environment-director.js',learningDomains:Object.freeze(["ENVIRONMENT_COMPOSITION","WORLD_GENERATION","STREAMING_OPTIMIZATION"]),practiceChecks:Object.freeze(["LANDMARK_STRUCTURE_AND_COLLISION","BIOME_AND_SET_DRESSING","STREAMING_AND_LOD_BUDGET","NAVIGATION_TRAVERSAL_CHECK"]),requiredProof:Object.freeze(["SOURCE_SCENE_REVISION","WORLD_SCREENSHOT","COLLISION_AND_NAVIGATION","MOBILE_FRAME_BUDGET"])}),
  Object.freeze({id:'vibe-motion',name:'리그·모션·애니메이션',specialists:Object.freeze(["MOTION","ANIMATION"]),owner:'GRAPHICS',existingScope:'MOTION_DIRECTOR',module:'assets/vibe-motion-director.js',learningDomains:Object.freeze(["LIVING_MOTION","ANIMATION_FEEL","CHARACTER_BEHAVIOR"]),practiceChecks:Object.freeze(["REAL_RIG_AND_BONE_COMPATIBILITY","ROOT_AND_FOOT_PLANT","STATE_BLEND_AND_LOOP_SEAM","HIT_CONTACT_TIMING"]),requiredProof:Object.freeze(["REAL_RIG_MAPPING","MOTION_RUNTIME_CAPTURE","CONTACT_AND_LOOP_CHECK","UNCHANGED_DAMAGE_AUTHORITY"])}),
  Object.freeze({id:'vibe-effects',name:'이펙트·음악·효과음',specialists:Object.freeze(["VFX","MUSIC","SFX"]),owner:'GRAPHICS_AND_AUDIO',existingScope:'PRESENTATION_AND_AUDIO',module:'assets/vibe-motion-effects-director.js',learningDomains:Object.freeze(["VFX","AUDIO_FEEL","CAMERA_LANGUAGE"]),practiceChecks:Object.freeze(["EVENT_LINKED_MISS_SPLASH_AND_IMPACT","MOBILE_PARTICLE_AND_POOL_LIMIT","AUDIO_MIX_AND_LOOP_TRANSITION","VISIBLE_AUDIO_ACTION_SYNC"]),requiredProof:Object.freeze(["EFFECT_EVENT_CAPTURE","AUDIO_SOURCE_RIGHTS","MOBILE_PERFORMANCE","NO_GAMEPLAY_MUTATION"])}),
  Object.freeze({id:'vibe-story',name:'스토리·세계관·캐릭터 설정',specialists:Object.freeze(["STORY"]),owner:'DESIGN',existingScope:'NARRATIVE_DIRECTION',module:'assets/vibe-character-identity-director.js',learningDomains:Object.freeze(["STORYTELLING","QUEST_DESIGN","CHARACTER_PERSONA"]),practiceChecks:Object.freeze(["WORLD_LORE_CONSISTENCY","NPC_AND_CHARACTER_IDENTITY","QUEST_CAUSAL_CHAIN","SAVE_COMPATIBLE_NARRATIVE_PROGRESSION"]),requiredProof:Object.freeze(["APPROVED_WORLD_DNA","QUEST_STATE_DIFF","DIALOGUE_REVIEW","SAVE_MIGRATION_IF_REQUIRED"])}),
  Object.freeze({id:'vibe-assets',name:'무료 자산 수급·재가공·로블록스 등록',specialists:Object.freeze([]),owner:'GRAPHICS_AND_ROBLOX_ASSET_UPLOAD',existingScope:'ASSET_PRODUCTION_AND_VERIFIED_OPEN_CLOUD',module:'tools/vibe2-asset-production-plan.mjs',learningDomains:Object.freeze(["ASSET_PRODUCTION","ASSET_ADAPTATION","ROBLOX_STUDIO"]),practiceChecks:Object.freeze(["EXISTING_LIBRARY_FIRST","CC0_RIGHTS_ORIGINAL_BINARY_SHA256","NONDESTRUCTIVE_PLATFORM_REAUTHORING","EXISTING_OPEN_CLOUD_UPLOAD_AND_UNIVERSE_USE_GRANT"]),requiredProof:Object.freeze(["LICENSE_SOURCE_AND_HASH","NATIVE_ASSET_ID_RECEIPT","UNIVERSE_USE_PERMISSION","ACTUAL_GAME_BINDING_AND_RUNTIME_QA"])}),
  Object.freeze({id:'vibe-research',name:'외부 코드·엔진 연구·검증 학습',specialists:Object.freeze([]),owner:'CANONICAL_LEARNING_AND_QA',existingScope:'VERIFIED_LEARNING_MOTOR',module:'tools/vibe2-learning-motor.mjs',learningDomains:Object.freeze(["DEBUGGING","SECURITY","PERFORMANCE"]),practiceChecks:Object.freeze(["FREE_LICENSED_SOURCE_TECHNIQUE_RESEARCH","SANDBOX_ISOLATION_AND_REPLAY","HOLDOUT_AB_AND_CANARY","VERIFIED_TEACHING_SAMPLE_DISTILLATION"]),requiredProof:Object.freeze(["SOURCE_PROVENANCE_AND_LICENSE","SANDBOX_SECURITY_AUDIT","INDEPENDENT_HOLDOUT","CANONICAL_LEARNING_GATE"])})
]);

// [바이브 엔진 전문팀] 기존 그래픽 제작기 내부의 책임을 세분화한다. 독립 큐/승인권 없음.
export const VIBE_ENGINE_SPECIALISTS=Object.freeze([
  Object.freeze({id:'GRAPHICS',name:'캐릭터·그래픽',family:'CHARACTER',keywords:Object.freeze(["캐릭터","그래픽","초상화","의상","character"]),stage:'HERO_CHARACTER_CREATURE_AND_SIGNATURE_ASSETS',owner:'GRAPHICS',details:Object.freeze(["SILHOUETTE","FACE","GARMENT","LOD"])}),
  Object.freeze({id:'CREATURE',name:'몬스터·생물',family:'CREATURE',keywords:Object.freeze(["몬스터","보스","동물","creature","monster"]),stage:'HERO_CHARACTER_CREATURE_AND_SIGNATURE_ASSETS',owner:'GRAPHICS',details:Object.freeze(["SPECIES","BODY_PLAN","RIG","HIT_DEATH"])}),
  Object.freeze({id:'BUILDING',name:'건축·시설',family:'BUILDING',keywords:Object.freeze(["건축","건물","시설","집","마을","building"]),stage:'ENVIRONMENT_BACKGROUND_LANDMARK_AND_SET_DRESSING',owner:'GRAPHICS',details:Object.freeze(["STRUCTURE","INTERIOR","NAVIGATION","COLLISION"])}),
  Object.freeze({id:'ENVIRONMENT',name:'배경·지형',family:'ENVIRONMENT',keywords:Object.freeze(["배경","지형","환경","빈땅","바다","environment","terrain"]),stage:'ENVIRONMENT_BACKGROUND_LANDMARK_AND_SET_DRESSING',owner:'GRAPHICS',details:Object.freeze(["BIOME_DNA","LANDMARK","DEPTH","SET_DRESSING","LOD"])}),
  Object.freeze({id:'ICON',name:'아이콘',family:'UI',keywords:Object.freeze(["아이콘","상징","문장","icon"]),stage:'VFX_UI_AND_PRESENTATION_BINDING',owner:'GRAPHICS',details:Object.freeze(["SILHOUETTE","CONTRAST","MOBILE_READABILITY"])}),
  Object.freeze({id:'UI',name:'화면·메뉴',family:'UI',keywords:Object.freeze(["메뉴","화면","인터페이스","hud","ui","ux"]),stage:'VFX_UI_AND_PRESENTATION_BINDING',owner:'GRAPHICS',details:Object.freeze(["TOUCH","SAFE_AREA","READABILITY","STATE"])}),
  Object.freeze({id:'VFX',name:'이펙트',family:'VFX',keywords:Object.freeze(["이펙트","폭발","물보라","파티클","vfx","effect"]),stage:'VFX_UI_AND_PRESENTATION_BINDING',owner:'GRAPHICS',details:Object.freeze(["CONTACT_SYNC","DEPTH","BUDGET"])}),
  Object.freeze({id:'MOTION',name:'모션·리그',family:'MOTION',keywords:Object.freeze(["모션","리그","걷기","동작","motion","retarget"]),stage:'ANIMATION_AND_MOTION_IDENTITY',owner:'GRAPHICS',details:Object.freeze(["RIG","FOOT_PLANT","ROOT_MOTION","CONTACT"])}),
  Object.freeze({id:'ANIMATION',name:'애니메이션',family:'ANIMATION',keywords:Object.freeze(["애니","움직임","animation"]),stage:'ANIMATION_AND_MOTION_IDENTITY',owner:'GRAPHICS',details:Object.freeze(["KEY_POSE","BLEND","LOOP","SECONDARY"])}),
  Object.freeze({id:'MUSIC',name:'음악',family:'AUDIO',keywords:Object.freeze(["음악","브금","bgm","music"]),stage:'VFX_UI_AND_PRESENTATION_BINDING',owner:'AUDIO',details:Object.freeze(["MOOD","LOOP","MIX","RIGHTS"])}),
  Object.freeze({id:'SFX',name:'효과음',family:'AUDIO',keywords:Object.freeze(["효과음","음향","소리","sfx","audio"]),stage:'VFX_UI_AND_PRESENTATION_BINDING',owner:'AUDIO',details:Object.freeze(["EVENT_SYNC","SPATIAL","VOICES"])}),
  Object.freeze({id:'STORY',name:'스토리·세계관',family:'ENVIRONMENT',keywords:Object.freeze(["스토리","세계관","서사","story","lore"]),stage:'ART_DIRECTION_AND_VISUAL_TARGET_LOCK',owner:'DESIGN',details:Object.freeze(["WORLD_DNA","STORYTELLING","NPC_IDENTITY"])}),
  Object.freeze({id:'MATERIAL',name:'재질·조명',family:'MATERIAL',keywords:Object.freeze(["재질","조명","텍스처","lighting","material"]),stage:'MATERIAL_LIGHTING_AND_PLATFORM_REAUTHORING',owner:'GRAPHICS',details:Object.freeze(["ROUGHNESS","SHADOW","LOD"])})
]);

// [에셋 엔진 개선] 실제 게임 수요·출처·무료 라이선스·해시를 먼저 확인한다.
// 확인된 외부 후보도 적용 전까지 미검증 상태이며 기존 F0~F9 통과를 대신하지 않는다.
export function createVibeEngineSpecialistPlan({gameId='',request='',target='ROBLOX',assetGaps=[],externalCandidates=[],runtimeEvidence=null,departmentEvidence=[]}={}){
  const platform=clean(target).toUpperCase(),goal=clean(request).toLowerCase();
  const gaps=Array.isArray(assetGaps)?assetGaps:[],sources=Array.isArray(externalCandidates)?externalCandidates:[];
  const full=/(?:모두|전체|전부|전 분야|부서별|역량.?강화|자가.?발전|엔진|engine|고도화)/i.test(goal);
  const active=VIBE_ENGINE_SPECIALISTS.filter(role=>full||role.keywords.some(key=>goal.includes(key.toLowerCase()))
    ||gaps.some(row=>clean(row?.family||row?.category||row).toUpperCase()===role.family));
  const teams=active.map(role=>{
    const needs=gaps.filter(row=>clean(row?.family||row?.category||row).toUpperCase()===role.family);
    const pool=sources.filter(row=>clean(row?.family||row?.category).toUpperCase()===role.family);
    const accepted=pool.filter(row=>['CC0','CC0-1.0','CC0 1.0 UNIVERSAL'].includes(clean(row?.license).toUpperCase())
      && /^[a-f0-9]{64}$/i.test(clean(row?.sha256||row?.sourceHash))
      && Boolean(clean(row?.source||row?.sourceUrl||row?.sourcePath))
      && row?.licenseVerified===true&&row?.commercialUseVerified===true
      && row?.quarantined!==true&&row?.securityBlocked!==true);
    return Object.freeze({id:role.id,name:role.name,family:role.family,owner:role.owner,
      existingStage:role.stage,detailRequirements:role.details,gapCount:needs.length,
      teamId:VIBE_ENGINE_TEAMS.find(team=>team.specialists.includes(role.id))?.id||null,
      acquisitionOrder:VIBE_ASSET_ACQUISITION_ORDER,
      externalSources:Object.freeze(accepted.map(row=>Object.freeze({
        id:clean(row.id),sourceHash:clean(row.sha256||row.sourceHash),
        source:clean(row.source||row.sourceUrl||row.sourcePath),license:clean(row.license),
        status:'VERIFIED_SOURCE_NOT_APPLIED'}))),
      unsafeOrUnverifiedSourceCount:pool.length-accepted.length,
      productionSteps:Object.freeze(['CHECK_EXISTING_COMPANY_LIBRARY','CHECK_REPOSITORY_SOURCE',
        'CHECK_CC0_EXTERNAL_LICENSE_AND_HASH','REAUTHOR_IN_EXISTING_GRAPHICS_STAGE',
        'BIND_BY_EXISTING_VIBE_GAME_SOURCE_OWNER','SAME_SHA_MOBILE_RUNTIME_BEFORE_AFTER_QA']),
      state:accepted.length?'SOURCE_VERIFIED_APPLICATION_PENDING':
        needs.length?'SOURCE_OR_DETAIL_GAP':'INSPECTION_PENDING',
      gameplayAuthority:false,qaAuthority:false,preparedIsNotApplied:true});
  });
  return Object.freeze({version:2,kind:'VIBE_ENGINE_SPECIALIST_IMPROVEMENT',
    gameId:clean(gameId)||null,platform,teams:Object.freeze(teams),
    // [부서별 역량 강화] 기존 제작/학습 엔진에만 훈련·증거 요구를 연결한다.
    // 외부 후보 또는 자체 신고 증거는 PASS/학습 샘플로 자동 승격하지 않는다.
    departments:Object.freeze(VIBE_ENGINE_TEAMS.map(team=>{
      const assigned=teams.filter(role=>role.teamId===team.id);
      const requested=full||assigned.length>0
        ||team.id==='vibe-core'&&/(?:엔진|자동.?코딩|vibe.?5|코드 개선)/i.test(goal)
        ||team.id==='vibe-research'&&/(?:학습|연구|외부.?코드|검증)/i.test(goal)
        ||team.id==='vibe-assets'&&(gaps.length>0||sources.length>0||/(?:자산|에셋|수급|등록)/i.test(goal));
      const sourceGaps=assigned.reduce((count,row)=>count+row.gapCount,0);
      const blockers=assigned.reduce((count,row)=>count+row.unsafeOrUnverifiedSourceCount,0);
      const proofRows=(Array.isArray(departmentEvidence)?departmentEvidence:[])
        .filter(row=>clean(row?.teamId)===team.id);
      const pinnedProof=proofRows.filter(row=>
        clean(row?.gameId)===clean(gameId)&&clean(row?.platform).toUpperCase()===platform
        &&/^[a-f0-9]{40}$/i.test(clean(row?.sourceRevision))
        &&/^[a-f0-9]{64}$/i.test(clean(row?.artifactSha256))
        &&row?.observed===true&&row?.independentQaPassed===true
        &&row?.securityBlocked!==true);
      // [부서 학습] 동일 원본·실행 캡처에 묶인 독립 QA 전후 점수만 연습 우선순위에 사용한다.
      // QA가 승인된 증거라도 공식 학습 게이트·네이티브 승격을 대신하지 않는다.
      const seenPractice=new Set();
      const measured=pinnedProof.filter(row=>{
        const technique=clean(row?.technique).toUpperCase();
        const before=Number(row?.beforeScore),after=Number(row?.afterScore);
        if(!team.practiceChecks.includes(technique)
          ||row?.nativeRuntimeVerified!==true||row?.runtimeObserved!==true
          ||row?.sourceAndOutputHashesVerified!==true
          ||!/^[a-f0-9]{64}$/i.test(clean(row?.runtimeCaptureSha256))
          ||row?.beforeScore==null||row?.afterScore==null
          ||!Number.isFinite(before)||!Number.isFinite(after)
          ||before<0||before>100||after<0||after>100)return false;
        const key=[technique,clean(row.sourceRevision),clean(row.artifactSha256)].join('|');
        if(seenPractice.has(key))return false;
        seenPractice.add(key);return true;
      });
      const practicePlan=Object.freeze((requested?team.practiceChecks:[]).map((check,index)=>{
        const records=measured.filter(row=>clean(row.technique).toUpperCase()===check);
        const delta=records.reduce((sum,row)=>sum+Number(row.afterScore)-Number(row.beforeScore),0);
        const regressions=records.filter(row=>Number(row.afterScore)<Number(row.beforeScore)).length;
        const improved=records.filter(row=>Number(row.afterScore)>Number(row.beforeScore)).length;
        const averageDelta=records.length?Number((delta/records.length).toFixed(2)):null;
        const priorityScore=regressions?90+regressions*5:
          !records.length?70:averageDelta<=0?80:Math.max(10,40-averageDelta);
        const status=regressions?'REPAIR_REGRESSION_AND_REVERIFY':
          !records.length?'PRACTICE_AND_RUNTIME_EVIDENCE_PENDING':
          averageDelta<=0?'REPLAN_AND_REVERIFY':'COMPARISON_REVIEWABLE_CANONICAL_LEARNING_PENDING';
        return Object.freeze({
          id:team.id+':'+(index+1),technique:check,status,
          existingModule:team.module,independentQaRequired:true,
          scoredRuntimeObservations:records.length,improvedObservations:improved,
          regressionObservations:regressions,averageQualityDelta:averageDelta,
          priorityScore,canonicalLearningAccepted:false
        });
      }));
      const nextPractice=[...practicePlan].sort((a,b)=>
        b.priorityScore-a.priorityScore||a.id.localeCompare(b.id))[0]||null;
      return Object.freeze({
        id:team.id,name:team.name,owner:team.owner,existingScope:team.existingScope,
        existingModule:team.module,specialistIds:team.specialists,
        activeSpecialists:Object.freeze(assigned.map(role=>role.id)),
        activeForCurrentRequest:Boolean(requested),
        trainingDomains:team.learningDomains,
        practicePlan,
        requiredEvidence:team.requiredProof,
        nextPractice:nextPractice?Object.freeze({technique:nextPractice.technique,priorityScore:nextPractice.priorityScore,reason:nextPractice.status}):null,
        scoredRuntimeObservationCount:measured.length,
        unscoredReviewableEvidenceCount:pinnedProof.length-measured.length,
        sourceGapCount:sourceGaps,unverifiedExternalCount:blockers,
        sourceAcquisitionNeeded:team.id==='vibe-assets'&&sources.length>0,
        reviewableEvidenceCount:pinnedProof.length,
        rejectedOrUnanchoredEvidenceCount:proofRows.length-pinnedProof.length,
        status:requested?'DEPARTMENT_CAPABILITY_WORK_PENDING':'NO_DEPARTMENT_WORK_REQUESTED',
        priority:sourceGaps||blockers?'SOURCE_OR_RIGHTS_REPAIR_FIRST':'EXISTING_ENGINE_CAPABILITY_REVIEW',
        learningRoute:'EXISTING_CANONICAL_VERIFIED_LEARNING_ONLY',
        verifiedTrainingSampleGranted:false,externalAssetUploadAuthorized:false,
        sourceWriteAuthority:'EXISTING_CANONICAL_VIBE_OWNER_ONLY',
        independentMain:false,newGitHubOrganization:false,
        separateVerifiedWorkBranch:true,gameplaySaveAndBalancePreserved:true
      });
    })),
    canonicalRepository:'hans1177/jaewoon-games',canonicalMain:'main',
    status:teams.length?'PLAN_UNVERIFIED':'NO_SPECIALIST_SIGNAL',singleGraphicsRoot:true,
    independentPipelineForbidden:true,newQueueForbidden:true,webGameAuthoring:false,
    freeCc0Only:true,originalAssetImmutable:true,gameplayAndSavePreserved:true,
    runtimeEvidenceObserved:runtimeEvidence?.pass===true,runtimeQaStillRequired:true,releaseAuthority:false,
    departmentImprovementUsesPinnedRuntimeComparisons:true,canonicalLearningGateUnchanged:true});
}

export const VIBE_ASSET_ACQUISITION_ORDER = Object.freeze([
  'VERIFIED_COMPANY_ASSET_AND_RIG_LIBRARY',
  'LICENSE_VERIFIED_EXISTING_REPOSITORY_ASSET',
  'LICENSE_VERIFIED_EXTERNAL_ASSET',
  'MODIFY_VERIFIED_CC0_ORIGINAL',
]);
export const VIBE_GOLDEN_SCENE_ROLES = Object.freeze([
  'PLAYER_OR_PRIMARY_CHARACTER_CLOSEUP',
  'PRIMARY_ENEMY_OR_CREATURE_CLOSEUP',
  'CORE_GAMEPLAY_ACTION',
  'WORLD_OR_REGION_WIDE',
  'MOBILE_GAMEPLAY_HUD',
]);
export const VIBE_HIGH_END_TARGET_FRAME_ROLES = Object.freeze([
  ...VIBE_GOLDEN_SCENE_ROLES,
  'KEY_LANDMARK_OR_HUB',
  'BOSS_OR_SIGNATURE_ENCOUNTER',
]);

export const VIBE_CINEMATIC_DIRECTION_AXES=Object.freeze([
  'SCENE_INTENT',
  'CHARACTER_AND_CREATURE_ACTING',
  'SHOT_AND_COMPOSITION_LANGUAGE',
  'MATERIAL_STORYTELLING',
  'ENVIRONMENTAL_STORYTELLING',
  'AMBIENT_WORLD_MOTION',
  'VFX_INTENSITY_HIERARCHY',
  'CAMERA_LIGHTING_AUDIO_VISUAL_SYNCHRONIZATION'
]);
export const VIBE_MOTION_LAYERS=Object.freeze(['PRIMARY_MOTION','SECONDARY_MOTION','PROCEDURAL_RESPONSE']);
export const VIBE_STUDIO_HUMANOID_LOCOMOTION=Object.freeze(['IDLE','WALK','JOG','RUN','SPRINT','START','STOP','STRAFE_LEFT','STRAFE_RIGHT','BACKWARD','TURN_45','TURN_90','TURN_180','JUMP_START','JUMP_AIR','LAND','CROUCH']);
export const VIBE_STUDIO_HUMANOID_COMBAT=Object.freeze(['LIGHT_ATTACK','HEAVY_ATTACK','GUARD','DODGE','DIRECTIONAL_HIT','KNOCKBACK','STUN','KNOCKDOWN','GET_UP','DEATH']);
export const VIBE_UNARMED_STYLE_FAMILIES=Object.freeze(['BOXING','KICKBOXING','MUAY_THAI','KARATE','TAEKWONDO','SANDA','WUSHU_KUNG_FU','WING_CHUN_REFERENCE','CAPOEIRA_REFERENCE','WRESTLING','JUDO_THROWING','JIU_JITSU_GRAPPLING','MMA_HYBRID','STREET_BRAWLER','HEAVY_BRUISER','ACROBATIC_FANTASY','WUXIA_UNARMED_FANTASY']);
export const VIBE_UNARMED_STANCE_GUARD=Object.freeze(['RELAXED_IDLE','FIGHT_IDLE','ORTHODOX_GUARD','SOUTHPAW_GUARD','HIGH_GUARD','LOW_GUARD','SIDE_ON_GUARD','OPEN_HAND_GUARD','CROUCH_GUARD','STANCE_SWITCH','READY_TAUNT']);
export const VIBE_UNARMED_FOOTWORK=Object.freeze(['STEP_FORWARD','STEP_BACK','SHUFFLE_FORWARD','SHUFFLE_BACK','PIVOT_LEFT','PIVOT_RIGHT','CIRCLE_LEFT','CIRCLE_RIGHT','SIDESTEP_LEFT','SIDESTEP_RIGHT','DASH_FORWARD','DASH_BACK','BURST_STEP','CROSS_STEP','STANCE_SWITCH_STEP','WUXIA_GLIDE_STEP','WUXIA_LIGHTNESS_DASH']);
export const VIBE_UNARMED_STRIKES=Object.freeze(['JAB','CROSS','LEAD_HOOK','REAR_HOOK','LEAD_UPPERCUT','REAR_UPPERCUT','OVERHAND','BACKFIST','SPINNING_BACKFIST','HAMMERFIST','PALM_HEEL','DOUBLE_PALM','KNIFE_HAND','RIDGE_HAND','SPEAR_HAND','FINGER_STRIKE_FANTASY','CLAW_STRIKE_FANTASY','LEAD_ELBOW','REAR_ELBOW','HORIZONTAL_ELBOW','UPWARD_ELBOW','SPINNING_ELBOW','LEAD_KNEE','REAR_KNEE','CLINCH_KNEE','SHOULDER_CHECK','BODY_CHECK']);
export const VIBE_UNARMED_KICKS=Object.freeze(['FRONT_KICK','PUSH_KICK','SIDE_KICK','LOW_ROUND_KICK','MID_ROUND_KICK','HIGH_ROUND_KICK','HOOK_KICK','AXE_KICK','BACK_KICK','SPINNING_BACK_KICK','CRESCENT_KICK','SPINNING_HOOK_KICK','SWEEP_KICK','JUMP_FRONT_KICK','FLYING_KNEE','JUMP_ROUND_KICK','ACROBATIC_SPIN_KICK']);
export const VIBE_UNARMED_DEFENSE_COUNTER=Object.freeze(['HIGH_BLOCK','LOW_BLOCK','BODY_BLOCK','INSIDE_PARRY','OUTSIDE_PARRY','PALM_DEFLECT','SLIP_LEFT','SLIP_RIGHT','WEAVE_LEFT','WEAVE_RIGHT','SWAY_BACK','DUCK','LEG_CHECK','CATCH_KICK','COUNTER_JAB','COUNTER_CROSS','COUNTER_HOOK','PARRY_COUNTER','REVERSAL_STRIKE']);
export const VIBE_UNARMED_GRAPPLE_THROW=Object.freeze(['CLINCH_ENTRY','DOUBLE_COLLAR_TIE','UNDERHOOK','OVERHOOK','BODY_LOCK','GRAB_FRONT','GRAB_SIDE','SINGLE_LEG_ENTRY','DOUBLE_LEG_ENTRY','TRIP','FOOT_SWEEP','HIP_THROW','SHOULDER_THROW','REAP_THROW','LEG_HOOK_THROW','SUPLEX_STYLE_GAME_THROW','PUSH_THROW','THROW_BREAK','GRAB_ESCAPE']);
export const VIBE_UNARMED_RECOVERY=Object.freeze(['BREAKFALL_BACK','BREAKFALL_SIDE','FORWARD_ROLL','BACKWARD_ROLL','TECH_ROLL_LEFT','TECH_ROLL_RIGHT','GROUND_GET_UP','COMBAT_GET_UP','KIP_UP','WALL_RECOVERY','KNOCKDOWN_IDLE','DOWNED_HIT_REACTION']);
export const VIBE_UNARMED_WUXIA=Object.freeze(['WUXIA_PALM_CHAIN','WUXIA_FINGER_CHAIN','WUXIA_CLAW_CHAIN','WUXIA_SHOULDER_STRIKE','WUXIA_SWEEP_CHAIN','WUXIA_SPIN_EVADE','WUXIA_AERIAL_PALM','WUXIA_AERIAL_KICK','WUXIA_DASH_STRIKE','WUXIA_AFTERIMAGE_STEP','WUXIA_COUNTER_PALM','WUXIA_LAUNCH_STRIKE','WUXIA_AIR_CHASE','WUXIA_LANDING_POSE','WUXIA_CHARGE_OR_FOCUS_POSE']);
export const VIBE_UNARMED_VERSUS_ACTION=Object.freeze(['NEUTRAL','STARTUP','ACTIVE_CONTACT','RECOVERY','BLOCK_REACTION','HIT_REACTION','COUNTER_HIT_REACTION','GUARD_BREAK_REACTION','LAUNCH_REACTION','AIR_HIT_REACTION','WALL_HIT_REACTION','WALL_BOUNCE_MOTION','GROUND_BOUNCE_MOTION','KNOCKDOWN','WAKEUP','TECH_RECOVERY','GRAB','THROW','THROW_BREAK','PARRY','REVERSAL','COMBO_LINK','COMBO_ENDER','AERIAL_CHAIN','FINISHER','SUPER_OR_ULTIMATE_PRESENTATION']);
export const VIBE_UNARMED_COMBO_ROLES=Object.freeze(['OPENER','LINKER','PRESSURE','COUNTER','LAUNCHER','AIR_FOLLOWUP','ENDER','THROW','REVERSAL','FINISHER']);
export const VIBE_UNARMED_MOTION_METADATA=Object.freeze(['STANCE','LEAD_SIDE','STARTUP_CLASS','CONTACT_PHASE','RECOVERY_CLASS','TRAVEL_VECTOR','HEIGHT_CLASS','DIRECTION','COMBO_ROLE','COUNTER_ROLE','LAUNCH_ROLE','AIR_ROLE','KNOCKDOWN_ROLE','CONTACT_LIMB','ROOT_MOTION_MODE','MIRROR_SAFE','LOOPABLE']);

export const VIBE_BIPED_CREATURE_FAMILIES=Object.freeze(['SMALL_HUMANOID_BIPED','STANDARD_HUMANOID_MONSTER','HEAVY_BIPED','DIGITIGRADE_BIPED','HUNCHED_BIPED','APE_LIKE_BIPED','SKELETAL_BIPED','BOSS_BIPED']);
export const VIBE_STUDIO_CREATURE_FAMILIES=Object.freeze(['HUMANOID',...VIBE_BIPED_CREATURE_FAMILIES,'QUADRUPED','INSECT','ARACHNID','REPTILE_OR_SERPENT','FLYING','HEAVY_GOLEM_OR_BOSS','AMORPHOUS_OR_TENTACLE']);
export const VIBE_CREATURE_STYLE_VARIANTS=Object.freeze(['CARTOON','ANIME_OR_CEL_SHADED','STYLIZED_FANTASY','DARK_FANTASY','LOW_POLY','REALISTIC','CHIBI','HORROR','WUXIA_FANTASY']);
export const VIBE_CARTOON_MOTION_TRANSFORMS=Object.freeze(['BODY_PROPORTION','SILHOUETTE','HEAD_HAND_FOOT_SCALE','LIMB_LENGTH','POSE_EXAGGERATION','ANTICIPATION_EXAGGERATION','OVERSHOOT_AND_SETTLE','SQUASH_STRETCH_PRESENTATION','BOUNCE_AND_SECONDARY_MOTION','FACIAL_AND_HEAD_ACTING','MATERIAL_PALETTE_OUTLINE','VFX_SHAPE_LANGUAGE','CAMERA_DISTANCE_READABILITY','TIMING_CURVE_PRESENTATION']);
export const VIBE_CREATURE_LIBRARY_GRAPH=Object.freeze(['CHARACTER_ARCHETYPE_LIBRARY','CREATURE_RIG_LIBRARY','ACTION_MOTION_LIBRARY','WEAPON_MOTION_LIBRARY','VFX_LIBRARY','ENVIRONMENT_KIT_LIBRARY','UI_PRESENTATION_LIBRARY']);
export const VIBE_STUDIO_MOTION_SOURCE_ORDER=Object.freeze(['VERIFIED_COMPANY_MOTION','LICENSE_VERIFIED_REPOSITORY_MOTION','LICENSE_VERIFIED_EXTERNAL_MOCAP_OR_ANIMATION','RETARGET_AND_CLEANUP','AUTHOR_NEW_MOTION_WHEN_REQUIRED']);
export const VIBE_STUDIO_RETARGET_CLEANUP=Object.freeze(['FOOT_PLANT_AND_FOOT_SLIDE_CONTROL','ROOT_AND_PELVIS_TRAJECTORY_CLEANUP','WEIGHT_TRANSFER','ARM_LEG_COUNTERSWING_WHEN_HUMANOID','START_STOP_ACCELERATION_DECELERATION','TURN_FOOT_PLANT_AND_BODY_FOLLOW','HAND_WEAPON_CONTACT','GROUND_AND_SLOPE_CONTACT_WHEN_SUPPORTED','LOOP_CONTINUITY','JOINT_LIMIT_AND_MESH_INTERSECTION_SANITY','IMPACT_EVENT_SYNC','UPPER_LOWER_BODY_LAYERING_WHEN_SUPPORTED','SECONDARY_MOTION_AND_PROCEDURAL_RESPONSE']);
export const VIBE_OWNER_CHANGE_REQUEST_SEQUENCE=Object.freeze([
  'READ_CURRENT_IMPLEMENTATION_AND_CURRENT_CENTRAL_POLICY',
  'RESOLVE_LATEST_EXPLICIT_OWNER_INTENT',
  'CALCULATE_AFFECTED_SCOPE',
  'MODIFY_EXISTING_RESPONSIBLE_SYSTEM',
  'REMOVE_OR_REPLACE_CONFLICTING_OLD_BEHAVIOR_IN_SAME_SCOPE',
  'PRESERVE_UNAFFECTED_BEHAVIOR',
  'REVALIDATE_CHANGED_SCOPE',
  'RUN_RELATED_REGRESSION',
  'REBIND_CURRENT_CENTRAL_POLICY_AND_EVIDENCE'
]);

export function createVibeOwnerChangeRequestStability({request='',previousRequests=[],affectedScopes=[]}={}) {
  const currentIntent=clean(request);
  const prior=unique((previousRequests||[]).map(clean).filter(Boolean));
  const scopes=unique((affectedScopes||[]).map(clean).filter(Boolean));
  return Object.freeze({
    version:1,
    currentIntent:currentIntent||null,
    previousIntentCount:prior.length,
    affectedScopes:Object.freeze(scopes),
    latestExplicitOwnerIntentWinsWithinSameScope:true,
    conflictingPriorIntentMustBeReplacedNotStacked:true,
    directResponsibleSystemModificationPreferred:true,
    preserveUnaffectedBehavior:true,
    wrapperOverrideV2FinalTemporaryPatchAccumulationForbidden:true,
    duplicateImplementationForSameResponsibilityForbidden:true,
    gameplayBalanceSaveProgressionEconomyAndHitSemanticsProtected:true,
    sequence:VIBE_OWNER_CHANGE_REQUEST_SEQUENCE,
    authority:'owner-change-request-stability'
  });
}

export function createVibeAssetAcquisitionPlan({ companyAssets = [], repositoryAssets = [], externalAssets = [], stage = 'INTERNAL_PLAYTEST' } = {}) {
  const normalizedStage = String(stage || 'INTERNAL_PLAYTEST').trim().toUpperCase();
  const rows = [
    { source: VIBE_ASSET_ACQUISITION_ORDER[0], assets: companyAssets },
    { source: VIBE_ASSET_ACQUISITION_ORDER[1], assets: repositoryAssets },
    { source: VIBE_ASSET_ACQUISITION_ORDER[2], assets: externalAssets },
  ].map((row) => ({ ...row, assets: Array.isArray(row.assets) ? row.assets.filter(asset => asset?.practiceOnly !== true && asset?.practiceArtifact !== true && asset?.authority !== 'PRACTICE_ONLY' && /^(?:CC0(?:-1\.0)?|CC0 1\.0 Universal)$/i.test(clean(asset?.license)) && asset?.securityBlocked !== true && asset?.quarantined !== true) : [] }));
  const selected = rows.find((row) => row.assets.length) || null;
  const primitiveFallbackAllowed = false;
  return Object.freeze({
    version: 1,
    stage: normalizedStage,
    order: VIBE_ASSET_ACQUISITION_ORDER,
    selectedSource: selected?.source || 'VERIFIED_CC0_SOURCE_REQUIRED',
    candidates: Object.freeze(selected ? selected.assets.slice() : []),
    rightsVerificationRequired: selected?.source === 'LICENSE_VERIFIED_EXTERNAL_ASSET' || selected?.source === 'LICENSE_VERIFIED_EXISTING_REPOSITORY_ASSET',
    createNewAssetWhenNoVerifiedCandidate: false,
    cc0OriginalModificationRequired: true,
    originalSourceAndLicenseEvidenceRequired: true,
    sourceHashAndModificationLineageRequired: true,
    inactiveGamesMustRemainUnchanged: true,
    primitiveFallbackAllowed,
    primitiveFallbackCreatesVisualDebt: true,
    primaryActorPrimitiveFallbackAllowed: primitiveFallbackAllowed,
    authority: 'asset-acquisition-plan-only',
  });
}

export function createVibeVisualDebtEntry({ id = '', role = '', reason = '', source = '', stage = 'PROTOTYPE', severity = 'high' } = {}) {
  const debtId = String(id || `visual-debt-${stableHash([role, reason, source, stage].join('|'))}`);
  return Object.freeze({
    version: 1,
    id: debtId,
    role: String(role || '').trim(),
    reason: String(reason || '').trim() || 'temporary-visual-fallback',
    source: String(source || '').trim() || 'temporary-fallback',
    stage: String(stage || 'PROTOTYPE').trim().toUpperCase(),
    severity: String(severity || 'high').trim().toLowerCase(),
    status: 'OPEN',
    automaticCompletionForbidden: true,
    requiresRuntimeVisualReplacementOrExplicitApproval: true,
    authority: 'visual-debt-record',
  });
}

function clean(value) { return String(value ?? '').trim(); }
function has(value, words) { const text = clean(value).toLowerCase(); return words.some((word) => text.includes(String(word).toLowerCase())); }
function unique(values) { return [...new Set(values.filter(Boolean))]; }
function clamp01(value) { return Math.max(0, Math.min(1, Number(value) || 0)); }
function stableHash(value='') { let h=2166136261; for (const ch of String(value)) { h ^= ch.charCodeAt(0); h = Math.imul(h, 16777619); } return (h >>> 0).toString(36); }
function classifyLicense(license = '') {
  const value = clean(license).toLowerCase().replace(/_/g, '-');
  const ownedOriginal = /^(project-original|company-owned|owned-original|created-in-project)$/.test(value);
  const noDerivatives = /cc[- ]?by(?:-[a-z]+)*-nd\b|no[- ]?derivatives/.test(value);
  const cc0 = /\bcc0\b|creative commons zero|public domain/.test(value);
  const ccBy = /\bcc[- ]?by\b/.test(value) && !noDerivatives;
  const shareAlike = ccBy && /\bsa\b|share[- ]?alike/.test(value);
  const nonCommercial = ccBy && /\bnc\b|non[- ]?commercial/.test(value);
  return Object.freeze({ ownedOriginal, recognizedContentLicense: ownedOriginal || cc0 || ccBy || noDerivatives, derivativesAllowedByLicense: ownedOriginal || ((cc0 || ccBy) && !noDerivatives), attributionRequired: ccBy, shareAlikeRequired: shareAlike, commercialUseAllowed: ownedOriginal || !nonCommercial, noDerivatives });
}

function level(request, words) {
  if (!has(request, words)) return 0;
  if (has(request, ['최고', '최상', '시네마틱', 'AAA', '고도', '고급', '전면', '완전히', '리메이크'])) return 3;
  if (has(request, ['고퀄', '퀄리티', '디테일', '자연스럽게', '강화'])) return 2;
  return 1;
}

export function createVibeAssetReconstructionContract({ asset = {}, requestedTransforms = ASSET_TRANSFORMS, derivativePurpose = 'game-art-reconstruction' } = {}) {
  const license = clean(asset.license);
  const source = clean(asset.source);
  const explicit = asset.derivativesAllowed;
  const rights = classifyLicense(license);
  const derivativesAllowed = explicit === true || (explicit !== false && rights.derivativesAllowedByLicense);
  const transforms = unique((requestedTransforms || []).filter((item) => ASSET_TRANSFORMS.includes(item)));
  const attributionRequired = asset.attributionRequired === true || rights.attributionRequired;
  const redistributionAllowed = asset.redistributionAllowed === true || rights.ownedOriginal || (asset.redistributionAllowed !== false && rights.recognizedContentLicense && !rights.noDerivatives);
  const commercialUseAllowed = asset.commercialUseAllowed === true || rights.ownedOriginal || (asset.commercialUseAllowed !== false && rights.commercialUseAllowed && rights.recognizedContentLicense);
  const blockedReason = derivativesAllowed ? null : (!license && explicit !== false ? 'license-missing' : explicit === false || rights.noDerivatives ? 'derivatives-explicitly-forbidden' : 'derivative-permission-unverified');
  return Object.freeze({
    version: 3,
    assetId: clean(asset.id || asset.name || asset.path),
    source,
    license,
    ownedOriginal: rights.ownedOriginal,
    derivativePurpose,
    derivativesAllowed,
    attributionRequired,
    redistributionAllowed,
    commercialUseAllowed,
    shareAlikeRequired: rights.shareAlikeRequired,
    requestedTransforms: Object.freeze(transforms),
    allowedTransforms: Object.freeze(derivativesAllowed ? transforms : []),
    blockedReason,
    reconstruction: Object.freeze({ decompose: derivativesAllowed, recombine: derivativesAllowed, silhouetteRedesign: derivativesAllowed, variantGeneration: derivativesAllowed, animationPreparation: derivativesAllowed, artBibleNormalization: derivativesAllowed, mobileOptimization: derivativesAllowed }),
    provenance: Object.freeze({ preserveOriginalSource: true, preserveOriginalLicense: true, recordTransformHistory: true, recordDerivedAssetParent: true, originalOverwriteForbidden: true }),
    policy: Object.freeze({ licenseBeforeTransform: true, explicitRightsOverride: true, preserveSourceMetadata: true, preserveAttribution: attributionRequired, preserveShareAlike: rights.shareAlikeRequired, noUnverifiedDerivativeUse: true, noGameplayMutation: true, noSaveMutation: true, originalAssetImmutable:true }),
    authority: 'asset-transformation-gate',
  });
}

function derivedPathFor(asset, profileId, index) {
  const sourcePath = clean(asset.path || asset.id || asset.name || 'asset');
  const slash = sourcePath.lastIndexOf('/');
  const dir = slash >= 0 ? sourcePath.slice(0, slash) : 'assets';
  const file = slash >= 0 ? sourcePath.slice(slash + 1) : sourcePath;
  const dot = file.lastIndexOf('.');
  const base = dot > 0 ? file.slice(0, dot) : file;
  const ext = dot > 0 ? file.slice(dot) : '';
  return `${dir}/derived/${base}--v3-${profileId}-${index + 1}${ext}`;
}

// [바이브5.9 재창조 엔진] 기존 변형/모션/오디오 제작 책임을 재사용하는 분해·교환·재조합 계약.
// 완성 메시·오디오·애니메이션 파일을 여기서 꾸며내지 않으며, 검증 불가능한 출처는 차단한다.
export const VIBE_RECOMPOSITION_FAMILIES=Object.freeze({
  CHARACTER:Object.freeze({operations:['PART_SWAP','MATERIAL_REAUTHOR','RIG_REBIND'],production:'tools/vibe-variation-gym.mjs'}),
  CREATURE:Object.freeze({operations:['PART_SWAP','SILHOUETTE_KITBASH','RIG_REBIND'],production:'tools/vibe-variation-gym.mjs'}),
  BUILDING:Object.freeze({operations:['PART_SWAP','SET_DRESSING','KITBASH'],production:'tools/vibe-variation-gym.mjs'}),
  ENVIRONMENT:Object.freeze({operations:['LANDMARK_KITBASH','BIOME_BLEND','LOD_REAUTHOR'],production:'assets/vibe-environment-director.js'}),
  PROP:Object.freeze({operations:['PART_SWAP','KITBASH','MATERIAL_REAUTHOR'],production:'tools/vibe-variation-gym.mjs'}),
  MATERIAL:Object.freeze({operations:['LAYER_SWAP','SURFACE_REAUTHOR'],production:'assets/vibe-art-pipeline.js'}),
  UI:Object.freeze({operations:['ICON_LAYER_SWAP','STATE_COMPOSITE'],production:'assets/vibe-presentation-director.js'}),
  ICON:Object.freeze({operations:['ICON_LAYER_SWAP','STATE_COMPOSITE'],production:'assets/vibe-presentation-director.js'}),
  VFX:Object.freeze({operations:['EMITTER_REASSEMBLE','EVENT_SYNC'],production:'assets/vibe-motion-effects-director.js'}),
  MOTION:Object.freeze({operations:['RIG_RETARGET','POSE_LAYER_SWAP','ROOT_MOTION_MATCH'],production:'assets/vibe-motion-director.js'}),
  ANIMATION:Object.freeze({operations:['RIG_RETARGET','STATE_BLEND','LOOP_STITCH'],production:'assets/vibe-motion-director.js'}),
  AUDIO:Object.freeze({operations:['STEM_LAYER_SWAP','LOOP_STITCH','SPATIAL_MIX'],production:'assets/vibe-presentation-director.js'}),
  MUSIC:Object.freeze({operations:['STEM_LAYER_SWAP','LOOP_STITCH','TRANSITION_BLEND'],production:'assets/vibe-presentation-director.js'}),
  SFX:Object.freeze({operations:['TRANSIENT_LAYER_SWAP','SPATIAL_MIX'],production:'assets/vibe-presentation-director.js'})
});

// [분해·조립] 사용자가 제공한 ChatGPT 제작물/내부 자산도 원본 권리·실제 바이너리 SHA 증거가 있어야 후보가 된다.
// 후보 파일 생성과 게임 업로드는 원래의 Blender·네이티브 제작 워커 및 독립 QA가 수행한다.
export function createVibeAssetRecompositionPlan({
  gameId='',target='ROBLOX',sourceAssets=[],request='',maxRecipes=8,verifiedObservations=[]
}={}){
  const platform=clean(target).toUpperCase();
  const approved=[],rejected=[],assets=Array.isArray(sourceAssets)?sourceAssets.slice(0,32):[];
  for(const source of assets){
    const family=clean(source?.family||source?.category).toUpperCase();
    const id=clean(source?.id),sha256=clean(source?.sha256||source?.sourceSha256||source?.sourceHash).toLowerCase();
    const origin=clean(source?.origin).toUpperCase();
    const license=clean(source?.license).toUpperCase();
    const rights=license==='CC0'||license==='CC0-1.0'
      ||['PROJECT-ORIGINAL','CREATED-IN-PROJECT','COMPANY-OWNED'].includes(license)&&source?.ownerRightsVerified===true;
    const parentSafety=source?.securityBlocked!==true&&source?.quarantined!==true
      &&source?.gameUseForbidden!==true&&source?.derivativesAllowed!==false;
    const verified=source?.licenseVerified===true&&source?.commercialUseVerified===true
      &&source?.sourceBytesVerified===true&&source?.sourceHashVerified===true;
    const components=Array.isArray(source?.components)?source.components.slice(0,24):[];
    const parts=components.filter(part=>clean(part?.id)&&clean(part?.slot)
      &&/^[a-f0-9]{64}$/i.test(clean(part?.sha256||part?.sourceHash))
      &&part?.sourceBytesVerified===true&&part?.safeForReuse===true);
    const reasons=[];
    if(!id||!Object.hasOwn(VIBE_RECOMPOSITION_FAMILIES,family))reasons.push('ASSET_ID_OR_FAMILY_INVALID');
    if(!/^[a-f0-9]{64}$/.test(sha256))reasons.push('ORIGINAL_SHA256_REQUIRED');
    if(!rights||!verified)reasons.push('SOURCE_RIGHTS_AND_BINARY_PROOF_REQUIRED');
    if(!parentSafety)reasons.push('SOURCE_QUARANTINED_OR_MUTATION_FORBIDDEN');
    if(!parts.length)reasons.push('VERIFIED_DECOMPOSED_PART_REQUIRED');
    if(origin==='CHATGPT_GENERATED'&&source?.ownerRightsVerified!==true)
      reasons.push('CHATGPT_OUTPUT_OWNER_RIGHTS_REVIEW_REQUIRED');
    if(reasons.length){
      rejected.push(Object.freeze({id:id||null,family:family||null,reasons:Object.freeze(reasons)}));
      continue;
    }
    approved.push(Object.freeze({
      id,family,sha256,origin,license,
      parts:Object.freeze(parts.map(part=>Object.freeze({
        id:clean(part.id),slot:clean(part.slot).toUpperCase(),
        sha256:clean(part.sha256||part.sourceHash).toLowerCase(),
        rigProfile:clean(part.rigProfile).toUpperCase()||null,
        compatibilityGroup:clean(part.compatibilityGroup).toUpperCase()||null
      }))),
      production:VIBE_RECOMPOSITION_FAMILIES[family].production,
      operators:VIBE_RECOMPOSITION_FAMILIES[family].operations
    }));
  }
  const recipes=[],limit=Math.max(0,Math.min(16,Math.floor(Number(maxRecipes)||8)));
  const requestedText=clean(request).toLowerCase();
  for(const base of approved){
    for(const donor of approved){
      if(base.id===donor.id||base.sha256===donor.sha256)continue;
      for(const basePart of base.parts){
        for(const donatedPart of donor.parts){
          if(recipes.length>=limit)break;
          if(basePart.slot!==donatedPart.slot)continue;
          if(base.family!==donor.family)continue;
          if(basePart.compatibilityGroup&&donatedPart.compatibilityGroup&&
            basePart.compatibilityGroup!==donatedPart.compatibilityGroup)continue;
          if(basePart.rigProfile!==donatedPart.rigProfile &&
            (basePart.rigProfile||donatedPart.rigProfile))continue;
          const operation=base.operators[0],recipeId='recompose-'+stableHash([
            base.sha256,donor.sha256,basePart.sha256,donatedPart.sha256,operation,platform
          ].join('|'));
          if(recipes.some(row=>row.id===recipeId))continue;
          recipes.push(Object.freeze({
            id:recipeId,gameId:clean(gameId)||null,platform,
            baseAssetId:base.id,donorAssetId:donor.id,
            parentHashes:Object.freeze([base.sha256,donor.sha256]),
            replacedPart:Object.freeze({id:basePart.id,slot:basePart.slot,sha256:basePart.sha256}),
            donorPart:Object.freeze({id:donatedPart.id,slot:donatedPart.slot,sha256:donatedPart.sha256}),
            operation,compatibleRig:basePart.rigProfile||null,
            production:base.production,
            sourceMutation:false,originalParentsImmutable:true,
            status:'COMPOSITION_RECIPE_NEEDS_NATIVE_AUTHORING_AND_RUNTIME_QA',
            externalModelMaySuggestParameters:true,externalModelMaySelfApprove:false,
            nativeOutputProduced:false,gameSourceApplied:false,robloxUploaded:false,
            authority:'EXISTING_GRAPHICS_AND_NATIVE_GAME_OWNER'
          }));
        }
      }
    }
  }
  const observations=Array.isArray(verifiedObservations)?verifiedObservations:[];
  // [재조합 학습] 정확한 레시피·부모·도너·플랫폼·해시를 검증하고 재전송 중복을 제거한다.
  // 기존 원본의 성공·실패 전후 비교는 다음 연습 순서만 바꾼다. 파일 생성/승격 판정에는 사용하지 않는다.
  const observedKeys=new Set();
  const evidence=observations.filter(row=>{
    const recipe=recipes.find(candidate=>candidate.id===clean(row?.recipeId)
      &&candidate.baseAssetId===clean(row?.parentAssetId));
    if(!recipe||row?.independentQaPassed!==true||row?.runtimeObserved!==true
      ||row?.rightsVerified!==true||row?.sourceAndOutputHashesVerified!==true
      ||!/^[a-f0-9]{40}$/i.test(clean(row?.sourceRevision))
      ||!/^[a-f0-9]{64}$/i.test(clean(row?.outputSha256)))return false;
    if(row?.gameId!=null&&clean(row.gameId)!==clean(gameId))return false;
    if(row?.platform!=null&&clean(row.platform).toUpperCase()!==platform)return false;
    if(row?.donorAssetId!=null&&clean(row.donorAssetId)!==recipe.donorAssetId)return false;
    if(row?.baseSourceSha256!=null&&clean(row.baseSourceSha256).toLowerCase()!==recipe.parentHashes[0])return false;
    if(row?.donorSourceSha256!=null&&clean(row.donorSourceSha256).toLowerCase()!==recipe.parentHashes[1])return false;
    const key=[recipe.id,clean(row.sourceRevision),clean(row.outputSha256)].join('|');
    if(observedKeys.has(key))return false;
    observedKeys.add(key);return true;
  });
  const recipeFeedback=Object.freeze(recipes.map(recipe=>{
    const records=evidence.filter(row=>clean(row.recipeId)===recipe.id);
    const passed=records.filter(row=>clean(row.outcome).toUpperCase()==='PASS'&&row?.nativeRuntimeVerified===true).length;
    const failed=records.filter(row=>clean(row.outcome).toUpperCase()==='FAIL').length;
    const scored=records.filter(row=>row?.beforeScore!=null&&row?.afterScore!=null
      &&Number.isFinite(Number(row.beforeScore))&&Number.isFinite(Number(row.afterScore))
      &&Number(row.beforeScore)>=0&&Number(row.beforeScore)<=100
      &&Number(row.afterScore)>=0&&Number(row.afterScore)<=100);
    const delta=scored.length?Number((scored.reduce((sum,row)=>
      sum+Number(row.afterScore)-Number(row.beforeScore),0)/scored.length).toFixed(2)):null;
    // 검증된 실패 회피 + 우수한 후보 재검증을 우선한다. 0개인 후보도 계속 탐색 대상으로 둔다.
    const priorityScore=Number((records.length?35:60)+(passed*15)-(failed*30)
      +(delta??0)).toFixed(2);
    return Object.freeze({recipeId:recipe.id,observations:records.length,
      runtimePassReferences:passed,verifiedFailureReferences:failed,
      scoredComparisons:scored.length,meanQualityDelta:delta,priorityScore,
      productionFileVerified:false,canonicalLearningAccepted:false});
  }));
  const rankedRecipeIds=Object.freeze([...recipeFeedback].sort((a,b)=>
    b.priorityScore-a.priorityScore||a.recipeId.localeCompare(b.recipeId)).map(row=>row.recipeId));
  return Object.freeze({
    version:2,kind:'VIBE_ASSET_COMPONENT_RECOMPOSITION',gameId:clean(gameId)||null,
    platform,request:requestedText.slice(0,180),families:Object.freeze(Object.keys(VIBE_RECOMPOSITION_FAMILIES)),
    inspectedCount:assets.length,approvedCount:approved.length,rejectedCount:rejected.length,
    approvedParents:Object.freeze(approved),rejectedParents:Object.freeze(rejected),
    recipes:Object.freeze(recipes),recipeFeedback,rankedRecipeIds,
    nextPracticeRecipeId:rankedRecipeIds[0]||null,
    verifiedObservations:Object.freeze(evidence.map(row=>Object.freeze({
      recipeId:clean(row.recipeId),outputSha256:clean(row.outputSha256),
      sourceRevision:clean(row.sourceRevision),
      outcome:['PASS','FAIL'].includes(clean(row.outcome).toUpperCase())?clean(row.outcome).toUpperCase():'OBSERVED_ONLY'
    }))),
    rejectedOrUnanchoredObservations:observations.length-evidence.length,
    incumbentAlgorithms:Object.freeze(['EXISTING_BLENDER_KITBASH','EXISTING_MOTION_RETARGET',
      'EXISTING_V3_VARIANT_TOURNAMENT','EXISTING_EPSILON_GREEDY_VARIATION_GYM']),
    externalFreeModelRouter:'tools/vibe2-gemini-free-rotation.mjs#selectVibe59FreeExperts',
    verifiedLearningOwner:'tools/department-learning-memory.mjs',
    externalDistillationOwner:'tools/vibe2-external-ai-distillation.mjs',
    noNewQueueOrPipeline:true,
    noOriginalOverwrite:true,gameplayAndSavePreserved:true,
    verifiedObservationIsNotModelTraining:true,feedbackChangesPracticeOrderOnly:true,
    automaticModelWeightUpdate:false,
    runtimeQaAndOwnerReviewStillRequired:true,
    status:recipes.length?'RECIPES_PENDING_NATIVE_AUTHORING_AND_RUNTIME_QA':
      rejected.length?'SOURCE_OR_PART_VERIFICATION_REQUIRED':'NO_COMPATIBLE_VERIFIED_PARTS',
    authority:'GRAPHICS_PRODUCTION_RESEARCH_ADVISORY_ONLY'
  });
}

export function createVibeAssetVariantPlan({ asset = {}, requestedTransforms = ASSET_TRANSFORMS, variantCount = 3 } = {}) {
  const rights = createVibeAssetReconstructionContract({asset,requestedTransforms,derivativePurpose:'vibe3-non-destructive-variant-tournament'});
  const count = Math.max(2, Math.min(6, Math.floor(Number(variantCount) || 3)));
  if (!rights.derivativesAllowed) return Object.freeze({version:1,ready:false,rights,variants:Object.freeze([]),blockedReason:rights.blockedReason,authority:'vibe3-asset-variant-plan'});
  const allowed = new Set(rights.allowedTransforms);
  const variants = Array.from({length:count},(_,index)=>{
    const profile=V3_VARIANT_PROFILES[index%V3_VARIANT_PROFILES.length];
    let transforms=profile.transforms.filter(item=>allowed.has(item));
    if(!transforms.length)transforms=rights.allowedTransforms.slice(0,Math.max(1,Math.min(4,rights.allowedTransforms.length)));
    const id=`${profile.id}-${index+1}-${stableHash(`${rights.assetId}|${profile.id}|${index}`)}`;
    return Object.freeze({
      id,
      parentAssetId:rights.assetId,
      profile:profile.id,
      transforms:Object.freeze(transforms),
      outputPath:derivedPathFor(asset,profile.id,index),
      sourceOverwrite:false,
      provenanceRequired:true,
      attributionRequired:rights.attributionRequired,
      shareAlikeRequired:rights.shareAlikeRequired,
      authority:'asset-variant-candidate-only',
    });
  });
  return Object.freeze({version:1,ready:true,rights,variantCount:count,variants:Object.freeze(variants),originalImmutable:true,authority:'vibe3-asset-variant-plan'});
}

export function evaluateVibeAssetVariant(variant={},metrics={}) {
  const blocked=[];
  if(variant.sourceOverwrite!==false)blocked.push('original-overwrite-forbidden');
  if(variant.provenanceRequired!==true)blocked.push('provenance-required');
  if(metrics.provenanceRecorded!==true)blocked.push('provenance-not-recorded');
  if(metrics.referenceIntegrity!==true)blocked.push('reference-integrity-failed');
  if(metrics.mobilePerformancePass!==true)blocked.push('mobile-performance-failed');
  const style=clamp01(metrics.styleConsistency);
  const silhouette=clamp01(metrics.silhouetteReadability);
  const quality=clamp01(metrics.visualQuality);
  const animation=clamp01(metrics.animationReadiness??0.5);
  const performance=clamp01(metrics.performanceScore??(metrics.mobilePerformancePass?1:0));
  const score=style*0.28+silhouette*0.24+quality*0.24+animation*0.10+performance*0.14;
  return Object.freeze({id:clean(variant.id),eligible:blocked.length===0,score:Number(score.toFixed(6)),blockedReasons:Object.freeze(blocked),metrics:Object.freeze({styleConsistency:style,silhouetteReadability:silhouette,visualQuality:quality,animationReadiness:animation,performanceScore:performance}),outputPath:clean(variant.outputPath),authority:'deterministic-art-variant-evaluation'});
}

export function selectVibeAssetVariant({plan,results=[],minScore=0.72}={}) {
  if(!plan?.ready)return Object.freeze({version:1,ready:false,winner:null,evaluations:Object.freeze([]),blockedReasons:Object.freeze([plan?.blockedReason||'variant-plan-not-ready']),authority:'deterministic-art-variant-tournament'});
  const byId=new Map((results||[]).map(item=>[clean(item?.id||item?.variantId),item]));
  const evaluations=plan.variants.map(variant=>evaluateVibeAssetVariant(variant,byId.get(variant.id)||{})).sort((a,b)=>b.score-a.score||a.id.localeCompare(b.id));
  const winner=evaluations.find(item=>item.eligible&&item.score>=clamp01(minScore))||null;
  const blocked=[];
  if(results.length<plan.variantCount)blocked.push('all-variants-must-be-observed');
  if(!winner)blocked.push('no-verified-art-winner');
  return Object.freeze({version:1,ready:blocked.length===0&&Boolean(winner),winner,evaluations:Object.freeze(evaluations),blockedReasons:Object.freeze(blocked),selectionRule:'rights-first-then-style-silhouette-quality-animation-performance',originalImmutable:true,authority:'deterministic-art-variant-tournament'});
}

export function createVibeArtPipeline({ request = '', target = 'auto', style = null, quality = 'auto' } = {}) {
  const prompt = clean(request);
  if (!prompt) throw new Error('art pipeline request required');
  const artLevel = quality === 'auto' ? level(prompt, QUALITY_WORDS.art) : Number(quality) || 1;
  const animationLevel = quality === 'auto' ? level(prompt, QUALITY_WORDS.animation) : Number(quality) || 1;
  const vfxLevel = quality === 'auto' ? level(prompt, QUALITY_WORDS.vfx) : Number(quality) || 1;
  const audioLevel = quality === 'auto' ? level(prompt, QUALITY_WORDS.audio) : Number(quality) || 1;
  const needsArt = artLevel > 0 || animationLevel > 0 || vfxLevel > 0;
  const states = ['idle', 'move', 'attack', 'hit', 'skill', 'death'];
  const layers = ['캐릭터 실루엣','본체/장비 파츠','그림자','방향 전환','애니메이션 상태','피격/공격 판정 연결','VFX 레이어','UI 피드백'];
  const steps = [];
  if (needsArt) steps.push('개발 에이전트가 현재 화면·에셋·Game DNA를 분석하고 부족한 표현을 능동적으로 식별');
  if (needsArt) steps.push('현재 에셋과 스타일을 분석하고 Art Bible·Style Lock·Material/Environment/Animation/VFX/Lighting/UI 언어를 포함한 목표 비주얼 프로필 확정');
  if (needsArt) steps.push('장면별 감정·위험도·플레이어 시선 목표·세계 맥락·게임플레이 가독성을 먼저 정의하고 카메라·조명·재질·환경·사운드를 같은 의도로 정렬');
  if (needsArt) steps.push('7개 Visual Target Frame 역할을 잠그고 실제 런타임 비교 기준으로 사용');
  if (needsArt) steps.push('플레이어·주 보스/적·시그니처 무기·핵심 랜드마크·시작지역을 Hero Quality 기준점으로 우선 완성');
  if (needsArt) steps.push('원본 에셋 라이선스와 파생저작물 허용 여부를 변형 전에 검사');
  if (needsArt) steps.push('허용 에셋은 원본을 보존한 채 V3 변형 후보를 최소 3개 독립 생성하고 각각 별도 derived 경로에 저장');
  if (needsArt) steps.push('변형 후보를 스타일 일관성·실루엣 가독성·시각 품질·애니메이션 준비도·모바일 성능으로 실제 화면 비교 후 1개만 채택');
  if (needsArt) steps.push('모든 Unity/Roblox 네이티브 게임은 회사 라이브러리를 먼저 조회하고, 같은 게임/회사 검증 자산 → 라이선스 검증 기존 저장소 → 라이선스 검증 외부 에셋·모션 → 리타겟/클린업 → 신규 제작 순서로 부족한 부분을 채운다');
  if (needsArt) steps.push('사용 가능한 target-compatible 자산은 신규 제작보다 먼저 실제 게임 책임 위치에 적용한다. 같은 게임에 이미 바인딩된 자산은 품질이 비슷하면 통합비용이 가장 낮은 후보로 우선하고, 실제 게임 카메라에서 부족한 부위만 파생 재제작한다');
  if (needsArt) steps.push('기존 자산 전체를 버리고 다시 만드는 대신 실루엣/구조/재질/리그/접촉/LOD 중 약한 책임만 파생본으로 재authoring하고 원본은 불변으로 유지한다');
  if (needsArt) steps.push('외부 에셋·모션은 다운로드만으로 회사 자산이 되지 않는다. 출처·라이선스·변형 이력을 보존하고 플랫폼 네이티브 적용과 실제 런타임·모바일 QA를 통과한 뒤에만 승격한다');
  if (needsArt) steps.push('Studio Asset Universe에서 CHARACTER/CREATURE/BUILDING/ENVIRONMENT/WEAPON/SKILL/MATERIAL/AUDIO/VFX/UI/MOTION/PROP 전체 Coverage를 스캔하고 실제 게임 수요·Style Lock·플랫폼 기준의 최대 gap부터 채운다');
  if (needsArt) steps.push('모든 Vibe 네이티브 업그레이드는 12개 에셋 계열을 전부 평가하고, 기존 게임에 존재하는 계열은 실제 책임 소스에 APPLIED로 바인딩한다. 배경·지형·건물·마을·학교·상점·랜드마크·소품은 ENVIRONMENT/BUILDING/PROP 실제 에셋 사용을 요구하며 마커/색상/단일 primitive만으로 완료 처리하지 않는다');
  if (needsArt) steps.push('몬스터는 30+ Body Plan/50+ Species 체계에서 silhouette/locomotion/attack/signature/audio/hit-death identity를 검증하고 색상만 바꾼 변종은 별도 종으로 세지 않는다');
  if (needsArt) steps.push('의복/갑옷은 15개 layer slot과 테마 문법·체형/리그 호환·clipping을 검사하고 충돌 시 alternate variant를 선택하거나 조합을 차단한다');
  if (needsArt) steps.push('건물/실내는 Foundation→Wall→Door/Window→Upper Floor→Roof→Decoration→Interior→Navigation QA 문법과 player/NPC 동선·collision을 검증한다');
  if (needsArt) steps.push('환경은 Biome DNA와 Prop Density Director를 사용해 terrain/vegetation/water/fog/sky/lighting/landmark/ambience/creature/architecture preference를 같은 지역 언어로 연결한다');
  if (needsArt) steps.push('무기-모션, 스킬 Cast→VFX→Projectile/Impact→Audio→Camera→Reaction, 재질·오디오 variation·damage/destruction presentation을 Cross-Asset Compatibility Graph로 연결한다');
  if (needsArt) steps.push('Universal Gap Fill은 검증 회사 자산→저장소→안전 파생→라이선스 검증 외부→PREPARED_SEMANTIC→신규 네이티브 제작 순서를 따르며 semantic seed는 실게임 runtime PASS 전 VERIFIED로 취급하지 않는다');
  if (artLevel) steps.push(`${artLevel >= 3 ? '고품질' : artLevel === 2 ? '상세' : '기본'} 캐릭터·적·보스·배경 에셋 구성`);
  if (artLevel >= 2) steps.push('허용 에셋을 분해하고 크롭/스케일/회전/색/명암/재질/실루엣을 재가공');
  if (artLevel >= 2) steps.push('분리 파츠를 재조합하고 지역종·변이종·보스 파생 디자인을 구성');
  if (artLevel >= 2) steps.push('Art Bible 기준으로 서로 다른 원본의 색·형태·재질·조명을 통일하고 raw asset-pack/kitbash 느낌을 제거');
  if (artLevel >= 2) steps.push('배경을 전경/중경/후경으로 구성하고 지역 랜드마크·set dressing·환경 스토리텔링·이동/전투 가독성을 확보');
  if (needsArt) steps.push('기존 게임을 포함한 모든 최종 게임플레이 월드는 실제 3D 메시·입체 지형·깊이 있는 카메라·공간 오브젝트로 구성한다. 2D·2.5D·평면 메시와 패럴랙스만으로 최종 통과시키지 않는다. 캐릭터·몬스터·건물·무기·소품 공용 라이브러리도 실제 3D만 채택한다. UI·텍스처·오디오는 보조 2D 자원으로 허용하며 기존 게임 규칙과 저장 데이터는 보존한다.');
  if (animationLevel) steps.push(`분리 파츠 기반 ${states.join('/')} 애니메이션 구성`);
  if (animationLevel) steps.push('공격 시작/명중/종료 타이밍을 실제 판정과 동기화');
  if (animationLevel) steps.push('PRIMARY_MOTION + SECONDARY_MOTION + PROCEDURAL_RESPONSE를 겹쳐 가감속·회전보간·체중이동·상태 블렌딩·시선/피격 방향 반응을 캐릭터와 종별로 차별화');
  if (animationLevel || needsArt) steps.push('사람형은 Idle/Walk/Jog/Run/Sprint/Start/Stop/Strafe/Backward/45·90·180도 Turn/Jump/Land/Crouch를 스튜디오 기본 이동 세트로 구축하고 약·강공격/가드/회피/방향 피격/넉백/스턴/다운/기상/사망을 전투 기본 세트로 연결');
  if (animationLevel || needsArt) steps.push('맨손 전투는 복싱·킥복싱·무에타이·가라테·태권도·산타·우슈/쿵푸·그래플링·MMA·무협 판타지까지 스타일군을 계속 연구하고, 가드/보법/주먹/팔꿈치/무릎/킥/방어/카운터/잡기/던지기/낙법/다운/기상/공중연계/피니셔 모션을 대전 액션용으로 확장한다');
  if (animationLevel || needsArt) steps.push('맨손 대전 모션은 STARTUP/CONTACT/RECOVERY/COUNTER/LAUNCH/AIR/WALL/KNOCKDOWN/TECH/THROW/PARRY/REVERSAL/FINISHER 역할 메타데이터를 제공하되 데미지·히트박스·쿨다운·콤보 규칙 자체는 게임 로직이 소유한다');
  if (animationLevel || needsArt) steps.push('2인 잡기/던지기는 공격자와 피격자 리그 위치·접촉·낙법을 쌍으로 맞추고 Unity/Roblox 각각에서 재리타겟·런타임 검증한다');
  if (animationLevel || needsArt) steps.push('무협 맨손은 장법·지법·조법·보법·회전회피·공중장법·대시타격·런처·공중추격을 판타지 표현층으로 연구하되 실제 게임 판정 의미는 바꾸지 않는다');
  if (animationLevel || needsArt) steps.push('모션 원본이 외부 모캡/애니메이션이면 발접지·발미끄러짐·루트/골반 궤적·체중 이동·회전 발디딤·손/무기 접촉·루프·관절/메시·타격 이벤트를 클린업한 뒤 사용');
  if (animationLevel || needsArt) steps.push('네발·곤충·뱀/파충·비행·골렘/거대 보스는 실제 신체구조와 종별 움직임을 연구해 별도 이동/회전/공격/피격/사망 언어를 만들며 비휴머노이드에 사람 모션을 단순 재사용하지 않는다');
  if (animationLevel || needsArt) steps.push('고블린·오크·미노타우로스·오우거·트롤·늑대인간·구울·골격형 등 두발 몬스터는 리그 공유 가능 여부와 별개로 SMALL/STANDARD/HEAVY/DIGITIGRADE/HUNCHED/APE_LIKE/SKELETAL/BOSS 체형군을 분리하고 체중·보폭·회전·공격·피격·사망 모션 정체성을 따로 연구한다');
  if (animationLevel || needsArt) steps.push('카툰/셀셰이딩/다크판타지/로우폴리/리얼리스틱/치비 등 게임 Style Lock에 맞춰 같은 검증 리그·모션 의미를 비율·실루엣·키포즈·anticipation·overshoot·squash/stretch·반동·표정·VFX 언어로 파생 변형할 수 있다');
  if (animationLevel || needsArt) steps.push('스타일 변형은 이동속도·히트박스·데미지·쿨다운·멀티플레이 의미를 바꾸지 않고 authoritative root movement envelope와 contact marker 동기화를 보존한다');
  if (animationLevel || needsArt) steps.push('Creature Archetype→Rig→Locomotion→Combat→Hit/Death→VFX→Environment→Style Variant→Unity/Roblox 네이티브 변형을 라이브러리 ID 참조로 연동한다');
  if (vfxLevel) steps.push(`${vfxLevel >= 3 ? '고급' : vfxLevel === 2 ? '상세' : '기본'} 히트·폭발·스킬·사망 VFX 구성`);
  if (vfxLevel) steps.push('게임 고유 VFX 언어를 유지하고 ambient/normal/heavy/critical-signature/boss-ultimate 강도 계층을 분리');
  if (audioLevel) steps.push('BGM과 전투/UI 효과음의 이벤트 연결');
  if (audioLevel) steps.push('audio 부서가 제작·선정한 음악을 탐험/긴장/전투/위기/보스/승리/휴식/특수 이벤트 상태와 컨셉에 맞게 바인딩');
  steps.push('모바일 해상도에서 실루엣 가독성·디테일·성능을 확인하고 필요 시 표현만 단순화');
  steps.push('에셋 라이선스·출처·귀속·경로·참조 무결성 검사');
  steps.push('실제 게임 화면에서 시각 품질·모션 가독성·VFX 과밀도를 비교하고 부족하면 표현 계층만 재수정');
  steps.push('실제 런타임 전/후 캡처를 같은 카메라·조명·상태에서 비교하고 결함을 ENVIRONMENT/COHESION/PRESENTATION/INTERFACE/SCENE_OBJECT 단위로 분해해 책임 범위만 다시 수정');
  steps.push('HUD·메뉴·미니맵·상호작용은 게임별 요구된 표면만 선언하고 모바일 런타임에서 실제 관찰·검토된 경우에만 완료 처리');
  steps.push('디자인·맵·실제 화면을 대조해 선언된 필수 오브젝트가 실제 장면에 바인딩됐는지 확인하고 누락은 게임 규칙을 바꾸지 않는 시각 오브젝트 보완으로만 되돌림');
  steps.push('GRAPHICS_PASS는 현재 표현 범위의 검증 체크포인트로만 기록하고 내부/공개 출시 뒤에도 다음 증거와 사용자 수정요청에 따라 계속 발전');
  const godot = target === 'godot' || /godot|고도|\.gd|씬/i.test(prompt);
  const web = target === 'web' || /웹|브라우저|html|javascript/i.test(prompt);
  const implementation = godot ? ['Node3D/CharacterBody3D','실제 입체 MeshInstance3D와 3D 지형·오브젝트','AnimationTree/AnimationPlayer','GPUParticles3D','AudioStreamPlayer3D'] : web ? ['Unity Web은 기존 Unity 3D 씬을 WebGL로 빌드하고 일반 Web은 WebGL/Three/Babylon 실제 3D만 사용','실제 3D 메시·입체 월드 오브젝트·깊이 카메라','3D 지형·건물·캐릭터·몬스터·무기 라이브러리','공간 조명·접지 그림자·깊이 VFX','Web Audio API','2D UI 오버레이'] : ['플랫폼 네이티브 실제 3D 메시·입체 월드 렌더러','3D 리그/애니메이터','깊이 대응 VFX·조명·카메라','2D UI 오버레이','오디오 이벤트'];
  return Object.freeze({
    version: 12,
    generation:'V3',
    target: godot ? 'godot' : web ? 'web' : target,
    quality: Object.freeze({ art: artLevel, animation: animationLevel, vfx: vfxLevel, audio: audioLevel }),
    style: style || '프로젝트 기존 스타일 분석 후 일관된 스타일로 확정',
    assetAcquisition: Object.freeze({ order: VIBE_ASSET_ACQUISITION_ORDER, preferVerifiedCompanyAssets:true, companyLibraryLookupRequiredForNative:true, existingRepositoryBeforeExternal:true, externalGapFillBeforeNewAuthoring:true, rightsVerifiedRepositoryOrExternalBeforeUse:true, externalMotionIsInputMaterialUntilRuntimeVerified:true, reconstructWhenRightsAllow:true, createWhenNoVerifiedCandidate:false, cc0Only:true, cc0OriginalModificationRequired:true, inactiveGamesMustRemainUnchanged:true, primitiveFallbackAllowed:false, fallbackCreatesVisualDebt:true }),
    minimumSpatialPresentation: Object.freeze({ required:needsArt, minimumFinalGameplayDimension:'3D', preferred:'REAL_3D_REQUIRED', flat2DFinalGameplayForbidden:true, twoPointFiveDFinalPassForbidden:true, allSpatialGameplayLibraryAssets3dOnly:true, realNativeMeshRuntimeProofRequired:true, ui2DOverlayAllowed:true, acceptedTechniques:Object.freeze(['ISOMETRIC_OR_OBLIQUE_PROJECTION','PERSPECTIVE_OR_ORTHOGRAPHIC_DEPTH_CAMERA','FOREGROUND_MIDGROUND_BACKGROUND_PARALLAX','DEPTH_SORTED_WORLD_ENTITIES','HEIGHT_OR_VERTICALITY','DIRECTIONAL_LIGHT_AND_CONTACT_SHADOWS','DEPTH_AWARE_VFX','CAMERA_PAN_ZOOM_ORBIT_WITH_WORLD_DEPTH']), actualRuntimeEvidenceRequired:true, markerOnlyPassForbidden:true, techniquesAloneCannotPassWithoutReal3dMesh:true, existing2DAction:'MANDATORY_IN_PLACE_NATIVE_3D_REDEVELOPMENT' }),
    runtimeVisualAcceptance: Object.freeze({ required:needsArt, goldenSceneRoles:VIBE_GOLDEN_SCENE_ROLES, highEndTargetFrameRoles:VIBE_HIGH_END_TARGET_FRAME_ROLES, actualRuntimeCaptureRequired:needsArt, mobileInterfaceEvidence:Object.freeze({orientations:Object.freeze(['PORTRAIT','LANDSCAPE']),exactSourceAndImageHashRequired:true,pixelReviewRequired:true,touchInputRequired:true,minimumTouchTargetPixels:44,safeAreaAndOverlapMeasurementsRequired:true,thumbnailCannotProveGameplayUi:true}), compareAgainstLastPassingPresentation:true, beforeAfterVisualRegressionRequired:true, markerOnlyPassForbidden:true, primaryActorPrimitivePlaceholderForbiddenAfterPrototype:true, environmentCoverageRequired:true, platformPerformanceEvidenceRequired:true, graphicsCheckpointOnly:true, graphicsPassIsTerminal:false, releaseAuthority:false }),
    highEndVisual: Object.freeze({
      required:needsArt,
      target:'HIGH_END_COMMERCIAL_NATIVE_PRESENTATION',
      artBibleRequired:true,
      styleLockRequired:true,
      targetFrames:VIBE_HIGH_END_TARGET_FRAME_ROLES,
      heroQualityTargets:Object.freeze(['PLAYER_CHARACTER','PRIMARY_BOSS','PRIMARY_ENEMY','SIGNATURE_WEAPON_OR_TOOL','KEY_LANDMARK','STARTING_HUB_OR_FIRST_REGION']),
      purposefulAssetDefault:true,
      environmentAndBackgroundFirstClass:true,
      worldLayers:Object.freeze(['FOREGROUND','MIDGROUND','BACKGROUND']),
      landmarkPerMajorRegionRequired:true,
      setDressingRequired:true,
      antiKitbashGateRequired:true,
      platformSpecificReauthoringExpected:true,
      primitiveFallbackPrototypeOnly:true,
      cinematicDirectionAxes:VIBE_CINEMATIC_DIRECTION_AXES,
      continuousEvolution:true,
      continuesAfterInternalRelease:true,
      continuesAfterPublicRelease:true,
      presentationCompletionIsTerminal:false
    }),
    art: Object.freeze({ required: needsArt, layers: Object.freeze(layers), replaceableAssets: true, silhouetteRequired: true, reconstructionSupported: true, transforms: ASSET_TRANSFORMS, derivativeGateRequired: true, artBibleNormalization: true, variantGeneration: true, selfTransformExistingAssets:true, nonDestructiveVariants:true, variantTournament:true, defaultVariantCount:3, originalOverwriteForbidden:true }),
    studioAssetUniverse:createStudioAssetUniversePlan({
      assets:[],
      repositoryAssets:[],
      externalSources:[],
      platform:target==='roblox'?'ROBLOX':target==='unity'?'UNITY':'UNITY',
      styleFamily:style||'STYLIZED_FANTASY'
    }),
    studioAssetUniverseContract:Object.freeze({
      target:STUDIO_ASSET_UNIVERSE_TARGET,
      families:STUDIO_ASSET_FAMILIES,
      creatureBodyPlans:CREATURE_BODY_PLANS,
      creatureSpecies:CREATURE_SPECIES,
      clothingLayerSlots:CLOTHING_LAYER_SLOTS,
      biomes:BIOME_FAMILIES,
      buildingThemes:BUILDING_THEMES,
      phases:Object.freeze(['STUDIO_ASSET_UNIVERSE_FOUNDATION','AUTONOMOUS_LIBRARY_POPULATION_24H']),
      universalCoverageScanner:true,
      crossAssetCompatibilityGraph:true,
      assetIdentityQa:true,
      styleBibleGenerator:true,
      libraryHeatmap:true,
      autonomousGapFill24h:true,
      preparedSemanticMayNotClaimVerified:true,
      gameplayAuthority:false
    }),
    animation: Object.freeze({
      required: animationLevel > 0 || needsArt,
      target:'STUDIO_GRADE_GAME_MOTION',
      states:Object.freeze(states),
      partSeparated:animationLevel >= 2,
      motionSyncRequired:true,
      motionLayers:VIBE_MOTION_LAYERS,
      motionSourceOrder:VIBE_STUDIO_MOTION_SOURCE_ORDER,
      humanoidLocomotion:VIBE_STUDIO_HUMANOID_LOCOMOTION,
      humanoidCombat:VIBE_STUDIO_HUMANOID_COMBAT,
      unarmedCombat:Object.freeze({
        target:'VERSUS_ACTION_READY_STUDIO_GRADE_UNARMED_COMBAT',
        noArtificialStyleOrMotionCap:true,
        styleFamilies:VIBE_UNARMED_STYLE_FAMILIES,
        stanceAndGuard:VIBE_UNARMED_STANCE_GUARD,
        footwork:VIBE_UNARMED_FOOTWORK,
        strikes:VIBE_UNARMED_STRIKES,
        kicks:VIBE_UNARMED_KICKS,
        defenseAndCounter:VIBE_UNARMED_DEFENSE_COUNTER,
        grappleAndThrow:VIBE_UNARMED_GRAPPLE_THROW,
        recovery:VIBE_UNARMED_RECOVERY,
        wuxiaFantasy:VIBE_UNARMED_WUXIA,
        versusActionSlots:VIBE_UNARMED_VERSUS_ACTION,
        comboRoles:VIBE_UNARMED_COMBO_ROLES,
        motionMetadata:VIBE_UNARMED_MOTION_METADATA,
        pairedActorAlignmentRequiredForThrows:true,
        animationTimingMarkersMayNotOwnGameplayRules:true
      }),
      creatureFamilies:VIBE_STUDIO_CREATURE_FAMILIES,
      bipedCreature:Object.freeze({
        target:'BODY_PLAN_SPECIFIC_BIPED_CREATURE_MOTION',
        families:VIBE_BIPED_CREATURE_FAMILIES,
        sharedRigDoesNotImplySharedMotionIdentity:true,
        speedScaleOnlyVariationForbidden:true,
        humanWalkWithOnlyScaleChangeForbidden:true,
        goblin:Object.freeze({family:'SMALL_HUMANOID_BIPED',traits:Object.freeze(['LOW_CENTER_OF_MASS','SHORT_STRIDE','FAST_PIVOT','QUICK_RECOVERY']),signatureMotionCandidates:Object.freeze(['SCAMPER_RUN','QUICK_SLASH','CLUB_SWING','SIDESTEP_EVADE','PANIC_BACKSTEP','FAST_FALL_DEATH'])}),
        minotaur:Object.freeze({family:'HEAVY_BIPED',traits:Object.freeze(['HEAD_AND_HORN_MASS','CHARGE_LEAN','BRAKING_INERTIA','HORN_ATTACK_NECK_SPINE_PELVIS_CHAIN','HEAVY_COLLAPSE_DEATH']),signatureMotionCandidates:Object.freeze(['HORN_CHARGE','HORN_GORE','SHOULDER_RAM','HEAVY_STOMP','RAGE_SNORT','WALL_IMPACT_RECOVERY'])})
      }),
      styleVariants:Object.freeze({
        target:'STYLE_LOCK_AWARE_ASSET_AND_MOTION_DERIVATION',
        styles:VIBE_CREATURE_STYLE_VARIANTS,
        cartoonTransforms:VIBE_CARTOON_MOTION_TRANSFORMS,
        libraryGraph:VIBE_CREATURE_LIBRARY_GRAPH,
        styleLockAlwaysWins:true,
        sameSourceMayHaveMultipleStyleVariants:true,
        originalImmutableAndDerivedProvenanceRequired:true,
        gameplayAuthorityImmutable:true,
        rootMotionMustRespectAuthoritativeMovementEnvelope:true,
        contactMarkersMustRemainSynchronized:true,
        runtimeVerificationRequiredPerGameAndPlatform:true
      }),
      motionDirector:createMotionDirectorPlan({
        platform:target==='roblox'?'ROBLOX':target==='unity'?'UNITY':'UNITY',
        bodyPlan:'HUMANOID',
        rigProfile:'HUMANOID',
        styleFamily:style||'STYLIZED_FANTASY',
        motionCandidates:[],
        context:{styleFamily:style||'STYLIZED_FANTASY'},
        layers:{},
        skill:{}
      }),
      motionDirectorContract:Object.freeze({
        target:'HIGH_END_COMPOSABLE_MOTION_DIRECTOR',
        compositionChannels:MOTION_COMPOSITION_CHANNELS,
        motionDNAFields:MOTION_DNA_FIELDS,
        grammars:MOTION_GRAMMARS,
        libraryGraphNodes:MOTION_LIBRARY_GRAPH_NODES,
        continuousExpansion:true,
        noArtificialCombinationCap:true,
        gameplayAuthority:false
      }),
      retargetCleanup:VIBE_STUDIO_RETARGET_CLEANUP,
      characterAndCreatureActing:true,
      speciesReferenceStudyRequired:true,
      blindHumanoidMotionReuseForNonHumanoidForbidden:true,
      platformNativeRetargetAndRuntimeEvidenceRequired:true,
      accelerationDeceleration:true,
      turnInterpolation:true,
      stateBlend:true,
      weightTransfer:true,
      directionalHitResponse:true,
      nonMechanicalIdleVariation:true
    }),
    vfx: Object.freeze({ required: vfxLevel > 0 || animationLevel >= 2, hit: true, skill: true, death: true, screenFeedback: true, gameSpecificLanguage:true, intensityHierarchy:Object.freeze(['AMBIENT','NORMAL','HEAVY','CRITICAL_OR_SIGNATURE','BOSS_OR_ULTIMATE']), gameplayReadabilityFirst:true, mobileDensityScaling:true }),
    audio: Object.freeze({ required: audioLevel > 0, bgm: audioLevel >= 2, sfx: true, eventDriven: true, mobileSafe: true, authoringOwner:'audio', conceptFit:true, stateAdaptive:true, states:Object.freeze(['EXPLORATION','DISCOVERY_OR_TENSION','COMBAT','DANGER','BOSS','VICTORY','REST_OR_HUB','SPECIAL_EVENT']) }),
    agentRole: Object.freeze({ mode:'active-art-direction-v3', universalAssetFirstUpgrade:true, allTwelveAssetFamiliesEvaluated:true, applicableFamilyActualBindingRequired:true, mapEnvironmentBuildingPropAssetUseRequired:true, inspectWithoutPrompting:true, identifyMissingAssets:true, chooseReuseReconstructOrCreate:true, preferVerifiedCompanyAssetLibrary:true, requireCompanyLibraryLookupForNative:true, fillLibraryGapsFromLicenseVerifiedExternalSources:true, externalGapFillBeforeNewAuthoring:true, followAssetAcquisitionOrder:true, createVisualDebtForFallback:true, requireGoldenSceneRuntimeEvidence:true, selfTransformExistingAssets:true, generateIndependentVariants:true, compareVariantsInActualPresentation:true, keepOriginalImmutable:true, prepareAnimationParts:true, studioMotionRetargetCleanup:true, unarmedVersusActionResearch:true, unarmedMartialArtsStyleResearch:true, wuxiaUnarmedMotionResearch:true, pairedGrappleThrowResearch:true, speciesMotionResearch:true, bipedCreatureMotionResearch:true, styleVariantDerivation:true, creatureLibraryGraphInterlink:true, motionDirectorComposition:true, contextMotionSelection:true, reactionMotionMatching:true, pairMotionAlignment:true, motionMutationAndVariationMemory:true, studioAssetUniverse:true, universalAssetCoverageScanner:true, crossAssetCompatibilityGraph:true, assetIdentityQa:true, styleBibleGenerator:true, autonomousLibraryPopulation24h:true, connectAnimationAndVfx:true, compareActualPresentation:true, iteratePresentationDefects:true, resolveLatestOwnerIntentBeforeMutation:true, affectedScopeOnly:true, replaceConflictingSameScopeBehavior:true, preserveUnaffectedBehavior:true, gameplayAuthority:false, saveAuthority:false }),
    implementation: Object.freeze(implementation),
    steps: Object.freeze(unique(steps)),
    qa: Object.freeze(['기존 게임 포함 최종 게임플레이 실제 3D 메시·입체 공간·독립 모바일 런타임 검증','회사 라이브러리 우선 조회/기존 저장소→외부 검증→신규 제작 순서','사람형 Studio Locomotion 기본 세트','맨손 대전 액션: 가드/보법/타격/킥/카운터/잡기/던지기/낙법/기상/공중연계','무협 맨손 장법/지법/조법/보법/공중연계','2인 잡기/던지기 리그 정렬','종별 몹 모션 연구','두발 몹 체형별 모션: 고블린/미노타우로스 등 리그 공유와 모션 정체성 분리','카툰/셀셰이딩/다크판타지/로우폴리/리얼리스틱 Style Variant','Creature→Rig→Motion→VFX→Environment→Style→Platform 라이브러리 연동','Motion DNA/Compatibility Graph/Body Layer Composer','Context Selector/Reaction Matcher/Pair Motion/Variation Memory','Skill Grammar/모션 Mutation/Species Signature','Studio Asset Universe: 캐릭터/의복/갑옷/몬스터/건물/실내/바이옴/무기/스킬/재질/오디오/VFX/UI/모션/소품','Universal Coverage Scanner/Asset Identity QA/Cross-Asset Compatibility/Style Bible/Library Heatmap/24H Gap Fill','의복 레이어 클리핑/테마 문법·건물 모듈/실내/동선 문법·Biome DNA/Prop Density','몬스터 30+ Body Plan/50+ Species/Mutation/Signature Identity','발접지/발미끄러짐/루트·골반/체중이동','출발/정지/회전 발디딤','손/무기 접촉과 타격 이벤트 동기화','비휴머노이드 사람 모션 단순 재사용 금지','Art Bible/Style Lock/Visual Target Frame 바인딩','Hero Quality 대상 완성도','안티-kitbash 스타일 통일','전경/중경/배경 환경 구성','랜드마크/set dressing/환경 스토리텔링','에셋 경로/라이선스/파생 허용','원본 불변/derived 경로 분리','변형 이력/부모 에셋 provenance','출처/귀속 메타데이터 보존','스타일 일관성','실루엣 식별성','파츠 분해/재조합 무결성','스프라이트/프레임 정상 로드','애니메이션 상태 전환','모션-판정 동기화','VFX 생명주기/중복 생성','오디오 이벤트 중복/누락','모바일 터치와 UI 겹침','실제 화면 표현 비교','Golden Scene 5종 런타임 캡처','주요 캐릭터/몹 primitive placeholder 제거','Visual Debt 해소','성능/메모리']),
    policy: Object.freeze({ preserveGameplay: true, preserveSave: true, directEditPreferred: true, universalAssetFirstUpgradeRequired:true, allTwelveAssetFamiliesEvaluated:true, applicableFamilyActualBindingRequired:true, assetMarkerOnlyPassForbidden:true, primitiveOnlyVisualUpgradeForbidden:true, mapEnvironmentBuildingPropAssetUseRequired:true, companyLibraryRequiredForUnityRoblox:true, companyLibraryLookupBeforeAssetChoice:true, existingRepositoryBeforeExternalGapFill:true, externalGapFillBeforeNewAuthoring:true, externalMotionRequiresRetargetCleanup:true, studioGradeMotionRequired:true, unarmedVersusActionMotionRequired:true, unarmedStyleResearchNoArtificialCap:true, wuxiaUnarmedMotionResearch:true, animationTimingMarkersCannotOwnGameplayRules:true, speciesMotionStudyRequired:true, bipedCreatureBodyPlanMotionRequired:true, sharedRigDoesNotImplySharedMotionIdentity:true, cartoonStyleVariantAllowed:true, styleVariantPreservesGameplayAuthority:true, creatureLibraryGraphInterlinkRequired:true, composableMotionDirectorRequired:true, motionDirectorContinuousExpansion:true, motionDirectorNoArtificialCombinationCap:true, motionDirectorGameplayAuthority:false, studioAssetUniverseRequired:true, universalAssetCoverageScannerRequired:true, assetIdentityQaRequired:true, crossAssetCompatibilityRequired:true, styleBibleGeneratorRequired:true, autonomousLibraryPopulation24h:true, preparedSemanticAssetMayNotClaimVerified:true, noPlaceholderArtForFinal: true, licenseBeforeDerivative: true, noUnverifiedDerivativeUse: true, proactiveArtIntervention:true, actualPresentationVerification:true, originalAssetImmutable:true, transformedAssetsUseDerivedPaths:true, assetVariantTournamentRequired:true, assetAcquisitionOrderEnforced:true, primitiveFallbackPrototypeOnly:true, visualDebtForFallbackRequired:true, goldenSceneRuntimeEvidenceRequired:true, markerOnlyPresentationPassForbidden:true, minimumFinalGameplayDimension:'3D', flat2DFinalGameplayForbidden:true, twoPointFiveDFinalPassForbidden:true, allSpatialGameplayLibraryAssets3dOnly:true, native3dMeshRuntimeQaRequired:true, ui2DOverlayAllowed:true, highEndVisualProduction:true, purposefulAssetDefault:true, environmentAndBackgroundFirstClass:true, antiKitbashGateRequired:true, beforeAfterVisualRegressionRequired:true, platformSpecificReauthoringExpected:true, continuousPresentationEvolution:true, graphicsPassIsCheckpointNotTerminal:true, highEndPresentationCompletionIsReleaseGate:false, ownerChangeRequestStabilityRequired:true, wrapperOrShadowPresentationAccumulationForbidden:true }),
  });
}


function graphicsProductionPlatforms(target='dual-native'){
  const value=clean(target).toLowerCase();
  if(['dual-native','native','roblox+unity','unity+roblox','roblox_unity'].includes(value))return Object.freeze(['ROBLOX','UNITY']);
  if(value==='roblox')return Object.freeze(['ROBLOX']);
  if(value==='unity')return Object.freeze(['UNITY']);
  if(value==='web')return Object.freeze(['WEB']);
  return Object.freeze(['ROBLOX','UNITY']);
}

export function createVibeGraphicsProductionEvidenceRoot({
  gameId='',
  candidateRevision='',
  sourceRevision='',
  platformEvidenceRefs={},
  assetProvenanceRefs=[],
  artBibleRef='',
  visualTargetFramesRef='',
  runtimeAudit=null
}={}){
  const id='graphics-production-'+stableHash([gameId,candidateRevision,sourceRevision].join('|'));
  const platformRefs=Object.freeze({
    ROBLOX:clean(platformEvidenceRefs?.ROBLOX||platformEvidenceRefs?.roblox)||null,
    UNITY:clean(platformEvidenceRefs?.UNITY||platformEvidenceRefs?.unity)||null
  });
  return Object.freeze({
    version:1,
    kind:'graphics-production-evidence',
    graphicsProductionId:id,
    gameId:clean(gameId)||null,
    candidateRevision:clean(candidateRevision)||null,
    sourceRevision:clean(sourceRevision)||null,
    artBibleRef:clean(artBibleRef)||null,
    visualTargetFramesRef:clean(visualTargetFramesRef)||null,
    assetProvenanceRefs:Object.freeze(unique(assetProvenanceRefs.map(clean))),
    platformEvidenceRefs:platformRefs,
    runtimeAudit:runtimeAudit||null,
    rawRuntimeCaptureDuplicationForbidden:true,
    independentCharacterEnvironmentAnimationVfxEvidenceAuthority:false,
    authority:'GRAPHICS_PRODUCTION_ROOT_EVIDENCE_ONLY'
  });
}

export function createVibeGraphicsProduction({
  gameId='',
  request='',
  target='dual-native',
  quality=3,
  style='',
  game={},
  world={},
  characters=[],
  files=[],
  graph=null,
  events=[],
  assetProductionPlan=null,
  reconstructionSources=[],
  reconstructionObservations=[],
  departmentEvidence=[],
  runtimeEvidence=null,
  candidateRevision='',
  sourceRevision='',
  platformEvidenceRefs={},
  assetProvenanceRefs=[],
  artBibleRef='',
  visualTargetFramesRef='',
  previousOwnerRequests=[],
  affectedScopes=[],
  referenceImages=[],
  characterEvents={},
  mapDetailInput=null,
  runtimeBeforeAfterEvidence=null,
  interfaceRequirements=[],
  sceneObjectRequirements=[],
  engineMeasurementCapture=null,
  spatialAssets=[]
}={}){
  const platforms=graphicsProductionPlatforms(target);
  const changeRequestStability=createVibeOwnerChangeRequestStability({request,previousRequests:previousOwnerRequests,affectedScopes});
  const assetRecomposition=createVibeAssetRecompositionPlan({
    gameId,target:platforms.length===1?platforms[0]:'ROBLOX',
    request,sourceAssets:reconstructionSources,verifiedObservations:reconstructionObservations
  });
  const engineImprovement=createVibeEngineSpecialistPlan({
    gameId,request,target:platforms.length===1?platforms[0]:'ROBLOX',
    assetGaps:assetProductionPlan?.familyAssetOptimization?.familyTasks?.filter(row=>row?.requested===true)||[],
    externalCandidates:assetProductionPlan?.externalAcquisition?.candidates||[],
    runtimeEvidence,departmentEvidence
  });
  const artSpec=createVibeArtPipeline({request,target:platforms.length===2?'native':String(platforms[0]||target).toLowerCase(),quality,style});
  const visualDirection=planVibeStyleAwareGraphicsAutopilot({game,world,characters,platform:platforms.length===2?'mobile':String(platforms[0]||'mobile').toLowerCase()});
  const visualWork=planVibeVisualAutopilot({files,graph,request});
  // 메인: 기존 엔진 측정 캡처에서 확인된 프레임 데이터만 표현 예산에 전달한다.
  // 누락된 데이터는 추정해 통과 처리하지 않으며 실제 게임 판정에 영향을 주지 않는다.
  const verifiedFrameSample=engineMeasurementCapture?.automatic===true
    &&Boolean(clean(engineMeasurementCapture?.sourceHash))
    &&Boolean(clean(engineMeasurementCapture?.captureHash))
    &&Number.isFinite(Number(engineMeasurementCapture?.frameMs))
    &&Number(engineMeasurementCapture.frameMs)>0;
  const presentation=planVibePresentationAutopilot({
    files,events,request,changeRequest:changeRequestStability,game,world,
    performanceTelemetry:verifiedFrameSample
      ? {actualRuntime:true,frameMs:Number(engineMeasurementCapture.frameMs),
        captureHash:clean(engineMeasurementCapture.captureHash).toLowerCase(),
        frameSamplesMs:Array.isArray(engineMeasurementCapture.frameSamplesMs)
          ?engineMeasurementCapture.frameSamplesMs:undefined,
        resources:engineMeasurementCapture.resources||null}
      : null,
    uiSurfaces:(Array.isArray(game?.interfaceComposition)?game.interfaceComposition:Array.isArray(game?.uiSurfaces)?game.uiSurfaces:[]).filter(row=>row&&typeof row==='object')
  });
  // 메인: 기존 GRAPHICS_PRODUCTION의 모션 단계에 검증 대상인 직업·종족 액션 후보를 연결한다.
  // 알 수 없는 직업/종족은 추측해 생성하지 않으며, 모션 계층은 게임 수치에 접근하지 않는다.
  const motionGenre=resolveCommonMotionGenre(game?.genre||'ACTION_RPG');
  const requestedCareer=clean(game?.careerId||game?.heroCareerId||characters.find(row=>row?.careerId)?.careerId).toUpperCase();
  const requestedSpecies=clean(game?.featuredSpeciesId||world?.featuredSpeciesId||'').toUpperCase();
  const motionPlatform=platforms.length===1?platforms[0]:'SHARED';
  // 기존 GRAPHICS_PRODUCTION/F0~F9 책임 단계에서 종별 60·정예/보스 50 모션을 자동 찾아 연결한다.
  // 공용 엔진에 없는 종을 임의 생성하지 않고, 게임에 실제 등록된 종/등급만 적용 후보로 삼는다.
  const registeredCreatures=[
    ...(Array.isArray(game?.monsters)?game.monsters:[]),
    ...(Array.isArray(game?.enemies)?game.enemies:[]),
    ...(Array.isArray(game?.creatures)?game.creatures:[]),
    ...(Array.isArray(world?.monsters)?world.monsters:[]),
    ...(Array.isArray(world?.creatures)?world.creatures:[]),
    ...(Array.isArray(game?.enemySpecies)?game.enemySpecies:[]),
    ...(Array.isArray(world?.enemySpecies)?world.enemySpecies:[]),
    ...characters.filter(row=>row&&/MONSTER|CREATURE|ENEMY|BOSS|ELITE/.test(clean(row.role||row.actorClass).toUpperCase())
      &&clean(row.speciesId||row.species))
  ];
  const sourceCreatureRows=[
    ...(requestedSpecies?[{speciesId:requestedSpecies,tier:game?.featuredMonsterTier||world?.featuredMonsterTier||'NORMAL'}]:[]),
    ...registeredCreatures
  ];
  const floorCreatures=new Map(),unresolvedCreatureIds=[];
  for(const source of sourceCreatureRows){
    const speciesId=clean(typeof source==='string'?source:source?.speciesId||source?.species).toUpperCase();
    if(!speciesId)continue;
    if(!COMMON_MONSTER_ACTION_SPECIES[speciesId]){
      if(!unresolvedCreatureIds.includes(speciesId))unresolvedCreatureIds.push(speciesId);
      continue;
    }
    const tierHint=clean(typeof source==='string'?'':source?.tier||source?.monsterTier||source?.presentationTier)
      .toUpperCase();
    const tier=tierHint||((source?.isBoss===true||source?.boss===true)?'BOSS'
      :(source?.isElite===true||source?.elite===true)?'ELITE':'NORMAL');
    if(!['NORMAL','ELITE','BOSS'].includes(tier)){
      unresolvedCreatureIds.push(speciesId+':INVALID_TIER:'+tier);
      continue;
    }
    const key=speciesId+':'+tier;
    if(!floorCreatures.has(key))floorCreatures.set(key,{speciesId,tier,source});
  }
  const primaryCreature=[...floorCreatures.values()][0]||null;
  const motionEffects=motionGenre?planVibeMotionEffectsAutopilot({
    graph,request,genre:motionGenre,platform:motionPlatform,
    careerId:COMMON_CAREER_MOTION_HIERARCHY[requestedCareer]?requestedCareer:'',
    speciesId:primaryCreature?.speciesId||'',
    monsterTier:primaryCreature?.tier||'NORMAL',
    mobile:true
  }):null;
  // 자동 묶음: 각 승인된 몬스터에 대해 60개의 종별 곡선과 50개의 정예/보스 안무를
  // 제작 실행 단계에 전달하되, 실제 리그/라이선스/Place 증거가 없으면 반드시 차단한다.
  const creatureMotionFloor=Object.freeze([...floorCreatures.values()].map(({speciesId,tier,source})=>{
    const motion=motionGenre?planVibeMotionEffectsAutopilot({
      graph,request,genre:motionGenre,platform:motionPlatform,speciesId,monsterTier:tier,mobile:true
    }):null;
    const motions=motion?.creatureActions.filter(row=>row.source==='DETAILED_BODY_PLAN_60')||[];
    const patterns=motion?.creatureActions.filter(row=>row.source==='ELITE_BOSS_PRESENTATION_50')||[];
    const nativeRig=source?.nativeRig||source?.rig||game?.creatureRigBindings?.[speciesId+':'+tier]
      ||game?.creatureRigBindings?.[speciesId]||null;
    const auth=nativeRig?.assetAuthorization||{};
    const problems=[];
    if(!nativeRig||nativeRig.bodyPlan!==COMMON_MONSTER_ACTION_SPECIES[speciesId].bodyPlan)
      problems.push('APPROVED_NATIVE_BODY_PLAN_RIG_MISSING');
    if(auth.approved!==true||!clean(auth.sourceAssetId)||!clean(auth.sourceHash)||auth.licenseVerified!==true)
      problems.push('APPROVED_MODEL_LICENSE_AND_HASH_MISSING');
    // 동시 네이티브 제작(SHARED)에도 Roblox Place 개별 사용 권한은 필수.
    if(platforms.includes('ROBLOX')&&auth.placeAccessVerified!==true)
      problems.push('ROBLOX_PLACE_USE_PERMISSION_MISSING');
    const expectedParts=[...new Set([...motions,...patterns].flatMap(row=>
      (row.jointTracks||[]).map(track=>track.part)))];
    if(motions.length!==60||patterns.length!==(tier==='NORMAL'?0:50))
      problems.push('SEMANTIC_MOTION_COVERAGE_MISSING');
    if(!nativeRig?.joints||expectedParts.some(part=>nativeRig.joints[part]==null))
      problems.push('EXISTING_NATIVE_JOINT_BINDINGS_MISSING');
    return Object.freeze({
      speciesId,tier,bodyPlan:COMMON_MONSTER_ACTION_SPECIES[speciesId].bodyPlan,
      detailMotionCount:motions.length,tierPatternCount:patterns.length,
      requiredNativeJointParts:Object.freeze(expectedParts),
      status:problems.length?'BLOCKED_AWAITING_VALID_NATIVE_RIG':'READY_FOR_NATIVE_BINDING_UNVERIFIED',
      blockers:Object.freeze(problems),
      engineSource:'assets/vibe-motion-effects-director.js',
      nativePlaybackFactory:'createVibeCreatureRigPlayback',
      nativeGameEventConnectionRequired:true,
      bindOnlyToExistingApprovedNativeJoints:true,
      productionVerified:false,runtimeVerified:false,gameplayAuthority:false
    });
  }));
  const creatureMotionFloorSummary=Object.freeze({
    registeredCount:floorCreatures.size,
    pendingNativeRigCount:creatureMotionFloor.filter(row=>row.blockers.length).length,
    readyToBindUnverifiedCount:creatureMotionFloor.filter(row=>!row.blockers.length).length,
    unresolvedSpeciesOrTiers:Object.freeze(unresolvedCreatureIds),
    appliesToGraphicsProductionAndExistingF0F9:true,
    automaticNativeRuntimePromotion:false,
    unverifiedMustNotPublish:true
  });
  const characterIdentity=planVibeCharacterIdentityAutopilot({characters,eventMap:characterEvents||{}});
  const mapDetail=mapDetailInput&&typeof mapDetailInput==='object'?createVibeMapDetailReconstruction(mapDetailInput):null;
  const assetPlanBound=assetProductionPlan?.kind==='vibe2-asset-production-plan';
  const referenceImageStudies=Object.freeze((referenceImages||[]).map((row,index)=>{
    const request=createVibeReferenceImageStudyRequest({
      sourceId:row?.sourceId||row?.id||`reference-${index+1}`,
      sourceType:row?.sourceType||'ABSTRACTED_MULTI_REFERENCE_ANALYSIS',
      imageRef:row?.imageRef||row?.path||row?.url||'',
      rights:row?.rights||{},
      purpose:row?.purpose||'MAP_STRUCTURE'
    });
    const observation=row?.observation?bindVibeReferenceImageObservation({
      request,observation:row.observation,verifiedAgainstSource:row.verifiedAgainstSource===true
    }):null;
    return Object.freeze({request,observation});
  }));
  const interfaceSource=(interfaceRequirements||[]).length?interfaceRequirements:(game?.interfaceRequirements||game?.uiRequirements||[]);
  const requiredInterfaceSurfaces=Object.freeze(unique((interfaceSource||[]).map(row=>typeof row==='string'?row:row?.surface||row?.id).map(value=>String(value||'').trim().toUpperCase()).filter(value=>['HUD','MENU','MINIMAP','INTERACTION'].includes(value))));
  const sceneSource=(sceneObjectRequirements||[]).length?sceneObjectRequirements:(world?.requiredObjects||game?.requiredSceneObjects||[]);
  const sceneRequirements=Object.freeze((sceneSource||[]).map(row=>typeof row==='string'?Object.freeze({id:row,required:true}):Object.freeze({...row})).filter(row=>clean(row?.id)));
  const runtimeEvidenceBase=runtimeEvidence&&typeof runtimeEvidence==='object'?runtimeEvidence:{};
  // [신규 네이티브 파생 자산] 실제 소스에 반영되기 전이라도 같은 그래픽 루트에서
  // 각 GLB의 실게임 모바일 캡처·측정값이 없으면 GRAPHICS_PASS를 봉쇄한다.
  const nativeImportTargets=Object.freeze((assetPlanBound
    ?assetProductionPlan?.automaticAssetBindingWork?.targets||[]:[])
    .filter(row=>row?.status==='NATIVE_IMPORT_AND_RUNTIME_QA_REQUIRED'));
  const nativeImportHashes=Object.freeze(unique(nativeImportTargets
    .map(row=>clean(row?.artifactHash).toLowerCase())
    .filter(hash=>/^[a-f0-9]{64}$/.test(hash))));
  const nativeImportIncompleteHash=nativeImportTargets.some(row=>
    !/^[a-f0-9]{64}$/.test(clean(row?.artifactHash).toLowerCase()));
  const nativeMobileQaRequired=nativeImportTargets.length>0||runtimeEvidenceBase.mobileAssetPerformanceRequired===true;
  const runtimeEvidenceBound=(Object.keys(runtimeEvidenceBase).length||requiredInterfaceSurfaces.length||sceneRequirements.length||runtimeBeforeAfterEvidence||nativeMobileQaRequired)?{
    ...runtimeEvidenceBase,
    ...(nativeMobileQaRequired?{mobileAssetPerformanceRequired:true}:{}),
    ...(nativeImportHashes.length?{mobileAssetHashesRequired:nativeImportHashes}:{}),
    ...(requiredInterfaceSurfaces.length?{requiredInterfaceSurfaces}:{}),
    ...(sceneRequirements.length?{sceneObjectCoverage:{...(runtimeEvidenceBase.sceneObjectCoverage||{}),requirements:sceneRequirements}}:{}),
    ...(runtimeBeforeAfterEvidence?{visualRegression:runtimeBeforeAfterEvidence}:{})
  }:null;
  const runtimeAudit=runtimeEvidenceBound?auditVibeRuntimeVisualEvidence(runtimeEvidenceBound):null;
  const beforeAfterAudit=runtimeEvidenceBound?.visualRegression?auditVibeRuntimeBeforeAfterComparison(runtimeEvidenceBound.visualRegression):null;
  const highEndFrameAudit=runtimeEvidenceBound&&(runtimeEvidenceBound.highEndVisualRequired===true||String(runtimeEvidenceBound.qualityProfile||'').toUpperCase()==='HIGH_END_COMMERCIAL_NATIVE_PRESENTATION')?auditVibeHighEndTargetFrameEvidence(runtimeEvidenceBound):null;
  const artDirectionReview=runtimeAudit?.artDirectionReview||null;
  // [실제 3D 적용 추적] 기존 그래픽 작업에서 원본 모델·게임 소스·실행 장면을 동일 개체로 묶는다.
  // 준비된 모델, 등록 선언, 자체 성공 플래그는 독립 런타임 증거가 아니다.
  const spatialDeclarations=[
    ...(Array.isArray(spatialAssets)?spatialAssets:[]),
    ...(Array.isArray(game?.spatialAssets)?game.spatialAssets:[]),
    ...(Array.isArray(world?.spatialAssets)?world.spatialAssets:[]),
    ...sceneRequirements.filter(row=>row.spatial3dRequired===true)
  ];
  const observations=Array.isArray(runtimeEvidenceBase.spatial3dObservations)
    ?runtimeEvidenceBase.spatial3dObservations:[];
  const spatialIds=new Set();
  const spatial3dItems=Object.freeze(spatialDeclarations.filter(row=>row&&typeof row==='object').map(row=>{
    const id=clean(row.id||row.sceneObjectId||row.assetId);
    const sourcePath=clean(row.masterGlbPath||row.sourcePath).replaceAll('\\','/');
    const sourceHash=clean(row.masterGlbSha256||row.sourceHash).toLowerCase();
    const binding=row.gameBinding||row.nativeBinding||{},issues=[];
    if(!id||spatialIds.has(id))issues.push('SPATIAL_OBJECT_ID_MISSING_OR_DUPLICATE');
    spatialIds.add(id);
    if(!/^(?!\/)(?!.*(?:^|\/)\.\.(?:\/|$))[a-zA-Z0-9_./-]+\.glb$/i.test(sourcePath))
      issues.push('REAL_MASTER_GLB_SOURCE_REQUIRED');
    if(!/^[a-f0-9]{64}$/.test(sourceHash))issues.push('SOURCE_SHA256_REQUIRED');
    if(row.licenseVerified!==true||row.visualContentReviewed!==true)
      issues.push('ASSET_RIGHTS_OR_CONTENT_REVIEW_REQUIRED');
    if(!sourceRevision||binding.sourceRevision!==sourceRevision||
       binding.sceneObjectId!==id||binding.sourceHash!==sourceHash||
       !clean(binding.modelPath||binding.modelAssetId))
      issues.push('EXACT_GAME_SOURCE_MODEL_BINDING_REQUIRED');
    const matches=observations.filter(observation=>
      observation?.sceneObjectId===id&&observation?.sourceRevision===sourceRevision&&
      observation?.candidateRevision===candidateRevision&&
      observation?.modelSourceHash===sourceHash);
    const observation=matches.length===1?matches[0]:null;
    // [런타임 이미지 결속] 선언된 임의 해시가 아니라 기존 Golden Scene의 실제 캡처 기록을 참조해야 한다.
    const capture=(Array.isArray(runtimeEvidenceBase.captures)?runtimeEvidenceBase.captures:[]).find(item=>
      item?.artifactId===observation?.captureArtifactId&&
      item?.imageSha256===observation?.captureSha256&&
      item?.candidateRevision===candidateRevision&&
      item?.runtimeScreenshot===true&&item?.observed===true&&item?.reviewed===true&&
      item?.markerOnly!==true&&
      ['runtime-capture','roblox-runtime-capture','internal-playtest-capture','golden-scene-capture']
        .includes(clean(item?.source).toLowerCase())&&
      Array.isArray(item?.visibleSceneObjectIds)&&item.visibleSceneObjectIds.includes(id));
    if(runtimeAudit?.pass!==true||!candidateRevision||!observation||!capture||
       observation.bindingObserved!==true||observation.realRuntimeCapture!==true||
       observation.sceneObjectVisibilityObserved!==true||
       observation.nativeModelIdentity!==clean(binding.modelPath||binding.modelAssetId)||
       observation.perspectiveDepthConfirmed!==true||
       !Number.isSafeInteger(observation.nativeTriangleCount)||
       observation.nativeTriangleCount<=0||
       !/^[a-f0-9]{64}$/i.test(clean(observation.captureSha256)))
      issues.push('INDEPENDENT_3D_RUNTIME_BINDING_EVIDENCE_REQUIRED');
    return Object.freeze({id,sourcePath,sourceHash,
      status:issues.length?'3D_BINDING_REPAIR_REQUIRED':'3D_RUNTIME_EVIDENCE_LINKED',
      issues:Object.freeze(issues),gameplayAuthority:false,saveAuthority:false});
  }));
  // [네이티브 에셋 연결 실증] 모바일 프레임만 잘 나와도 새 GLB가 적용됐다는 뜻은 아니다.
  // 기존 게임 소스에 실제 연결된 개체와 동일한 GLB의 런타임 캡처가 있어야 한다.
  const nativeImportBinding=Object.freeze(nativeImportTargets.map(row=>{
    const id=clean(row?.assetId),hash=clean(row?.artifactHash).toLowerCase();
    const observed=spatial3dItems.filter(item=>item.id===id&&item.sourceHash===hash);
    const issues=[];
    if(!id||!['ROBLOX','UNITY','WEB'].includes(clean(target).toUpperCase())
      ||!hash||!(/^[a-f0-9]{64}$/.test(hash)))
      issues.push('PREPARED_NATIVE_ASSET_ID_OR_HASH_INVALID');
    if(row?.sourceBound!==true)
      issues.push('PREPARED_NATIVE_GAME_SOURCE_BINDING_REQUIRED');
    if(observed.length!==1||observed[0].status!=='3D_RUNTIME_EVIDENCE_LINKED')
      issues.push('PREPARED_NATIVE_ASSET_EXACT_RUNTIME_MODEL_NOT_OBSERVED');
    return Object.freeze({id,artifactHash:hash,issues:Object.freeze(issues),
      nativeRuntimeBound:issues.length===0,gameplayAuthority:false});
  }));
  const nativeImportRepairTargets=Object.freeze(nativeImportBinding.filter(row=>row.issues.length)
    .map(row=>Object.freeze({surface:'NATIVE_ASSET_BINDING',id:row.id,artifactHash:row.artifactHash,
      findings:row.issues,responsibleExistingStage:'HERO_CHARACTER_CREATURE_AND_SIGNATURE_ASSETS',
      scope:'EXISTING_GAME_SOURCE_AND_VISUAL_ONLY',preserveGameplayAndSave:true})));
  const spatial3dApplication=Object.freeze({
    required:spatial3dItems.length>0,
    requiredCount:spatial3dItems.length,
    runtimeLinkedCount:spatial3dItems.filter(row=>!row.issues.length).length,
    status:spatial3dItems.some(row=>row.issues.length)?'3D_BINDING_REPAIR_REQUIRED':
      spatial3dItems.length?'3D_RUNTIME_EVIDENCE_LINKED':'NO_EXPLICIT_3D_ASSET_DECLARATIONS',
    items:spatial3dItems,nativeImportBinding,nativeImportIncompleteHash,sourceFilesModified:false,
    applicationOwner:'EXISTING_VIBE_GAME_SOURCE_WORKER',
    verifier:'EXISTING_NATIVE_OR_WEB_RUNTIME_QA',
    cannotClaim3dRuntimePassFromMetadataAlone:true
  });
  // [기존 작업으로 복구] 자산 수급·게임 소스 연결·실행 QA의 실제 책임 단계만 반환한다.
  const spatialRepairTargets=Object.freeze(spatial3dItems.filter(row=>row.issues.length).map(row=>Object.freeze({
    surface:'SPATIAL_3D',id:row.id,sourcePath:row.sourcePath,
    findings:row.issues,
    responsibleExistingStage:row.issues.some(issue=>['REAL_MASTER_GLB_SOURCE_REQUIRED','SOURCE_SHA256_REQUIRED','ASSET_RIGHTS_OR_CONTENT_REVIEW_REQUIRED'].includes(issue))
      ?'ASSET_INVENTORY_ACQUISITION_AND_MUTATION'
      :row.issues.includes('EXACT_GAME_SOURCE_MODEL_BINDING_REQUIRED')
        ?'HERO_CHARACTER_CREATURE_AND_SIGNATURE_ASSETS'
        :'RUNTIME_VISUAL_QA_AND_BEFORE_AFTER_REGRESSION',
    scope:'NATIVE_MODEL_BINDING_AND_VISUAL_ONLY',
    preserveGameplayAndSave:true
  })));
  const verifiedReferenceStructure=Object.freeze(referenceImageStudies.filter(row=>row.observation?.verifiedAgainstSource===true).map(row=>Object.freeze({sourceId:row.request.sourceId,structuralEvidence:row.observation.features,directSceneCopyAllowed:false})));
  const runtimeRepairLoop=runtimeAudit?Object.freeze({
    status:runtimeAudit.pass&&spatialRepairTargets.length===0&&nativeImportRepairTargets.length===0&&!nativeImportIncompleteHash?'VERIFIED_CHECKPOINT':'RUNTIME_VISUAL_REPAIR_REQUIRED',
    defects:Object.freeze([...(runtimeAudit.repairTargets||[]),...spatialRepairTargets,...nativeImportRepairTargets]),
    beforeAfter:beforeAfterAudit,
    artDirectionReview,
    preciseArtDirectionRepairTargets:Object.freeze((runtimeAudit.repairTargets||[]).filter(row=>row.surface==='ART_DIRECTION'&&row.sourcePath&&row.targetId&&row.property)),
    highEndFrames:highEndFrameAudit,
    sameCaptureConditionsRequired:true,
    changedVisualResponsibilityOnly:true,
    gameplaySaveBalanceMutationForbidden:true,
    recaptureAfterEveryRepair:true,
    closeOnlyAfterRuntimeReobservation:true
  }):Object.freeze({status:'RUNTIME_EVIDENCE_PENDING',defects:Object.freeze([...spatialRepairTargets,...nativeImportRepairTargets]),sameCaptureConditionsRequired:true,recaptureAfterEveryRepair:true,closeOnlyAfterRuntimeReobservation:true});
  // [바이브 5.9 상용 그래픽 감독] 기존 GRAPHICS_PRODUCTION 안에서 관찰된 결함을
  // 조형·PBR·모션·조명·VFX·카메라·UI·모바일 책임 단계로 직접 되돌린다.
  // 계획만 작성해 PASS로 승격하지 않고 동일 소스/화면 재촬영으로 닫는다.
  const professionalStageFor=defect=>{
    const key=clean(defect?.axis||defect?.surface||'').toUpperCase();
    if(/MOBILE|PERFORMANCE|LOD|FRAME/.test(key))return 'PLATFORM_PERFORMANCE_AND_COHESION_FAN_IN';
    if(/MOTION|ANIMATION|RIG|CONTACT|CHARACTER_NPC_CREATURE/.test(key))return 'ANIMATION_AND_MOTION_IDENTITY';
    if(/MATERIAL|PBR|LIGHT|COHESION/.test(key))return 'MATERIAL_LIGHTING_AND_PLATFORM_REAUTHORING';
    if(/VFX|UI|INTERFACE|CAMERA|PRESENTATION|HUD/.test(key))return 'VFX_UI_AND_PRESENTATION_BINDING';
    if(/ENVIRONMENT|BACKGROUND|LANDMARK|SCENE_OBJECT/.test(key))return 'ENVIRONMENT_BACKGROUND_LANDMARK_AND_SET_DRESSING';
    if(/SPATIAL_3D|MODEL|MESH|SILHOUETTE|HERO|CHARACTER/.test(key))return 'HERO_CHARACTER_CREATURE_AND_SIGNATURE_ASSETS';
    return 'RUNTIME_VISUAL_QA_AND_BEFORE_AFTER_REGRESSION';
  };
  const repairSourceRows=runtimeRepairLoop.defects.map((defect,index)=>Object.freeze({
    id:clean(defect?.id)||'visual-defect-'+index,
    surface:clean(defect?.surface)||'VISUAL_REGRESSION',
    stage:professionalStageFor(defect),
    sourcePath:clean(defect?.sourcePath)||null,
    property:clean(defect?.property)||null,
    region:defect?.region||null,
    issue:clean(defect?.issue)||null,
    findings:Object.freeze(Array.isArray(defect?.findings)?[...defect.findings]:[]),
    evidenceRequired:clean(defect?.evidenceRequired)||'CURRENT_RUNTIME_SCREENSHOT_AND_RECAPTURE',
    directExistingSourceEditOnly:true,
    originalMeshMaterialRigAndGameplayPreserved:true,
    applicationVerified:false
  }));
  const stageOrder=new Map(GRAPHICS_PRODUCTION_STAGES.map((stage,index)=>[stage,index]));
  repairSourceRows.sort((a,b)=>(stageOrder.get(a.stage)??99)-(stageOrder.get(b.stage)??99)
    ||a.sourcePath?.localeCompare(b.sourcePath||'')||a.id.localeCompare(b.id));
  const professionalGraphics=Object.freeze({
    version:1,
    owner:'GRAPHICS_PRODUCTION',
    visualStyleLock:visualDirection?.highEnd?.artBible||null,
    work:Object.freeze(repairSourceRows),
    defectCount:repairSourceRows.length,
    status:runtimeAudit?.pass===true&&runtimeRepairLoop.status==='VERIFIED_CHECKPOINT'
      ?'RUNTIME_CHECKPOINT_VERIFIED':repairSourceRows.length?'SOURCE_BOUND_REPAIR_REQUIRED':'RUNTIME_CAPTURE_REQUIRED',
    disciplines:Object.freeze(['MODEL_UV','PBR_MATERIAL','CHARACTER_MOTION','LIGHTING_AND_CAMERA',
      'VFX_AND_AUDIO_SYNC','UI_AND_READABILITY','MOBILE_RUNTIME_PERFORMANCE']),
    measuredPresentationBudget:presentation.presentationBudget,
    screenshotBoundBeforeAfter:beforeAfterAudit||null,
    artDirectionReview:artDirectionReview||null,
    actualSourceEditPerformed:false,
    actualNativeRuntimeVerification:runtimeAudit?.pass===true,
    noNewQueueOrPipeline:true,
    preserveGameplaySaveAndOriginalAssets:true
  });
  const measurementCapture=Object.freeze({
    required:Boolean(artSpec.animation?.required||artSpec.highEndVisual?.required),
    provided:Boolean(engineMeasurementCapture&&typeof engineMeasurementCapture==='object'&&Object.keys(engineMeasurementCapture).length),
    automatic:engineMeasurementCapture?.automatic===true,
    sourceHash:clean(engineMeasurementCapture?.sourceHash)||null,
    captureHash:clean(engineMeasurementCapture?.captureHash)||null,
    platform:clean(engineMeasurementCapture?.platform)||null,
    channels:Object.freeze([...(engineMeasurementCapture?.channels||[])]),
    missingCaptureRemainsUnverified:true,
    captureDeclarationAloneCannotCloseDefect:true
  });
  const status=runtimeAudit?(runtimeAudit.pass&&spatial3dApplication.status!=='3D_BINDING_REPAIR_REQUIRED'
    &&nativeImportRepairTargets.length===0&&!nativeImportIncompleteHash
    ?'GRAPHICS_PASS':'RUNTIME_VISUAL_REPAIR_REQUIRED'):'GRAPHICS_PRODUCTION_ACTIVE';
  const evidence=createVibeGraphicsProductionEvidenceRoot({
    gameId,candidateRevision,sourceRevision,platformEvidenceRefs,assetProvenanceRefs,artBibleRef,visualTargetFramesRef,runtimeAudit
  });
  return Object.freeze({
    version:3,
    kind:'GRAPHICS_PRODUCTION',
    status,
    graphicsProductionId:evidence.graphicsProductionId,
    gameId:clean(gameId)||null,
    platforms,
    externalTopLevelWorkUnit:true,
    topLevelWorkUnitCount:1,
    soleCoordinator:GRAPHICS_PRODUCTION_INTERNAL_MODULES.coordinator,
    inputPlanner:GRAPHICS_PRODUCTION_INTERNAL_MODULES.inputPlanner,
    engineImprovement,
    assetRecomposition,
    internalModules:GRAPHICS_PRODUCTION_INTERNAL_MODULES,
    stages:GRAPHICS_PRODUCTION_STAGES,
    assetProductionPlanBound:assetPlanBound,
    assetProductionPlan:assetPlanBound?assetProductionPlan:null,
    // 자산 12계열 최적화는 기존 자산 작업자+F0~F9가 수행하고 같은 그래픽 작업 루트에서만 추적한다.
    familyAssetOptimization:assetPlanBound?assetProductionPlan?.familyAssetOptimization||null:null,
    studioQuality120:assetPlanBound?assetProductionPlan?.studioQuality120||null:null,
    artSpec,
    visualDirection,
    visualWork,
    presentation,
    motionEffects,
    creatureMotionFloor,creatureMotionFloorSummary,
    characterIdentity,
    mapDetail,
    referenceImageStudies,
    verifiedReferenceStructure,
    referenceImageObservationReadyCount:referenceImageStudies.filter(row=>row.request.ready&&row.observation?.valid).length,
    verifiedReferenceImageObservationCount:referenceImageStudies.filter(row=>row.observation?.verifiedAgainstSource===true).length,
    changeRequestStability,
    continuousEvolution:Object.freeze({enabled:true,graphicsPassIsCheckpointNotTerminal:true,continuesAfterInternalRelease:true,continuesAfterPublicRelease:true,highEndCompletionIsReleaseGate:false}),
    runtimeAudit,
    nativeMobileQaRequired,
    pendingNativeAssetHashes:nativeImportHashes,
    nativeImportRepairTargets,
    runtimeRepairLoop,
    professionalGraphics,
    engineMeasurementCapture:measurementCapture,
    interfaceRequirements:requiredInterfaceSurfaces,
    sceneObjectRequirements:sceneRequirements,
    spatial3dApplication,
    evidence,
    queue:Object.freeze({
      siblingTopLevelGraphicsTasksForbidden:true,
      internalStagesMayFanOutOnDisjointFiles:true,
      internalFanOutMustFanInToSameRoot:true,
      failedInternalScopeReturnsToSameRoot:true
    }),
    authority:Object.freeze({
      graphicsDepartmentOwnsVisualDirection:true,
      vibeOwnsGameSourceMutation:true,
      audioAuthoringOwner:'audio',
      graphicsConsumesAudioEvidenceOnly:true,
      gameplayMutationAllowed:false,
      independentInternalModuleAcceptanceForbidden:true
    }),
    policy:Object.freeze({
      highEndCommercialNativePresentation:true,
      purposefulAssetsDefault:true,
      backgroundAndEnvironmentFirstClass:true,
      assetMutationAndExpansion:true,
      antiKitbashCohesionGate:true,
      platformSpecificReauthoring:true,
      beforeAfterVisualRegression:true,
      platformPerformanceEvidence:true,
      preparedNativeAssetRequiresExactMobileTelemetry:true,
      oneRootEvidenceRecord:true,
      shadowGraphicsPipelineForbidden:true,
      continuousPresentationEvolution:true,
      graphicsPassIsCheckpointNotTerminal:true,
      highEndPresentationCompletionIsReleaseGate:false,
      ownerChangeRequestStabilityRequired:true,
      rightsVerifiedReferenceImageObservationSupported:true,
      rawProtectedReferenceImagePersistentLearningForbidden:true,
      directReferenceSceneOrMapCopyForbidden:true,
      referenceObservationIsProposalUntilVerifiedAgainstSource:true,
      runtimeVisualRepairLoopRequired:true,
      sourceBoundAestheticReviewSupported:true,
      visualChangeAloneCannotProveAestheticImprovement:true,
      screenshotBoundTargetedArtRepairRequiredWhenReviewRequested:true,
      multipleIndependentVisualCandidatesComparedWhenRequested:true,
      runtimeBeforeAfterComparisonRequiredForHighEnd:true,
      declaredInterfaceSurfacesRequireMobileRuntimeEvidence:true,
      declaredSceneObjectsRequireRuntimeBindingEvidence:true,
      declaredSpatialModelsRequireExactMasterGlbToRuntimeProof:true,
      characterIdentityDirectorIntegrated:true,
      environmentDetailDirectorIntegrated:true,
      engineMeasurementCaptureRequired:true,
      missingEngineMeasurementRemainsUnverified:true,
      studioAssetQualityScaleMaximum:120,
      studioAssetQualityScoreIsNotDevelopmentBindingGate:true,
      lowQualityAssetMayBindWhenNoBetterSafeCompatibleAlternative:true,
      lowQualityBindingKeepsVisualDebtOpen:true,
      heroAssetsDefineQualityBaseline:true,
      worstPartFirstAssetEvolution:true,
      uiItemAndPresentationFamiliesIncluded:true,
      productionVerificationIndependentFromQualityScore:true,
      verifiedRuntimeOutcomeOnlyMayTeachPositiveAssetLearning:true
    })
  });
}

export const planVibeArtPipeline = createVibeArtPipeline;
if (typeof window !== 'undefined') Object.assign(window,{createJaewoonVibeArtPipeline:createVibeArtPipeline,createJaewoonVibeGraphicsProduction:createVibeGraphicsProduction,createJaewoonVibeGraphicsProductionEvidenceRoot:createVibeGraphicsProductionEvidenceRoot,createJaewoonVibeOwnerChangeRequestStability:createVibeOwnerChangeRequestStability,createJaewoonVibeAssetReconstructionContract:createVibeAssetReconstructionContract,createJaewoonVibeAssetVariantPlan:createVibeAssetVariantPlan,selectJaewoonVibeAssetVariant:selectVibeAssetVariant});
