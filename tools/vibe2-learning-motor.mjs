// 파일명: tools/vibe2-learning-motor.mjs
// 역할: 검증된 개발 결과를 Mastery, 복습, 벤치마크, Web->Roblox handoff, 통합 retrieval로 즉시 환류한다.
// 원칙: 학습/숙련은 권한·관문·PASS를 확대하지 않는다. 양의 숙련은 검증 증거가 있는 결과만 반영한다.

import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { createVibeExperienceMemory } from '../assets/vibe-experience-memory.js';
import {recordVerifiedMotionEvolution,loadVerifiedMotionHistory} from './vibe2-motion-evolution.mjs';
import {ingestVerifiedCodePatterns} from './vibe2-code-pattern-ingest.mjs';

const clean=v=>String(v??'').trim();
const upper=v=>clean(v).toUpperCase();
const lower=v=>clean(v).toLowerCase();
const uniq=v=>[...new Set((v||[]).map(clean).filter(Boolean))];
const readJson=(file,fallback={})=>file&&fs.existsSync(file)?JSON.parse(fs.readFileSync(file,'utf8')):fallback;
const writeJson=(file,value)=>{fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,JSON.stringify(value,null,2)+'\n','utf8');};
const freeze=v=>Object.freeze(v);
const freezeList=v=>freeze([...(v||[])]);
const hash=s=>{let h=2166136261;for(const ch of String(s)){h^=ch.charCodeAt(0);h=Math.imul(h,16777619);}return (h>>>0).toString(36);};

// 검증된 외부 APK 관찰은 게임 소스 원칙과 런타임 검증 원칙으로 명시적으로 분류한다.
const EXTERNAL_GAME_PRINCIPLE_DOMAINS=freeze({
  'compact-tactical-state-with-immediate-feedback':['CORE_GAMEPLAY_FEEL','VISIBLE_ACTION_FEEDBACK','UI_UX_LAYOUT_FEEDBACK_AND_TOUCH_READABILITY'],
  'persistent-primary-rpg-navigation':['HUD_AND_CONTEXTUAL_GUIDANCE','PROGRESSION_RISK_READABILITY'],
  'danger-and-level-gating-visible-before-commitment':['PROGRESSION_RISK_READABILITY','HUD_AND_CONTEXTUAL_GUIDANCE'],
  'touch-look-produces-immediate-spatial-feedback':['PLAYER_INPUT_AND_TOUCH','CAMERA_RESPONSE'],
  'persistent-core-state-around-world-view':['WORLD_AND_BACKGROUND_PRESENTATION','HUD_AND_CONTEXTUAL_GUIDANCE'],
  'movement-needs-immediate-visible-response':['MOTION_ANIMATION_TRANSITIONS_IMPACT_AND_SECONDARY_MOTION','VISIBLE_ACTION_FEEDBACK'],
  'persistent-contextual-action-controls':['HUD_AND_CONTEXTUAL_GUIDANCE','PLAYER_INPUT_AND_TOUCH'],
  'immediate-spatially-anchored-input-feedback':['PLAYER_INPUT_AND_TOUCH','VISIBLE_ACTION_FEEDBACK'],
  'touch-instruction-near-first-play-state':['CONTEXTUAL_ONBOARDING','MOBILE_READABILITY_AND_RESPONSE']
});
const EXTERNAL_VALIDATION_PRINCIPLE_IDS=freeze(new Set([
  'native-arm64-redroid-is-valid-free-server-route',
  'separate-system-overlay-consent-and-game-entry',
  'visual-state-change-plus-process-survival-strengthens-input-evidence',
  'tutorial-separated-from-game-entry',
  'semantic-gameplay-input-plus-survival',
  'first-run-friction-separated-from-game-entry',
  'semantic-input-plus-runtime-survival',
  'content-setup-is-separate-from-3d-game-entry',
  'world-entry-needs-load-window-before-input-proof',
  'narrative-onboarding-is-not-game-entry',
  'gameplay-state-must-be-visually-distinct-from-selection-state',
  'before-after-plus-runtime-survival-evidence',
  'separate-android-overlay-onboarding-and-gameplay-entry',
  'input-visual-transition-plus-foreground-survival'
]));
function externalGameMood(gameId=''){
  const game=lower(gameId);
  if(/puzzle|cascade|block/.test(game))return'BRIGHT_BOARD_AND_PRECISE_CELL_FEEDBACK';
  if(/survival|horror|escape/.test(game))return'TENSE_WORLD_AND_THREAT_READABILITY';
  if(/tycoon|simulator|island/.test(game))return'WARM_BUILDER_AND_RESOURCE_FEEDBACK';
  if(/rpg|dungeon|fantasy|adventure/.test(game))return'ADVENTURE_PROGRESS_AND_CHARACTER_MOTION';
  if(/roleplay|social/.test(game))return'WELCOMING_SHARED_AVATAR_SPACE';
  if(/defense|war/.test(game))return'TACTICAL_WAVE_AND_PLACEMENT_READABILITY';
  return'READABLE_GAME_SPECIFIC_ACTION_FEEDBACK';
}
export function classifyVerifiedExternalBlackBoxPrinciples(rows=[],{gameId='',target='',sourceScope=''}={}){
  const dispositionRows=[];
  const game=lower(gameId),platform=upper(target);
  for(const row of rows){
    for(const raw of row?.distilledApplicationPrinciples||[]){
      const value=clean(raw);
      const id=value.match(/(?:^|;)\s*id=([^;]+)/i)?.[1]?.trim()||'';
      if(!id)throw new Error('EXTERNAL_PRINCIPLE_ID_REQUIRED:'+clean(row?.id));
      let disposition='FAIL_CLOSED',domains=[],reason='UNMAPPED_VERIFIED_PRINCIPLE';
      if(EXTERNAL_VALIDATION_PRINCIPLE_IDS.has(id)){
        disposition='VALIDATION_ONLY';reason='ANDROID_OR_QA_RUNTIME_EVIDENCE';
      }else if(EXTERNAL_GAME_PRINCIPLE_DOMAINS[id]){
        disposition='APPLIED_GAME_SOURCE';
        domains=EXTERNAL_GAME_PRINCIPLE_DOMAINS[id];
        reason=game?'GAME_SPECIFIC_SEMANTIC_ADAPTATION':'GAME_SOURCE_SEMANTIC_ADAPTATION';
        if(sourceScope==='INTERNAL_ASSET_LIBRARY'){
          domains=domains.filter(domain=>domain==='MOTION_ANIMATION_TRANSITIONS_IMPACT_AND_SECONDARY_MOTION');
          if(!domains.length){disposition='NOT_APPLICABLE';reason='OUTSIDE_SINGLE_OBJECT_MOTION_SOURCE';}
        }
      }
      dispositionRows.push(freeze({id,sourceLearningId:clean(row?.id),raw:value,disposition,domains:freezeList(domains),reason,gameId:clean(gameId),target:platform,genreMood:externalGameMood(gameId)}));
    }
  }
  const failClosed=dispositionRows.filter(row=>row.disposition==='FAIL_CLOSED');
  return freeze({rows:freezeList(dispositionRows),sourceRows:freezeList(dispositionRows.filter(row=>row.disposition==='APPLIED_GAME_SOURCE')),validationRows:freezeList(dispositionRows.filter(row=>row.disposition==='VALIDATION_ONLY')),failClosed:freezeList(failClosed),allDisposed:dispositionRows.length>0&&!failClosed.length});
}

export const MASTERY_DOMAINS=freeze([
  'CORE_LOOP','STATE_MACHINE','COMBAT','AI','PROGRESSION','ECONOMY','SAVE','MOBILE_INPUT','UI_STATE',
  'DEBUGGING','RECOVERY','SECURITY','PERFORMANCE','ASSET_PRODUCTION','ASSET_ADAPTATION','LIVING_MOTION','ANIMATION_FEEL','VFX','AUDIO_FEEL','CAMERA_LANGUAGE',
  'STORYTELLING','NARRATIVE_STRUCTURE','QUEST_DESIGN','CHARACTER_ARC','DIALOGUE','CHARACTER_PERSONA','RELATIONSHIP_MEMORY','WORLD_NARRATIVE',
  'MAIN_STORY_GENERATION','QUEST_GRAPH','FORESHADOWING_PAYOFF','TWIST_EVIDENCE_CHAIN','CHARACTER_VOICE','CHARACTER_RELATIONSHIP_MEMORY',
  'CHARACTER_BEHAVIOR','COMPANION_BEHAVIOR','NPC_BEHAVIOR','MONSTER_BEHAVIOR_PERSONALITY','WORLD_NARRATIVE_BINDING',
  'VISUAL_IDENTITY','CONCEPT_DIRECTION','ENVIRONMENT_COMPOSITION','WORLD_GENERATION','LEVEL_DESIGN','NAVIGATION','ROUTE_DESIGN','STREAMING','STREAMING_OPTIMIZATION',
  'WEB_RUNTIME','ROBLOX_STUDIO','ROBLOX_DATASTORE',
  'ROBLOX_REMOTE_SECURITY','ROBLOX_REPLICATION','ROBLOX_MULTIPLAYER','ROBLOX_TOUCH_INPUT','ROBLOX_CHARACTER_STATE','ROBLOX_UI_STATE',
  'UNITY_RUNTIME','UNITY_PHYSICS','UNITY_NETCODE',
  'UEFN_RUNTIME','UEFN_VERSE','UEFN_REPLICATION'
]);

const DOMAIN_PATTERNS=freeze({
  CORE_LOOP:/core.?loop|game.?loop|runtime.?loop|session|retry|restart|run.?state/i,
  STATE_MACHINE:/state.?machine|state|phase|terminal|win|fail|softlock|goal.?state/i,
  COMBAT:/combat|attack|damage|weapon|skill|hit|enemy|boss/i,
  AI:/\bai\b|npc|opponent|pathfind|enemy.?intent|navigation|bot/i,
  PROGRESSION:/progress|objective|quest|unlock|level|stage|wave|reward|mastery|discovery|build.?combination|파고들기|숙련|보상|발견|해금|조합/i,
  ECONOMY:/econom|currency|gold|coin|cost|price|shop|resource|reward/i,
  SAVE:/save|load|restore|persist|storage|checkpoint|migration|datastore/i,
  MOBILE_INPUT:/mobile|touch|pointer|swipe|drag|virtual.?stick|input/i,
  UI_STATE:/\bui\b|hud|menu|panel|feedback|responsive|usability|quality.?of.?life|loadout|preset|loot.?filter|contextual.?shortcut|batch.?preview|메뉴|편의성|프리셋|일괄|바로가기|필터/i,
  DEBUGGING:/debug|failure|bug|repair|causal|responsibility|regression/i,
  RECOVERY:/recovery|recover|retry|requeue|bottleneck|stale|checkpoint|fallback|repair.?loop|resume.?exact/i,
  SECURITY:/security|malware|virus|attack|secret|token|credential|supply.?chain|prompt.?injection|exfiltrat|backdoor|privilege|tamper/i,
  PERFORMANCE:/performance|fps|frame|memory|cpu|jank|pool|latency/i,
  ASSET_PRODUCTION:/building[ _-]grammar|building[ _-]authoring|architectural[ _-]mesh|건축[물]?[ \t]*(?:제작|모델|메시|구조|실패)|asset|sprite|svg|canvas|texture|animation|vfx|audio|model|\bglb\b|mesh|rigging|skin.?weight|hair.?author|hair.?mesh|beard.?mesh|헤어|수염|모발|자산.?제작|원본.?제작|메시|골격|리깅|스킨.?가중치|텍스처|clothing[ _-]clipping|wearable[ _-]fit|wardrobe[ _-]fit|복장[ \t]*피팅|의상[ \t]*관통/i,
  ASSET_ADAPTATION:/building[ _-]lod|architectural[ _-](?:lod|material)|건축[물]?[ \t]*(?:경량화|재질|가공)|asset.?adapt|style.?lock|material|roughness|gloss|emission|outline|palette|texture.?rework|mesh.?reduc|skin.?deform|uv.?seam|hair.?fit|hair.?density|hair.?length|모발.?밀도|모발.?길이|헤어.?피팅|자산.?가공|피부.?변형|메시.?경량화|텍스처.?압축|가중치.?보정|clothing[ _-]clipping|wearable[ _-]fit|wardrobe[ _-]fit|복장[ \t]*피팅|의상[ \t]*관통|파츠|재질|색감|스타일.?락/i,
  LIVING_MOTION:/living.?motion|idle.?breath|breath|locomotion.?blend|idle.?walk.?run|turn.?smooth|secondary.?motion|foot.?slid|foot.?plant|접지|발.?미끄럼|보행.?모션|기립.?모션|후행.?움직임|숨쉬기|부드러운.?이동/i,
  ANIMATION_FEEL:/animation.?feel|anticipation|hit.?stop|recoil|recovery|overshoot|settle|smear|squash|stretch|타격감|반동|복귀|예비.?동작/i,
  VFX:/\bvfx\b|particle|trail|afterimage|hit.?flash|shockwave|impact.?wave|telegraph|glow|이펙트|잔상|파티클|충격파/i,
  AUDIO_FEEL:/audio.?feel|adaptive.?music|music.?state|crossfade|beat.?aware|mute|volume|audio.?context|sound.?effect|bgm|음악|효과음|사운드/i,
  CAMERA_LANGUAGE:/camera.?language|camera.?shake|screen.?shake|camera.?zoom|hero.?moment|camera.?follow|카메라|화면.?흔들/i,
  STORYTELLING:/story|storytelling|서사|스토리|세계관|plot|narrative|theme|reveal|foreshadow|복선|반전|payoff|결말/i,
  NARRATIVE_STRUCTURE:/narrative.?structure|plot.?structure|story.?structure|act.?structure|scene.?structure|story.?transition|causal.?transition|사건.?인과|스토리.?전이|인과.?전이|기승전결|도입|전개|클라이맥스|결말|pacing|tension|긴장/i,
  QUEST_DESIGN:/quest|퀘스트|objective.?chain|mission.?chain|prerequisite|의뢰|선행.?조건|완료.?조건|선택지|choice.?consequence/i,
  CHARACTER_ARC:/character.?arc|character.?growth|want.?need|motivation|캐릭터.?아크|인물.?변화|욕망|동기|갈등|관계.?변화/i,
  DIALOGUE:/dialogue|conversation|대화|대사|subtext|말투|화법|scene.?objective/i,
  CHARACTER_PERSONA:/persona|personality|temperament|character.?voice|성격|말투|행동.?성향|욕망|두려움|비밀|금기/i,
  RELATIONSHIP_MEMORY:/relationship|memory|trust|affinity|respect|betrayal|promise|faction.?relationship|관계|기억|신뢰|배신|약속|호감|세력.?관계/i,
  WORLD_NARRATIVE:/world.?narrative|environmental.?story|landmark.?story|lore|세계.?서사|환경.?스토리|지역.?서사|랜드마크.?서사/i,
  VISUAL_IDENTITY:/visual.?identity|style.?bible|silhouette|shape.?language|palette|비주얼.?정체성|스타일.?바이블|실루엣|형태.?언어/i,
  CONCEPT_DIRECTION:/concept.?director|concept.?blend|style.?blend|art.?tone|world.?era|컨셉|스타일.?혼합|아트.?톤|세계관.?톤/i,
  ENVIRONMENT_COMPOSITION:/environment.?composition|biome.?dna|prop.?density|landmark.?hierarchy|환경.?구성|바이옴.?DNA|소품.?밀도|랜드마크.?위계/i,
  WORLD_GENERATION:/world.?generation|procedural.?world|map.?dna|terrain.?generation|월드.?생성|맵.?DNA|지형.?생성/i,
  LEVEL_DESIGN:/level.?design|route.?grammar|encounter.?space|choke|shortcut|레벨.?디자인|동선|전투.?공간|병목|지름길/i,
  NAVIGATION:/navigation|navmesh|pathfind|route.?graph|reachability|길찾기|경로.?그래프|도달.?가능|내비/i,
  STREAMING:/streaming|chunk|cell.?stream|lod|prewarm|object.?pool|스트리밍|청크|프리워밍|오브젝트.?풀/i,
  MAIN_STORY_GENERATION:/main.?story|story.?spine|story.?transition|causal.?story|inciting.?event|final.?confrontation|메인.?스토리|스토리.?전이|인과.?스토리|도입.?사건|최종.?대결/i,
  QUEST_GRAPH:/quest.?graph|quest.?dependency|quest.?prerequisite|퀘스트.?그래프|퀘스트.?선행|의뢰.?연결/i,
  FORESHADOWING_PAYOFF:/foreshadow|payoff|복선|회수|떡밥/i,
  TWIST_EVIDENCE_CHAIN:/twist.?evidence|reveal.?evidence|반전.?근거|증거.?연쇄/i,
  CHARACTER_VOICE:/character.?voice|speech.?rhythm|formality|말투|화법|문장.?리듬/i,
  CHARACTER_RELATIONSHIP_MEMORY:/relationship.?memory|faction.?relationship|trust|betrayal|promise|debt|관계.?기억|세력.?관계|신뢰|배신|약속|빚/i,
  CHARACTER_BEHAVIOR:/character.?behavior|behavior.?intent|행동.?의도|행동.?성향/i,
  COMPANION_BEHAVIOR:/companion.?behavior|ally.?behavior|동료.?행동/i,
  NPC_BEHAVIOR:/npc.?behavior|npc.?intent|엔피시.?행동|NPC.?행동/i,
  MONSTER_BEHAVIOR_PERSONALITY:/monster.?behavior|monster.?personality|creature.?behavior|몬스터.?행동|몹.?성향/i,
  WORLD_NARRATIVE_BINDING:/world.?narrative.?binding|environmental.?story|faction.?state|faction.?relationship|world.?state|세계.?서사.?연결|환경.?스토리|세력.?상태|세력.?관계|월드.?상태/i,
  ROUTE_DESIGN:/route.?design|route.?graph|shortcut|choke|path.?width|길.?설계|동선|지름길|병목/i,
  STREAMING_OPTIMIZATION:/streaming.?optimization|streaming.?hitch|chunk.?budget|lod.?budget|스트리밍.?최적화|청크.?예산/i,
  WEB_RUNTIME:/\bweb\b|browser|html|canvas|dom|css|javascript/i,
  ROBLOX_STUDIO:/roblox|studio|luau|rbxl|rbxlx/i,
  ROBLOX_DATASTORE:/datastore|ordered.?data.?store/i,
  ROBLOX_REMOTE_SECURITY:/remoteevent|remotefunction|remote.?security|server.?validate/i,
  ROBLOX_REPLICATION:/replication|replicated|server.?client|network.?ownership/i,
  ROBLOX_MULTIPLAYER:/multiplayer|multi.?client|playeradded|playerremoving|late.?join|rejoin|matchmaking|authoritative.?sync/i,
  ROBLOX_TOUCH_INPUT:/roblox.*touch|touch.*roblox|contextactionservice|userinputservice|touchstarted|touchended|virtual.?thumbstick|ROBLOX_TOUCH_INPUT/i,
  ROBLOX_CHARACTER_STATE:/roblox.*character|characteradded|characterremoving|humanoidrootpart|loadcharacter|respawn|ROBLOX_CHARACTER_RESPAWN_STATE/i,
  ROBLOX_UI_STATE:/roblox.*(?:ui|gui)|screengui|guibutton|textbutton|imagebutton|activated|ROBLOX_UI_STATE/i,
  UNITY_RUNTIME:/\bunity\b|unity.?runtime|unity.?webgl|native.?3d|gameobject|monobehaviour|scene.?manager|prefab|scriptable.?object|meshfilter|meshrenderer|skinnedmeshrenderer|3d.?scene|3d.?mesh/i,
  UNITY_PHYSICS:/unity.*physics|rigidbody|collider|character.?controller|fixedupdate/i,
  UNITY_NETCODE:/unity.*netcode|netcode.?for.?gameobjects|networkobject|networkbehaviour|clientrpc|serverrpc/i,
  UEFN_RUNTIME:/uefn|fortnite.?uefn|unreal.?editor.?for.?fortnite|creative.?device/i,
  UEFN_VERSE:/uefn.*verse|fortnite.*verse|verse.*(?:uefn|fortnite|device)|fortnite\.com\//i,
  UEFN_REPLICATION:/uefn.*(?:replication|authority|multiplayer.?sync)|fortnite.*(?:replication|authority|multiplayer.?sync)|verse.*(?:replication|authority|multiplayer)|replicated.?state.*(?:uefn|fortnite)/i
});

const WEB_TRANSFERABLE=new Set(['CORE_LOOP','STATE_MACHINE','COMBAT','AI','PROGRESSION','ECONOMY','SAVE','MOBILE_INPUT','UI_STATE','DEBUGGING','PERFORMANCE','ASSET_ADAPTATION','LIVING_MOTION','ANIMATION_FEEL','VFX','AUDIO_FEEL','CAMERA_LANGUAGE','STORYTELLING','NARRATIVE_STRUCTURE','QUEST_DESIGN','CHARACTER_ARC','DIALOGUE','CHARACTER_PERSONA','RELATIONSHIP_MEMORY','WORLD_NARRATIVE','VISUAL_IDENTITY','CONCEPT_DIRECTION','ENVIRONMENT_COMPOSITION','WORLD_GENERATION','LEVEL_DESIGN','NAVIGATION','STREAMING']);
const ROBLOX_NATIVE_ONLY=new Set(['ROBLOX_STUDIO','ROBLOX_DATASTORE','ROBLOX_REMOTE_SECURITY','ROBLOX_REPLICATION','ROBLOX_MULTIPLAYER','ROBLOX_TOUCH_INPUT','ROBLOX_CHARACTER_STATE','ROBLOX_UI_STATE']);
const UNITY_NATIVE_ONLY=new Set(['UNITY_RUNTIME','UNITY_PHYSICS','UNITY_NETCODE']);
const UEFN_NATIVE_ONLY=new Set(['UEFN_RUNTIME','UEFN_VERSE','UEFN_REPLICATION']);
const XP_SUCCESS=12;
const XP_FAILURE=5;
const LEVEL_THRESHOLDS=[0,30,70,120,180,250,340,450,580,730];
const POST_LEGACY_LEVEL_XP_STEP=200;

function inferDomains(text='',engine=''){
  const source=String(text);
  const out=[];
  for(const [domain,re] of Object.entries(DOMAIN_PATTERNS)) if(re.test(source)) out.push(domain);
  const e=lower(engine);
  if(e==='web') out.push('WEB_RUNTIME');
  if(e==='roblox') out.push('ROBLOX_STUDIO');
  if(e==='unity') out.push('UNITY_RUNTIME');
  if(['uefn','fortnite_uefn','fortnite-uefn','fortnite'].includes(e)) out.push('UEFN_RUNTIME','UEFN_VERSE');
  return uniq(out);
}

export function classifyLearningDomains(task={}){
  const engine=lower(task.target||task.engine);
  const weighted=[
    ...(task.assetAuthoring?.buildingSpec&&typeof task.assetAuthoring.buildingSpec==='object'
      &&lower(task.gameId)==='mare-essentia'&&engine==='roblox'
      ?[{text:'building authoring architectural mesh asset production',weight:5,source:'explicit-building-spec'}]:[]),
    {text:[task.blocker,task.lastOutcome,...(task.evidence||[])].filter(Boolean).join(' '),weight:5,source:'failure-evidence'},
    {text:clean(task.goal),weight:3,source:'goal'},
    {text:[...(task.acceptanceCriteria||[]),...(task.responsibleFiles||[])].join(' '),weight:2,source:'scope'}
  ];
  const scores=new Map(),sources=new Map();
  for(const row of weighted){
    for(const domain of inferDomains(row.text,'')){
      scores.set(domain,(scores.get(domain)||0)+row.weight);
      if(!sources.has(domain))sources.set(domain,new Set());
      sources.get(domain).add(row.source);
    }
  }
  for(const domain of inferDomains('',engine)){
    scores.set(domain,(scores.get(domain)||0)+1);
    if(!sources.has(domain))sources.set(domain,new Set());
    sources.get(domain).add('engine');
  }
  const ranked=[...scores.entries()]
    .map(([domain,score])=>({domain,score,sources:[...(sources.get(domain)||[])]}))
    .sort((a,b)=>b.score-a.score||a.domain.localeCompare(b.domain));
  const top=ranked[0]?.score||0;
  const primaryThreshold=Math.max(3,top-2);
  const primary=ranked.filter(x=>x.score>=primaryThreshold&&top>=3).map(x=>x.domain).slice(0,3);
  const secondary=ranked.filter(x=>!primary.includes(x.domain)&&x.score>=2).map(x=>x.domain).slice(0,6);
  return{
    primary,
    secondary,
    all:uniq([...primary,...secondary,...ranked.map(x=>x.domain)]),
    ranked,
    authorityExpanded:false
  };
}

function domainsForKnowledgeRow(row={}){
  const explicitSystem=upper(row.system);
  if(MASTERY_DOMAINS.includes(explicitSystem))return[explicitSystem];
  return uniq(inferDomains([
    row.id,row.problem,row.pattern,row.failureCause,
    ...(row.tags||[]),...(row.reusablePatterns||[]),...(row.avoidPatterns||[])
  ].filter(Boolean).join(' '),''));
}

function nativeDomainsForEngine(engine=''){
  const e=lower(engine);
  if(e==='roblox')return ROBLOX_NATIVE_ONLY;
  if(e==='unity')return UNITY_NATIVE_ONLY;
  if(['uefn','fortnite_uefn','fortnite-uefn','fortnite'].includes(e))return UEFN_NATIVE_ONLY;
  return null;
}
function matchingRobloxCloudRuntimePassEvidence(record={}){
  if(lower(record?.engine||record?.target)!=='roblox')return true;
  if(record?.cloudRuntimeVerified===true)return true;
  const evidence=(record?.evidence||[]).map(clean).filter(Boolean);
  const runtimePass=evidence.some(value=>value==='roblox-open-cloud-runtime:PASS'||value.startsWith('roblox-open-cloud-runtime:PASS:'));
  const exactCandidate=evidence.some(value=>value==='roblox-open-cloud-exact-candidate:PASS'||value.startsWith('roblox-open-cloud-exact-candidate:PASS:'));
  return runtimePass&&exactCandidate;
}
function matchingNativeRuntimePassEvidence(record={}){
  const e=lower(record?.engine||record?.target);
  const nativeDomains=nativeDomainsForEngine(e);
  if(!nativeDomains)return true;
  if(e==='roblox')return matchingRobloxCloudRuntimePassEvidence(record);
  if(record?.engineQaVerified===true||record?.nativeRuntimeVerified===true||record?.runtimeVerified===true)return true;
  const evidence=(record?.evidence||[]).map(clean).filter(Boolean);
  const text=evidence.join(' ').toLowerCase();
  if(e==='unity')return /unity[^\n]*(?:runtime|playmode|build|qa)[^\n]*(?:pass|verified|success)|(?:pass|verified|success)[^\n]*unity[^\n]*(?:runtime|playmode|build|qa)/i.test(text);
  return /(?:uefn|fortnite)[^\n]*(?:runtime|verse|playtest|qa)[^\n]*(?:pass|verified|success)|(?:pass|verified|success)[^\n]*(?:uefn|fortnite)[^\n]*(?:runtime|verse|playtest|qa)/i.test(text);
}
const ROBLOX_CLOUD_ASSET_RUNTIME_REQUIRED_DOMAINS=new Set(['ASSET_PRODUCTION','ASSET_ADAPTATION']);
function matchingRobloxCloudAssetRuntimePassEvidence(record={}){
  if(lower(record?.engine||record?.target)!=='roblox')return true;
  if(record?.cloudAssetRuntimeBindingPassed===true)return true;
  const evidence=(record?.evidence||[]).map(clean).filter(Boolean);
  return evidence.some(value=>value==='ROBLOX_OPEN_CLOUD_ASSET_RUNTIME_BINDING_PASS'||value.startsWith('ROBLOX_OPEN_CLOUD_ASSET_RUNTIME_BINDING_PASS:'));
}
function nativePositiveMasteryAllowed(record={},domain=''){
  const engine=lower(record?.engine||record?.target);
  const normalizedDomain=upper(domain);
  if(engine==='roblox'&&ROBLOX_CLOUD_ASSET_RUNTIME_REQUIRED_DOMAINS.has(normalizedDomain)){
    return matchingRobloxCloudRuntimePassEvidence(record)&&matchingRobloxCloudAssetRuntimePassEvidence(record);
  }
  const nativeDomains=nativeDomainsForEngine(engine);
  if(!nativeDomains||!nativeDomains.has(normalizedDomain))return true;
  return matchingNativeRuntimePassEvidence(record);
}

function masteryLevel(xp=0){
  const value=Math.max(0,Number(xp)||0);
  let level=1;
  for(let i=0;i<LEVEL_THRESHOLDS.length;i++) if(value>=LEVEL_THRESHOLDS[i]) level=i+1;
  const legacyCeiling=LEVEL_THRESHOLDS.length;
  const legacyCeilingXp=LEVEL_THRESHOLDS[LEVEL_THRESHOLDS.length-1];
  if(value<legacyCeilingXp)return level;
  return legacyCeiling+Math.floor((value-legacyCeilingXp)/POST_LEGACY_LEVEL_XP_STEP);
}


function normalizeCodingStrategyMemory(input={}){
  const source=input&&typeof input==='object'?input:{};
  const strategies={};
  for(const [name,rowRaw] of Object.entries(source.strategies||{})){
    const row=rowRaw&&typeof rowRaw==='object'?rowRaw:{};
    const games={};for(const [k,v] of Object.entries(row.games||{}))games[clean(k)]=Math.max(0,Number(v)||0);
    const targets={};for(const [k,v] of Object.entries(row.targets||{}))targets[clean(k)]=Math.max(0,Number(v)||0);
    const contextModes={};
    for(const [mode,modeRaw] of Object.entries(row.contextModes||{})){
      const m=modeRaw&&typeof modeRaw==='object'?modeRaw:{};
      const applications=Math.max(0,Number(m.verifiedApplications)||0);
      contextModes[clean(mode)]={verifiedApplications:applications,verifiedFailures:Math.max(0,Number(m.verifiedFailures)||0),firstCandidatePasses:Math.max(0,Math.min(applications,Number(m.firstCandidatePasses)||0)),totalGenerationAttempts:Math.max(0,Number(m.totalGenerationAttempts)||0),totalContextBytes:Math.max(0,Number(m.totalContextBytes)||0),lastEvidence:clean(m.lastEvidence)||null,lastFailureEvidence:clean(m.lastFailureEvidence)||null,lastUpdatedAt:clean(m.lastUpdatedAt)||null};
    }
    const failureFingerprints={};
    for(const [fingerprint,contextRaw] of Object.entries(row.failureFingerprints||{})){
      const context=contextRaw&&typeof contextRaw==='object'?contextRaw:{};
      const contextGames={};for(const [k,v] of Object.entries(context.games||{}))contextGames[clean(k)]=Math.max(0,Number(v)||0);
      const contextTargets={};for(const [k,v] of Object.entries(context.targets||{}))contextTargets[clean(k)]=Math.max(0,Number(v)||0);
      const contextApplications=Math.max(0,Number(context.verifiedApplications)||0);
      const failureGames={};for(const [k,v] of Object.entries(context.failureGames||{}))failureGames[clean(k)]=Math.max(0,Number(v)||0);
      const failureTargets={};for(const [k,v] of Object.entries(context.failureTargets||{}))failureTargets[clean(k)]=Math.max(0,Number(v)||0);
      const failureClasses={};for(const [k,v] of Object.entries(context.failureClasses||{}))failureClasses[clean(k).toUpperCase()]=Math.max(0,Number(v)||0);
      failureFingerprints[clean(fingerprint)]={
        verifiedApplications:contextApplications,
        firstCandidatePasses:Math.max(0,Math.min(contextApplications,Number(context.firstCandidatePasses)||0)),
        totalGenerationAttempts:Math.max(0,Number(context.totalGenerationAttempts)||0),
        verifiedFailures:Math.max(0,Number(context.verifiedFailures)||0),
        games:contextGames,
        targets:contextTargets,
        failureGames,
        failureTargets,
        failureClasses,
        lastEvidence:clean(context.lastEvidence)||null,
        lastFailureEvidence:clean(context.lastFailureEvidence)||null,
        lastUpdatedAt:clean(context.lastUpdatedAt)||null
      };
    }
    const applications=Math.max(0,Number(row.verifiedApplications)||0);
    const firstPasses=Math.max(0,Math.min(applications,Number(row.firstCandidatePasses)||0));
    strategies[clean(name)]={
      verifiedApplications:applications,
      firstCandidatePasses:firstPasses,
      totalGenerationAttempts:Math.max(0,Number(row.totalGenerationAttempts)||0),
      verifiedFailures:Math.max(0,Number(row.verifiedFailures)||0),
      games,targets,contextModes,failureFingerprints,
      state:clean(row.state)||'CANDIDATE',
      lastEvidence:clean(row.lastEvidence)||null,
      lastFailureEvidence:clean(row.lastFailureEvidence)||null,
      lastUpdatedAt:clean(row.lastUpdatedAt)||null
    };
  }
  return{version:2,seenOutcomeIds:uniq(source.seenOutcomeIds||[]),seenNegativeOutcomeIds:uniq(source.seenNegativeOutcomeIds||[]),strategies};
}
function normalizeCodingCalibration(input={}){
  const source=input&&typeof input==='object'?input:{};
  const contexts={};
  for(const [key,rowRaw] of Object.entries(source.contexts||{})){
    const row=rowRaw&&typeof rowRaw==='object'?rowRaw:{};
    contexts[clean(key)]={
      verifiedSamples:Math.max(0,Number(row.verifiedSamples)||0),
      highConfidenceSamples:Math.max(0,Number(row.highConfidenceSamples)||0),
      highConfidenceFailures:Math.max(0,Number(row.highConfidenceFailures)||0),
      firstCandidatePasses:Math.max(0,Number(row.firstCandidatePasses)||0),
      semanticHardGatePasses:Math.max(0,Number(row.semanticHardGatePasses)||0),
      lastEvidence:clean(row.lastEvidence)||null,lastUpdatedAt:clean(row.lastUpdatedAt)||null
    };
  }
  return{version:1,seenOutcomeIds:uniq(source.seenOutcomeIds||[]),contexts};
}
function normalizeRegressionHotspots(input={}){
  const source=input&&typeof input==='object'?input:{};
  const entries={};
  for(const [key,rowRaw] of Object.entries(source.entries||{})){
    const row=rowRaw&&typeof rowRaw==='object'?rowRaw:{};
    entries[clean(key)]={
      gameId:clean(row.gameId)||null,target:lower(row.target)||null,kind:clean(row.kind)||null,name:clean(row.name)||null,
      verifiedRegressionFailures:Math.max(0,Number(row.verifiedRegressionFailures)||0),
      verifiedPasses:Math.max(0,Number(row.verifiedPasses)||0),
      lastFailureEvidence:clean(row.lastFailureEvidence)||null,lastPassEvidence:clean(row.lastPassEvidence)||null,
      lastVerifiedOutcome:['PASS','REGRESSION_FAIL'].includes(upper(row.lastVerifiedOutcome))?upper(row.lastVerifiedOutcome):null,lastUpdatedAt:clean(row.lastUpdatedAt)||null
    };
  }
  return{version:1,seenEventIds:uniq(source.seenEventIds||[]),entries};
}

function normalizeArchitectureDriftMemory(input={}){
  const source=input&&typeof input==='object'?input:{};
  const signals={};
  for(const [name,rowRaw] of Object.entries(source.signals||{})){
    const row=rowRaw&&typeof rowRaw==='object'?rowRaw:{};
    const games={};for(const [k,v] of Object.entries(row.games||{}))games[clean(k)]=Math.max(0,Number(v)||0);
    const failureGames={};for(const [k,v] of Object.entries(row.failureGames||{}))failureGames[clean(k)]=Math.max(0,Number(v)||0);
    const passGames={};for(const [k,v] of Object.entries(row.passGames||{}))passGames[clean(k)]=Math.max(0,Number(v)||0);
    signals[clean(name)]={observations:Math.max(0,Number(row.observations)||0),verifiedRegressionFailures:Math.max(0,Number(row.verifiedRegressionFailures)||0),verifiedPasses:Math.max(0,Number(row.verifiedPasses)||0),games,failureGames,passGames,state:clean(row.state)||'CANDIDATE',lastEvidence:clean(row.lastEvidence)||null,lastUpdatedAt:clean(row.lastUpdatedAt)||null};
  }
  return{version:1,seenEventIds:uniq(source.seenEventIds||[]),signals};
}
function normalizeCodingConstitution(input={}){
  const source=input&&typeof input==='object'?input:{};
  const rules=(source.rules||[]).filter(row=>row&&typeof row==='object').map(row=>({
    id:clean(row.id),failureFingerprint:clean(row.failureFingerprint),strategy:clean(row.strategy),state:clean(row.state)||'CANDIDATE',
    globalVerifiedApplications:Math.max(0,Number(row.globalVerifiedApplications)||0),
    contextualVerifiedApplications:Math.max(0,Number(row.contextualVerifiedApplications)||0),
    globalGameCount:Math.max(0,Number(row.globalGameCount)||0),contextualGameCount:Math.max(0,Number(row.contextualGameCount)||0),
    firstCandidatePassRatePct:Math.max(0,Number(row.firstCandidatePassRatePct)||0),
    contextualFailureRatePct:Math.max(0,Number(row.contextualFailureRatePct)||0),
    advisoryOnly:true,authorityExpanded:false
  })).filter(row=>row.id&&row.failureFingerprint&&row.strategy);
  return{version:1,rules,advisoryOnly:true,authorityExpanded:false,lastBuiltAt:clean(source.lastBuiltAt)||null};
}

function normalizeProductionConfidence(input={}){
  const source=input&&typeof input==='object'?input:{},domains={};
  for(const d of MASTERY_DOMAINS){
    const row=source.domains?.[d]||{};
    domains[d]={
      verifiedApplications:Math.max(0,Number(row.verifiedApplications)||0),
      verifiedFailures:Math.max(0,Number(row.verifiedFailures)||0),
      firstPasses:Math.max(0,Number(row.firstPasses)||0),
      failureSignatureClears:Math.max(0,Number(row.failureSignatureClears)||0),
      regressionFailures:Math.max(0,Number(row.regressionFailures)||0),
      primaryDomainMatches:Math.max(0,Number(row.primaryDomainMatches)||0),
      primaryDomainMismatches:Math.max(0,Number(row.primaryDomainMismatches)||0),
      games:{...(row.games||{})},
      holdoutPasses:Math.max(0,Number(row.holdoutPasses)||0),
      level:Math.max(1,Math.min(5,Number(row.level)||1)),
      lastEvidence:clean(row.lastEvidence)||null,
      lastUpdatedAt:clean(row.lastUpdatedAt)||null
    };
  }
  return{version:1,domains,seenOutcomeIds:uniq(source.seenOutcomeIds||[])};
}
function knowledgeLifecycle(row={}){
  const apps=Math.max(0,Number(row.verifiedApplications)||0),fails=Math.max(0,Number(row.verifiedFailures)||0);
  const firstPasses=Math.max(0,Number(row.firstPasses)||0),signatureClears=Math.max(0,Number(row.failureSignatureClears)||0);
  const regressions=Math.max(0,Number(row.regressionFailures)||0),domainMatches=Math.max(0,Number(row.primaryDomainMatches)||0),domainMismatches=Math.max(0,Number(row.primaryDomainMismatches)||0);
  const games=Object.keys(row.games||{}).filter(Boolean).length;
  const positive=apps+firstPasses*.5+signatureClears*.75+domainMatches*.25;
  const negative=fails+regressions*1.5+domainMismatches*.5;
  const total=positive+negative,failRate=total?negative/total:0;
  if(regressions>=4&&failRate>=0.65)return'RETIRED';
  // 검증 실패가 4회 이상이고 실패 비율이 높다면 부가 감점이 없어도 폐기한다.
  if(fails>=4&&failRate>=0.7)return'RETIRED';
  if(negative>=2&&failRate>0.5)return'DEMOTED';
  // 여러 게임의 실제 검증 성공 없이 부가 점수만으로 최상위 지식에 승격하지 않는다.
  if(apps>=6&&positive>=6&&games>=2&&regressions===0&&failRate<=0.35)return'PREFERRED';
  // 성공 횟수만으로 실패율이 높은 지식을 검증 완료로 승격하지 않는다.
  if(positive>=2&&apps>=2&&failRate<=0.5)return'VERIFIED';
  return'CANDIDATE';
}
function normalizeKnowledgeAttribution(input={}){
  const source=input&&typeof input==='object'?input:{},entries={};
  for(const [id,raw] of Object.entries(source.entries||{})){
    const row=raw&&typeof raw==='object'?raw:{};
    entries[clean(id)]={
      source:clean(row.source)||'UNKNOWN',
      verifiedApplications:Math.max(0,Number(row.verifiedApplications)||0),
      verifiedFailures:Math.max(0,Number(row.verifiedFailures)||0),
      firstPasses:Math.max(0,Number(row.firstPasses)||0),
      failureSignatureClears:Math.max(0,Number(row.failureSignatureClears)||0),
      regressionFailures:Math.max(0,Number(row.regressionFailures)||0),
      primaryDomainMatches:Math.max(0,Number(row.primaryDomainMatches)||0),
      primaryDomainMismatches:Math.max(0,Number(row.primaryDomainMismatches)||0),
      games:{...(row.games||{})},
      targets:{...(row.targets||{})},
      // 저장된 상태 문자열보다 검증된 성공·실패 카운터를 우선해 수명주기를 재계산한다.
      state:knowledgeLifecycle(row),
      lastEvidence:clean(row.lastEvidence)||null,
      lastFailureEvidence:clean(row.lastFailureEvidence)||null,
      lastUpdatedAt:clean(row.lastUpdatedAt)||null
    };
  }
  return{version:1,entries,seenOutcomeIds:uniq(source.seenOutcomeIds||[])};
}
function productionConfidenceLevel(row={}){
  const apps=Math.max(0,Number(row.verifiedApplications)||0),fails=Math.max(0,Number(row.verifiedFailures)||0);
  const games=Object.keys(row.games||{}).filter(Boolean).length,total=apps+fails,failRate=total?fails/total:0,holdouts=Math.max(0,Number(row.holdoutPasses)||0);
  if(holdouts>=2&&games>=3&&apps>=8&&failRate<=0.15)return 5;
  if(games>=3&&apps>=7&&failRate<=0.25)return 4;
  if(games>=2&&apps>=4&&failRate<=0.35)return 3;
  if(apps>=2&&failRate<=0.5)return 2;
  return 1;
}
function knowledgeEffectAdjustment(master={},source='',id=''){
  const key=upper(source)+':'+clean(id),row=master?.knowledgeAttribution?.entries?.[key];
  if(!row)return 0;
  const firstPasses=Math.max(0,Number(row.firstPasses)||0),clears=Math.max(0,Number(row.failureSignatureClears)||0);
  const regressions=Math.max(0,Number(row.regressionFailures)||0),failures=Math.max(0,Number(row.verifiedFailures)||0),matches=Math.max(0,Number(row.primaryDomainMatches)||0),mismatches=Math.max(0,Number(row.primaryDomainMismatches)||0);
  // 검증 실패도 검색 우선순위에 즉시 반영하고, 회귀 실패는 더 강하게 감점한다.
  return Math.max(-12,Math.min(12,firstPasses*1.5+clears*2+matches*.5-failures*1.5-regressions*3-mismatches));
}
function knowledgeRefsFromEvidence(evidence=[]){
  const marker=(evidence||[]).map(clean).filter(x=>x.startsWith('learning-knowledge-ids:')).at(-1);
  if(!marker)return[];
  try{
    const rows=JSON.parse(decodeURIComponent(marker.slice('learning-knowledge-ids:'.length)));
    return Array.isArray(rows)?uniq(rows.map(clean).filter(ref=>{
      const at=ref.indexOf(':');
      return at>0&&at<ref.length-1&&ref.length<=512&&/^[A-Za-z][A-Za-z0-9_-]*$/.test(ref.slice(0,at));
    }).map(ref=>{
      const at=ref.indexOf(':');
      return upper(ref.slice(0,at))+':'+clean(ref.slice(at+1));
    })).sort():[];
  }catch{return[];}
}
export function applyVerifiedKnowledgeOutcomes(stateInput={},queueInput={}){
  const state=createMasteryState(stateInput),memory=normalizeKnowledgeAttribution(state.knowledgeAttribution),confidence=normalizeProductionConfidence(state.productionConfidence);
  const seen=new Set(memory.seenOutcomeIds||[]);let added=0,positive=0,negative=0;
  for(const task of queueInput?.tasks||[]){
    const evidence=(task?.evidence||[]).map(clean).filter(Boolean);
    const outcome=codingVerificationOutcome(task);
    if(!outcome)continue;
    const refs=uniq(knowledgeRefsFromEvidence(evidence)).sort();if(!refs.length)continue;
    const gameId=clean(task.gameId)||'unknown',target=lower(task.target)||'unknown';
    // 여러 실행 증거가 합쳐진 경우 가장 최근 실행을 기준으로 학습 결과를 식별한다.
    const run=evidence.filter(x=>x.startsWith('actions-run:')).at(-1)||evidence.filter(x=>x.startsWith('vibe2/candidate/')).at(-1)||clean(task.id);
    const legacyEventId='knowledge_'+hash([clean(task.id),run,outcome,refs.join(',')].join('|'));
    const hasExactCandidate=evidence.some(value=>/^candidate-sha:[a-f0-9]{40}$/i.test(value));
    const eventId=hasExactCandidate?'knowledge_'+hash([codingOutcomeIdentity(task,'KNOWLEDGE'),outcome,refs.join(',')].join('|')):legacyEventId;
    if(seen.has(eventId)||seen.has(legacyEventId))continue;
    for(const ref of refs){
      const at=ref.indexOf(':');
      // 출처가 없는 지식 ID는 검증된 학습 기록으로 승격하지 않는다.
      if(at<=0||at===ref.length-1)continue;
      const source=upper(ref.slice(0,at)),id=clean(ref.slice(at+1));
      if(!/^[A-Z][A-Z0-9_-]*$/.test(source)||!id)continue;
      const key=source+':'+id,row=memory.entries[key]||{source,verifiedApplications:0,verifiedFailures:0,firstPasses:0,failureSignatureClears:0,regressionFailures:0,primaryDomainMatches:0,primaryDomainMismatches:0,games:{},targets:{},state:'CANDIDATE',lastEvidence:null,lastFailureEvidence:null,lastUpdatedAt:null};
      const firstPass=outcome==='PASS'&&lastEvidenceMarker(evidence,'coding-candidate-first-attempt:')==='YES';
      const signatureClear=outcome==='PASS'&&Boolean(lastEvidenceMarker(evidence,'coding-failure-fingerprint:'));
      const primaryDomains=decodeEvidenceArray(evidence,'learning-primary-domains:');
      const primarySystems=decodeEvidenceArray(evidence,'coding-primary-systems:');
      const observedDomains=uniq(primarySystems.flatMap(name=>inferDomains(name,target)));
      const domainComparable=primaryDomains.length>0&&observedDomains.length>0;
      const domainMatch=domainComparable&&primaryDomains.some(domain=>observedDomains.includes(domain));
      if(outcome==='PASS'){row.verifiedApplications+=1;row.lastEvidence=eventId;positive+=1;if(firstPass)row.firstPasses+=1;if(signatureClear)row.failureSignatureClears+=1;}
      else{row.verifiedFailures+=1;row.lastFailureEvidence=eventId;negative+=1;if(outcome==='REGRESSION_FAIL')row.regressionFailures+=1;}
      if(domainComparable){if(domainMatch)row.primaryDomainMatches+=1;else row.primaryDomainMismatches+=1;}
      row.games[gameId]=(row.games[gameId]||0)+1;row.targets[target]=(row.targets[target]||0)+1;row.state=knowledgeLifecycle(row);row.lastUpdatedAt=new Date().toISOString();memory.entries[key]=row;
    }
    const domains=inferDomains(clean(task.goal),task.target);
    for(const domain of domains){
      const row=confidence.domains[domain];if(!row)continue;
      const nativePassAllowed=outcome!=='PASS'||nativePositiveMasteryAllowed({engine:task.target,evidence,engineQaVerified:task?.engineQaVerified===true,nativeRuntimeVerified:task?.nativeRuntimeVerified===true,runtimeVerified:task?.runtimeVerified===true},domain);
      if(!nativePassAllowed)continue;
      if(outcome==='PASS'){row.verifiedApplications+=1;if(evidence.some(x=>x.startsWith('phase4-unseen-game:')||x==='phase4-strong-generalization-evidence:YES'))row.holdoutPasses+=1;}
      else row.verifiedFailures+=1;
      row.games[gameId]=(row.games[gameId]||0)+1;row.level=productionConfidenceLevel(row);row.lastEvidence=eventId;row.lastUpdatedAt=new Date().toISOString();
    }
    seen.add(eventId);added+=1;
  }
  memory.seenOutcomeIds=[...seen].slice(-5000);state.knowledgeAttribution=memory;state.productionConfidence=confidence;state.updatedAt=new Date().toISOString();
  return{state,added,positive,negative};
}
function knowledgeStateFor(master={},source='',id=''){
  const key=upper(source)+':'+clean(id);
  return clean(master?.knowledgeAttribution?.entries?.[key]?.state)||'VERIFIED';
}

function normalizeGraphicsEvolutionMemory(input={}){
  const source=input&&typeof input==='object'?input:{};
  const entries={};
  for(const [key,rowRaw] of Object.entries(source.entries||{})){
    const row=rowRaw&&typeof rowRaw==='object'?rowRaw:{};
    entries[clean(key)]={
      gameId:clean(row.gameId)||null,
      pass:upper(row.pass)||null,
      signalSource:upper(row.signalSource)||null,
      verifiedPasses:Math.max(0,Number(row.verifiedPasses)||0),
      verifiedRegressions:Math.max(0,Number(row.verifiedRegressions)||0),
      ownerRepeatInsufficientSignals:Math.max(0,Number(row.ownerRepeatInsufficientSignals)||0),
      highestPriorityScore:Math.max(0,Number(row.highestPriorityScore)||0),
      alternativesRequiredCount:Math.max(0,Number(row.alternativesRequiredCount)||0),
      lastSelectedApproach:clean(row.lastSelectedApproach)||null,
      lastOutcome:upper(row.lastOutcome)||null,
      lastEvidence:clean(row.lastEvidence)||null,
      lastUpdatedAt:clean(row.lastUpdatedAt)||null
    };
  }
  return{version:1,seenOutcomeIds:uniq(source.seenOutcomeIds||[]),entries};
}

export function createMasteryState(seed={}){
  const domains={};
  for(const d of MASTERY_DOMAINS){
    const row=seed?.domains?.[d]||{};
    const xp=Math.max(0,Number(row.xp)||0);
    domains[d]={xp,level:masteryLevel(xp),verifiedSuccesses:Math.max(0,Number(row.verifiedSuccesses)||0),verifiedFailureLessons:Math.max(0,Number(row.verifiedFailureLessons)||0),lastEvidence:clean(row.lastEvidence)||null};
  }
  return {
    version:1,
    kind:'vibe2-mastery-state',
    legacyDevelopmentLevelUnaffected:true,
    authorityExpanded:false,
    domains,
    seenExperienceIds:uniq(seed.seenExperienceIds||[]),
    seenCodePatternIds:uniq(seed.seenCodePatternIds||[]),
    failureSignatures:{...(seed.failureSignatures||{})},
    codingStrategyMemory:normalizeCodingStrategyMemory(seed.codingStrategyMemory),
    codingCalibration:normalizeCodingCalibration(seed.codingCalibration),
    regressionHotspots:normalizeRegressionHotspots(seed.regressionHotspots),
    architectureDriftMemory:normalizeArchitectureDriftMemory(seed.architectureDriftMemory),
    codingConstitution:normalizeCodingConstitution(seed.codingConstitution),
    productionConfidence:normalizeProductionConfidence(seed.productionConfidence),
    knowledgeAttribution:normalizeKnowledgeAttribution(seed.knowledgeAttribution),
    graphicsEvolutionMemory:normalizeGraphicsEvolutionMemory(seed.graphicsEvolutionMemory),
    algorithmEvolutionMemory:normalizeAlgorithmEvolutionMemory(seed.algorithmEvolutionMemory),
    updatedAt:clean(seed.updatedAt)||null
  };
}

const CODE_PATTERN_MASTERY=Object.freeze({
  SAVE_PERSISTENCE:['SAVE'],
  INPUT_EVENT_BINDING:['MOBILE_INPUT','UI_STATE'],
  STATE_MACHINE:['STATE_MACHINE','CORE_LOOP'],
  AI_INTENT:['AI'],
  COMBAT_RESOLUTION:['COMBAT'],
  ECONOMY_TRANSACTION:['ECONOMY'],
  FRAME_LOOP_PERFORMANCE:['PERFORMANCE'],
  MOBILE_UI_FLOW:['MOBILE_INPUT','UI_STATE'],
  REGRESSION_REPAIR:['DEBUGGING','RECOVERY'],
  EXACT_STAGE_RESUME:['RECOVERY','DEBUGGING','STATE_MACHINE'],
  QUEUE_RECOVERY:['RECOVERY','DEBUGGING'],
  CACHE_RUNTIME_RECOVERY:['RECOVERY','DEBUGGING','PERFORMANCE'],
  PROVIDER_FALLBACK:['RECOVERY','DEBUGGING'],
  ORCHESTRATION_RECOVERY:['RECOVERY','DEBUGGING'],
  MACHINE_STATE_RECOVERY:['RECOVERY','DEBUGGING','STATE_MACHINE'],
  RUNTIME_OBSERVATION_RECOVERY:['RECOVERY','DEBUGGING'],
  UNITY_3D_SPATIAL_INTEGRITY:['UNITY_RUNTIME','ASSET_ADAPTATION','ENVIRONMENT_COMPOSITION'],
  UNITY_3D_CAUSAL_REPAIR:['UNITY_RUNTIME','DEBUGGING','RECOVERY'],
  SECURITY_PERIMETER:['SECURITY','DEBUGGING'],
  SECRET_PROTECTION:['SECURITY'],
  SUPPLY_CHAIN_SECURITY:['SECURITY','DEBUGGING'],
  WORKFLOW_INTEGRITY:['SECURITY','DEBUGGING'],
  PROMPT_INJECTION_DEFENSE:['SECURITY'],
  MALWARE_DETECTION:['SECURITY','DEBUGGING'],
  EXFILTRATION_DEFENSE:['SECURITY']
});

export function applyVerifiedCodePatternsToMastery(stateInput={},libraryInput={}){
  const state=createMasteryState(stateInput);
  const seen=new Set(state.seenCodePatternIds||[]);
  let added=0;
  for(const pattern of libraryInput?.patterns||[]){
    if(pattern?.verified!==true||pattern?.rawCodeStored===true||
      pattern?.retrievalEligible===false||pattern?.quarantineReason)continue;
    if(pattern?.masteryEligible===false)continue;
    if(upper(pattern.independentQa)!=='PASS')continue;
    const id=clean(pattern.id);if(!id||seen.has(id))continue;
    const domains=CODE_PATTERN_MASTERY[upper(pattern.system)]||inferDomains([pattern.system,pattern.pattern,...(pattern.tags||[])].join(' '),pattern.engine);
    for(const d of domains){
      if(!state.domains[d])continue;
      if(!nativePositiveMasteryAllowed(pattern,d))continue;
      const row=state.domains[d];
      row.xp+=8;row.level=masteryLevel(row.xp);row.verifiedSuccesses+=1;row.lastEvidence=id;
    }
    seen.add(id);added++;
  }
  state.seenCodePatternIds=[...seen].slice(-5000);
  state.updatedAt=new Date().toISOString();
  return {state,added};
}

function failureSignature(record={}){
  const raw=clean(record.failureCause)||(record.avoidPatterns||[]).map(clean).filter(Boolean).sort().join('|');
  if(!raw) return '';
  return 'fail_'+hash(raw.toLowerCase().replace(/\s+/g,' '));
}

export function applyVerifiedExperienceToMastery(stateInput={},experienceInput={}){
  const state=createMasteryState(stateInput);
  const seen=new Set(state.seenExperienceIds);
  let added=0;
  for(const record of experienceInput?.records||[]){
    if(record?.verified!==true||record?.reusable!==true) continue;
    const id=clean(record.id||record.fingerprint);
    if(!id||seen.has(id)) continue;
    const outcome=upper(record.outcome);
    const failure=clean(record.failureCause)||(record.avoidPatterns||[]).length>0;
    if(outcome!=='PASS'&&!failure) continue;
    // [복장 학습] Existing verified experience only; a diagnostic report is not ingress.
    const evidence=(record.evidence||[]).map(clean);
    const infrastructureFailure=record.infrastructureFailure===true||evidence.some(value=>/^(?:infrastructure|infra)[ _-]?failure\s*[:=]\s*(?:true|yes|1)$/i.test(value));
    if(outcome!=='PASS'&&infrastructureFailure)continue;
    const assetCause=outcome==='FAIL'&&evidence.some(value=>/^(?:verified-marker:)?VERIFIED_CLOTHING_CLIPPING_FAILURE$/i.test(value))?'clothing clipping'
      :outcome==='FAIL'&&evidence.some(value=>/^(?:verified-marker:)?VERIFIED_BUILDING_GRAMMAR_FAILURE$/i.test(value))?'building grammar architectural mesh asset production':'';
    const buildingRecord=lower(record.gameId)==='mare-essentia'&&lower(record.engine)==='roblox'
      &&/building[ _-]grammar|building[ _-]authoring|architectural[ _-]mesh|건축[물]?[ \t]*(?:제작|모델|메시|구조|실패|경량화|재질)/i.test([record.problem,record.goal,record.change,record.failureCause,...evidence].map(clean).join(' '));
    // 건축 코드/정적 제작만으로 다른 숙련 영역에도 성공 XP가 새지 않게 한다.
    if(buildingRecord&&outcome==='PASS'&&!nativePositiveMasteryAllowed(record,'ASSET_PRODUCTION'))continue;
    const text=[record.problem,record.goal,record.change,record.failureCause,assetCause,...(record.reusablePatterns||[]),...(record.avoidPatterns||[])].filter(Boolean).join(' ');
    const domains=inferDomains(text,record.engine);
    for(const d of domains){
      const row=state.domains[d];
      if(!row)continue;
      if(outcome==='PASS'&&!nativePositiveMasteryAllowed(record,d))continue;
      const amount=outcome==='PASS'?XP_SUCCESS:XP_FAILURE;
      row.xp+=amount;
      row.level=masteryLevel(row.xp);
      if(outcome==='PASS') row.verifiedSuccesses+=1; else row.verifiedFailureLessons+=1;
      row.lastEvidence=id;
    }
    if(failure){
      const sig=failureSignature(record);
      if(sig){
        const cur=state.failureSignatures[sig]||{count:0,lastEvidence:null,example:clean(record.failureCause)||(record.avoidPatterns||[]).join(' | '),domains:[]};
        cur.count+=1;
        cur.lastEvidence=id;
        cur.domains=uniq([...(cur.domains||[]),...domains]);
        state.failureSignatures[sig]=cur;
      }
    }
    seen.add(id); added+=1;
  }
  state.seenExperienceIds=[...seen].slice(-5000);
  state.updatedAt=new Date().toISOString();
  return {state,added};
}


function lastEvidenceMarker(evidence=[],prefix=''){
  const rows=(evidence||[]).map(clean).filter(value=>value.startsWith(prefix));
  return rows.length?rows.at(-1).slice(prefix.length):'';
}
function verifiedCodingStrategyFailures(evidence=[]){
  const rows=[];
  for(const value of evidence||[]){
    const marker=clean(value);
    if(!marker.startsWith('coding-strategy-negative:'))continue;
    try{
      const payload=JSON.parse(decodeURIComponent(marker.slice('coding-strategy-negative:'.length)));
      if(payload?.version!==1)continue;
      if(clean(payload?.verifiedBy)!=='IMMUTABLE_WORKER_RESULT'||payload?.infrastructureFailure===true)continue;
      const strategy=clean(payload?.strategy),failureFingerprint=clean(payload?.failureFingerprint),failureClass=upper(payload?.failureClass);
      if(!strategy||!failureFingerprint||!failureClass)continue;
      rows.push({
        variant:clean(payload?.variant)||'primary',
        strategy,failureFingerprint,failureClass,
        runEvidence:clean(payload?.runEvidence)||null
      });
    }catch{}
  }
  return rows;
}
function codingOutcomeIdentity(task={},strategy=''){
  const evidence=(task.evidence||[]).map(clean);
  // [후보 식별] CI 재시도 번호보다 실제 코드 후보 SHA를 우선한다.
  // 동일 소스를 새 Actions 실행에서 검증해도 독립 개선 횟수로 중복 계산하지 않는다.
  const candidate=evidence.filter(value=>/^candidate-sha:[a-f0-9]{40}$/i.test(value)).at(-1)
    ||evidence.filter(value=>value.startsWith('vibe2/candidate/')).at(-1)
    ||clean(task.id);
  return 'coding_'+hash([clean(task.id),clean(strategy),candidate].join('|'));
}
function strategyLifecycle(row={}){
  const applications=Math.max(0,Number(row.verifiedApplications)||0);
  const failures=Math.max(0,Number(row.verifiedFailures)||0);
  const games=Object.keys(row.games||{}).filter(Boolean).length;
  const firstPassRate=applications?Number(row.firstCandidatePasses||0)/applications:0;
  // [위험 보정] 과거 PASS가 많아도 검증된 실패가 누적되면 선호 전략 자격을 회수한다.
  // 재검증에 성공하면 기존 양성 증거를 유지한 채 자동으로 선호 자격을 복구할 수 있다.
  if(failures>=3&&failures>=applications)return'REVALIDATION_REQUIRED';
  if(applications>=5&&games>=2&&firstPassRate>=0.6)return'PREFERRED';
  if(applications>=3)return'VERIFIED';
  if(applications>=1)return'OBSERVED';
  return'CANDIDATE';
}
export function applyVerifiedCodingStrategyOutcomes(stateInput={},queueInput={}){
  const state=createMasteryState(stateInput);
  const memory=normalizeCodingStrategyMemory(state.codingStrategyMemory);
  const seen=new Set(memory.seenOutcomeIds||[]);
  const seenNegative=new Set(memory.seenNegativeOutcomeIds||[]);
  let added=0,negativeAdded=0;
  for(const task of queueInput?.tasks||[]){
    const evidence=(task?.evidence||[]).map(clean).filter(Boolean);
    const gameId=clean(task.gameId)||'unknown';
    const target=lower(task.target)||'unknown';
    const taskContextMode=clean(lastEvidenceMarker(evidence,'coding-context-mode:'));
    for(const failure of verifiedCodingStrategyFailures(evidence)){
      const legacyNegativeId='coding_negative_'+hash([clean(task.id),failure.variant,failure.strategy,failure.failureFingerprint,failure.failureClass,failure.runEvidence||''].join('|'));
      // [실패 학습 중복 방지] 같은 코드 후보의 동일 결함은 재시도마다 실패 횟수를 올리지 않는다.
      // 다른 소스 SHA 또는 다른 실패 클래스는 독립적인 실패 증거로 보존한다.
      const hasExactCandidate=evidence.some(value=>/^candidate-sha:[a-f0-9]{40}$/i.test(value));
      const negativeId=hasExactCandidate?'coding_negative_'+hash([codingOutcomeIdentity(task,'NEGATIVE'),
        failure.variant,failure.strategy,failure.failureFingerprint,failure.failureClass].join('|')):legacyNegativeId;
      if(seenNegative.has(negativeId)||seenNegative.has(legacyNegativeId))continue;
      const row=memory.strategies[failure.strategy]||{verifiedApplications:0,firstCandidatePasses:0,totalGenerationAttempts:0,verifiedFailures:0,games:{},targets:{},contextModes:{},failureFingerprints:{},state:'CANDIDATE',lastEvidence:null,lastFailureEvidence:null,lastUpdatedAt:null};
      row.verifiedFailures=Math.max(0,Number(row.verifiedFailures)||0)+1;
      row.contextModes=row.contextModes||{};
      if(taskContextMode){
        const modeRow=row.contextModes[taskContextMode]||{verifiedApplications:0,verifiedFailures:0,firstCandidatePasses:0,totalGenerationAttempts:0,totalContextBytes:0,lastEvidence:null,lastFailureEvidence:null,lastUpdatedAt:null};
        modeRow.verifiedFailures=Math.max(0,Number(modeRow.verifiedFailures)||0)+1;
        modeRow.lastFailureEvidence=negativeId;
        modeRow.lastUpdatedAt=new Date().toISOString();
        row.contextModes[taskContextMode]=modeRow;
      }
      row.failureFingerprints=row.failureFingerprints||{};
      const contextual=row.failureFingerprints[failure.failureFingerprint]||{verifiedApplications:0,firstCandidatePasses:0,totalGenerationAttempts:0,verifiedFailures:0,games:{},targets:{},failureGames:{},failureTargets:{},failureClasses:{},lastEvidence:null,lastFailureEvidence:null,lastUpdatedAt:null};
      contextual.verifiedFailures=Math.max(0,Number(contextual.verifiedFailures)||0)+1;
      contextual.failureGames=contextual.failureGames||{};
      contextual.failureTargets=contextual.failureTargets||{};
      contextual.failureClasses=contextual.failureClasses||{};
      contextual.failureGames[gameId]=(contextual.failureGames[gameId]||0)+1;
      contextual.failureTargets[target]=(contextual.failureTargets[target]||0)+1;
      contextual.failureClasses[failure.failureClass]=(contextual.failureClasses[failure.failureClass]||0)+1;
      contextual.lastFailureEvidence=negativeId;
      contextual.lastUpdatedAt=new Date().toISOString();
      row.failureFingerprints[failure.failureFingerprint]=contextual;
      row.lastFailureEvidence=negativeId;
      row.lastUpdatedAt=new Date().toISOString();
      row.state=strategyLifecycle(row);
      memory.strategies[failure.strategy]=row;
      seenNegative.add(negativeId);
      negativeAdded+=1;
    }
    // [실제 개선 학습] 재검증 실패가 함께 기록된 후보는 성공 전략으로 축적하지 않는다.
    if(codingVerificationOutcome(task)!=='PASS')continue;
    const strategy=lastEvidenceMarker(evidence,'coding-strategy:');
    if(!strategy)continue;
    const id=codingOutcomeIdentity(task,strategy);
    if(seen.has(id))continue;
    const firstAttempt=lastEvidenceMarker(evidence,'coding-candidate-first-attempt:')==='YES';
    const attempts=Math.max(1,Number(lastEvidenceMarker(evidence,'coding-generation-attempts:'))||1);
    // [복구 경험 귀속] 정식 오류 식별자가 있으면 기존 지문 형식으로 동일 원인을 연결한다.
    // 오래된 로그와 현재 원인이 충돌하면 전체 성공만 집계하고 특정 오류의 해결 경험으로는 승격하지 않는다.
    const recordedFingerprint=clean(lastEvidenceMarker(evidence,'coding-failure-fingerprint:'));
    const currentCodes=explicitFailureCodes([task.failureSignature],{allowBare:true});
    const currentFingerprint=currentCodes.length&&target!=='unknown'
      ?[target,...currentCodes].join('|'):'';
    const failureFingerprint=currentFingerprint
      ?(!recordedFingerprint||recordedFingerprint===currentFingerprint?currentFingerprint:'')
      :recordedFingerprint;
    const contextMode=clean(lastEvidenceMarker(evidence,'coding-context-mode:'))||'UNKNOWN';
    const contextBytes=Math.max(0,Number(lastEvidenceMarker(evidence,'coding-context-bytes:'))||0);
    const row=memory.strategies[strategy]||{verifiedApplications:0,firstCandidatePasses:0,totalGenerationAttempts:0,verifiedFailures:0,games:{},targets:{},contextModes:{},failureFingerprints:{},state:'CANDIDATE',lastEvidence:null,lastFailureEvidence:null,lastUpdatedAt:null};
    row.verifiedApplications+=1;
    if(firstAttempt)row.firstCandidatePasses+=1;
    row.totalGenerationAttempts+=attempts;
    row.games[gameId]=(row.games[gameId]||0)+1;
    row.targets[target]=(row.targets[target]||0)+1;
    row.contextModes=row.contextModes||{};
    const modeRow=row.contextModes[contextMode]||{verifiedApplications:0,verifiedFailures:0,firstCandidatePasses:0,totalGenerationAttempts:0,totalContextBytes:0,lastEvidence:null,lastFailureEvidence:null,lastUpdatedAt:null};
    modeRow.verifiedApplications+=1;
    if(firstAttempt)modeRow.firstCandidatePasses+=1;
    modeRow.totalGenerationAttempts+=attempts;
    modeRow.totalContextBytes+=contextBytes;
    modeRow.lastEvidence=id;
    modeRow.lastUpdatedAt=new Date().toISOString();
    row.contextModes[contextMode]=modeRow;
    row.failureFingerprints=row.failureFingerprints||{};
    if(failureFingerprint){
      const contextual=row.failureFingerprints[failureFingerprint]||{verifiedApplications:0,firstCandidatePasses:0,totalGenerationAttempts:0,verifiedFailures:0,games:{},targets:{},failureGames:{},failureTargets:{},failureClasses:{},lastEvidence:null,lastFailureEvidence:null,lastUpdatedAt:null};
      contextual.verifiedApplications+=1;
      if(firstAttempt)contextual.firstCandidatePasses+=1;
      contextual.totalGenerationAttempts+=attempts;
      contextual.games[gameId]=(contextual.games[gameId]||0)+1;
      contextual.targets[target]=(contextual.targets[target]||0)+1;
      contextual.lastEvidence=id;
      contextual.lastUpdatedAt=new Date().toISOString();
      row.failureFingerprints[failureFingerprint]=contextual;
    }
    row.state=strategyLifecycle(row);
    row.lastEvidence=id;
    row.lastUpdatedAt=new Date().toISOString();
    memory.strategies[strategy]=row;
    seen.add(id);
    added+=1;
  }
  memory.seenOutcomeIds=[...seen].slice(-5000);
  memory.seenNegativeOutcomeIds=[...seenNegative].slice(-5000);
  state.codingStrategyMemory=memory;
  state.updatedAt=new Date().toISOString();
  return{state,added,negativeAdded};
}

function decodeEvidenceArray(evidence=[],prefix=''){
  const marker=(evidence||[]).map(clean).filter(value=>value.startsWith(prefix)).at(-1);
  if(!marker)return[];
  try{const parsed=JSON.parse(decodeURIComponent(marker.slice(prefix.length)));return Array.isArray(parsed)?uniq(parsed):[];}catch{return[];}
}
function codingVerificationOutcome(task={}){
  const evidence=(task.evidence||[]).map(clean).filter(Boolean);
  const pass=evidence.includes('role-result:regression:PASS')&&evidence.includes('role-result:review:PASS')&&evidence.includes('candidate-identity:PASS');
  const regressionFail=evidence.some(value=>value==='failure-cause:fan-in-regression-failed'||value.startsWith('failure-cause:fan-in-regression-failed:'));
  // [실패 우선] 소스 후보의 오래된 PASS와 최신 fan-in 실패가 함께 있어도 긍정 학습 금지.
  if(regressionFail)return'REGRESSION_FAIL';
  if(!pass)return null;
  // [공통 학습 판정] 코드 전략·지식 귀속·위험 분석 전부 네이티브 실행 증거 없이는
  // 성공 후보로 등록할 수 없다. 실패 결과는 이 검증과 무관하게 계속 학습한다.
  const nativeDomains=nativeDomainsForEngine(task?.target||task?.engine);
  if(nativeDomains){
    const target=lower(task?.target||task?.engine),domains=inferDomains(clean(task.goal),target);
    const assetDomain=domains.includes('ASSET_PRODUCTION')?'ASSET_PRODUCTION'
      :domains.includes('ASSET_ADAPTATION')?'ASSET_ADAPTATION':null;
    const requiredDomain=assetDomain||[...nativeDomains][0];
    if(!nativePositiveMasteryAllowed({
      engine:target,evidence,
      cloudRuntimeVerified:task?.cloudRuntimeVerified===true,
      cloudAssetRuntimeBindingPassed:task?.cloudAssetRuntimeBindingPassed===true,
      engineQaVerified:task?.engineQaVerified===true,
      nativeRuntimeVerified:task?.nativeRuntimeVerified===true,
      runtimeVerified:task?.runtimeVerified===true
    },requiredDomain))return null;
  }
  return'PASS';
}
function hotspotRisk(row={}){
  const failures=Math.max(0,Number(row.verifiedRegressionFailures)||0),passes=Math.max(0,Number(row.verifiedPasses)||0);
  // 성공 기록이 많더라도 최근 검증된 회귀 실패 자체는 복구 검토 대상에서 제외하지 않는다.
  const score=Math.max(0,failures*3-passes);
  // 최신 검증 성공이 있으면 과거 실패 누적만으로 미복구 상태라고 단정하지 않는다.
  const level=row.lastVerifiedOutcome==='PASS'?(failures>=2&&score>=2?'MEDIUM':'LOW')
    :row.lastVerifiedOutcome==='REGRESSION_FAIL'?(failures>=3?'HIGH':'MEDIUM')
    :failures>=3&&score>=6?'HIGH':failures>=1?'MEDIUM':'LOW';
  return{score,level};
}
export function applyVerifiedCodingCalibration(stateInput={},queueInput={}){
  const state=createMasteryState(stateInput);
  const calibration=normalizeCodingCalibration(state.codingCalibration);
  const hotspots=normalizeRegressionHotspots(state.regressionHotspots);
  const seen=new Set(calibration.seenOutcomeIds||[]),hotspotSeen=new Set(hotspots.seenEventIds||[]);
  let added=0,hotspotEventsAdded=0;
  for(const task of queueInput?.tasks||[]){
    const evidence=(task?.evidence||[]).map(clean).filter(Boolean);
    const outcome=codingVerificationOutcome(task);
    if(!outcome)continue;
    const confidence=upper(lastEvidenceMarker(evidence,'coding-responsibility-confidence:'))||'LOW';
    const gameId=clean(task.gameId)||'unknown',target=lower(task.target)||'unknown';
    const run=evidence.filter(value=>value.startsWith('actions-run:')).at(-1)||evidence.filter(value=>value.startsWith('vibe2/candidate/')).at(-1)||clean(task.id);
    const legacyEventId='coding_cal_'+hash([clean(task.id),run,outcome,confidence].join('|'));
    const candidateIdentity=codingOutcomeIdentity(task,'CALIBRATION');
    const hasExactCandidate=evidence.some(value=>/^candidate-sha:[a-f0-9]{40}$/i.test(value));
    const eventId=hasExactCandidate?'coding_cal_'+hash([candidateIdentity,outcome,confidence].join('|')):legacyEventId;
    if(!seen.has(eventId)&&!seen.has(legacyEventId)){
      const contextKeys=['target:'+target,'game:'+gameId];
      for(const key of contextKeys){
        const row=calibration.contexts[key]||{verifiedSamples:0,highConfidenceSamples:0,highConfidenceFailures:0,firstCandidatePasses:0,semanticHardGatePasses:0,lastEvidence:null,lastUpdatedAt:null};
        row.verifiedSamples+=1;
        if(confidence==='HIGH'){row.highConfidenceSamples+=1;if(outcome!=='PASS')row.highConfidenceFailures+=1;}
        if(outcome==='PASS'&&lastEvidenceMarker(evidence,'coding-candidate-first-attempt:')==='YES')row.firstCandidatePasses+=1;
        if(outcome==='PASS'&&lastEvidenceMarker(evidence,'coding-semantic-diff-mode:')==='HARD_ENFORCE'&&lastEvidenceMarker(evidence,'coding-semantic-diff-pass:')==='YES')row.semanticHardGatePasses+=1;
        row.lastEvidence=eventId;row.lastUpdatedAt=new Date().toISOString();calibration.contexts[key]=row;
      }
      seen.add(eventId);added+=1;
    }
    // 동일 책임 대상의 순서 차이는 별도 회귀 이벤트로 계산하지 않는다.
    const primaryTargets=uniq(decodeEvidenceArray(evidence,'coding-primary-targets:')).sort();
    const primarySystems=uniq(decodeEvidenceArray(evidence,'coding-primary-systems:')).sort();
    const legacyHotspotEventId='coding_hotspot_'+hash([clean(task.id),run,outcome,primaryTargets.join(','),primarySystems.join(',')].join('|'));
    const hotspotEventId=hasExactCandidate?'coding_hotspot_'+hash([candidateIdentity,outcome,primaryTargets.join(','),primarySystems.join(',')].join('|')):legacyHotspotEventId;
    if(!hotspotSeen.has(hotspotEventId)&&!hotspotSeen.has(legacyHotspotEventId)){
      const refs=[...primaryTargets.map(name=>({kind:'SYMBOL',name})),...primarySystems.map(name=>({kind:'SYSTEM',name}))];
      for(const ref of refs){
        const key=[gameId,ref.kind,clean(ref.name)].join('|');
        const row=hotspots.entries[key]||{gameId,target,kind:ref.kind,name:clean(ref.name),verifiedRegressionFailures:0,verifiedPasses:0,lastFailureEvidence:null,lastPassEvidence:null,lastVerifiedOutcome:null,lastUpdatedAt:null};
        if(outcome==='REGRESSION_FAIL'){row.verifiedRegressionFailures+=1;row.lastFailureEvidence=hotspotEventId;}
        else if(outcome==='PASS'){row.verifiedPasses+=1;row.lastPassEvidence=hotspotEventId;}
        else continue;
        row.lastVerifiedOutcome=outcome;
        row.lastUpdatedAt=new Date().toISOString();hotspots.entries[key]=row;
      }
      hotspotSeen.add(hotspotEventId);hotspotEventsAdded+=1;
    }
  }
  calibration.seenOutcomeIds=[...seen].slice(-5000);
  hotspots.seenEventIds=[...hotspotSeen].slice(-5000);
  state.codingCalibration=calibration;state.regressionHotspots=hotspots;state.updatedAt=new Date().toISOString();
  return{state,added,hotspotEventsAdded};
}
export function responsibilityCalibrationForTask({task={},stateInput={}}={}){
  const state=createMasteryState(stateInput),gameId=clean(task.gameId)||'unknown',target=lower(task.target)||'unknown';
  const gameRow=state.codingCalibration?.contexts?.['game:'+gameId]||null,targetRow=state.codingCalibration?.contexts?.['target:'+target]||null;
  const chosen=gameRow?.highConfidenceSamples>=3?gameRow:targetRow?.highConfidenceSamples>=3?targetRow:gameRow||targetRow;
  const samples=Number(chosen?.highConfidenceSamples||0),failures=Number(chosen?.highConfidenceFailures||0);
  const failureRatePct=samples?Number(((failures/samples)*100).toFixed(1)):0;
  const recommendation=samples>=3&&failureRatePct>=34?'DOWNGRADE_HIGH_TO_MEDIUM':'KEEP_RAW_CONFIDENCE';
  return{recommendation,highConfidenceSamples:samples,highConfidenceFailures:failures,highConfidenceFailureRatePct:failureRatePct,extraReadOnlyExploration:recommendation==='DOWNGRADE_HIGH_TO_MEDIUM',writableScopeExpansionAllowed:false,authorityExpanded:false};
}
export function regressionHotspotRiskForTask({task={},stateInput={}}={}){
  const state=createMasteryState(stateInput),gameId=clean(task.gameId)||'unknown';
  // 다른 엔진에서 발생한 회귀 오류를 현재 작업의 위험으로 오인하지 않는다.
  const target=lower(task.target);
  const entries=Object.values(state.regressionHotspots?.entries||{}).filter(row=>clean(row.gameId)===gameId&&(!target||!lower(row.target)||lower(row.target)===target)).map(row=>({...row,risk:hotspotRisk(row)}));
  // 작업의 실제 책임 파일과 겹치는 회귀 위험을 먼저 보여주되, 다른 위험도 삭제하지 않는다.
  // 담당 파일 입력이 배열이 아니어도 위험 분석이 중단되지 않도록 정규화한다.
  const responsible=new Set((Array.isArray(task.responsibleFiles)?task.responsibleFiles:[]).map(value=>lower(value).replace(/\\/g,'/')).filter(Boolean));
  // [사전 예방] 명시된 책임 심볼·시스템과 동일 게임/플랫폼의 검증된 회귀만 예측에 사용한다.
  const evidence=Array.isArray(task.evidence)?task.evidence.map(clean):[];
  const symbols=new Set(decodeEvidenceArray(evidence,'coding-primary-targets:').map(value=>lower(value)).filter(Boolean));
  const systems=new Set(decodeEvidenceArray(evidence,'coding-primary-systems:').map(value=>upper(value)).filter(Boolean));
  const directMatches=entries.filter(row=>{
    if(!gameId||gameId==='unknown'||!target||lower(row.target)!==target||!clean(row.lastFailureEvidence)||
      row.risk.level==='LOW'||!row.verifiedRegressionFailures)return false;
    const name=lower(row.name).replace(/\\/g,'/');
    return responsible.has(name)||(row.kind==='SYMBOL'&&symbols.has(lower(row.name)))||
      (row.kind==='SYSTEM'&&systems.has(upper(row.name)));
  });
  const predictedRiskLevel=directMatches.some(row=>row.risk.level==='HIGH')?'HIGH':
    directMatches.length?'MEDIUM':'UNKNOWN';
  entries.sort((a,b)=>{
    const aMatch=responsible.has(lower(a.name).replace(/\\/g,'/'))?1:0;
    const bMatch=responsible.has(lower(b.name).replace(/\\/g,'/'))?1:0;
    // 높은 회귀 위험은 담당 파일 우선순위 때문에 화면 밖으로 밀려나지 않아야 한다.
    const priority={HIGH:2,MEDIUM:1,LOW:0};
    return priority[b.risk.level]-priority[a.risk.level]||bMatch-aMatch||b.risk.score-a.risk.score||Number(b.verifiedRegressionFailures||0)-Number(a.verifiedRegressionFailures||0);
  });
  // 실제 위험이 없는 항목이 상위 8개를 차지해 복구 지침을 흐리지 않도록 한다.
  const top=entries.filter(row=>row.risk.level!=='LOW').slice(0,8);
  const riskLevel=entries.some(row=>row.risk.level==='HIGH')?'HIGH':entries.some(row=>row.risk.level==='MEDIUM')?'MEDIUM':'LOW';
  return{riskLevel,entries:top,predictedRiskLevel,
    predictedRiskEvidence:directMatches.map(row=>({kind:row.kind,name:row.name,level:row.risk.level,evidenceId:row.lastFailureEvidence})).slice(0,8),
    predictionIsAdvisory:true,requiresFocusedDependentQa:riskLevel!=='LOW',preferVerifiedStrategy:riskLevel!=='LOW',increaseCandidateDiversity:riskLevel==='HIGH',writableScopeExpansionAllowed:false,authorityExpanded:false};
}
export function codingRiskGuidance({calibration={},hotspot={}}={}){
  const rows=[];
  if(clean(calibration?.recommendation)==='DOWNGRADE_HIGH_TO_MEDIUM')rows.push('[RESPONSIBILITY CONFIDENCE CALIBRATION] Prior verified HIGH-confidence work regressed often enough that raw HIGH must be treated as MEDIUM; perform extra read-only exploration before writing.');
  if(clean(hotspot?.riskLevel)&&clean(hotspot.riskLevel)!=='LOW'){
    rows.push('[REGRESSION HOTSPOT MEMORY] risk='+clean(hotspot.riskLevel));
    for(const row of hotspot.entries||[]){
      rows.push(row.kind+':'+row.name+' failures='+Number(row.verifiedRegressionFailures||0)+' passes='+Number(row.verifiedPasses||0)+' latestVerifiedOutcome='+(row.lastVerifiedOutcome||'UNKNOWN'));
      if(row.risk?.level==='HIGH')rows.push('Recovery guidance for '+row.kind+':'+row.name+': '+(row.lastVerifiedOutcome==='PASS'?'A verified pass followed the recorded failure; retain historical risk and run focused dependent QA before promotion.':'Inspect verified regression evidence '+(clean(row.lastFailureEvidence)||'(evidence unavailable)')+', compare known-good implementation, and run focused dependent QA before retrying. Do not repeat an unverified fix.')+' '+(row.lastPassEvidence?'Verified pass evidence: '+clean(row.lastPassEvidence)+'.':'No verified recovery pass recorded.'));
      else if(row.risk?.level==='MEDIUM')rows.push('Recovery guidance for '+row.kind+':'+row.name+': '+(row.lastVerifiedOutcome==='PASS'?'A later verified pass exists; recheck affected dependencies before lowering historical risk.':'Inspect the unresolved regression evidence and verify the suspected change before promotion.'));
    }
    rows.push('Hotspot memory requires focused dependent QA and a proven strategy when available. It MUST NOT expand writable scope or bypass QA.');
  }
  return rows.join('\n');
}

function architectureDriftEvidence(evidence=[]){
  const status=upper(lastEvidenceMarker(evidence,'architecture-drift-status:'));
  if(status!=='ANALYZED')return null;
  const riskLevel=upper(lastEvidenceMarker(evidence,'architecture-drift-risk:'))||'LOW';
  const signals=clean(lastEvidenceMarker(evidence,'architecture-drift-signals:')).split(',').map(clean).filter(value=>value&&value!=='NONE');
  const score=Math.max(0,Number(lastEvidenceMarker(evidence,'architecture-drift-score:'))||0);
  return{riskLevel,signals:uniq(signals),score};
}
export function applyVerifiedArchitectureDriftOutcomes(stateInput={},queueInput={}){
  const state=createMasteryState(stateInput);
  const memory=normalizeArchitectureDriftMemory(state.architectureDriftMemory);
  const seen=new Set(memory.seenEventIds||[]);
  let added=0;
  for(const task of queueInput?.tasks||[]){
    const evidence=(task?.evidence||[]).map(clean).filter(Boolean);
    const drift=architectureDriftEvidence(evidence);
    const outcome=codingVerificationOutcome(task);
    if(!drift||!outcome||!drift.signals.length)continue;
    const gameId=clean(task.gameId)||'unknown';
    const run=evidence.filter(value=>value.startsWith('actions-run:')).at(-1)||evidence.filter(value=>value.startsWith('vibe2/candidate/')).at(-1)||clean(task.id);
    const legacyEventId='architecture_drift_'+hash([clean(task.id),run,outcome,drift.riskLevel,drift.signals.join(',')].join('|'));
    const eventId=evidence.some(value=>/^candidate-sha:[a-f0-9]{40}$/i.test(value))
      ?'architecture_drift_'+hash([codingOutcomeIdentity(task,'ARCHITECTURE'),outcome,drift.riskLevel,drift.signals.join(',')].join('|')):legacyEventId;
    if(seen.has(eventId)||seen.has(legacyEventId))continue;
    for(const signal of drift.signals){
      const row=memory.signals[signal]||{observations:0,verifiedRegressionFailures:0,verifiedPasses:0,games:{},failureGames:{},passGames:{},state:'CANDIDATE',lastEvidence:null,lastUpdatedAt:null};
      row.observations+=1;
      row.games[gameId]=(row.games[gameId]||0)+1;
      if(outcome==='REGRESSION_FAIL'){row.verifiedRegressionFailures+=1;row.failureGames[gameId]=(row.failureGames[gameId]||0)+1;}
      else{row.verifiedPasses+=1;row.passGames[gameId]=(row.passGames[gameId]||0)+1;}
      const failureGameCount=Object.keys(row.failureGames||{}).filter(Boolean).length;
      row.state=row.verifiedRegressionFailures>=2&&failureGameCount>=2?'VERIFIED_RISK':row.observations>=2?'OBSERVED':'CANDIDATE';
      row.lastEvidence=eventId;row.lastUpdatedAt=new Date().toISOString();
      memory.signals[signal]=row;
    }
    seen.add(eventId);added+=1;
  }
  memory.seenEventIds=[...seen].slice(-5000);
  state.architectureDriftMemory=memory;state.updatedAt=new Date().toISOString();
  return{state,added};
}
export function architectureDriftRiskForTask({task={},stateInput={}}={}){
  const state=createMasteryState(stateInput),gameId=clean(task.gameId)||'unknown';
  const rows=Object.entries(state.architectureDriftMemory?.signals||{}).map(([signal,row])=>({
    signal,state:clean(row.state)||'CANDIDATE',verifiedRegressionFailures:Number(row.verifiedRegressionFailures||0),verifiedPasses:Number(row.verifiedPasses||0),
    sameGameFailures:Number(row.failureGames?.[gameId]||0),sameGamePasses:Number(row.passGames?.[gameId]||0),
    failureGameCount:Object.keys(row.failureGames||{}).filter(Boolean).length
  })).filter(row=>row.state==='VERIFIED_RISK'||row.sameGameFailures>0);
  rows.sort((a,b)=>Number(b.state==='VERIFIED_RISK')-Number(a.state==='VERIFIED_RISK')||b.sameGameFailures-a.sameGameFailures||b.verifiedRegressionFailures-a.verifiedRegressionFailures);
  const top=rows.slice(0,8);
  const riskLevel=top.some(row=>row.state==='VERIFIED_RISK'&&row.sameGameFailures>0)?'HIGH':top.length?'MEDIUM':'LOW';
  return{riskLevel,signals:top,observeOnly:true,hardReject:false,focusedReviewRequired:riskLevel!=='LOW',writableScopeExpansionAllowed:false,authorityExpanded:false};
}
export function architectureDriftGuidance(risk={}){
  if(!risk||clean(risk.riskLevel)==='LOW')return'';
  const lines=['[VERIFIED ARCHITECTURE DRIFT MEMORY - observe-first]','risk='+clean(risk.riskLevel)];
  for(const row of risk.signals||[])lines.push(row.signal+' state='+row.state+' verifiedRegressionFailures='+row.verifiedRegressionFailures+' sameGameFailures='+row.sameGameFailures);
  lines.push('Avoid repeating correlated drift when choosing the patch shape. Run focused review for affected responsibilities. This memory is observe-first and MUST NOT expand scope or bypass canonical QA.');
  return lines.join('\n');
}
export function buildCodingConstitution(stateInput={}){
  const state=createMasteryState(stateInput);
  const rules=[];
  for(const [strategy,row] of Object.entries(state.codingStrategyMemory?.strategies||{})){
    const globalApplications=Number(row.verifiedApplications||0),globalGames=Object.keys(row.games||{}).filter(Boolean).length;
    const globalFirstPassRate=globalApplications?Number(row.firstCandidatePasses||0)/globalApplications:0;
    if(clean(row.state)!=='PREFERRED'||globalApplications<5||globalGames<2||globalFirstPassRate<0.6)continue;
    for(const [fingerprint,context] of Object.entries(row.failureFingerprints||{})){
      const apps=Number(context.verifiedApplications||0),failures=Number(context.verifiedFailures||0),games=Object.keys(context.games||{}).filter(Boolean).length;
      const total=apps+failures,failureRate=total?failures/total:0;
      if(apps<3||games<2||failureRate>0.25)continue;
      rules.push({
        id:'constitution_'+hash([strategy,fingerprint].join('|')),
        failureFingerprint:fingerprint,
        strategy,
        state:'PREFERRED',
        globalVerifiedApplications:globalApplications,
        contextualVerifiedApplications:apps,
        globalGameCount:globalGames,
        contextualGameCount:games,
        firstCandidatePassRatePct:Number((globalFirstPassRate*100).toFixed(1)),
        contextualFailureRatePct:Number((failureRate*100).toFixed(1)),
        advisoryOnly:true,
        authorityExpanded:false
      });
    }
  }
  rules.sort((a,b)=>b.contextualVerifiedApplications-a.contextualVerifiedApplications||b.globalVerifiedApplications-a.globalVerifiedApplications||a.id.localeCompare(b.id));
  return{version:1,rules,lastBuiltAt:new Date().toISOString(),advisoryOnly:true,authorityExpanded:false};
}
export function codingConstitutionRuleForTask({task={},stateInput={}}={}){
  const state=createMasteryState(stateInput);
  const fingerprint=failureFingerprintForTask(task);
  const constitution=state.codingConstitution?.rules?.length?normalizeCodingConstitution(state.codingConstitution):buildCodingConstitution(state);
  const rows=(constitution.rules||[]).filter(row=>row.failureFingerprint===fingerprint&&row.state==='PREFERRED');
  rows.sort((a,b)=>b.contextualVerifiedApplications-a.contextualVerifiedApplications||b.globalVerifiedApplications-a.globalVerifiedApplications);
  const rule=rows[0]||null;
  return rule?{...rule,matched:true,writableScopeExpansionAllowed:false,qaBypassAllowed:false,authorityExpanded:false}:{matched:false,failureFingerprint:fingerprint,advisoryOnly:true,writableScopeExpansionAllowed:false,qaBypassAllowed:false,authorityExpanded:false};
}
export function codingConstitutionGuidance(rule={}){
  if(rule?.matched!==true)return'';
  return[
    '[CODING CONSTITUTION - verified contextual advisory rule]',
    'failureFingerprint='+clean(rule.failureFingerprint),
    'preferredStrategy='+clean(rule.strategy),
    'contextualVerifiedApplications='+Number(rule.contextualVerifiedApplications||0),
    'contextualGameCount='+Number(rule.contextualGameCount||0),
    'contextualFailureRatePct='+Number(rule.contextualFailureRatePct||0),
    'Use this rule to order the coding method only. It MUST NOT expand writable scope, weaken QA, change protected gameplay/save semantics, or override owner/central policy.'
  ].join('\n');
}

function preferredContextModeForStrategy(row={}){
  const modes=Object.entries(row.contextModes||{}).map(([mode,stats])=>{
    const verifiedApplications=Math.max(0,Number(stats.verifiedApplications)||0);
    const verifiedFailures=Math.max(0,Number(stats.verifiedFailures)||0);
    const totalOutcomes=verifiedApplications+verifiedFailures;
    const firstCandidatePassRatePct=verifiedApplications?Number(((Number(stats.firstCandidatePasses||0)/verifiedApplications)*100).toFixed(1)):0;
    const failureRatePct=totalOutcomes?Number(((verifiedFailures/totalOutcomes)*100).toFixed(1)):0;
    const averageGenerationAttempts=verifiedApplications?Number((Number(stats.totalGenerationAttempts||0)/verifiedApplications).toFixed(2)):0;
    const averageContextBytes=verifiedApplications?Math.round(Number(stats.totalContextBytes||0)/verifiedApplications):0;
    return{mode,verifiedApplications,verifiedFailures,totalOutcomes,firstCandidatePassRatePct,failureRatePct,averageGenerationAttempts,averageContextBytes};
  }).filter(item=>item.verifiedApplications>=3);
  modes.sort((a,b)=>a.failureRatePct-b.failureRatePct||b.firstCandidatePassRatePct-a.firstCandidatePassRatePct||a.averageGenerationAttempts-b.averageGenerationAttempts||a.averageContextBytes-b.averageContextBytes||a.mode.localeCompare(b.mode));
  return modes[0]||null;
}

export function preferredCodingStrategyForTask({task={},stateInput={}}={}){
  const state=createMasteryState(stateInput);
  const rows=Object.entries(state.codingStrategyMemory?.strategies||{}).map(([strategy,row])=>({strategy,...row}));
  const gameId=clean(task.gameId),target=lower(task.target),failureFingerprint=failureFingerprintForTask(task);
  const eligibleGlobal=rows.filter(row=>row.state==='PREFERRED');
  // [반례 기억] 동일 오류 지문에서 실패가 2회 이상이고 성공을 상쇄하면 해당 전략은 우선 추천하지 않는다.
  // 기존 후보 순서와 쓰기 권한은 건드리지 않고 검증된 같은 오류의 증거만 참고한다.
  const quarantinedStrategies=eligibleGlobal.filter(row=>{
    const context=failureFingerprint?row.failureFingerprints?.[failureFingerprint]:null;
    const successes=Math.max(0,Number(context?.verifiedApplications)||0);
    const failures=Math.max(0,Number(context?.verifiedFailures)||0);
    return failures>=2&&failures>=successes;
  }).map(row=>row.strategy).sort();
  const eligible=eligibleGlobal.filter(row=>!quarantinedStrategies.includes(row.strategy));
  if(!eligible.length)return{strategy:null,state:quarantinedStrategies.length?'CONTEXT_RISK_REVALIDATION_REQUIRED':'NO_PREFERRED_STRATEGY',
    evidenceApplications:0,failureFingerprint,selectionReason:quarantinedStrategies.length?'VERIFIED_CONTEXT_FAILURES':'NO_PREFERRED_STRATEGY',
    quarantinedStrategies,advisoryOnly:true,authorityExpanded:false};
  const contextualScore=row=>{
    const context=failureFingerprint?row.failureFingerprints?.[failureFingerprint]:null;
    const sameGameSameFailure=Number(context?.games?.[gameId]||0);
    const sameFailure=Number(context?.verifiedApplications||0);
    const sameGameSameFailureFailures=Number(context?.failureGames?.[gameId]||0);
    const sameFailureFailures=Number(context?.verifiedFailures||0);
    const sameGame=Number(row.games?.[gameId]||0);
    const sameTarget=Number(row.targets?.[target]||0);
    const preferredContext=preferredContextModeForStrategy(row);
    const contextEfficiencyBonus=preferredContext?Math.round((100-preferredContext.failureRatePct)*0.25+preferredContext.firstCandidatePassRatePct*0.15-Math.min(12,preferredContext.averageGenerationAttempts*2)-Math.min(12,preferredContext.averageContextBytes/6000)):0;
    return sameGameSameFailure*1000+sameFailure*200+sameGame*20+sameTarget*5+Number(row.firstCandidatePasses||0)*2+Number(row.verifiedApplications||0)+contextEfficiencyBonus-sameGameSameFailureFailures*800-sameFailureFailures*120-Math.min(50,Number(row.verifiedFailures||0)*2);
  };
  eligible.sort((a,b)=>contextualScore(b)-contextualScore(a)||String(a.strategy).localeCompare(String(b.strategy)));
  const winner=eligible[0];
  const preferredContextMode=preferredContextModeForStrategy(winner);
  const context=failureFingerprint?winner.failureFingerprints?.[failureFingerprint]:null;
  const sameGameSameFailureApplications=Number(context?.games?.[gameId]||0);
  const sameFailureApplications=Number(context?.verifiedApplications||0);
  const selectionReason=sameGameSameFailureApplications>0?'SAME_GAME_SAME_FAILURE_VERIFIED'
    :sameFailureApplications>0?'SAME_FAILURE_VERIFIED'
    :Number(winner.games?.[gameId]||0)>0?'SAME_GAME_VERIFIED'
    :Number(winner.targets?.[target]||0)>0?'SAME_TARGET_VERIFIED'
    :'GLOBAL_PREFERRED';
  return{
    strategy:winner.strategy,state:winner.state,evidenceApplications:Number(winner.verifiedApplications||0),
    firstCandidatePassRatePct:winner.verifiedApplications?Number(((winner.firstCandidatePasses/winner.verifiedApplications)*100).toFixed(1)):0,
    failureFingerprint,
    sameFailureApplications,
    sameGameSameFailureApplications,
    sameFailureVerifiedFailures:Number(context?.verifiedFailures||0),
    sameGameSameFailureVerifiedFailures:Number(context?.failureGames?.[gameId]||0),
    contextualFirstCandidatePassRatePct:context?.verifiedApplications?Number(((context.firstCandidatePasses/context.verifiedApplications)*100).toFixed(1)):0,
    sameGameApplications:Number(winner.games?.[gameId]||0),sameTargetApplications:Number(winner.targets?.[target]||0),
    selectionReason,
    quarantinedStrategies,
    contextualScore:contextualScore(winner),
    preferredContextMode:preferredContextMode?.mode||null,
    preferredContextModeSamples:Number(preferredContextMode?.verifiedApplications||0),
    preferredContextModeVerifiedFailures:Number(preferredContextMode?.verifiedFailures||0),
    preferredContextModeFirstCandidatePassRatePct:Number(preferredContextMode?.firstCandidatePassRatePct||0),
    preferredContextModeAverageGenerationAttempts:Number(preferredContextMode?.averageGenerationAttempts||0),
    preferredContextModeAverageContextBytes:Number(preferredContextMode?.averageContextBytes||0),
    advisoryOnly:true,authorityExpanded:false
  };
}
export function codingStrategyGuidance(preference={}){
  if(!clean(preference?.strategy))return Array.isArray(preference.quarantinedStrategies)&&preference.quarantinedStrategies.length
    ?'[VERIFIED CODING STRATEGY CONTEXT RISK - advisory only] failedStrategies='+preference.quarantinedStrategies.join(',')+'; perform read-only investigation and revalidation before reuse; no scope or QA changes.'
    :'';
  return[
    '[VERIFIED CODING STRATEGY PREFERENCE - advisory inside reserved scope]',
    'strategy='+clean(preference.strategy),
    'verifiedApplications='+Number(preference.evidenceApplications||0),
    'firstCandidatePassRatePct='+Number(preference.firstCandidatePassRatePct||0),
    'sameGameApplications='+Number(preference.sameGameApplications||0),
    'failureFingerprint='+(clean(preference.failureFingerprint)||'NONE'),
    'sameFailureApplications='+Number(preference.sameFailureApplications||0),
    'sameGameSameFailureApplications='+Number(preference.sameGameSameFailureApplications||0),
    'sameFailureVerifiedFailures='+Number(preference.sameFailureVerifiedFailures||0),
    'sameGameSameFailureVerifiedFailures='+Number(preference.sameGameSameFailureVerifiedFailures||0),
    'selectionReason='+(clean(preference.selectionReason)||'GLOBAL_PREFERRED'),
    'contextQuarantinedStrategies='+(Array.isArray(preference.quarantinedStrategies)?preference.quarantinedStrategies.join(',')||'NONE':'NONE'),
    'preferredContextMode='+(clean(preference.preferredContextMode)||'NONE'),
    'preferredContextModeSamples='+Number(preference.preferredContextModeSamples||0),
    'preferredContextModeVerifiedFailures='+Number(preference.preferredContextModeVerifiedFailures||0),
    'preferredContextModeFirstCandidatePassRatePct='+Number(preference.preferredContextModeFirstCandidatePassRatePct||0),
    'preferredContextModeAverageGenerationAttempts='+Number(preference.preferredContextModeAverageGenerationAttempts||0),
    'preferredContextModeAverageContextBytes='+Number(preference.preferredContextModeAverageContextBytes||0),
    'This preference may change patch ordering and context packing but MUST NOT expand writable scope, bypass the compiled edit contract, weaken QA, or alter protected gameplay/save semantics.'
  ].join('\n');
}

// 공식 플랫폼 문서의 응용 방법만 참고한다. 외부 코드를 복사하거나 검증된 학습으로 승격하지 않는다.
const OFFICIAL_GAME_CODING_REFERENCES=Object.freeze([
  {
    id:'roblox-luau-types',platform:'ROBLOX',always:true,
    source:'https://create.roblox.com/docs/luau',
    principle:'Use Luau type checking to discover public API and state errors earlier.',
    apply:'Review existing Luau responsibilities first, type existing interfaces, and avoid duplicate modules.',
    verify:'Run existing Luau static checks, game-specific mobile and server/client regression.'
  },
  {
    id:'roblox-remote-boundary',platform:'ROBLOX',
    match:/remote|replicat|network|client|server|combat|attack|trade|inventory|shop|reward|multiplayer|pvp|전투|공격|상점|보상|멀티|서버|통신|복제/i,
    source:'https://create.roblox.com/docs/scripting/security/client-server-boundary',
    principle:'Client-triggered state changes require server-side type, permission, state and frequency validation.',
    apply:'Modify existing RemoteEvent handlers, not a new authority layer; never trust client damage, rewards or saves.',
    verify:'Test malformed and rapid requests, then real server/client gameplay.'
  },
  {
    id:'roblox-datastore-lifecycle',platform:'ROBLOX',
    match:/save|load|restore|persist|datastore|data.?store|checkpoint|rejoin|inventory|trade|purchase|저장|불러|복구|재접속|거래|인벤|구매/i,
    source:'https://create.roblox.com/docs/cloud-services/data-stores/best-practices',
    principle:'Limit persistent writes; preserve stable keys and use UpdateAsync for concurrent state-dependent writes.',
    apply:'Preserve current save schema, batching semantics and retry boundaries in the existing save owner.',
    verify:'Check isolated rejoin, concurrent session, write failure and migration compatibility.'
  },
  {
    id:'roblox-profile-before-optimization',platform:'ROBLOX',
    match:/performance|(^|[^a-z])(?:lag|fps|frame|npc|ai)(?=$|[^a-z])|render|slow|enemy|physics|network|memory|optimi|최적|지연|렉|프레임|메모리|몬스터|물리|성능/i,
    source:'https://create.roblox.com/docs/performance-optimization/improve',
    principle:'Profile high-frequency Luau work and replication traffic before changing a hot path.',
    apply:'Optimize only measured loops or unnecessary network traffic; preserve gameplay and server state.',
    verify:'Compare same-scene CPU and network profiles; run gameplay and multiplayer regression.'
  },
  {
    id:'unity-csharp-profiler',platform:'UNITY',
    match:/performance|slow|fps|frame|render|gc|alloc|memory|physics|profil|asset|optimi|최적|성능|지연|메모리|렉|프레임|물리|로딩|빌드/i,
    source:'https://docs.unity3d.com/6000.0/Documentation/ScriptReference/Profiling.Profiler.html',
    principle:'Measure Unity C# execution and allocations in a development build before optimizing.',
    apply:'Edit responsible scripts only; preserve game rules, state and physics timing.',
    verify:'Compare Unity Profiler baseline and candidate plus native regression.'
  },
  {
    id:'unity-web-mobile-delivery',platform:'UNITY_WEB',always:true,
    source:'https://docs.unity.com/en-us/engine/6000.5/manual/platform-specific/webgl/building-distribution/web-optimization-mobile',
    principle:'Small Web builds load faster on phones; consider Brotli and deferred Addressables only if supported.',
    apply:'Review existing Unity Web build and hosting Content-Encoding; avoid forced quality changes or new packages.',
    verify:'Play the real mobile Web build; inspect download, compression, touch, startup, memory and save.'
  },
  {
    id:'unity-web-memory',platform:'UNITY_WEB',
    match:/memory|heap|crash|loading|startup|browser|mobile|asset|stream|메모리|힙|로딩|브라우저|모바일|에셋|충돌|크래시/i,
    source:'https://docs.unity3d.com/6000.0/Documentation/Manual/webgl-memory.html',
    principle:'Unity Web memory depends on the browser process, heap and loaded asset data.',
    apply:'Measure scene and asset memory in the actual browser before tuning heap or startup loading.',
    verify:'Check mobile browser first load, reload and extended play; never infer Android APK PASS.'
  },
  {
    id:'unity-android-device-performance',platform:'UNITY_ANDROID',always:true,
    source:'https://developer.android.com/games/optimize/gameperformance',
    principle:'Separate CPU and GPU bottlenecks using real Android device traces and A/B measurements.',
    apply:'Inspect existing Unity Android source; scope any rendering or logic change to measured causes.',
    verify:'Test frame times, battery and touch/save behavior on the same physical Android device.'
  },
  {
    id:'unity-android-thermal-frame-pacing',platform:'UNITY_ANDROID',
    match:/thermal|heat|fps|frame|battery|power|adpf|long.?session|optimi|프레임|성능|최적|발열|배터리|전력|온도/i,
    source:'https://developer.android.com/games/optimize/adpf/best-practices-adpf',
    principle:'Thermal feedback supports gradual independent graphics changes for sustained performance.',
    apply:'Reuse existing project quality controls, not new packages or altered combat/movement timing.',
    verify:'Run sustained physical-device tests and confirm save, input and gameplay regression.'
  }
]);

function words(value=''){return new Set(lower(value).match(/[a-z0-9가-힣_]{2,}/g)||[]);}
function overlapScore(a,b){let n=0;for(const x of a)if(b.has(x))n++;return n;}


const FAILURE_FINGERPRINT_CLASSES=Object.freeze([
  ['NO_OP',/no.?op|no[-_ ]?changes|empty.?patch|unchanged/i],
  ['EDIT_MATCH',/edit.?match|match.?not.?found|replace.?target|anchor.?not.?found/i],
  ['TIMEOUT',/timeout|timed.?out|time.?limit/i],
  ['MALFORMED_OUTPUT',/malformed|invalid.?json|parse.?fail|schema.?invalid/i],
  ['MOBILE_INPUT',/mobile|touch|pointer|swipe|drag|virtual.?stick|input/i],
  ['SAVE_RESTORE',/save|load|restore|persist|storage|checkpoint|datastore/i],
  ['UNITY_3D_SPATIAL',/UNITY_WEB_(?:2D_GAMEPLAY_FORBIDDEN_REDEVELOP_3D|QA_VISUAL_RUNTIME_REPAIR_REQUIRED|3D_ONLY_POLICY_REQUIRED|NATIVE_3D_ONLY_POLICY_REQUIRED)|READINESS_NATIVE_3D_MESH_EVIDENCE_REQUIRED|NATIVE_3D_MESH|MESH_INTEGRITY|SPATIAL_3D|3d.?mesh.?missing|2\.5d.?rebuild/i],
  ['COMBAT',/combat|attack|damage|weapon|skill|enemy|boss/i],
  ['PLACEMENT',/placement|place.?tower|deploy|grid|slot/i],
  ['STATE_FLOW',/state.?machine|state|phase|softlock|terminal|win|lose|objective/i],
  ['RUNTIME',/runtime|exception|crash|undefined|null.?reference|hard.?failure/i],
  ['RELEASE',/release|deploy|promotion|candidate|qa.?deployment/i]
]);
function explicitFailureCodes(values=[],{allowBare=false}={}){
  const out=[];
  for(const value of values){
    const text=clean(value);
    for(const match of text.matchAll(/(?:runtime-failure|source-generation-failure|failure-code|blocker)[:=]([A-Za-z0-9_-]+)/gi)) out.push(upper(match[1]));
    // [오류 식별자] 로그 접두사가 없는 정식 failureSignature도 기존 검색에서 식별한다.
    if(allowBare&&text.length>=8&&text.length<=120&&/^[A-Za-z][A-Za-z0-9]*(?:[_-][A-Za-z0-9]+)+$/.test(text))
      out.push(upper(text));
  }
  return uniq(out).sort();
}
export function failureFingerprintForTask(task={}){
  const evidence=[task.failureSignature,task.failureStage,task.blocker,task.lastOutcome,...(task.evidence||[]),task.goal].map(clean).filter(Boolean);
  const text=evidence.join(' ');
  // [정확한 원인 우선] 과거 evidence에 다른 오류가 섞여도 현재 정식 식별자를 우선한다.
  const current=explicitFailureCodes([task.failureSignature],{allowBare:true});
  const explicit=current.length?current:explicitFailureCodes(evidence);
  const classes=FAILURE_FINGERPRINT_CLASSES.filter(([,re])=>re.test(text)).map(([name])=>name);
  const domains=inferDomains(text,task.target).filter(domain=>!['DEBUGGING','RECOVERY'].includes(domain)).sort();
  if(!explicit.length&&!classes.length&&!/fail|failure|block|repair|error|bug|오류|실패|누락/i.test(text))return null;
  if(explicit.length)return [lower(task.target)||'any',...explicit].filter(Boolean).join('|');
  return [lower(task.target)||'any',...classes,...domains].filter(Boolean).join('|');
}
function failureFingerprintForExperience(record={}){
  const values=[
    record.failureSignature,record.failureCause,record.problem,record.goal,
    ...(record.evidence||[])
  ].map(clean).filter(Boolean);
  const text=values.join(' ');
  // [검증된 복구 원인] 학습 기록의 확정 실패 식별자를 과거 주변 로그보다 우선한다.
  const direct=explicitFailureCodes([record.failureSignature,record.failureCause],{allowBare:true});
  const explicit=direct.length?direct:explicitFailureCodes(values);
  const classes=FAILURE_FINGERPRINT_CLASSES.filter(([,re])=>re.test(text)).map(([name])=>name);
  const domains=inferDomains(text,record.engine).filter(domain=>!['DEBUGGING','RECOVERY'].includes(domain)).sort();
  if(!explicit.length&&!classes.length&&!clean(record.failureCause))return null;
  if(explicit.length)return [lower(record.engine)||'any',...explicit].filter(Boolean).join('|');
  return [lower(record.engine)||'any',...classes,...domains].filter(Boolean).join('|');
}

function assetMotionIdentity(value={}){
  const unit=value?.motionRepairWorkUnit&&typeof value.motionRepairWorkUnit==='object'?value.motionRepairWorkUnit:null;
  const directObject=lower(unit?.objectId),directClip=lower(unit?.clipId);
  if(directObject&&directClip)return directObject+'|'+directClip;
  const text=[value?.id,value?.goal,value?.problem,value?.change,...(value?.evidence||[])].map(clean).filter(Boolean).join(' ');
  const taskId=text.match(/internal-motion-([a-z0-9-]+?)-(idle|walk|chase|attack|hit|death)(?:-v\d+)?\b/i);
  if(taskId)return 'roblox-world-ghost-'+lower(taskId[1])+'|'+lower(taskId[2]);
  const object=text.match(/roblox-world-ghost-([a-z0-9-]+)/i);
  const clip=text.match(/\b(idle|walk|chase|attack|hit|death)\b/i);
  return object&&clip?'roblox-world-ghost-'+lower(object[1])+'|'+lower(clip[1]):null;
}

export function retrieveUnifiedLearning({task={},experienceInput={},codePatternsInput={},playbooksInput={},practiceDistilledInput={},externalAiDistilledInput={},masteryInput={}}={}){
  const qWords=words([task.goal,task.gameId,task.target,task.genre,task.failureSignature,task.failureStage,task.blocker,task.lastOutcome,...(task.evidence||[])].filter(Boolean).join(' '));
  const gameId=clean(task.gameId);
  const engine=lower(task.target);
  const failureFingerprint=failureFingerprintForTask(task);
  const taskAssetMotionIdentity=assetMotionIdentity(task);
  const currentFailureCodes=explicitFailureCodes([task.failureSignature],{allowBare:true});
  const taskFailureCodes=currentFailureCodes.length?currentFailureCodes:
    explicitFailureCodes([task.failureStage,task.blocker,task.lastOutcome,...(task.evidence||[]),task.goal].map(clean).filter(Boolean));
  // 검증된 프로젝트 지식보다 낮은 읽기 전용 공식 문서 참고 정보.
  const codingScopeText=[task.goal,task.blocker,task.lastOutcome,task.sourceRoot,...(task.responsibleFiles||[]),...(task.evidence||[])].map(clean).join(' ');
  const unityWebScope=(engine==='unity'||engine==='web')&&(
    task.unityWebDevelopment===true||/unity.?web|webgl|unity[-_ ]web|web[-_ ]floor|web[-_ ]build|유니티.?웹|유니티.?브라우저/i.test(codingScopeText)
  );
  const unityAndroidScope=(engine==='unity'||engine==='android')&&
    /android|apk|aab|gradle|안드로이드|구글.?플레이/i.test(codingScopeText)
    &&(!unityWebScope||/apk|aab|gradle|android.?native|android.?player|안드로이드.?앱|네이티브.?안드로이드/i.test(codingScopeText));
  const officialGameCodingReferences=OFFICIAL_GAME_CODING_REFERENCES
    .filter(row=>{
      const applicable=row.platform==='ROBLOX'?engine==='roblox'
        :row.platform==='UNITY'?engine==='unity'
        :row.platform==='UNITY_WEB'?unityWebScope
        :row.platform==='UNITY_ANDROID'?unityAndroidScope:false;
      return applicable&&(row.always===true||row.match?.test(codingScopeText)===true);
    })
    .slice(0,6)
    .map(({id,platform,source,principle,apply,verify})=>({
      id,platform,source,principle,apply,verify,
      authority:'OFFICIAL_PLATFORM_DOCUMENTATION_ADVISORY',advisoryOnly:true,
      verifiedForProject:false,trainingSample:false,productionPass:false,sourceWriteAuthorized:false
    }));
  const mastery=createMasteryState(masteryInput);
  const domainClassification=classifyLearningDomains(task);
  const primaryDomains=new Set(domainClassification.primary);
  const secondaryDomains=new Set(domainClassification.secondary);
  const normalizedExperience=createVibeExperienceMemory(experienceInput);
  const normalizedExperienceById=new Map((normalizedExperience.records||[]).map(row=>[clean(row.id),row]));
  // Clothing fitting tasks should not be led by unrelated generic Roblox history.
  const fittingScope=/clothing[ _-]clipping|garment[ _-]clipping|wardrobe[ _-]clipping|wearable[ _-]fit|wardrobe[ _-]fit|accessory[ _-]fit|headwear[ _-]fit|rouen-wardrobe|복장[ \t]*(?:피팅|관통)|의상[ \t]*관통|장신구[ \t]*피팅|모자[ \t]*피팅/i;
  const fittingTask=fittingScope.test(codingScopeText);
  const sourceFittingTask=fittingTask&&engine==='roblox'&&gameId==='mare-essentia';
  // 기존 학습 증거의 원본 해시를 사용한다. 다중 또는 잘못된 해시는
  // 특정 의상에 대한 재가공 지시가 아니며 임의로 하나를 고르지 않는다.
  const fittingSourceMarkers=sourceFittingTask?(task.evidence||[]).map(clean)
    .filter(v=>/^(?:asset-source-sha256|asset-sha256):/i.test(v)):[];
  const fittingSourceHashes=uniq(fittingSourceMarkers.filter(v=>/^(?:asset-source-sha256|asset-sha256):[0-9a-f]{64}$/.test(v)).map(v=>v.split(':')[1]));
  const fittingSourceSha256=fittingSourceHashes.length===1&&fittingSourceMarkers.every(v=>/^(?:asset-source-sha256|asset-sha256):[0-9a-f]{64}$/.test(v))
    ?fittingSourceHashes[0]:null;
  const explicitHairTask=engine==='roblox'&&gameId==='mare-essentia'&&task.assetAuthoring?.module==='hair';
  const buildingScope=/building[ _-]grammar|building[ _-]authoring|architectural[ _-]mesh|건축[물]?[ \t]*(?:제작|모델|메시|구조|실패|경량화|재질)/i;
  const buildingTask=engine==='roblox'&&gameId==='mare-essentia'
    &&(Boolean(task.assetAuthoring?.buildingSpec&&typeof task.assetAuthoring.buildingSpec==='object')||buildingScope.test(codingScopeText));
  const assetTask=buildingTask||explicitHairTask||[...primaryDomains,...secondaryDomains].some(d=>ROBLOX_CLOUD_ASSET_RUNTIME_REQUIRED_DOMAINS.has(d))
    &&/asset|\bglb\b|mesh|rigging|texture|material|\bhair\b|beard|자산|제작기|메시|골격|리깅|스킨|재질|텍스처|가축|복장|헤어|수염/i.test(clean(task.goal)+' '+(task.responsibleFiles||[]).join(' '));
  const ranked=(normalizedExperience.records||[]).filter(record=>record.verified===true&&record.reusable===true
    &&record.retrievalEligible!==false&&knowledgeStateFor(mastery,'EXPERIENCE',record.id)!=='RETIRED').map(record=>{
    let score=0;const reasons=[];
    const recordFailureFingerprint=failureFingerprintForExperience(record);
    const recordFailureCodes=explicitFailureCodes([
      record.failureCause,record.problem,record.goal,record.change,
      ...(record.evidence||[]),...(record.avoidPatterns||[]),...(record.reusablePatterns||[])
    ].map(clean).filter(Boolean));
    const sameGame=Boolean(gameId&&clean(record.gameId)===gameId);
    const recordAssetMotionIdentity=assetMotionIdentity(record);
    const sameAssetMotion=Boolean(taskAssetMotionIdentity&&recordAssetMotionIdentity===taskAssetMotionIdentity);
    if(sameAssetMotion){score+=220;reasons.push('same-asset-same-motion');}
    const exactFailureFingerprint=Boolean(failureFingerprint&&recordFailureFingerprint===failureFingerprint);
    const sharedFailureCode=taskFailureCodes.find(code=>recordFailureCodes.includes(code))||null;
    const sameFailure=Boolean(exactFailureFingerprint||sharedFailureCode);
    if(sharedFailureCode)reasons.push('same-explicit-failure-code:'+sharedFailureCode);
    if(sameGame&&sameFailure){score+=140;reasons.push('same-game-same-failure');}
    else if(sameFailure){score+=90;reasons.push('same-failure');}
    if(sameGame){score+=40;reasons.push('same-game');}
    if(engine&&lower(record.engine)===engine){score+=20;reasons.push('same-engine');}
    const robloxCloudVerified=Boolean(
      engine==='roblox'
      &&lower(record.engine)==='roblox'
      &&(
        clean(record.taskType)==='roblox-open-cloud-runtime'
        ||record.cloudRuntimeVerified===true
        ||(record.evidence||[]).some(value=>/roblox-open-cloud-runtime:PASS|provider:ROBLOX_OFFICIAL_CLOUD_API_ONLY/i.test(clean(value)))
      )
    );
    if(robloxCloudVerified){score+=45;reasons.push('roblox-open-cloud-verified');}
    const rWords=words([record.problem,record.goal,record.change,record.failureCause,...(record.reusablePatterns||[]),...(record.avoidPatterns||[])].filter(Boolean).join(' '));
    const overlap=overlapScore(qWords,rWords);
    if(overlap){score+=Math.min(20,overlap*2);reasons.push('keyword-overlap:'+overlap);}
    const fittingRecord=fittingScope.test([record.problem,record.goal,record.change,record.failureCause,...(record.reusablePatterns||[]),...(record.avoidPatterns||[]),...(record.evidence||[])].join(' '));
    const fitEvidence=(record.evidence||[]).map(clean);
    const clippingMarker=fitEvidence.some(v=>/^(?:verified-marker:)?VERIFIED_CLOTHING_CLIPPING_FAILURE$/i.test(v));
    const sourceMarkers=fitEvidence.filter(v=>/^(?:asset-source-sha256|asset-sha256):/i.test(v));
    const sourceBoundClipping=upper(record.outcome)==='FAIL'&&(clippingMarker||(
      sourceMarkers.length>0&&/clothing[ _-]clipping|garment[ _-]clipping|wardrobe[ _-]clipping|복장[ \t]*관통|의상[ \t]*관통/i.test(clean(record.failureCause))));
    let exactFittingFailure=false;
    if(sourceFittingTask&&sourceBoundClipping){
      // Source-specific correction is retrieved only from the existing
      // independently verified evidence contract, never from a similar garment.
      const hashes=uniq(sourceMarkers.filter(v=>/^(?:asset-source-sha256|asset-sha256):[0-9a-f]{64}$/.test(v)).map(v=>v.split(':')[1]));
      const revisions=uniq(fitEvidence.filter(v=>/^source-revision:[0-9a-f]{40}$/.test(v)));
      const artifacts=uniq(fitEvidence.filter(v=>/^artifact-id:\S+$/.test(v)));
      exactFittingFailure=Boolean(sameGame&&lower(record.engine)===engine&&clippingMarker&&fittingSourceSha256
        &&hashes.length===1&&hashes[0]===fittingSourceSha256
        &&sourceMarkers.every(v=>/^(?:asset-source-sha256|asset-sha256):[0-9a-f]{64}$/.test(v))
        &&revisions.length===1&&artifacts.length===1
        &&fitEvidence.some(v=>/^(?:actions-run|qa-run):[1-9][0-9]*$/.test(v))
        &&fitEvidence.some(v=>/^(?:runtime-evidence-ref|qa-evidence-ref):\S+$/.test(v))
        &&record.infrastructureFailure!==true
        &&!fitEvidence.some(v=>/^(?:infrastructure|infra)[ _-]?failure\s*[:=]\s*(?:true|yes|1)$/i.test(v)));
      if(!exactFittingFailure)return {record,score:0,reasons:[]};
      score+=260;reasons.push('same-source-verified-clothing-clipping');
    }
    if(fittingTask&&fittingRecord&&engine&&lower(record.engine)===engine){score+=60;reasons.push('same-verified-fitting-domain');}
    if(fittingTask&&!fittingRecord&&!exactFittingFailure&&!sameFailure&&!sameAssetMotion&&!overlap)return {record,score:0,reasons:[]};
    if(assetTask){
      const buildingRecord=buildingScope.test([record.problem,record.goal,record.change,record.failureCause,
        ...(record.evidence||[]),...(record.reusablePatterns||[]),...(record.avoidPatterns||[])].map(clean).join(' '));
      if(buildingTask&&buildingRecord&&sameGame&&lower(record.engine)===engine){
        const evidence=(record.evidence||[]).map(clean);
        const verifiedBuildingFailure=upper(record.outcome)==='FAIL'
          &&record.infrastructureFailure!==true
          &&!evidence.some(v=>/^(?:infrastructure|infra)[ _-]?failure\s*[:=]\s*(?:true|yes|1)$/i.test(v))
          &&(Boolean(clean(record.failureCause))||evidence.some(v=>/^(?:verified-marker:)?VERIFIED_BUILDING_GRAMMAR_FAILURE$/i.test(v)));
        const verifiedBuildingPass=upper(record.outcome)==='PASS'&&nativePositiveMasteryAllowed(record,'ASSET_PRODUCTION');
        if(verifiedBuildingFailure||verifiedBuildingPass){
          score+=180;reasons.push('same-game-verified-building-feedback');
        }else return {record,score:0,reasons:[]};
      }else if(buildingTask&&!sameFailure&&!overlap){
        return {record,score:0,reasons:[]};
      }
      const assetDomains=inferDomains([record.problem,record.goal,record.change,record.failureCause,...(record.reusablePatterns||[]),...(record.avoidPatterns||[])].join(' '),'');
      const relevantAsset=assetDomains.some(d=>ROBLOX_CLOUD_ASSET_RUNTIME_REQUIRED_DOMAINS.has(d));
      const verifiedAssetPass=upper(record.outcome)==='PASS'&&relevantAsset&&nativePositiveMasteryAllowed(record,'ASSET_PRODUCTION');
      const verifiedAssetFailure=upper(record.outcome)==='FAIL'&&(relevantAsset||exactFittingFailure)
        &&record.infrastructureFailure!==true&&!(record.evidence||[]).some(v=>/^(?:infrastructure|infra)[ _-]?failure\s*[:=]\s*(?:true|yes|1)$/i.test(clean(v)));
      // 실제 자산 실패/성공을 먼저 전달한다. 일반 클라우드 성공은 자산 제작 성과로 추천하지 않는다.
      if(verifiedAssetPass||verifiedAssetFailure){score+=80;reasons.push('verified-asset-production-feedback');}
      else if(relevantAsset&&upper(record.outcome)==='PASS'&&lower(record.engine)==='roblox'&&!verifiedAssetPass)return {record,score:0,reasons:[]};
      else if(!sameFailure&&!sameAssetMotion&&!overlap)return {record,score:0,reasons:[]};
    }
    score+=Math.min(10,Math.log2(Math.max(1,Number(record.confirmations)||1)+1)*2);
    score+=knowledgeEffectAdjustment(mastery,'EXPERIENCE',record.id);
    return {record,score:Number(score.toFixed(3)),reasons};
  }).filter(x=>x.score>0).sort((a,b)=>b.score-a.score).slice(0,8);

  const patterns=(codePatternsInput?.patterns||[])
    .filter(row=>{
      if(row?.retrievalEligible===false||knowledgeStateFor(mastery,'CODE_PATTERN',row?.id)==='RETIRED')return false;
      // 실제 엔진 소스에 묶인 레시피는 다른 엔진 PASS를 근거로 재사용하지 않는다.
      // 엔진 중립 원칙과 비권위 외부 자문은 기존 검색/적합성 절차를 유지한다.
      if(row?.implementationRecipe&&engine&&lower(row.engine)!==engine)return false;
      return true;
    })
    .map(row=>{
      const pWords=words([row.id,row.system,row.problem,row.pattern,row.tags].flat().filter(Boolean).join(' '));
      const overlap=overlapScore(qWords,pWords);
      const sameGame=Boolean(gameId&&clean(row.gameId)===gameId);
      const sameEngine=Boolean(engine&&lower(row.engine)===engine);
      const knowledgeDomains=domainsForKnowledgeRow(row);
      const primaryMatches=knowledgeDomains.filter(domain=>primaryDomains.has(domain));
      const secondaryMatches=knowledgeDomains.filter(domain=>secondaryDomains.has(domain));
      let score=overlap*3;
      if(sameGame)score+=30;
      if(primaryMatches.length)score+=18+Math.min(8,(primaryMatches.length-1)*4);
      else if(secondaryMatches.length)score+=7+Math.min(4,(secondaryMatches.length-1)*2);
      if(sameEngine&&(overlap>0||sameGame||primaryMatches.length||secondaryMatches.length))score+=4;
      const domainMismatch=domainClassification.primary.length>0&&knowledgeDomains.length>0&&!primaryMatches.length&&!secondaryMatches.length;
      if(domainMismatch&&!sameGame&&overlap<2)score=0;
      const lifecycle=knowledgeStateFor(mastery,'CODE_PATTERN',row?.id);
      score+=knowledgeEffectAdjustment(mastery,'CODE_PATTERN',row?.id);
      if(lifecycle==='DEMOTED')score-=8;
      const robloxNativePattern=Boolean(engine==='roblox'&&sameEngine&&knowledgeDomains.some(domain=>ROBLOX_NATIVE_ONLY.has(domain)));
      const retrievalTier=robloxNativePattern?4:primaryMatches.length?3:secondaryMatches.length?2:(sameGame||overlap>0)?1:0;
      if(retrievalTier===0)score=0;
      return {...row,relevance:score,retrievalTier,knowledgeDomains,primaryDomainMatches:primaryMatches,secondaryDomainMatches:secondaryMatches,knowledgeLifecycle:lifecycle};
    })
    .filter(x=>x.verified===true&&x.relevance>0)
    .sort((a,b)=>b.retrievalTier-a.retrievalTier||b.relevance-a.relevance||clean(a.id).localeCompare(clean(b.id)))
    .slice(0,6);

  const taskType=lower(task.taskType||task.type||'coding');
  const presentationLike=['graphics','motion','presentation','ui','vfx'].includes(taskType);
  const playbookKeys=uniq([
    taskType,
    ['roblox','unity','web'].includes(engine)?engine:null,
    presentationLike?'graphics':null,
    taskType!=='coding'?'coding':null,
    'general'
  ]).filter(Boolean);
  const verifiedPlaybooks=playbookKeys
    .map(key=>({key,row:playbooksInput?.taskTypes?.[key]}))
    .filter(item=>item.row&&clean(item.row.authority)==='verified-task-playbook');
  const playbookReuseById=new Map();
  for(const item of verifiedPlaybooks){
    for(const raw of Array.isArray(item.row?.reuse)?item.row.reuse:[]){
      const id=clean(raw?.id);if(!id)continue;
      const previous=playbookReuseById.get(id);
      const next={
        id,
        project:clean(raw?.project)||previous?.project||null,
        sourceRevision:clean(raw?.sourceRevision)||previous?.sourceRevision||null,
        score:Math.max(Number(previous?.score||0),Number(raw?.score||0)),
        verified:true,
        authority:'verified-task-playbook',
        sourcePlaybooks:uniq([...(previous?.sourcePlaybooks||[]),item.key]),
        distilledApplicationPrinciples:uniq([...(previous?.distilledApplicationPrinciples||[]),...(Array.isArray(raw?.distilledApplicationPrinciples)?raw.distilledApplicationPrinciples:[])]),
        distilledAvoidancePrinciples:uniq([...(previous?.distilledAvoidancePrinciples||[]),...(Array.isArray(raw?.distilledAvoidancePrinciples)?raw.distilledAvoidancePrinciples:[])]),
        distilledLearningUseAllowed:uniq([...(previous?.distilledLearningUseAllowed||[]),...(Array.isArray(raw?.distilledLearningUseAllowed)?raw.distilledLearningUseAllowed:[])]),
        distilledLearningUseForbidden:uniq([...(previous?.distilledLearningUseForbidden||[]),...(Array.isArray(raw?.distilledLearningUseForbidden)?raw.distilledLearningUseForbidden:[])])
      };
      playbookReuseById.set(id,next);
    }
  }
  const playbookReuse=[...playbookReuseById.values()];
  const playbook=verifiedPlaybooks.length?{
    authority:'verified-task-playbook',
    taskTypes:verifiedPlaybooks.map(item=>item.key),
    checklist:uniq(verifiedPlaybooks.flatMap(item=>Array.isArray(item.row?.checklist)?item.row.checklist:[])),
    reuse:playbookReuse,
    avoid:uniq(verifiedPlaybooks.flatMap(item=>Array.isArray(item.row?.avoid)?item.row.avoid:[])),
    causalLessons:uniq(verifiedPlaybooks.flatMap(item=>Array.isArray(item.row?.causalLessons)?item.row.causalLessons:[]))
  }:null;
  const domains=inferDomains(clean(task.goal),engine);
  const practiceDistilled=(practiceDistilledInput?.entries||[])
    .filter(row=>row?.verified===true&&row?.independentlyVerified===true&&row?.retrievalEligible===true&&clean(row.authority)==='VERIFIED_DISTILLED_PRACTICE_KNOWLEDGE'&&knowledgeStateFor(mastery,'PRACTICE_DISTILLED',row?.id)!=='RETIRED'&&domains.includes(upper(row.domain)))
    .map(row=>{
      const evidence=new Set((row.verificationEvidence||[]).map(clean));
      // Resolve instructions from current verified sources, never from raw practice text.
      // Revoked or revised evidence must stop supplying its previous implementation advice.
      const patterns=(codePatternsInput.patterns||[]).filter(item=>item.verified===true&&item.rawCodeStored!==true&&item.retrievalEligible!==false&&upper(item.independentQa)==='PASS'&&knowledgeStateFor(mastery,'CODE_PATTERN',item.id)!=='RETIRED'
        &&evidence.has('code-pattern:'+clean(item.id)+':'+(clean(item.sourceRevision)||clean(item.id))));
      const experiences=(normalizedExperience.records||[]).filter(item=>item.verified===true&&item.reusable===true&&item.retrievalEligible!==false&&lower(item.taskType)!=='game-study'&&knowledgeStateFor(mastery,'EXPERIENCE',item.id)!=='RETIRED'
        &&evidence.has('experience:'+clean(item.id||item.fingerprint)+':'+(clean(item.gameId)||clean(item.id))));
      return{id:clean(row.id),domain:upper(row.domain),confirmations:Math.max(1,Number(row.confirmations)||1),verificationEvidence:[...evidence].slice(0,6),
        reusablePatterns:uniq([...patterns.map(item=>item.pattern),...experiences.flatMap(item=>item.reusablePatterns||[])]).slice(0,4),
        avoidPatterns:uniq(experiences.flatMap(item=>item.avoidPatterns||[])).slice(0,4),
        authority:clean(row.authority),relevance:Math.min(12,4+Math.max(1,Number(row.confirmations)||1))};
    })
    .sort((a,b)=>b.relevance-a.relevance||a.domain.localeCompare(b.domain)).slice(0,6);
  const externalAiDistilled=(externalAiDistilledInput?.entries||[])
    .filter(row=>row?.verified===true&&row?.independentlyVerified===true&&row?.distilled===true&&row?.advisoryOnly===true&&row?.reusable===true&&row?.rawOutputStored===false&&row?.directSourceWrite!==true&&row?.directProductionPass!==true&&knowledgeStateFor(mastery,'EXTERNAL_AI_DISTILLED',row?.id)!=='RETIRED')
    .map(row=>{
      const rowDomains=(row.domains||[]).map(upper);
      const primaryMatches=rowDomains.filter(domain=>primaryDomains.has(domain));
      const secondaryMatches=rowDomains.filter(domain=>secondaryDomains.has(domain));
      const eWords=words([row.id,row.engine,row.gameId,...rowDomains,...(row.patterns||[]),...(row.cautions||[])].filter(Boolean).join(' '));
      const overlap=overlapScore(qWords,eWords);
      let relevance=overlap*2;
      if(gameId&&clean(row.gameId)===gameId)relevance+=8;
      if(primaryMatches.length)relevance+=18+Math.min(8,(primaryMatches.length-1)*4);
      else if(secondaryMatches.length)relevance+=7+Math.min(4,(secondaryMatches.length-1)*2);
      else if(rowDomains.some(domain=>domains.includes(domain)))relevance+=2;
      const sameEngine=Boolean(engine&&lower(row.engine)===engine);
      if(sameEngine&&(overlap>0||primaryMatches.length||secondaryMatches.length))relevance+=3;
      const retrievalTier=primaryMatches.length?3:secondaryMatches.length?2:overlap>0?1:0;
      return{id:clean(row.id),provider:clean(row.provider),model:clean(row.model),engine:lower(row.engine),gameId:clean(row.gameId),domains:rowDomains,patterns:(row.patterns||[]).map(clean).filter(Boolean).slice(0,8),cautions:(row.cautions||[]).map(clean).filter(Boolean).slice(0,8),primaryDomainMatches:primaryMatches,secondaryDomainMatches:secondaryMatches,retrievalTier,relevance,state:knowledgeStateFor(mastery,'EXTERNAL_AI_DISTILLED',row?.id)};
    })
    .filter(row=>row.relevance>0&&row.retrievalTier>0&&row.state!=='RETIRED')
    .sort((a,b)=>b.retrievalTier-a.retrievalTier||b.relevance-a.relevance||a.id.localeCompare(b.id)).slice(0,4);
  return {
    version:1,kind:'vibe2-unified-learning-context',gameId:gameId||null,target:engine||null,
    priority:[...(taskAssetMotionIdentity?['EXACT_ASSET_AND_MOTION_VERIFIED']:[]),'SAME_GAME_SAME_FAILURE_VERIFIED','ROBLOX_OPEN_CLOUD_VERIFIED_WHEN_TARGET_ROBLOX','PRIMARY_DOMAIN_VERIFIED','SAME_FAILURE_VERIFIED','SECONDARY_DOMAIN_VERIFIED','SAME_GAME_VERIFIED','SEMANTIC_MATCH_VERIFIED','SAME_ENGINE_TIE_BREAK_ONLY','VERIFIED_PRACTICE_DISTILLED_ADVISORY','EXTERNAL_AI_DISTILLED_VERIFIED_ADVISORY','GENERAL_PLAYBOOK'],
    failureFingerprint,
    domainClassification,
    ...(buildingTask?{buildingFeedbackScope:'VERIFIED_SAME_GAME_BUILDING_OUTCOMES_ONLY'}:{}),
    ...(sourceFittingTask?{fittingFeedbackScope:'EXACT_SOURCE_VERIFIED_CLIPPING_ONLY',fittingSourceSha256}:{}),
    failureLocalMemory:ranked.filter(x=>x.reasons.includes('same-game-same-failure')||x.reasons.includes('same-failure')||x.reasons.includes('same-source-verified-clothing-clipping')).slice(0,5).map(x=>({id:x.record.id,gameId:x.record.gameId,engine:x.record.engine,outcome:x.record.outcome,failureCause:x.record.failureCause,reusablePatterns:x.record.reusablePatterns,avoidPatterns:x.record.avoidPatterns,relevance:x.score,reasons:x.reasons,verified:true,reusable:true})),
    // [자체 제작 환류] 승인된 같은 게임의 실제 자산 증거를 기존 경험 조회에서 전달한다.
    // 원본 제작 수치는 메인 제작 계획에서 실제 GLB/제작 영수증과 다시 대조한다.
    nativeAssetRecipeEvidence:assetTask?ranked.flatMap(({record})=>{
      if(record.gameId!==gameId||lower(record.engine)!==engine||engine!=='roblox'
        ||upper(record.outcome)!=='PASS'||!nativePositiveMasteryAllowed(record,'ASSET_PRODUCTION'))return [];
      const evidence=(record.evidence||[]).map(clean);
      if(!evidence.includes('ROBLOX_OPEN_CLOUD_ASSET_RUNTIME_BINDING_PASS')
        ||!evidence.includes('roblox-open-cloud-runtime:PASS')
        ||evidence.some(v=>/^(?:infrastructure|infra)[ _-]?failure\s*[:=]\s*(?:true|yes|1)$/i.test(v)))return [];
      const paths=evidence.filter(v=>/^asset-authoring-evidence:assets\/generated\/roblox\/mare-essentia\/(?:item|prop)-hair-[0-9a-f]{16}\/evidence\.json$/.test(v));
      const hashes=uniq(evidence.filter(v=>/^(?:asset-source-sha256|asset-sha256):[0-9a-f]{64}$/.test(v)).map(v=>v.split(':')[1]));
      const revisions=uniq(evidence.filter(v=>/^source-revision:[0-9a-f]{40}$/.test(v)));
      const artifacts=uniq(evidence.filter(v=>/^artifact-id:\S+$/.test(v)));
      if(paths.length!==1||hashes.length!==1||revisions.length!==1||artifacts.length!==1
        ||!evidence.some(v=>/^(?:actions-run|qa-run|artifact-run-id):[1-9][0-9]*$/.test(v))
        ||!evidence.some(v=>/^(?:runtime-evidence-ref|qa-evidence-ref):\S+$/.test(v)))return [];
      return [{experienceId:clean(record.id),gameId,engine,sourceSha256:hashes[0],
        evidencePath:paths[0].slice('asset-authoring-evidence:'.length),
        sourceRevision:revisions[0].slice('source-revision:'.length),artifactIdentity:artifacts[0].slice('artifact-id:'.length),
        verifiedAt:record.lastVerifiedAt||record.createdAt||null}];
    }):[],
    experience:ranked.map(x=>{
      const normalized=normalizedExperienceById.get(clean(x.record.id))||null;
      return {id:x.record.id,gameId:x.record.gameId,engine:x.record.engine,outcome:x.record.outcome,reusablePatterns:x.record.reusablePatterns,avoidPatterns:x.record.avoidPatterns,failureCause:x.record.failureCause,relevance:x.score,reasons:x.reasons,verifiedExternalLearningApplication:normalized?.verifiedExternalLearningApplication||null};
    }),
    codePatterns:patterns,
    practiceDistilled,
    externalAiDistilled,
    officialGameCodingReferences,
    playbookReuse,
    exactKnowledgeIds:uniq([
      ...ranked.map(x=>'EXPERIENCE:'+clean(x.record.id)),
      ...patterns.map(x=>'CODE_PATTERN:'+clean(x.id)),
      ...practiceDistilled.map(x=>'PRACTICE_DISTILLED:'+clean(x.id)),
      ...externalAiDistilled.map(x=>'EXTERNAL_AI_DISTILLED:'+clean(x.id)),
      ...playbookReuse.map(x=>'PLAYBOOK_REUSE:'+clean(x.id))
    ]).filter(Boolean),
    playbook,
    mastery:domains.map(d=>({domain:d,...mastery.domains[d],productionConfidenceLevel:Number(mastery.productionConfidence?.domains?.[d]?.level||1)})),
    authorityExpanded:false
  };
}

export function learningGuidance(context={}){
  if(context?.kind!=='vibe2-unified-learning-context') return '';
  const exactAssetMotionPriority=(context.priority||[]).includes('EXACT_ASSET_AND_MOTION_VERIFIED');
  const lines=['[VIBE VERIFIED LEARNING MOTOR]',exactAssetMotionPriority?'우선순위=exact-asset+motion > same-game+same-failure > Roblox target이면 verified Open Cloud runtime > same-failure > same-game > same-engine > system-match > general. Studio-local 또는 캐시된 로컬 증거는 cloud production runtime PASS를 대신하지 않는다.':'우선순위=same-game+same-failure > Roblox target이면 verified Open Cloud runtime > same-failure > same-game > same-engine > system-match > general. Studio-local 또는 캐시된 로컬 증거는 cloud production runtime PASS를 대신하지 않는다.'];
  if(context.buildingFeedbackScope==='VERIFIED_SAME_GAME_BUILDING_OUTCOMES_ONLY')
    lines.push('- building-feedback: prefer same-game verified building successes and failure causes; preserve explicit dimensions, style, purpose, openings and collision; compare fresh actual asset/runtime evidence; no automatic parameter promotion from static or private unreviewed outputs.');
  if(context.fittingFeedbackScope==='EXACT_SOURCE_VERIFIED_CLIPPING_ONLY')
    lines.push(context.fittingSourceSha256
      ?'- wardrobe-feedback: apply bounded rework only to the exact source '+context.fittingSourceSha256+' with verified clipping evidence; preserve rig, UV and existing fitting budget; compare actual native wear before learning success.'
      :'- wardrobe-feedback: exact source identity unavailable or ambiguous; use general verified fitting principles only, not source-specific clearance changes.');
  if(context.failureFingerprint)lines.push(`- current-failure-fingerprint=${context.failureFingerprint}`);
  if(/UNITY_3D_SPATIAL|READINESS_NATIVE_3D_MESH_EVIDENCE_REQUIRED|UNITY_WEB_(?:2D_GAMEPLAY_FORBIDDEN_REDEVELOP_3D|3D_ONLY_POLICY_REQUIRED|NATIVE_3D_ONLY_POLICY_REQUIRED)/.test(clean(context.failureFingerprint)))
    lines.push('- unity-native-3d-repair: prefer verified same-game real-MeshFilter mesh/triangle/material causality; reject 2D/2.5D final surfaces and synthetic PASS. Verify WebGL gameplay/mobile/save regression before positive learning.');
  if(context.domainClassification)lines.push(`- learning-domains=PRIMARY[${(context.domainClassification.primary||[]).join(',')||'none'}] SECONDARY[${(context.domainClassification.secondary||[]).join(',')||'none'}]`);
  for(const row of context.failureLocalMemory||[]) lines.push(`- verified-failure-local=${row.id}; relevance=${row.relevance}; cause=${clean(row.failureCause)||'none'}; reuse=${(row.reusablePatterns||[]).slice(0,4).join('|')||'none'}; avoid=${(row.avoidPatterns||[]).slice(0,4).join('|')||'none'}`);
  for(const row of context.experience||[]){
    const external=row?.verifiedExternalLearningApplication;
    const externalTrace=external?.fullCoverageVerified===true
      ?`; external-application=VERIFIED_100; external-ids=${(external.verifiedExternalLearningIds||[]).join('|')||'none'}; external-axes=${(external.verifiedExternalLearningApplyAxes||[]).join('|')||'none'}`
      :'';
    lines.push(`- experience=${row.id}; game=${row.gameId||'n/a'}; engine=${row.engine||'n/a'}; relevance=${row.relevance}; reuse=${(row.reusablePatterns||[]).slice(0,5).join('|')||'none'}; avoid=${(row.avoidPatterns||[]).slice(0,5).join('|')||row.failureCause||'none'}${externalTrace}`);
  }
  for(const row of context.codePatterns||[]){
    lines.push(`- verified-code-pattern=${row.id}; system=${row.system||'general'}; relevance=${row.relevance}; pattern=${clean(row.pattern).slice(0,280)}`);
    const recipe=row?.implementationRecipe;
    if(recipe&&clean(recipe.source)&&Array.isArray(recipe.proof)&&recipe.proof.length){
      // 검증된 레시피의 실제 소스 책임과 필수 증거를 후보 작성 지시로 전달한다.
      // proof는 완료 판정이 아니라 새 프로젝트에서 다시 확인할 검증 조건이다.
      lines.push(`  - verified-source-bound-recipe=${row.id}; engine=${row.engine}; source=${clean(recipe.source).slice(0,280)}; required-fresh-runtime-checks=${recipe.proof.slice(0,12).map(clean).filter(Boolean).join('|')}; edit-existing-responsible-code-only; source-guidance-not-a-pass; no-gameplay-or-save-authority`);
    }
    if(row?.observedReplay?.actualPlatformRuntime===true&&row?.observedReplay?.independentQaPass===true&&
      clean(row.observedReplay.sourceRevision)===clean(row.sourceRevision)){
      lines.push(`  - verified-gameplay-replay=${row.id}; scenario=${clean(row.observedReplay.scenarioId)}; horizon=${clean(row.observedReplay.horizon)}; revision=${clean(row.sourceRevision)}; replay-must-be-repeated-in-current-game; past-runtime-pass-does-not-transfer`);
    }
  }
  for(const row of context.practiceDistilled||[]) lines.push(`- verified-practice-distilled=${row.domain}; confirmations=${row.confirmations}; reuse=${(row.reusablePatterns||[]).join('|')||'none'}; avoid=${(row.avoidPatterns||[]).join('|')||'none'}; evidence=${(row.verificationEvidence||[]).slice(0,3).join('|')}`);
  for(const row of context.externalAiDistilled||[]) lines.push(`- external-ai-distilled-advisory=${row.id}; provider=${row.provider||'unknown'}; relevance=${row.relevance}; patterns=${(row.patterns||[]).slice(0,4).join('|')}; cautions=${(row.cautions||[]).slice(0,3).join('|')}`);
  if(context.officialGameCodingReferences?.length){
    lines.push('- official-coding-guidance=ADVISORY_ONLY_NOT_A_VERIFIED_SAMPLE; inspect current responsible code; no raw code copying, new pipeline, QA bypass, synthetic PASS, or automatic training credit.');
    for(const row of context.officialGameCodingReferences)
      lines.push(`- official-coding-reference=${row.id}; target=${row.platform}; source=${row.source}; principle=${row.principle}; apply=${row.apply}; verify=${row.verify}`);
  }
  for(const row of context.playbookReuse||[]){
    lines.push(`- verified-commercial-app-reuse=${row.id}; project=${row.project||'unknown'}; score=${row.score}; sourcePlaybooks=${(row.sourcePlaybooks||[]).join('|')||'unknown'}; sourceRevision=${row.sourceRevision||'unknown'}; apply=TRANSFORMATIVE_REUSE_NOT_RAW_COPY`);
    for(const principle of row.distilledApplicationPrinciples||[]) lines.push(`  - verified-commercial-application-principle=${principle}`);
    for(const principle of row.distilledAvoidancePrinciples||[]) lines.push(`  - verified-commercial-avoidance-principle=${principle}`);
    for(const allowed of row.distilledLearningUseAllowed||[]) lines.push(`  - verified-commercial-learning-use=${allowed}`);
    for(const forbidden of row.distilledLearningUseForbidden||[]) lines.push(`  - verified-commercial-learning-forbidden=${forbidden}`);
  }
  if(context.mastery?.length) lines.push(`- production-confidence=${context.mastery.map(x=>x.domain+':PC'+Number(x.productionConfidenceLevel||1)).join(' | ')}`);
  if(context.playbook?.checklist?.length) lines.push(`- playbook=${context.playbook.checklist.join(' | ')}`);
  if(context.mastery?.length) lines.push(`- mastery=${context.mastery.map(x=>x.domain+':LV'+x.level).join(' | ')}`);
  return lines.join('\n');
}

// 메인 · C01-C08: 기존 학습/후보 비교 엔진에서 사용하는 검증 전용 계약.
// 게임 소스 수정이나 학습 승격은 하지 않는다. 실제 QA/런타임 근거 없는 PASS 금지.
const VIBE_CODING_REQUIREMENTS=Object.freeze(['C01','C02','C03','C04','C05','C06','C07','C08']);
const capabilityRows=value=>Array.isArray(value)?value:[];
const capabilityClean=value=>String(value??'').trim();
const capabilityEngine=value=>capabilityClean(value).toLowerCase();
const capabilityProof=(row={},revision='')=>{
  const proof=row?.proof||row?.verification||{};
  const sha=capabilityClean(row.sourceRevision||proof.sourceRevision);
  return /^[a-f0-9]{40}$/i.test(sha)&&(!revision||sha===revision)
    &&capabilityClean(row.evidenceId||proof.evidenceId)!==''
    &&capabilityClean(proof.independentQa).toUpperCase()==='PASS'
    &&capabilityClean(proof.regression).toUpperCase()==='PASS'
    &&capabilityClean(proof.runtime).toUpperCase()==='PASS'
    &&proof.actualPlatformRuntime===true
    &&proof.stale!==true&&proof.flaky!==true;
};
const capabilityResult=(id,pass,issues=[],details={})=>Object.freeze({
  id,status:pass?'VERIFIED':'BLOCKED',verified:pass,
  issues:Object.freeze([...new Set(issues)]),...details,
  countsAsReleasePass:false,authorityExpanded:false
});

export function composeVerifiedCodingRecipes(recipes=[],{engine='',genre='',sourceRevision=''}={}){
  const rows=capabilityRows(recipes);
  const issues=[];
  const found=new Map();
  if(!/^[a-f0-9]{40}$/i.test(capabilityClean(sourceRevision)))issues.push('EXACT_COMPOSITION_SOURCE_REVISION_REQUIRED');
  for(const r of rows){
    const id=capabilityClean(r?.id);
    if(!id||found.has(id)){issues.push('DUPLICATE_OR_MISSING_RECIPE_ID');continue;}
    if(!capabilityProof(r,sourceRevision)||r.verified!==true||
      capabilityEngine(r.engine)!==capabilityEngine(engine)||
      (genre&&capabilityEngine(r.genre)!==capabilityEngine(genre))||
      !capabilityClean(r.rollbackFingerprint)||
      !capabilityRows(r.permittedEditScope).length||
      !capabilityRows(r.preconditions).length||
      capabilityRows(r.preconditions).some(value=>typeof value!=='string'||!capabilityClean(value))||
      !['CONNECT_EXISTING_ACTION','REPLACE_EXACT_SCOPE'].includes(r.declarativeTransformation?.kind)||
      r.rawPatch||r.arbitraryCode){
      issues.push('UNVERIFIED_OR_INCOMPATIBLE_RECIPE:'+id);continue;
    }
    found.set(id,r);
  }
  if(rows.length<2)issues.push('TWO_RECIPES_REQUIRED');
  // Use explicit DFS frames so deep verified dependency chains cannot overflow the JS call stack.
  // Each recipe and dependency is visited at most once; preserve post-order and scope conflict detection.
  const ordered=[],visited=new Set(),visiting=new Set(),scopes=new Set();
  // [복합 조합] 상위 책임 범위와 하위 책임 범위의 중첩도 충돌이다.
  // 접두사 집합으로 깊은 조합에서도 전체 범위의 쌍별 비교를 하지 않는다.
  const ancestorScopes=new Set();
  for(const rootId of found.keys()){
    if(visited.has(rootId))continue;
    const stack=[{id:rootId,dependencies:capabilityRows(found.get(rootId).dependencies),next:0}];
    visiting.add(rootId);
    while(stack.length){
      const frame=stack[stack.length-1];
      if(frame.next<frame.dependencies.length){
        const dependencyId=capabilityClean(frame.dependencies[frame.next++]);
        if(visited.has(dependencyId))continue;
        if(visiting.has(dependencyId)){issues.push('CYCLIC_RECIPE_DEPENDENCY');continue;}
        const dependency=found.get(dependencyId);
        if(!dependency){issues.push('MISSING_RECIPE_DEPENDENCY:'+dependencyId);continue;}
        visiting.add(dependencyId);
        stack.push({id:dependencyId,dependencies:capabilityRows(dependency.dependencies),next:0});
        continue;
      }
      stack.pop();
      visiting.delete(frame.id);
      visited.add(frame.id);
      for(const rawScope of capabilityRows(found.get(frame.id).permittedEditScope)){
        const scope=typeof rawScope==='string'?rawScope.trim().replace(/\\/g,'/').replace(/\/+/g,'/'):'';
        const parts=scope.split('/');
        if(!scope||parts.some(part=>!part||part==='.'||part==='..')||/[?*\x00-\x1f]/.test(scope)||/^[A-Za-z]:/.test(scope)){
          issues.push('INVALID_EDIT_SCOPE:'+frame.id);continue;
        }
        if(scopes.has(scope)||ancestorScopes.has(scope))issues.push('EDIT_SCOPE_CONFLICT:'+scope);
        let prefix='';
        for(let i=0;i<parts.length-1;i++){
          prefix=prefix?prefix+'/'+parts[i]:parts[i];
          if(scopes.has(prefix))issues.push('EDIT_SCOPE_CONFLICT:'+prefix);
          ancestorScopes.add(prefix);
        }
        scopes.add(scope);
      }
      ordered.push(frame.id);
    }
  }
  return capabilityResult('C02',issues.length===0,issues,{
    order:Object.freeze(issues.length?[]:ordered),manualExecutionRequired:true,
    // 개별 기술의 검증은 통합 시스템의 동작 검증을 대신하지 않는다.
    compositionPlanOnly:true,combinedRuntimeVerified:false,automaticCodePromotion:false,
    requiredCombinedVerification:Object.freeze(['FRESH_INDEPENDENT_QA','INTEGRATED_RUNTIME','INTERFACE_REGRESSION','SAVE_AND_BALANCE_PRESERVATION'])
  });
}

// C06: 동일 시나리오/디바이스/예산으로 비교한 실제 QA 후보만 파레토 비교한다.
// 회귀가 하나라도 늘거나 기준 조건이 다르면 단순 속도가 빨라도 자동 승자로 선정하지 않는다.
export function chooseRegressionSafeVibeWinner(candidates=[],{sourceRevision='',benchmarkKey='',deviceClass='',modelFingerprint='',baselineId=''}={}){
  const rows=capabilityRows(candidates);
  const issues=[];
  if(!/^[a-f0-9]{40}$/i.test(capabilityClean(sourceRevision)))issues.push('EXACT_SOURCE_REVISION_REQUIRED');
  // 모델의 정확한 빌드와 측정 시나리오를 모두 고정한다. 기기와 예산만 같아도 다른 모델이면 비교 금지.
  if(!capabilityClean(benchmarkKey)||!capabilityClean(deviceClass)||
    !capabilityClean(modelFingerprint)||!capabilityClean(baselineId)){
    issues.push('FIXED_BENCHMARK_DEVICE_MODEL_AND_BASELINE_REQUIRED');
  }
  const eligible=rows.filter(c=>capabilityProof(c,sourceRevision)&&c.saveAndBalancePreserved===true&&
    c.sameTaskBudget===true&&c.benchmarkKey===benchmarkKey&&c.deviceClass===deviceClass&&
    c.modelFingerprint===modelFingerprint&&typeof c.id==='string'&&c.id===capabilityClean(c.id)&&c.id.length>0&&
    Number.isInteger(c.regressionCount)&&c.regressionCount>=0&&
    Number.isFinite(c.runtimeMs)&&c.runtimeMs>0&&
    Number.isFinite(c.peakMemoryMb)&&c.peakMemoryMb>0&&
    Number.isInteger(c.modelCalls)&&c.modelCalls>=0);
  const baseline=eligible.find(c=>c.id===baselineId);
  const ids=eligible.map(c=>c.id);
  const evidenceIds=eligible.map(c=>capabilityClean(c.evidenceId||c.proof?.evidenceId||c.verification?.evidenceId));
  // 재사용한 증거와 0ms/0MB 같은 무효 측정치를 실제 개선으로 계산하지 않는다.
  if(!baseline||eligible.length!==rows.length||new Set(ids).size!==ids.length||
    new Set(evidenceIds).size!==evidenceIds.length){
    issues.push('EXACT_PAIRED_CANDIDATE_EVIDENCE_REQUIRED');
  }
  // Winner-only tournament: a linear scan avoids sorting every candidate (O(n log n)).
  // Preserve the exact previous ordering by regressions, runtime, memory, calls, then ID.
  const betterThan=(a,b)=>a.regressionCount-b.regressionCount||
    a.runtimeMs-b.runtimeMs||a.peakMemoryMb-b.peakMemoryMb||
    a.modelCalls-b.modelCalls||a.id.localeCompare(b.id);
  let best=null,safeImprovementCount=0;
  if(baseline)for(const c of eligible){
    if(c.id===baselineId||c.regressionCount>baseline.regressionCount||
      c.runtimeMs>baseline.runtimeMs||c.peakMemoryMb>baseline.peakMemoryMb||
      c.modelCalls>baseline.modelCalls)continue;
    if(!(c.regressionCount<baseline.regressionCount||c.runtimeMs<baseline.runtimeMs||
      c.peakMemoryMb<baseline.peakMemoryMb||c.modelCalls<baseline.modelCalls))continue;
    safeImprovementCount++;
    if(!best||betterThan(c,best)<0)best=c;
  }
  const comparisonEvidenceComplete=issues.length===0;
  if(!best)issues.push('NO_REGRESSION_SAFE_MEASURED_IMPROVEMENT');
  const winner=issues.length?null:best;
  return capabilityResult('C06',issues.length===0,issues,{
    winnerId:winner?.id||null,baselineId:baseline?.id||null,eligibleCandidates:eligible.length,
    comparisonEvidenceComplete,safeImprovementCount:comparisonEvidenceComplete?safeImprovementCount:null,
    selectionDecision:winner?'PREFER_VERIFIED_CANDIDATE':comparisonEvidenceComplete?'RETAIN_BASELINE':'COLLECT_MATCHED_EVIDENCE',
    modelFingerprint:capabilityClean(modelFingerprint)||null,
    runtimeSpeedup:winner&&baseline?baseline.runtimeMs/winner.runtimeMs:null,
    memorySavedMb:winner&&baseline?baseline.peakMemoryMb-winner.peakMemoryMb:null,
    modelCallsSaved:winner&&baseline?baseline.modelCalls-winner.modelCalls:null,
    // 전달된 증거의 형식 검증만 수행한다. 실제 게임 성능이나 외부 CI 결과를 대신 증명하지 않는다.
    externalMeasurementVerified:false,comparisonOnly:true,automaticCodePromotion:false
  });
}

export function verifyVibeCausalGameplayContract(contract={},trace={}){
  const issues=[];
  const steps=['INPUT','STATE_TRANSITION','PHYSICS_OR_ANIMATION','COLLISION_OR_HIT','FEEDBACK_OR_REWARD'];
  if(!capabilityProof(trace,capabilityClean(contract.sourceRevision)))issues.push('EXACT_RUNTIME_PROOF_REQUIRED');
  if(!capabilityClean(contract.gameId)||!capabilityClean(contract.sourceRevision))issues.push('SOURCE_CONTRACT_REQUIRED');
  if(trace.gameId!==contract.gameId)issues.push('GAME_ID_MISMATCH');
  if(trace.authoritativeStateChanged!==true)issues.push('NO_AUTHORITATIVE_STATE_CHANGE');
  if(trace.saveAndBalancePreserved!==true)issues.push('PROTECTED_STATE_NOT_PRESERVED');
  const actual=capabilityRows(trace.events).map(e=>capabilityClean(e.kind));
  let index=-1;
  for(const step of steps){const next=actual.indexOf(step,index+1);if(next<0){issues.push('CAUSAL_STEP_MISSING_OR_ORDER:'+step);break;}index=next;}
  if(trace.multiplayer===true&&trace.serverAuthorityVerified!==true)issues.push('SERVER_AUTHORITY_REQUIRED');
  // 정밀 인과 리플레이 선택 시: 화면상의 타격 효과와 실제 서버 체력 변경은 별개다.
  // 모든 단계는 같은 input ID의 단조 시간 이벤트와 이전 단계 연결을 가져야 한다.
  if(contract.causalReplayRequired===true){
    const events=capabilityRows(trace.events);
    const actionId=capabilityClean(contract.actionId);
    const targetId=capabilityClean(contract.targetId);
    const maxLatency=Number(contract.maxLatencyMs);
    if(!actionId||!targetId||!Number.isFinite(maxLatency)||maxLatency<=0){
      issues.push('STRICT_CAUSAL_REPLAY_SPEC_REQUIRED');
    }
    if(events.length!==steps.length)issues.push('UNEXPECTED_OR_MISSING_CAUSAL_EVENT');
    let previous=null;
    const uniqueEventIds=new Set();
    for(let i=0;i<events.length;i++){
      const event=events[i];
      if(!event||event.kind!==steps[i]||event.actionId!==actionId||
        (typeof event.eventId!=='string'||!capabilityClean(event.eventId))||
        !Number.isFinite(event.timestampMs)||event.timestampMs<0||
        (i===0?event.causedBy!==null:event.causedBy!==previous?.eventId)||
        (previous&&event.timestampMs<=previous.timestampMs)){
        issues.push('UNBOUND_OR_OUT_OF_ORDER_CAUSAL_EVENT:'+i);
      }
      if(event?.eventId&&uniqueEventIds.has(event.eventId))issues.push('DUPLICATE_CAUSAL_EVENT_ID:'+i);
      if(event?.eventId)uniqueEventIds.add(event.eventId);
      previous=event;
    }
    const start=events[0],last=events.at(-1),hit=events[3];
    if(!Number.isFinite(start?.timestampMs)||!Number.isFinite(last?.timestampMs)||
      last.timestampMs-start.timestampMs>maxLatency){
      issues.push('CAUSAL_LATENCY_BUDGET_EXCEEDED');
    }
    if(hit?.targetId!==targetId||hit?.collisionVerified!==true||
      hit?.authority!=='SERVER'&&trace.multiplayer===true||
      !Number.isFinite(hit.beforeHp)||!Number.isFinite(hit.afterHp)||
      hit.beforeHp<=hit.afterHp||hit.afterHp<0){
      issues.push('NO_AUTHORITATIVE_TARGET_DAMAGE');
    }
    if(last?.targetId!==targetId||last?.reportedHp!==hit?.afterHp){
      issues.push('FEEDBACK_NOT_BOUND_TO_ACTUAL_DAMAGE');
    }
  }
  return capabilityResult('C05',issues.length===0,issues,{observedSteps:Object.freeze(actual)});
}

export function buildVerifiedVibeCapabilityLedger(attempts=[]){
  const domains=new Map(),seen=new Set(),comparisons=new Map();
  for(const a of capabilityRows(attempts)){
    const evidenceId=capabilityClean(a?.evidenceId);
    if(!evidenceId||seen.has(evidenceId))continue;
    const domain=capabilityClean(a.domain),genre=capabilityClean(a.genre),platform=capabilityClean(a.platform);
    const result=capabilityClean(a.result).toUpperCase();
    if(!domain||!genre||!['WEB','ROBLOX'].includes(platform)||!['PASS','FAIL'].includes(result))continue;
    if(!/^[a-f0-9]{40}$/i.test(capabilityClean(a.sourceRevision))||
      a.independentQaRecorded!==true||a.regressionRecorded!==true||
      !capabilityClean(a.benchmarkVersion))continue;
    if(a.infrastructureFailure===true||a.proof?.stale===true||a.proof?.flaky===true)continue;
    if(result==='PASS'&&!capabilityProof(a))continue;
    // Invalid earlier rows must not reserve an evidence ID and suppress a later attested attempt.
    seen.add(evidenceId);
    const key=[domain,genre,platform,a.benchmarkVersion].join('|');
    const row=domains.get(key)||{domain,genre,platform,benchmarkVersion:a.benchmarkVersion,pass:0,fail:0,holdoutPass:0,holdoutTotal:0,modelFreePass:0,regressions:0};
    row[result==='PASS'?'pass':'fail']++;
    if(a.holdout===true){row.holdoutTotal++;if(result==='PASS')row.holdoutPass++;}
    if(result==='PASS'&&a.modelCalls===0)row.modelFreePass++;
    if(a.regressionDetected===true)row.regressions++;
    domains.set(key,row);
    // [성장 측정] 같은 과제·동일 검증 계약의 전후 증거만 비교한다. 단순 누적 성공률은 성장 증거가 아니다.
    const proof=a.proof||{},role=upper(a.comparisonRole),pairId=clean(a.comparisonId);
    const taskClass=clean(a.taskClass),taskFingerprint=clean(a.taskFingerprint),gameId=clean(a.gameId);
    const contract=clean(a.comparisonContractDigest);
    if(!pairId||!taskClass||!taskFingerprint||!gameId||!['BEFORE','AFTER'].includes(role)
      ||!(/^[a-f0-9]{64}$/i.test(contract))||proof.evidenceId!==evidenceId
      ||proof.sourceRevision!==a.sourceRevision||proof.outcome!==result
      ||proof.comparisonId!==pairId||proof.comparisonRole!==role
      ||proof.comparisonContractDigest!==contract||proof.actualPlatformRuntime!==true
      ||!['PASS','FAIL'].includes(proof.independentQa)||!['PASS','FAIL'].includes(proof.regression)
      ||!['PASS','FAIL'].includes(proof.runtime)
      ||a.saveAndBalancePreserved!==true
      ||!Number.isSafeInteger(a.generationAttempts)||a.generationAttempts<1
      ||typeof a.firstCandidatePass!=='boolean'||(a.firstCandidatePass&&(result!=='PASS'||a.generationAttempts!==1))
      ||typeof a.repeatedFailure!=='boolean')continue;
    const pairKey=JSON.stringify([key,pairId,gameId,taskClass,taskFingerprint,contract]);
    const pair=comparisons.get(pairKey)||{key,pairId,before:null,after:null,ambiguous:false};
    const slot=role.toLowerCase();
    if(pair[slot])pair.ambiguous=true;
    else pair[slot]={evidenceId,sourceRevision:a.sourceRevision,pass:result==='PASS',
      firstCandidatePass:a.firstCandidatePass,repeatedFailure:a.repeatedFailure,
      generationAttempts:a.generationAttempts,regressionDetected:a.regressionDetected===true||proof.regression==='FAIL'};
    comparisons.set(pairKey,pair);
  }
  const growthByDomain=new Map();
  for(const pair of comparisons.values()){
    if(pair.ambiguous||!pair.before||!pair.after||pair.before.sourceRevision===pair.after.sourceRevision)continue;
    const list=growthByDomain.get(pair.key)||[];
    list.push(pair);growthByDomain.set(pair.key,list);
  }
  return Object.freeze([...domains.entries()].map(([key,row])=>{
    const pairs=growthByDomain.get(key)||[];
    const metrics=slot=>pairs.length?{
      passRate:pairs.filter(p=>p[slot].pass).length/pairs.length,
      firstCandidatePassRate:pairs.filter(p=>p[slot].firstCandidatePass).length/pairs.length,
      repeatedFailureRate:pairs.filter(p=>p[slot].repeatedFailure).length/pairs.length,
      regressionRate:pairs.filter(p=>p[slot].regressionDetected).length/pairs.length,
      averageGenerationAttempts:pairs.reduce((n,p)=>n+p[slot].generationAttempts,0)/pairs.length
    }:null;
    const before=metrics('before'),after=metrics('after');
    const delta=before?Object.fromEntries(Object.keys(before).map(name=>[name,after[name]-before[name]])):null;
    const growth=Object.freeze({matchedPairs:pairs.length,before,after,delta,
      status:pairs.length>=3?'MATCHED_OBSERVATIONS':pairs.length?'INSUFFICIENT_MATCHED_SAMPLES':'NO_MATCHED_EVIDENCE',
      evidencePairs:Object.freeze(pairs.map(p=>({comparisonId:p.pairId,before:p.before.evidenceId,after:p.after.evidenceId}))
        .sort((a,b)=>a.comparisonId.localeCompare(b.comparisonId)||a.before.localeCompare(b.before)).slice(0,128)),
      learningImprovementProven:false,authorityExpanded:false});
    return Object.freeze({
    ...row,attempts:row.pass+row.fail,
    verifiedPassRate:row.pass/(row.pass+row.fail),
    holdoutPassRate:row.holdoutTotal?row.holdoutPass/row.holdoutTotal:null,
    regressionRate:row.regressions/(row.pass+row.fail),
    modelFreeRate:row.modelFreePass/(row.pass+row.fail),
    confidence:'EVIDENCE_ONLY',growth
  });}));
}

export function assessVibeCodingCapabilities({recipes=[],attempts=[],failures=[],causalContract={},causalTrace={},candidates=[],transfers=[],holdouts=[],engine='',genre='',sourceRevision='',optimizationBenchmark=null}={}){
  const valid=capabilityRows(recipes).filter(r=>capabilityProof(r,sourceRevision)&&r.verified===true
    &&capabilityEngine(r.engine)===capabilityEngine(engine)
    &&(!genre||capabilityEngine(r.genre)===capabilityEngine(genre))
    &&capabilityRows(r.permittedEditScope).length
    &&capabilityRows(r.preconditions).length&&capabilityClean(r.rollbackFingerprint));
  const c01=capabilityResult('C01',valid.length>0,valid.length?[]:['NO_SOURCE_BOUND_VERIFIED_RECIPE'],
    {eligibleRecipeIds:Object.freeze(valid.map(r=>r.id)),automaticPromotion:false});
  const c02=composeVerifiedCodingRecipes(recipes,{engine,genre,sourceRevision});
  const ledger=buildVerifiedVibeCapabilityLedger(attempts);
  const c03=capabilityResult('C03',ledger.length>0,ledger.length?[]:['NO_ATTESTED_BENCHMARKS'],{ledger});
  // [인과 디버깅] 같은 게임·실패·검사에서 재현 실패와 수정 성공을 연결한다.
  // 검증 완료 표시만으로 오류 원인이 해결됐다고 학습하지 않는다.
  const verifiedFailures=[],seenRepairEvidence=new Set(),seenReproductions=new Set();
  for(const f of capabilityRows(failures)){
    const red=f?.beforeRepair,green=f?.afterRepair;
    const game=capabilityClean(f?.gameId),signature=capabilityClean(f?.failureSignature);
    const test=capabilityClean(f?.preventiveTest),reproduction=capabilityClean(f?.reproductionId);
    const beforeId=capabilityClean(red?.evidenceId),afterId=capabilityClean(green?.evidenceId);
    const beforeSha=capabilityClean(red?.sourceRevision),afterSha=capabilityClean(green?.sourceRevision);
    const reproductionKey=[game,signature,reproduction].join('|');
    if(!game||!signature||!test||!reproduction||seenReproductions.has(reproductionKey)||
      !capabilityClean(f?.responsibleScope)||f.reproduced!==true||f.regressionTestRed!==true||
      f.regressionTestGreen!==true||!capabilityProof(f,sourceRevision)||
      !/^[a-f0-9]{40}$/i.test(beforeSha)||beforeSha===afterSha||afterSha!==capabilityClean(f.sourceRevision||f.proof?.sourceRevision||f.verification?.sourceRevision)||
      !beforeId||!afterId||beforeId===afterId||seenRepairEvidence.has(beforeId)||seenRepairEvidence.has(afterId)||
      red?.result!=='FAIL'||green?.result!=='PASS'||red?.independentQaRecorded!==true||
      !capabilityProof(green,afterSha)||green?.protectedStatePreserved!==true||
      [red,green].some(row=>row?.gameId!==game||row?.failureSignature!==signature||
        row?.testId!==test||row?.reproductionId!==reproduction||row?.stale===true||row?.flaky===true))continue;
    seenRepairEvidence.add(beforeId);seenRepairEvidence.add(afterId);seenReproductions.add(reproductionKey);
    verifiedFailures.push(f);
  }
  const c04=capabilityResult('C04',verifiedFailures.length>0,verifiedFailures.length?[]:['RED_GREEN_CAUSAL_FAILURE_REQUIRED','MATCHED_REPRODUCTION_AND_INDEPENDENT_REPAIR_EVIDENCE_REQUIRED'],
    {preventions:Object.freeze(verifiedFailures.map(f=>({failureSignature:f.failureSignature,preventiveTest:f.preventiveTest}))),automaticRepairAuthorized:false});
  const c05=verifyVibeCausalGameplayContract(causalContract,causalTrace);
  // [최적 후보 선택] 고정 비교 조건이 없는 과거 방식으로는 승자를 확정하지 않는다.
  // 모든 호출을 동일 기존 비교 함수에 연결해 저장·밸런스·회귀·비용 보호를 유지한다.
  const c06=chooseRegressionSafeVibeWinner(candidates,{...(optimizationBenchmark||{}),sourceRevision});
  // [교차 응용] 다른 게임의 독립 실행 증거만 인정한다. 원본 코드 복사나 과거 PASS 전이는 허용하지 않는다.
  const goodTransfers=[],transferIds=new Set(),targetEvidenceIds=new Set();
  for(const t of capabilityRows(transfers)){
    const id=capabilityClean(t?.id),source=t?.sourceProof,target=t?.targetProof;
    const sourceGame=capabilityClean(source?.gameId),targetGame=capabilityClean(target?.gameId);
    const sourceGenre=capabilityEngine(t?.sourceGenre),targetGenre=capabilityEngine(t?.targetGenre);
    const sourceEngine=capabilityEngine(source?.engine),targetEngine=capabilityEngine(target?.engine);
    const sourceEvidence=capabilityClean(source?.evidenceId||source?.proof?.evidenceId||source?.verification?.evidenceId);
    const targetEvidence=capabilityClean(target?.evidenceId||target?.proof?.evidenceId||target?.verification?.evidenceId);
    if(!id||transferIds.has(id)||!sourceGame||!targetGame||sourceGame===targetGame||
      !sourceGenre||!targetGenre||sourceGenre===targetGenre||
      capabilityEngine(source?.genre)!==sourceGenre||capabilityEngine(target?.genre)!==targetGenre||
      !['web','roblox','unity'].includes(sourceEngine)||!['web','roblox','unity'].includes(targetEngine)||
      (sourceEngine!==targetEngine&&t.nativeAdaptationVerified!==true)||
      !capabilityProof(source)||!capabilityProof(target,sourceRevision)||
      !sourceEvidence||!targetEvidence||sourceEvidence===targetEvidence||targetEvidenceIds.has(targetEvidence)||
      t.preconditionsMatch!==true||t.protectedStatePreserved!==true)continue;
    transferIds.add(id);targetEvidenceIds.add(targetEvidence);goodTransfers.push(t);
  }
  const c07=capabilityResult('C07',goodTransfers.length>0,goodTransfers.length?[]:['BOTH_GENRES_REQUIRE_QA','DISTINCT_GAME_AND_FRESH_TARGET_EVIDENCE_REQUIRED'],{
    eligibleTransfers:Object.freeze(goodTransfers.map(t=>t.id))
  });
  const eligibleHoldouts=capabilityRows(holdouts).filter(h=>h.blind===true&&h.fixedTasks===true&&
    h.modelCalls===0&&h.unseenFingerprint===true&&capabilityProof(h,sourceRevision));
  const c08=capabilityResult('C08',eligibleHoldouts.length>0,eligibleHoldouts.length?[]:['MODEL_FREE_HOLDOUT_RUNTIME_REQUIRED'],{
    tested:eligibleHoldouts.length,success:eligibleHoldouts.filter(h=>h.result==='PASS').length,
    passRate:eligibleHoldouts.length?eligibleHoldouts.filter(h=>h.result==='PASS').length/eligibleHoldouts.length:null
  });
  return Object.freeze({version:1,requirements:Object.freeze({
    C01:c01,C02:c02,C03:c03,C04:c04,C05:c05,C06:c06,C07:c07,C08:c08
  }),allVerified:VIBE_CODING_REQUIREMENTS.every(id=>({C01:c01,C02:c02,C03:c03,C04:c04,C05:c05,C06:c06,C07:c07,C08:c08})[id].verified),
    authorityExpanded:false,sourceMutationAuthorized:false});
}


// [학습] WEB/ROBLOX 검증된 실제 게임 소스 변경과 플레이테스트에서만 AST 개념을 축적한다.
// 결과가 없는 후보, 이전 소스의 테스트, 외부 원문, 라이선스가 불확실한 자료는 학습 승격 금지.
function normalizeAlgorithmEvolutionMemory(input={}){
  return {version:1,concepts:Array.isArray(input?.concepts)?input.concepts.slice(-128):[],
    failures:Array.isArray(input?.failures)?input.failures.slice(-128):[],
    seenEvidenceIds:uniq(input?.seenEvidenceIds||[]).slice(-1024)};
}
const ALGORITHM_LICENSES=new Set(['OWN_WORK','MIT','Apache-2.0','BSD-2-Clause','BSD-3-Clause','ISC','CC0-1.0','PUBLIC_DOMAIN']);
function permittedAlgorithmAST(ast){
  if(!Array.isArray(ast))return false;
  const arity={param:2,const:2,'+':3,'-':3,'*':3,'/':3,'%':3,
    min:3,max:3,gt:3,lt:3,abs:2,floor:2,round:2,neg:2,select:4};
  let count=0;
  const stack=[[ast,0]],seen=new Set();
  while(stack.length){
    const [node,level]=stack.pop(),op=node?.[0];
    if(!Array.isArray(node)||seen.has(node)||node.length!==arity[op]||
       level>4||++count>39)return false;
    seen.add(node);
    if(op==='param'&&(!Number.isInteger(node[1])||node[1]<0||node[1]>2))return false;
    if(op==='const'&&(!Number.isFinite(node[1])||Math.abs(node[1])>1000))return false;
    if(op!=='param'&&op!=='const')for(let i=1;i<node.length;i++)stack.push([node[i],level+1]);
  }
  return true;
}
export function applyVerifiedAlgorithmEvolution(stateInput={},queueInput={}){
  const state=createMasteryState(stateInput);
  const memory=normalizeAlgorithmEvolutionMemory(state.algorithmEvolutionMemory);
  const seen=new Set(memory.seenEvidenceIds);
  let added=0,negative=0,rejected=0;
  const records=Array.isArray(queueInput?.algorithmEvolutionEvidence)
    ?queueInput.algorithmEvolutionEvidence.slice(-500):[];
  for(const row of records){
    const id=clean(row?.evidenceId||row?.proof?.evidenceId),revision=clean(row?.sourceRevision);
    if(!id||seen.has(id))continue;
    const platform=upper(row.platform),strategy=clean(row.searchStrategy);
    if(!['WEB','ROBLOX'].includes(platform)||!['BOUNDED_AST_EVOLUTION_CEGIS','BOUNDED_ENUMERATIVE_CEGIS'].includes(strategy)
      ||!clean(row.gameId)||!clean(row.domain)||!capabilityProof(row,revision)
      ||row.proof?.sourceRevision!==revision||row.proof?.evidenceId!==id
      ||!Number.isSafeInteger(row.playtestRunId)||row.playtestRunId<=0
      ||row.gameSourceChanged!==true||row.playtestSourceRevision!==revision
      ||row.saveAndBalancePreserved!==true||row.actualGamePlaytest!==true
      ||!Number.isInteger(row.heldOutCases)||row.heldOutCases<2
      ||!Number.isInteger(row.regressionCount)||row.regressionCount<0
      ||row.license&&!ALGORITHM_LICENSES.has(row.license)
      ||row.referenceUrl&&(!/^https:\/\/(?:github\.com|arxiv\.org|doi\.org)\//.test(row.referenceUrl)
        ||!row.license)||!['PASS','FAIL'].includes(upper(row.result))){
      rejected++;continue;
    }
    const shared={id,gameId:clean(row.gameId),platform,domain:upper(row.domain),
      searchStrategy:strategy,sourceRevision:revision,license:row.license||'OWN_WORK',
      proof:{...row.proof,evidenceId:id,sourceRevision:revision},
      benchmarkKey:clean(row.benchmarkKey),regressionCount:row.regressionCount,
      playtestRunId:row.playtestRunId};
    if(upper(row.result)==='PASS'&&row.regressionCount===0&&permittedAlgorithmAST(row.ast)){
      const concept={...shared,ast:row.ast,verified:true,
        playtestRunId:row.playtestRunId||null};
      memory.concepts=memory.concepts.filter(old=>old.id!==id&&!(old.gameId===concept.gameId
        &&old.platform===concept.platform&&old.domain===concept.domain
        &&old.sourceRevision===concept.sourceRevision&&old.searchStrategy===concept.searchStrategy
        &&clean(old.benchmarkKey)===concept.benchmarkKey));
      memory.concepts.push(concept);added++;
    }else if(upper(row.result)==='FAIL'&&row.reproduced===true
      &&row.infrastructureFailure!==true
      &&!['INFRASTRUCTURE_CONTRACT_FAILURE','RUNNER_OR_INFRASTRUCTURE_FAILURE',
        'RESERVATION_OR_LOCK_CONTENTION','EXTERNAL_SERVICE_OR_CREDENTIAL_FAILURE',
        'CENTRAL_POLICY_OR_SHARED_CONTEXT_MISMATCH','SECURITY_OR_AUTHORITY_BOUNDARY'].includes(upper(row.failureClass))
      &&clean(row.counterexampleId)&&clean(row.failureSignature)){
      memory.failures.push({...shared,counterexampleId:clean(row.counterexampleId),
        failureSignature:clean(row.failureSignature),failureClass:upper(row.failureClass)});negative++;
    }else{rejected++;continue;}
    seen.add(id);
  }
  memory.concepts=memory.concepts.slice(-128);
  memory.failures=memory.failures.slice(-128);
  memory.seenEvidenceIds=[...seen].slice(-1024);
  state.algorithmEvolutionMemory=memory;
  if(added||negative)state.updatedAt=new Date().toISOString();
  return {state,added,negative,rejected};
}
export function retrieveVerifiedAlgorithmConcepts({stateInput={},platform='',domain='',gameId='',max=8,includeEvidence=false,parameterCount=null,benchmarkKey=''}={}){
  const memory=normalizeAlgorithmEvolutionMemory(stateInput?.algorithmEvolutionMemory);
  const platformKey=upper(platform),domainKey=upper(domain),gameKey=clean(gameId);
  const blocked=[];
  const scoped=parameterCount!==null,benchmark=clean(benchmarkKey);
  if(!['WEB','ROBLOX'].includes(platformKey)||!domainKey
    ||(scoped&&(!Number.isInteger(parameterCount)||parameterCount<1||parameterCount>3)))
    return includeEvidence?{concepts:[],blocked}:[];
  // [실패 예방] 검증된 반례와 성공 기록의 게임·플랫폼·도메인·리비전·전략·벤치마크가
  // 모두 일치할 때만 해당 개념의 재사용을 막는다. 새 후보 합성과 독립 QA는 계속한다.
  const valid=row=>row&&clean(row.id)&&clean(row.gameId)&&['WEB','ROBLOX'].includes(row.platform)
    &&row.domain===domainKey&&capabilityProof(row,row.sourceRevision)
    &&row.proof?.sourceRevision===row.sourceRevision&&row.proof?.evidenceId===row.id
    &&row.retrievalEligible!==false&&!row.quarantineReason&&row.infrastructureFailure!==true
    &&ALGORITHM_LICENSES.has(row.license||'OWN_WORK');
  const key=row=>JSON.stringify([row.gameId,row.platform,row.domain,row.sourceRevision,row.searchStrategy,row.benchmarkKey]);
  const failures=new Map();
  for(const row of memory.failures){
    if(!valid(row)||!clean(row.benchmarkKey)||!clean(row.searchStrategy)
      ||!clean(row.counterexampleId)||!clean(row.failureSignature)
      ||!Number.isInteger(row.regressionCount)||row.regressionCount<0
      ||['INFRASTRUCTURE_CONTRACT_FAILURE','RUNNER_OR_INFRASTRUCTURE_FAILURE',
        'RESERVATION_OR_LOCK_CONTENTION','EXTERNAL_SERVICE_OR_CREDENTIAL_FAILURE',
        'CENTRAL_POLICY_OR_SHARED_CONTEXT_MISMATCH','SECURITY_OR_AUTHORITY_BOUNDARY'].includes(upper(row.failureClass)))continue;
    const k=key(row),ids=failures.get(k)||new Set();
    ids.add(row.id);failures.set(k,ids);
  }
  const eligible=memory.concepts.filter(row=>{
    if(!valid(row)||row.verified!==true||row.regressionCount!==0||!permittedAlgorithmAST(row.ast))return false;
    // [교차 응용] 현재 함수가 제공하지 않는 인자에 의존하는 식은 가져오지 않는다.
    // 검증된 순수 수치식만 후보 씨앗으로 전달하며 새 게임의 예제/숨은 입력 검사는 필수다.
    if(scoped){
      const pending=[row.ast];
      while(pending.length){
        const node=pending.pop();
        if(node[0]==='param'&&node[1]>=parameterCount)return false;
        if(node[0]!=='param'&&node[0]!=='const')pending.push(...node.slice(1));
      }
    }
    const counterexamples=clean(row.benchmarkKey)?failures.get(key(row)):null;
    if(counterexamples?.size){
      blocked.push({knowledgeId:row.id,failureEvidenceIds:[...counterexamples].sort()});
      return false;
    }
    return true;
  }).sort((a,b)=>(scoped?Number(b.platform===platformKey)-Number(a.platform===platformKey):0)
    ||Number(Boolean(benchmark)&&b.benchmarkKey===benchmark)-Number(Boolean(benchmark)&&a.benchmarkKey===benchmark)
    ||Number(Boolean(gameKey)&&b.gameId===gameKey)-Number(Boolean(gameKey)&&a.gameId===gameKey)
    ||Number(b.platform===platformKey)-Number(a.platform===platformKey)||a.id.localeCompare(b.id));
  const seen=new Set(),seenAst=new Set();
  const concepts=eligible.filter(row=>{
    const astKey=JSON.stringify(row.ast);
    if(seen.has(row.id)||(scoped&&seenAst.has(astKey)))return false;
    seen.add(row.id);seenAst.add(astKey);return true;
  }).slice(0,Math.max(0,Math.min(8,max))).map(row=>({
    verified:true,ast:row.ast,proof:row.proof,originPlatform:row.platform,
    evidenceId:row.id,sourceRevision:row.sourceRevision,
    requiresFreshHoldoutAndRuntimeQa:true,sourceWriteAuthorized:false
  }));
  return includeEvidence?{concepts,blocked:blocked.sort((a,b)=>a.knowledgeId.localeCompare(b.knowledgeId))}:concepts;
}
export function preferVerifiedAlgorithmStrategy({stateInput={},platform='',domain='',benchmarkKey=''}={}){
  const memory=normalizeAlgorithmEvolutionMemory(stateInput?.algorithmEvolutionMemory);
  const platformKey=upper(platform),domainKey=upper(domain),benchmark=clean(benchmarkKey);
  const strategies=['BOUNDED_AST_EVOLUTION_CEGIS','BOUNDED_ENUMERATIVE_CEGIS'];
  // [전략 자가학습] 정식 저장소의 기록도 검색 시 다시 검증한다.
  // 같은 게임/리비전/전략의 반복 검사는 한 번만 계산하며 반례가 있으면 성공보다 우선한다.
  const byRevision=new Map(),byId=new Map(),conflicts=new Set();
  for(const [records,passed] of [[memory.concepts,true],[memory.failures,false]]){
    for(const row of records){
      const id=clean(row?.id),revision=clean(row?.sourceRevision);
      if(!['WEB','ROBLOX'].includes(platformKey)||!domainKey
        ||!row||!id||!clean(row.gameId)||row.platform!==platformKey||row.domain!==domainKey
        ||(benchmark&&clean(row.benchmarkKey)!==benchmark)
        ||!strategies.includes(row.searchStrategy)||!capabilityProof(row,revision)
        ||row.proof?.sourceRevision!==revision||row.proof?.evidenceId!==id
        ||row.retrievalEligible===false||row.quarantineReason||row.infrastructureFailure===true
        ||!ALGORITHM_LICENSES.has(row.license||'OWN_WORK')
        ||(!passed&&['INFRASTRUCTURE_CONTRACT_FAILURE','RUNNER_OR_INFRASTRUCTURE_FAILURE',
          'RESERVATION_OR_LOCK_CONTENTION','EXTERNAL_SERVICE_OR_CREDENTIAL_FAILURE',
          'CENTRAL_POLICY_OR_SHARED_CONTEXT_MISMATCH','SECURITY_OR_AUTHORITY_BOUNDARY'].includes(upper(row.failureClass)))
        ||!Number.isInteger(row.regressionCount)||row.regressionCount<0
        ||(passed?(row.verified!==true||row.regressionCount!==0||!permittedAlgorithmAST(row.ast)):
          (!clean(row.counterexampleId)||!clean(row.failureSignature))))continue;
      const key=JSON.stringify([row.gameId,revision,row.searchStrategy]);
      const previous=byId.get(id);
      if(previous&&(previous.key!==key||previous.passed!==passed)){conflicts.add(id);continue;}
      if(!previous)byId.set(id,{key,passed,id,strategy:row.searchStrategy,
        failureSignature:passed?'':clean(row.failureSignature)});
    }
  }
  for(const row of byId.values()){
    if(conflicts.has(row.id))continue;
    const previous=byRevision.get(row.key);
    if(!previous||(!row.passed&&previous.passed)
      ||(row.passed===previous.passed&&row.id.localeCompare(previous.id)<0))
      byRevision.set(row.key,row);
  }
  const rows=[...byRevision.values()];
  const scores=strategies.map(strategy=>{
    const samples=rows.filter(r=>r.strategy===strategy);
    const success=samples.filter(r=>r.passed).length;
    const failures=samples.length-success;
    return {strategy,samples:samples.length,success,failures,
      score:(success+1)/(samples.length+2),
      evidenceIds:samples.map(r=>r.id).sort()};
  });
  // 충분한 독립 변경 경험과 성공 우위가 없으면 기존 후보 탐색을 계속한다.
  const eligible=scores.filter(row=>row.samples>=3&&row.success>row.failures)
    .sort((a,b)=>b.score-a.score||b.samples-a.samples||a.strategy.localeCompare(b.strategy));
  // [실패 경험 재사용] 같은 벤치마크의 독립 리비전에서 같은 실패가 반복될 때만
  // 다른 탐색 계열을 먼저 시도하도록 권고한다. 성공 검증이나 기존 계열의 금지는 아니다.
  const repeated=[];
  if(benchmark)for(const strategy of strategies){
    const grouped=new Map();
    for(const row of rows.filter(r=>r.strategy===strategy&&!r.passed)){
      const group=grouped.get(row.failureSignature)||[];
      group.push(row.id);grouped.set(row.failureSignature,group);
    }
    for(const [signature,ids] of grouped)if(ids.length>=2)
      repeated.push({strategy,signature,evidenceIds:ids.sort()});
  }
  repeated.sort((a,b)=>b.evidenceIds.length-a.evidenceIds.length||
    a.strategy.localeCompare(b.strategy)||a.signature.localeCompare(b.signature));
  const adverse=new Set(repeated.map(row=>row.strategy));
  const alternate=adverse.size===1?strategies.find(strategy=>!adverse.has(strategy)):null;
  // 기존의 검증된 성공 우위를 우선한다. 실패만으로 다른 계열이 검증됐다고 표시하지 않는다.
  const advisoryStrategy=eligible.length?null:alternate||null;
  return {strategy:eligible[0]?.strategy||null,eligible:eligible.length>0,
    evidenceIds:eligible[0]?.evidenceIds||[],
    benchmarkKey:benchmark,advisoryStrategy,repeatedFailures:repeated,
    selectionReason:eligible.length?'VERIFIED_SUCCESS_RANKING':advisoryStrategy?'REPEATED_BENCHMARK_FAILURE':'INSUFFICIENT_EVIDENCE',
    evidenceOnly:true,sourceWriteAuthorized:false,scores};
}

// 메인 · 자율 고도화는 검증된 실패와 회귀의 원인별 연습·실험 과제만 기존 큐에 제공한다.
// 추가 파이프라인/소스 쓰기/품질 게이트 우회 없이 고정 예산과 증거 기반으로 선택한다.
export function planVibeAutonomousImprovement({stateInput={},capabilityEvidence=null,maxProposals=4}={}){
  const state=createMasteryState(stateInput);
  const cap=Math.min(4,Math.max(1,Number.isInteger(maxProposals)?maxProposals:4));
  const suggestions=new Map();
  const add=(id,priority,kind,domains,reason,fingerprint,measurement=null)=>{
    const safeId=clean(id).replace(/[^a-zA-Z0-9._-]/g,'-').slice(0,100);
    const validDomains=uniq(domains).filter(domain=>state.domains[domain]);
    if(!safeId||!validDomains.length||suggestions.has(safeId))return;
    suggestions.set(safeId,Object.freeze({
      id:safeId,priority,kind,domains:Object.freeze(validDomains),reason,
      sourceFailure:clean(fingerprint)||null,practiceOnly:true,
      ...(measurement?{measurement:Object.freeze(measurement)}:{}),
      independentQaRequired:true,automaticSourceWrite:false,automaticPromotion:false,
      productionPreemptible:true,countsAsProductionPass:false
    }));
  };
  for(const [signature,row] of Object.entries(state.failureSignatures||{})){
    const count=Number(row?.count)||0;
    if(!Number.isInteger(count)||count<2)continue;
    add('causal-prevention-'+hash(signature),Math.min(100,count*8+20),
      'REPRO_DRILL',row.domains||[],'REPEATED_VERIFIED_FAILURE',signature);
  }
  for(const [key,row] of Object.entries(state.regressionHotspots?.entries||{})){
    const risk=hotspotRisk(row),failures=Number(row?.verifiedRegressionFailures)||0;
    if(failures<2||risk.level==='LOW'||!clean(row?.name)||!clean(row?.gameId))continue;
    const domain=(row?.kind==='SYSTEM'&&state.domains[upper(row.name)])?upper(row.name):
      (state.domains.DEBUGGING?'DEBUGGING':'RECOVERY');
    add('regression-hotspot-'+hash(key),Math.min(95,failures*6+25),
      'PREVIOUS_RESULT_COMPARISON_DRILL',[domain],'VERIFIED_GAME_REGRESSION_HOTSPOT',row.lastFailureEvidence);
  }
  const attempts=capabilityEvidence?.attempts;
  if(Array.isArray(attempts)&&attempts.length){
    const ledger=buildVerifiedVibeCapabilityLedger(attempts);
    for(const row of ledger){
      // [취약 능력 훈련] 전후 짝이 충분하면 최신 비교 결과를 우선하고, 없으면 기존 관측 지표를 사용한다.
      const matched=row.growth?.matchedPairs>=3&&row.growth?.after;
      const samples=matched?row.growth.matchedPairs:row.attempts;
      const passRate=matched?matched.passRate:row.verifiedPassRate;
      const regressionRate=matched?matched.regressionRate:row.regressionRate;
      const repeatRate=matched?matched.repeatedFailureRate:0;
      const firstPass=matched?matched.firstCandidatePassRate:null;
      if(samples<3||passRate>=0.7&&regressionRate===0&&repeatRate===0&&(firstPass===null||firstPass>=0.7))continue;
      const domain=upper(row.domain);
      if(!state.domains[domain])continue;
      const focus=regressionRate>0?'REGRESSION':repeatRate>0?'REPEATED_FAILURE':
        passRate<0.7?'TASK_SUCCESS':'FIRST_CANDIDATE_SUCCESS';
      add('capability-benchmark-'+hash([domain,row.genre,row.platform,row.benchmarkVersion].join('|')),
        Math.min(90,35+Math.round((1-passRate)*40)+Math.round(regressionRate*15)+Math.round(repeatRate*10)),
        'HYPOTHESIS_FALSIFICATION_DRILL',[domain],
        'MEASURED_UNDERPERFORMING_CAPABILITY',row.benchmarkVersion,
        {platform:lower(row.platform),benchmarkVersion:row.benchmarkVersion,samples,focus,
          basis:matched?'MATCHED_AFTER_OBSERVATIONS':'VERIFIED_CAPABILITY_LEDGER'});
    }
  }
  const failures=state.algorithmEvolutionMemory?.failures||[];
  const grouped=new Map();
  for(const record of failures){
    const key=record.platform+'|'+record.domain+'|'+record.failureSignature;
    grouped.set(key,[...(grouped.get(key)||[]),record]);
  }
  for(const [key,records] of grouped){
    if(records.length<2)continue;
    add('algorithm-counterexample-'+hash(key),Math.min(94,45+records.length*9),
      'COUNTEREXAMPLE_REPRODUCTION_DRILL',
      state.domains[records[0].domain]?[records[0].domain]:['DEBUGGING'],
      'REPEATED_ATTESTED_ALGORITHM_COUNTEREXAMPLE',records.at(-1).counterexampleId);
  }
  const ranked=[...suggestions.values()].sort((a,b)=>b.priority-a.priority||a.id.localeCompare(b.id));
  return Object.freeze({
    version:1,proposals:Object.freeze(ranked.slice(0,cap)),
    eligible:ranked.length>0,observedCandidates:ranked.length,
    skippedForInsufficientEvidence:ranked.length===0,
    practiceOnly:true,sourceMutationAuthorized:false,trainingPromotionAuthorized:false,
    independentQaAndNativeRuntimeRequired:true,
    newPipelineCreated:false
  });
}

export function candidateTournamentPolicy({task={},masteryInput={}}={}){
  const state=createMasteryState(masteryInput);
  const goal=clean(task.goal);
  const repeated=Object.values(state.failureSignatures||{}).some(row=>Number(row.count)>=2&&(row.domains||[]).some(d=>inferDomains(goal,task.target).includes(d)));
  const highRisk=lower(task.priority)==='critical'||lower(task.estimatedRisk)==='high'||/FULL_WEB_GAME_REBUILD|release|migration|multiplayer|datastore/i.test(goal);
  const strategies=Object.values(state.codingStrategyMemory?.strategies||{}),promotionGap=strategies.some(row=>row.state==='VERIFIED')&&!strategies.some(row=>row.state==='PREFERRED')&&lower(task.type||'implementation')==='implementation';
  const prediction=regressionHotspotRiskForTask({task,stateInput:state});
  const predictedHigh=prediction.predictedRiskLevel==='HIGH';
  const count=repeated||highRisk||predictedHigh||promotionGap?3:1;
  // C01-C08 측정 결과는 기존 후보 비교 정책의 검증 정보이며 QA/권한 우회에 쓰지 않는다.
  const capabilities=task.capabilityEvidence?assessVibeCodingCapabilities(task.capabilityEvidence):null;
  return {candidateCount:count,maxCandidates:5,reason:repeated?'repeated-verified-failure':highRisk?'high-risk':predictedHigh?'predicted-responsibility-regression':promotionGap?'strategy-promotion-evidence-gap':'normal',winnerRule:'VERIFIED_QA_PLUS_LOWEST_REGRESSION_RISK',gateBypass:false,
    preventiveRisk:{level:prediction.predictedRiskLevel,evidence:prediction.predictedRiskEvidence,
      focusedQaRecommended:prediction.predictedRiskLevel!=='UNKNOWN',predictionOnly:true,sourceWriteAuthorized:false},
    ...(capabilities?{capabilities}:{} )};
}

function phase4GeneralizationBenchmarkCases(experienceInput={},companyQueueInput={}){
  const catalogRows=(companyQueueInput?.items||companyQueueInput?.projects||[])
    .filter(row=>clean(get(row,'gameId','id')));
  const cases=[];
  const normalizedExperience=createVibeExperienceMemory(experienceInput);
  for(const record of normalizedExperience.records||[]){
    if(record?.verified!==true||record?.reusable!==true||clean(record?.taskType)!=='coding-capability-distillation')continue;
    const lifecycle=record?.capabilityLifecycle||{};
    if(lifecycle.generalizationCandidate!==true||lifecycle.strongGeneralizationVerified===true||lifecycle.retrievalEligible===false)continue;
    const seenGames=new Set([
      clean(record?.gameId),
      ...(record?.capabilityApplications||[]).map(row=>clean(row?.gameId)),
      ...(record?.capabilityBenchmarks||[]).map(row=>clean(row?.gameId))
    ].filter(Boolean));
    // 명시된 플랫폼이 다른 게임은 제외한다. 같은 플랫폼의 새 장르를 우선하고,
    // 레거시 플랫폼 미기재 항목은 기존 분석 전용 screen으로만 유지한다.
    const targetEngine=lower(record.engine)||'web';
    const sourceGenre=lower(projectGenre(catalogRows.find(row=>clean(get(row,'gameId','id'))===clean(record.gameId))||record));
    const candidates=catalogRows.map(row=>{
      const gameId=clean(get(row,'gameId','id'));
      const platform=lower(get(row,'selectedPlatform','targetPlatform','INITIAL_TARGET_PLATFORM'));
      const compatible=platform===targetEngine||(targetEngine==='web'&&webBaselinePassed(row));
      const genre=lower(projectGenre(row));
      return {gameId,compatible,unknown:!platform,differentGenre:Boolean(sourceGenre&&genre&&genre!==sourceGenre)};
    }).filter(row=>!seenGames.has(row.gameId)&&(row.compatible||row.unknown))
      .sort((a,b)=>Number(b.compatible)-Number(a.compatible)||Number(b.differentGenre)-Number(a.differentGenre)||a.gameId.localeCompare(b.gameId));
    const holdoutGameId=candidates[0]?.gameId||null;
    const pairId=`phase4-pair-${hash([clean(record.id),holdoutGameId||'unassigned'].join('|'))}`;
    const unseenProblemFingerprint=holdoutGameId?`phase4-unseen-${hash([clean(record.id),holdoutGameId,'screen-v1'].join('|'))}`:null;
    cases.push({
      id:`phase4-generalization-${clean(record.id)}`,
      track:'CAPABILITY_GENERALIZATION',
      level:1,
      state:holdoutGameId?'READY_FOR_UNSEEN_SCREEN':'WAITING_FOR_UNSEEN_GAME',
      countsAsTrainingSample:false,
      countsAsProductionPass:false,
      productionPreemptible:true,
      capabilityId:clean(record.id),
      sourceGameId:clean(record.gameId)||null,
      targetEngine,
      holdoutGameId,
      pairId,
      unseenProblemFingerprint,
      pairRoles:['CONTROL','CHALLENGER'],
      pairedControlChallengerRequired:true,
      screenOnly:true,
      mayPromoteGeneralization:false,
      fixedBetweenVariants:['NON_TARGET_CONTEXT','WRITABLE_SCOPE','MODEL_BUDGET','QA_CONTRACT'],
      requiredVerification:['UNSEEN_GAME','UNSEEN_PROBLEM_FINGERPRINT','PAIRED_CONTROL_CHALLENGER','FRESH_INDEPENDENT_QA','REGRESSION','NATIVE_RUNTIME_WHEN_REQUIRED','CAPABILITY_SPECIFIC_SUPPORT','ZERO_CAPABILITY_SPECIFIC_CONTRADICTIONS'],
      promotionRule:'SCREEN_ONLY_NEVER_GENERALIZES_WITHOUT_PHASE4_RUNTIME_EVIDENCE',
      authority:'practice-and-measurement-only'
    });
  }
  return cases;
}

export function buildBenchmarkLadder(masteryInput={},experienceInput={},companyQueueInput={},capabilityEvidence=null){
  const state=createMasteryState(masteryInput);
  const mapping={CODING:['CORE_LOOP','STATE_MACHINE'],BUGFIX:['DEBUGGING'],WEB_GAMEPLAY:['WEB_RUNTIME','MOBILE_INPUT'],ROBLOX_NATIVE:['ROBLOX_DATASTORE','ROBLOX_REMOTE_SECURITY','ROBLOX_REPLICATION','ROBLOX_MULTIPLAYER','ROBLOX_TOUCH_INPUT','ROBLOX_CHARACTER_STATE','ROBLOX_UI_STATE'],UNITY_NATIVE:['UNITY_RUNTIME','UNITY_PHYSICS','UNITY_NETCODE'],FORTNITE_UEFN_NATIVE:['UEFN_RUNTIME','UEFN_VERSE','UEFN_REPLICATION'],AI:['AI'],SAVE:['SAVE'],PERFORMANCE:['PERFORMANCE'],ASSET_PRODUCTION:['ASSET_PRODUCTION'],ASSET_ADAPTATION:['ASSET_ADAPTATION'],LIVING_MOTION:['LIVING_MOTION'],ANIMATION_FEEL:['ANIMATION_FEEL'],VFX:['VFX'],AUDIO_FEEL:['AUDIO_FEEL'],CAMERA_LANGUAGE:['CAMERA_LANGUAGE'],STORYTELLING:['STORYTELLING','NARRATIVE_STRUCTURE','MAIN_STORY_GENERATION'],QUEST_DESIGN:['QUEST_DESIGN','QUEST_GRAPH'],CHARACTER_ARC:['CHARACTER_ARC'],DIALOGUE:['DIALOGUE','CHARACTER_VOICE'],CONCEPT_DIRECTION:['CONCEPT_DIRECTION'],WORLD_GENERATION:['WORLD_GENERATION','LEVEL_DESIGN','ROUTE_DESIGN'],STREAMING_OPTIMIZATION:['STREAMING_OPTIMIZATION'],FORESHADOWING_PAYOFF:['FORESHADOWING_PAYOFF','TWIST_EVIDENCE_CHAIN'],CHARACTER_BEHAVIOR:['CHARACTER_BEHAVIOR','COMPANION_BEHAVIOR','NPC_BEHAVIOR','MONSTER_BEHAVIOR_PERSONALITY'],RELATIONSHIP_MEMORY:['CHARACTER_RELATIONSHIP_MEMORY','WORLD_NARRATIVE_BINDING']};
  const cases=[];
  for(const [track,domains] of Object.entries(mapping)){
    const avg=domains.reduce((n,d)=>n+(state.domains[d]?.level||1),0)/domains.length;
    const level=Math.max(1,Math.ceil(avg));
    const difficultyGeneration=Math.max(1,level-9);
    cases.push({id:`mastery-${lower(track)}-l${level}-g${difficultyGeneration}`,track,level,difficultyGeneration,state:'READY_FOR_VERIFIED_PRACTICE',countsAsTrainingSample:false,requiredVerification:['SYNTAX','RUNTIME_WHEN_APPLICABLE','INDEPENDENT_QA','REGRESSION'],promotionRule:'ONLY_VERIFIED_RESULT_MAY_ENTER_CANONICAL_DISTILLATION'});
  }
  const phase4GeneralizationCases=phase4GeneralizationBenchmarkCases(experienceInput,companyQueueInput);
  return {version:1,kind:'vibe2-benchmark-ladder',cases:[...cases,...phase4GeneralizationCases],phase4GeneralizationCases:phase4GeneralizationCases.length,
    ...(Array.isArray(capabilityEvidence?.attempts)?{capabilityLedger:buildVerifiedVibeCapabilityLedger(capabilityEvidence.attempts)}:{}),
    authority:'practice-and-measurement-only'};
}

export function enrichQueueForCandidateTournaments(queueInput={},masteryInput={}){
  const state=createMasteryState(masteryInput);
  let changed=0;
  const tasks=(queueInput?.tasks||[]).map(task=>{
    if(lower(task?.status)!=='queued'||lower(task?.type)!=='implementation') return task;
    const policy=candidateTournamentPolicy({task,masteryInput:state});
    if(policy.candidateCount<=1) return task;
    const evidence=uniq([...(task.evidence||[]),`learning-motor-candidate-tournament:${policy.reason}`]);
    const next={...task,speculativeEligible:true,estimatedRisk:'high',evidence};
    if(task.speculativeEligible!==true||lower(task.estimatedRisk)!=='high'||evidence.length!==(task.evidence||[]).length) changed++;
    return next;
  });
  return {queue:{...queueInput,tasks},changed};
}

function idleDrillKindForDomain(domain=''){
  const d=upper(domain);
  if(d==='ASSET_ADAPTATION')return'ASSET_ADAPTATION_DRILL';
  if(d==='LIVING_MOTION')return'MOTION_CONTINUITY_DRILL';
  if(d==='ANIMATION_FEEL')return'ANIMATION_FEEL_DRILL';
  if(d==='VFX')return'VFX_READABILITY_DRILL';
  if(d==='AUDIO_FEEL')return'AUDIO_FEEL_DRILL';
  if(d==='CAMERA_LANGUAGE')return'CAMERA_LANGUAGE_DRILL';
  if(d==='STORYTELLING'||d==='NARRATIVE_STRUCTURE')return'NARRATIVE_STRUCTURE_DRILL';
  if(d==='QUEST_DESIGN')return'QUEST_CAUSALITY_DRILL';
  if(d==='CHARACTER_ARC')return'CHARACTER_ARC_DRILL';
  if(d==='DIALOGUE'||d==='CHARACTER_VOICE')return d==='CHARACTER_VOICE'?'CHARACTER_VOICE_DRILL':'DIALOGUE_SCENE_DRILL';
  if(d==='CONCEPT_DIRECTION'||d==='VISUAL_IDENTITY')return d==='VISUAL_IDENTITY'?'GAME_VISUAL_DNA_DRILL':'CONCEPT_DIRECTION_DRILL';
  if(d==='ENVIRONMENT_COMPOSITION'||d==='WORLD_GENERATION')return'WORLD_GENERATION_DRILL';
  if(d==='LEVEL_DESIGN')return'LEVEL_DESIGN_DRILL';
  if(d==='NAVIGATION'||d==='ROUTE_DESIGN')return'ROUTE_DESIGN_DRILL';
  if(d==='STREAMING'||d==='STREAMING_OPTIMIZATION')return'STREAMING_OPTIMIZATION_DRILL';
  if(d==='MAIN_STORY_GENERATION')return'MAIN_STORY_GENERATION_DRILL';
  if(d==='QUEST_GRAPH')return'QUEST_CAUSALITY_DRILL';
  if(d==='FORESHADOWING_PAYOFF')return'FORESHADOWING_PAYOFF_DRILL';
  if(d==='TWIST_EVIDENCE_CHAIN')return'TWIST_EVIDENCE_CHAIN_DRILL';
  if(d==='RELATIONSHIP_MEMORY'||d==='CHARACTER_RELATIONSHIP_MEMORY')return'RELATIONSHIP_MEMORY_DRILL';
  if(['CHARACTER_PERSONA','CHARACTER_BEHAVIOR','COMPANION_BEHAVIOR','NPC_BEHAVIOR','MONSTER_BEHAVIOR_PERSONALITY'].includes(d))return'CHARACTER_BEHAVIOR_DRILL';
  if(d==='WORLD_NARRATIVE'||d==='WORLD_NARRATIVE_BINDING')return'WORLD_NARRATIVE_BINDING_DRILL';
  if(UNITY_NATIVE_ONLY.has(d))return'UNITY_NATIVE_DRILL';
  if(UEFN_NATIVE_ONLY.has(d))return'FORTNITE_UEFN_NATIVE_DRILL';
  return'MINI_GAME_SYSTEM_DRILL';
}
function practiceInstructionForDrill(drill={}){
  const kind=upper(drill.kind);
  if(kind==='PLATFORM_CODE_REPAIR')return'플랫폼별 고장 코드를 기존 책임 안에서 고치고 숨긴 입력·상태 순서 변형을 실행한다. 웹은 실제 모바일 브라우저, 유니티는 격리된 C# 상태 논리로 검증하며 엔진 플레이 통과로 승격하지 않는다.';
  if(kind==='ROBLOX_CODE_REPAIR')return'제공된 Luau 오류 함수를 기존 책임 안에서 직접 수정하고 숨겨진 변형 검사를 통과한다. 독립 Luau 논리 검사는 Roblox Studio 플레이 증거가 아니다.';
  if(kind==='ASSET_ADAPTATION_DRILL')return'원본 에셋을 보존하면서 색감·재질·외곽선·비율·파츠·텍스처를 게임 Style Lock에 맞게 변형하는 방법과 라이선스/모바일 비용 검증을 분석한다.';
  if(kind==='CHARACTER_ARCHETYPE_LIBRARY_DRILL')return'회사 공용 캐릭터 베이스를 준비한다. 실루엣·체형·머리·장비 결합 규칙을 다양화하고 HUMANOID_LIGHT/STANDARD/HEAVY를 포함해 같은 외형의 단순 색상 변형으로 수를 채우지 않는다. 지정 platformProfile에 맞는 Unity/Roblox 리그 차이를 명시하고 게임별 Style Lock 변형 여지를 남긴다.';
  if(kind==='CREATURE_RIG_LIBRARY_DRILL')return'4족·곤충·파충류·비행형·골렘·비정형·대형 보스 리그/관절/부착 규칙을 공용 capability로 준비하는 방법을 설계한다. 종별 실루엣과 이동 방식이 달라야 하고 Unity/Roblox 네이티브 리그 제약을 분리한다.';
  if(kind==='ACTION_MOTION_LIBRARY_DRILL')return'액션 게임에 바로 쓸 수준의 공용 모션팩을 설계·검증한다. idle 4종 이상, 8방향 이동, 시작/정지/회전, 점프/착지, 회피, 가드/패링, 경직/넉백/다운/기상, 방향별 피격, 사망 3종 이상과 anticipation→acceleration→impact→hit-stop→recoil→recovery를 포함한다.';
  if(kind==='WEAPON_MOTION_LIBRARY_DRILL')return'맨손·한손검·대검·창·도끼·망치·활·총·지팡이 무기별 공격 리듬을 분리한다. 약공격 콤보 3타 이상, 강공격 2종 이상, 공중/돌진/스킬 변형을 준비하고 속도 배율만 바꾼 가짜 다양화는 금지한다.';
  if(kind==='VFX_LIBRARY_DRILL')return'공용 VFX를 ambient/normal/heavy/critical/boss 강도로 분리해 타격·trail·afterimage·telegraph·impact wave·landing·reward 계열을 준비한다. 게임별 색/재질/밀도 변형이 가능해야 하며 모바일 가독성과 pooling 예산을 지킨다.';
  if(kind==='ENVIRONMENT_KIT_LIBRARY_DRILL')return'숲·설원·사막·마을·던전·폐허 등 환경 키트를 전경/중경/배경, 랜드마크, 지형, 건축, 식생, 소품 조합으로 준비한다. 완성 맵 복제보다 재조합 가능한 모듈과 게임별 환경 언어 변형을 우선한다.';
  if(kind==='UI_PRESENTATION_LIBRARY_DRILL')return'모바일 우선 HUD·인벤토리·상점·설정·체력바·슬롯·버튼·상호작용 피드백을 장르별로 변형 가능한 공용 표현 규격으로 준비한다. 하나의 전역 UI가 모든 게임 정체성을 평준화하지 않게 한다.';
  if(kind==='CREATURE_UNIVERSE_DRILL')return'몬스터 Body Plan과 Species 라이브러리를 확장한다. 최소 30개 body plan과 50개 species 목표를 유지하고 색만 바꾼 변종은 별도 종으로 세지 않는다. 실루엣·이동·공격·시그니처·오디오·피격/사망 정체성을 분리한다.';
  if(kind==='CLOTHING_ARMOR_LIBRARY_DRILL')return'HEAD/HAIR/FACE/NECK/TORSO/SHOULDER/ARM/GLOVE/BELT/LEG/BOOT/BACK/CAPE/ACCESSORY 레이어를 체형·리그·Style Lock별로 준비하고 clipping/exclusion/theme grammar를 검증한다.';
  if(kind==='BUILDING_MODULAR_LIBRARY_DRILL')return'건물을 FOUNDATION/WALL/CORNER/WINDOW/DOOR/ROOF/STAIRS/BALCONY/PILLAR/FENCE/SIGN/INTERIOR/DECORATION 모듈로 준비하고 문·창·계단·지붕·플레이어/NPC 동선·충돌 규칙을 검증한다.';
  if(kind==='INTERIOR_KIT_LIBRARY_DRILL')return'BEDROOM/KITCHEN/SHOP/BLACKSMITH/TAVERN/TEMPLE/WAREHOUSE/LAB/ARMORY/DUNGEON/BOSS_ROOM 실내 키트와 가구·조명·선반·상자·작업대·장식 조합을 준비한다.';
  if(kind==='BIOME_DNA_LIBRARY_DRILL')return'FOREST/MAGICAL_FOREST/JUNGLE/SWAMP/DESERT/SNOW/VOLCANO/MOUNTAIN/PLAINS/BEACH/OCEAN/CAVE/UNDERGROUND/SKY/VOID/RUINS/CITY/VILLAGE별 Ground/Rock/Vegetation/Water/Fog/Sky/Lighting/Landmark/Props/Ambience/Creature/Architecture DNA를 채운다.';
  if(kind==='PROP_LIBRARY_DRILL')return'Furniture/Container/Crafting/Decoration/Resource/Interactive/Destruction 소품을 방/바이옴/상호작용 의미와 연결하고 모바일 Prop Density와 navigation clearance를 함께 검증한다.';
  if(kind==='MATERIAL_LIBRARY_DRILL')return'Wood/Stone/Metal/Cloth/Leather/Skin/Fur/Scale/Ice/Lava/Crystal/Slime/Bone 재질을 Cartoon/Realistic/Dark/LowPoly/Cel 스타일과 Unity/Roblox 성능 예산별로 준비한다.';
  if(kind==='AUDIO_VARIATION_LIBRARY_DRILL')return'Footstep/Creature Vocal/Attack/Hit/Weapon/Environment/UI/Magic/Boss/Building/Weather 오디오를 반복 이벤트당 최소 3개, 목표 8개 변형으로 준비하고 같은 샘플 연속 반복을 억제한다.';
  if(kind==='SKILL_PRESENTATION_LIBRARY_DRILL')return'스킬을 Cast Motion→VFX→Projectile/Range→Impact→Audio→Camera→Reaction 구성으로 준비한다. 데미지·쿨다운·타겟팅 권한은 게임플레이에 남긴다.';
  if(kind==='DAMAGE_PRESENTATION_LIBRARY_DRILL')return'Slash/Blunt/Pierce/Bite/Claw/Fire/Ice/Electric/Poison/Explosion/Magic/Heavy Knockback별 Reaction+VFX+Audio+Camera Feedback 세트를 준비한다.';
  if(kind==='DESTRUCTION_LIBRARY_DRILL')return'Wood/Stone/Door/Container/Ice/Wall/Metal 파괴 표현을 FULL/SIMPLIFIED/VFX_ONLY LOD로 준비하고 모바일 파편·VFX 비용을 검증한다.';
  if(kind==='ASSET_IDENTITY_QA_DRILL')return'색상만 다른 자산을 별도 identity로 세지 않는다. 몬스터는 silhouette/locomotion/attack/signature/audio/death 차이, 건물/소품은 shape/function/theme 차이를 검증한다.';
  if(kind==='STYLE_BIBLE_LIBRARY_DRILL')return'Shape/Proportion/Silhouette/Palette/Material/Lighting/VFX/Animation/UI/Building/Creature 언어를 Style Bible로 정규화하고 게임 Style Lock에서 벗어난 자산을 감지한다.';
  if(kind==='UNIVERSAL_ASSET_COVERAGE_DRILL')return'CHARACTER/CREATURE/BUILDING/ENVIRONMENT/WEAPON/SKILL/MATERIAL/AUDIO/VFX/UI/MOTION/PROP의 verified/prepared/baseline/demand/style/platform coverage를 계산하고 가장 큰 gap부터 재사용→외부 검증→semantic seed→native authoring 순으로 보강한다.';
  if(kind==='MOTION_CONTINUITY_DRILL')return'Idle 생동감, 속도 기반 이동 블렌딩, 가속·감속, 회전 후행, secondary motion, 발 미끄러짐 억제를 게임 수치 변경 없이 구현·검증하는 방법을 분석한다.';
  if(kind==='ANIMATION_FEEL_DRILL')return'준비→가속→impact→표현용 hit-stop→반동→복귀 흐름과 authoritative hit event 동기화를 분석한다. 게임 판정이나 쿨다운을 표현 계층에서 바꾸지 않는다.';
  if(kind==='VFX_READABILITY_DRILL')return'타격 피드백·trail·particle·telegraph를 모바일 가독성과 effect budget 안에서 구현하고 무제한 객체 생성을 막는 방법을 분석한다.';
  if(kind==='AUDIO_FEEL_DRILL')return'상태형 음악 전환, crossfade, 첫 사용자 제스처 오디오 unlock, mute/volume, impact sync, resume 중복재생 방지를 분석한다.';
  if(kind==='CAMERA_LANGUAGE_DRILL')return'일반/강공격/hero moment 카메라 반응을 구분하고 흔들림·줌·추적이 모바일 조작과 위험 정보를 가리지 않도록 검증하는 방법을 분석한다.';
  if(kind==='NARRATIVE_STRUCTURE_DRILL')return'원문 문장이나 특정 작가 표현을 복사하지 않는다. 세계 규칙, 인물 욕망/갈등, 사건 인과, 스토리 전이의 선행 조건과 source event, 긴장 상승, 복선과 회수, 결말 보상을 구조 수준에서 분석하고 검증 방법을 제시한다.';
  if(kind==='QUEST_CAUSALITY_DRILL')return'퀘스트의 선행 조건 → 플레이어 행동 → 상태 변화 → 결과/보상 → 다음 상태를 연결하고 저장/재진입/중복 보상/소프트락 검증을 포함한다.';
  if(kind==='CHARACTER_ARC_DRILL')return'캐릭터의 욕망, 필요, 갈등, 선택, 결과, 관계 변화가 사건과 연결되는지 분석하고 지식 범위와 동기 일관성을 검증한다.';
  if(kind==='DIALOGUE_SCENE_DRILL')return'장면 목표, 인물 관계, 알고 있는 정보, 숨은 의도와 말투를 기준으로 대화 구조를 분석한다. 원문 스타일 모사는 금지한다.';
  if(kind==='GAME_VISUAL_DNA_DRILL')return'게임별 Concept Blend·Style Bible·World DNA·캐릭터/몬스터/건축/모션/VFX/오디오/UI/서사 표현 언어를 하나의 Visual DNA로 고정한다. 이후 업데이트가 일반 프리셋으로 게임 고유 정체성을 덮지 않는지 검증한다.';
  if(kind==='ASSET_LOADOUT_SELECTION_DRILL')return'요구 자산마다 검증 회사 자산→저장소→라이선스 검증 외부→안전 파생→신규 제작 순으로 후보를 비교하고 Visual DNA·플랫폼·리그/모션·검증 이력·모바일 비용·실패 이력으로 선택한다.';
  if(kind==='FUTURE_ASSET_DEMAND_FORECAST_DRILL')return'활성 게임과 승인된 설계 큐의 장르·플랫폼·자산 요구를 현재 coverage와 비교해 앞으로 부족할 capability 슬롯을 예측한다. 예측은 준비 작업만 만들 수 있고 VERIFIED 승격은 금지한다.';
  if(kind==='PLATFORM_VARIANT_OPTIMIZATION_DRILL')return'같은 스타일 정체성을 유지한 채 Unity/Roblox별 LOD·메시·재질·텍스처·파티클·오디오·모션 LOD·조명 비용을 조정한다. 데미지·쿨다운·히트박스·저장·진행·네트워크 권한은 바꾸지 않는다.';
  if(kind==='STUDIO_TESTBED_DRILL')return'기본/저조도/근접전/군중전/날씨/저사양 모바일/LOD 거리/내비·충돌/모션 접촉/UI 가독성 시험장에서 자산과 월드를 검증한다. 시험장 PASS만으로 회사 검증 자산 승격은 불가하며 실제 게임 런타임이 필요하다.';
  if(kind==='VERIFIED_ASSET_USAGE_FEEDBACK_DRILL')return'자산 사용 횟수·소비 게임 수·선택 맥락·런타임 PASS/FAIL·스타일/정체성/내비·모바일 비용을 모아 검증된 성공과 실패만 기존 학습 모터에 환류한다. 원시 텔레메트리 직접 학습은 금지한다.';
  if(kind==='GENRE_WORLD_GRAMMAR_DRILL')return'생존/RPG/로그라이크/디펜스/타이쿤/오픈월드/던전/퍼즐/호러 등 장르마다 메인길·샛길·안전/위험·자원·전투공간·랜드마크·숏컷·재방문 문법을 다르게 적용하고 같은 매크로 패턴 반복을 피한다.';
  if(kind==='CONCEPT_DIRECTION_DRILL')return'카툰·무협·다크·SF 등 컨셉 축을 가중 혼합하고 캐릭터·몬스터·무기·모션·VFX·오디오·건축·바이옴·조명·UI·서사 표현까지 같은 Style Lock으로 전파한다. 색상만 바꾼 가짜 변형과 서로 충돌하는 시대·재질·UI 언어를 탐지한다.';
  if(kind==='WORLD_GENERATION_DRILL')return'허용된 레퍼런스에서 능선·계곡·길 그래프·밀도·랜드마크 위계·시야 공개 같은 추상 구조만 뽑아 Map DNA와 월드 구성으로 변환한다. 특정 보호 맵이나 랜드마크 배치를 복제하지 않고 게임 규칙·밸런스·저장 의미를 보존한다.';
  if(kind==='LEVEL_DESIGN_DRILL')return'전투 공간의 좁음/개방 리듬, 시야 유도, 랜드마크 공개, 안전/위험 구역, 자원과 이벤트 간격을 분석한다. 목표 도달성과 플레이 리듬을 검증하고 반복적인 같은 패턴을 회피한다.';
  if(kind==='ROUTE_DESIGN_DRILL')return'시작점→목표점 연결, 우회로, 지름길, 루프, 병목/개방 전환, 경사·폭·곡률을 장르와 컨셉에 맞게 설계하고 필수 목표가 항상 도달 가능한지 검증한다.';
  if(kind==='STREAMING_OPTIMIZATION_DRILL')return'초기 플레이 구역 프리워밍, 청크/셀 스트리밍, 거리·중요도 LOD, 오브젝트 풀링, 백그라운드 생성 예산을 검증한다. 청크 해제 시 저장/권위 월드 상태가 사라지지 않게 하고 플랫폼별 실제 런타임 증거 없이는 성공 숙련을 올리지 않는다.';
  if(kind==='MAIN_STORY_GENERATION_DRILL')return'세계 규칙과 플레이 목표에서 도입 사건→확대→중간 전환→후반 역전→최종 대결→결말이 원인과 결과로 이어지는 메인 스토리를 설계한다. 게임플레이가 가능한 한 서사를 진행하게 하고 설명만으로 진행하는 구조를 피한다.';
  if(kind==='FORESHADOWING_PAYOFF_DRILL')return'복선마다 seed→clue→reveal→payoff를 추적하고 회수되지 않은 떡밥은 의도적 미해결인지 부채인지 명시한다. 후반 정보가 초반 근거 없이 갑자기 등장하지 않게 검증한다.';
  if(kind==='TWIST_EVIDENCE_CHAIN_DRILL')return'반전을 결론부터 만드는 대신 플레이어가 이전에 관찰할 수 있었던 증거 연쇄를 먼저 설계한다. 반전 전후의 사건·캐릭터 동기·세계 규칙이 동시에 성립하는지 반증 테스트한다.';
  if(kind==='CHARACTER_VOICE_DRILL')return'인물별 격식, 어휘, 문장 리듬, 감정 상태, 관계 변화, 알고 있는 정보 범위를 분리해 같은 말투로 붕괴하지 않게 한다. 원문 작가 스타일 모사는 하지 않는다.';
  if(kind==='RELATIONSHIP_MEMORY_DRILL')return'신뢰·호감·두려움·존중·빚·배신·약속·목격 사건과 세력 관계 변화를 원인 이벤트에 연결하고 동일 source event가 중복 적용되지 않게 한다. 저장/불러오기 뒤에도 관계와 세력 상태가 일관되게 복구되는지 검증하며 관계 수치가 선언되지 않은 보상·데미지·진행을 직접 쓰지 못하게 한다.';
  if(kind==='CHARACTER_BEHAVIOR_DRILL')return'성격·욕망·공포·역할을 NPC/동료/몬스터의 행동 의도와 연결하되 실제 이동·공격·보상은 게임 소유 API가 처리하게 한다. 겁쟁이·호전적·보호형·매복형·영역형 같은 행동 차이가 런타임에서 관찰되는지 검증한다.';
  if(kind==='WORLD_NARRATIVE_BINDING_DRILL')return'지역·랜드마크·환경·아이템·NPC·세력·보스·퀘스트 표현을 현재 월드/스토리 상태와 묶는다. 죽은 NPC 재등장, 파괴된 장소의 원상복귀, 아직 모르는 사실 대사 같은 모순을 검증한다.';
  if(kind==='UNITY_NATIVE_DRILL')return'Unity 네이티브 런타임, 물리, 입력, 씬 수명주기, 필요 시 Netcode 경계를 분석한다. Unity runtime QA 없는 결과는 검증된 네이티브 성공으로 취급하지 않는다.';
  if(kind==='FORTNITE_UEFN_NATIVE_DRILL')return'Fortnite UEFN의 Verse, device lifecycle, authoritative multiplayer state와 replication 경계를 분석한다. Verse/UEFN 실제 runtime QA 없는 결과는 검증된 네이티브 성공으로 취급하지 않는다.';
  if(kind==='REPRO_DRILL'||kind==='COUNTEREXAMPLE_REPRODUCTION_DRILL')return'원본 소스 수정 없이 오류 발생 조건과 원인 가설을 분리한다. 동일 입력의 수정 전 실패를 재현하고 책임 함수와 최소 수정안을 특정한다. 같은 검사로 수정 후 성공을 검증하는 방법과 저장·밸런스·다른 시스템 회귀 방지 조건을 작성한다. 실제 독립 실행 증거 없이는 원인 해결 또는 자동 수정 성공으로 기록하지 않는다.';
  if(kind==='HYPOTHESIS_FALSIFICATION_DRILL')return'현재 가장 약한 검증 도메인에 대해 개선 가설 하나와 반증 조건 하나를 명시하고, 가설을 지지하는 증거보다 먼저 실패시킬 수 있는 테스트를 설계한다. 반증되면 실패 원인을 다음 학습 신호로 보존한다.';
  if(kind==='PREVIOUS_RESULT_COMPARISON_DRILL')return'동일 도메인의 이전 검증 결과와 현재 접근을 비교해 개선/퇴보/불확실을 분리하고, 차이를 설명할 수 있는 최소 인과 가설과 다음 검증을 만든다.';
  if(kind==='RELEARNING_REPLAY_DRILL')return'반복된 검증 실패를 그대로 암기하지 말고 원인 fingerprint를 재현한 뒤 다른 해결 전략으로 다시 풀고 이전 실패와 결과를 비교한다.';
  if(kind==='CAPABILITY_GENERALIZATION_SCREEN')return upper(drill.phase4Role)==='CONTROL'?'지정된 holdout 문제를 대상 capability 없이 분석한다. 다른 조건은 challenger와 동일하게 유지하고 대상 capability의 재사용/회피 패턴을 사용하지 않는다.':'같은 holdout 문제를 지정된 capability 하나만 추가한 challenger로 분석한다. 지정되지 않은 capability는 사용하지 않고 control과 다른 조건을 바꾸지 않는다.';
  return'문제 원인, 최소 안전 해결 전략, 검증 테스트, 재사용/회피 패턴을 작성한다.';
}
function companyGraphicsLibraryDrills(roadmapInput={}){
  const families=[
    ['character-archetype','CHARACTER_ARCHETYPE_LIBRARY_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION']],
    ['creature-rig','CREATURE_RIG_LIBRARY_DRILL',['ASSET_PRODUCTION','LIVING_MOTION']],
    ['action-motion','ACTION_MOTION_LIBRARY_DRILL',['LIVING_MOTION','ANIMATION_FEEL']],
    ['weapon-motion','WEAPON_MOTION_LIBRARY_DRILL',['LIVING_MOTION','ANIMATION_FEEL']],
    ['vfx-library','VFX_LIBRARY_DRILL',['VFX','ASSET_PRODUCTION']],
    ['environment-kit','ENVIRONMENT_KIT_LIBRARY_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION']],
    ['ui-presentation','UI_PRESENTATION_LIBRARY_DRILL',['ASSET_ADAPTATION','VFX']],
    ['creature-universe','CREATURE_UNIVERSE_DRILL',['ASSET_PRODUCTION','LIVING_MOTION','ANIMATION_FEEL']],
    ['clothing-armor','CLOTHING_ARMOR_LIBRARY_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION']],
    ['building-modular','BUILDING_MODULAR_LIBRARY_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION']],
    ['interior-kit','INTERIOR_KIT_LIBRARY_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION']],
    ['biome-dna','BIOME_DNA_LIBRARY_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION','AUDIO_FEEL']],
    ['prop-library','PROP_LIBRARY_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION']],
    ['material-library','MATERIAL_LIBRARY_DRILL',['ASSET_ADAPTATION']],
    ['audio-variation','AUDIO_VARIATION_LIBRARY_DRILL',['AUDIO_FEEL']],
    ['skill-presentation','SKILL_PRESENTATION_LIBRARY_DRILL',['ASSET_PRODUCTION','LIVING_MOTION','VFX','AUDIO_FEEL','CAMERA_LANGUAGE']],
    ['damage-presentation','DAMAGE_PRESENTATION_LIBRARY_DRILL',['LIVING_MOTION','VFX','AUDIO_FEEL','CAMERA_LANGUAGE']],
    ['destruction-library','DESTRUCTION_LIBRARY_DRILL',['ASSET_PRODUCTION','VFX','AUDIO_FEEL']],
    ['asset-identity-qa','ASSET_IDENTITY_QA_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION']],
    ['style-bible','STYLE_BIBLE_LIBRARY_DRILL',['ASSET_ADAPTATION','VFX','CAMERA_LANGUAGE']],
    ['universal-coverage','UNIVERSAL_ASSET_COVERAGE_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION']],
    ['concept-direction','CONCEPT_DIRECTION_DRILL',['CONCEPT_DIRECTION','ASSET_ADAPTATION']],
    ['world-generation','WORLD_GENERATION_DRILL',['WORLD_GENERATION','LEVEL_DESIGN','ROUTE_DESIGN']],
    ['world-streaming','STREAMING_OPTIMIZATION_DRILL',['STREAMING_OPTIMIZATION','PERFORMANCE']],
    ['game-visual-dna','GAME_VISUAL_DNA_DRILL',['VISUAL_IDENTITY','CONCEPT_DIRECTION']],
    ['asset-loadout','ASSET_LOADOUT_SELECTION_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION','VISUAL_IDENTITY']],
    ['future-demand','FUTURE_ASSET_DEMAND_FORECAST_DRILL',['ASSET_PRODUCTION','CONCEPT_DIRECTION']],
    ['platform-variant','PLATFORM_VARIANT_OPTIMIZATION_DRILL',['ASSET_ADAPTATION','PERFORMANCE']],
    ['studio-testbed','STUDIO_TESTBED_DRILL',['ASSET_PRODUCTION','VISUAL_IDENTITY','PERFORMANCE']],
    ['verified-usage','VERIFIED_ASSET_USAGE_FEEDBACK_DRILL',['ASSET_PRODUCTION','ASSET_ADAPTATION']],
    ['genre-world-grammar','GENRE_WORLD_GRAMMAR_DRILL',['WORLD_GENERATION','LEVEL_DESIGN','ROUTE_DESIGN']]
  ];
  const targets=roadmapInput?.assetProductionParallelContract?.activeProductionTargets||['UNITY','ROBLOX'];
  return targets.filter(platform=>['UNITY','ROBLOX'].includes(platform)).flatMap(platform=>families.map(([id,kind,domains])=>({
    id:`company-graphics-${lower(platform)}-${id}`,
    kind,
    priority:'low',
    productionPreemptible:true,
    countsAsProductionPass:false,
    companyGraphicsLibrary:true,
    platformProfile:platform,
    domains
  })));
}

// APK 관찰 샘플은 기존 학습 상태에서 읽고 기존 교재만 실행한다. 외부 코드는 받지 않는다.
export function readExternalGameplayPracticeSamples(directory=''){
  if(!directory||!fs.existsSync(directory))return [];
  return fs.readdirSync(directory).filter(name=>/^commercial-runtime-[a-z0-9._-]+\.json$/i.test(name)).sort().flatMap(name=>{
    try{return [JSON.parse(fs.readFileSync(path.join(directory,name),'utf8'))];}catch{return [];}
  });
}

export function buildIdlePracticeQueue(masteryInput={},benchmarkInput={},externalRuntimeSamples=[],roadmapInput={}){
  const state=createMasteryState(masteryInput);
  const gaps=Object.entries(state.domains).sort((a,b)=>a[1].level-b[1].level||a[0].localeCompare(b[0]));
  const repeated=Object.entries(state.failureSignatures).filter(([,row])=>Number(row.count)>=2).sort((a,b)=>Number(b[1].count)-Number(a[1].count)).slice(0,5);
  const improvement=planVibeAutonomousImprovement({stateInput:state,capabilityEvidence:benchmarkInput?.capabilityEvidence});
  const adaptiveDrills=improvement.proposals.map(row=>({
    id:row.id,kind:row.kind,priority:'high',productionPreemptible:true,
    countsAsProductionPass:false,domains:[...row.domains],sourceFailure:row.sourceFailure,
    optimizationReason:row.reason,improvementOnly:true,automaticPromotion:false,
    ...(row.measurement?{measurement:row.measurement}: {})
  }));
  const phase4Drills=(benchmarkInput?.cases||[])
    .filter(row=>row?.track==='CAPABILITY_GENERALIZATION'&&row?.state==='READY_FOR_UNSEEN_SCREEN'&&row?.screenOnly===true)
    .flatMap(row=>['CONTROL','CHALLENGER'].map(role=>({
      id:`${clean(row.id)}-${lower(role)}`,
      kind:'CAPABILITY_GENERALIZATION_SCREEN',
      priority:'low',
      productionPreemptible:true,
      countsAsProductionPass:false,
      domains:['CAPABILITY_GENERALIZATION'],
      phase4Benchmark:true,
      phase4CapabilityId:clean(row.capabilityId),
      phase4BenchmarkCaseId:clean(row.id),
      phase4PairId:clean(row.pairId),
      phase4Role:role,
      holdoutGameId:clean(row.holdoutGameId),
      targetEngine:lower(row.targetEngine)||'web',
      unseenProblemFingerprint:clean(row.unseenProblemFingerprint),
      mayPromoteGeneralization:false
    })));
  const weakest=gaps[0]||null;
  const hypothesisDrills=weakest?[{
    id:`hypothesis-${lower(weakest[0])}`,
    kind:'HYPOTHESIS_FALSIFICATION_DRILL',
    priority:'low',productionPreemptible:true,countsAsProductionPass:false,
    domains:[weakest[0]]
  },{
    id:`compare-${lower(weakest[0])}`,
    kind:'PREVIOUS_RESULT_COMPARISON_DRILL',
    priority:'low',productionPreemptible:true,countsAsProductionPass:false,
    domains:[weakest[0]]
  }]:[];
  const relearningDrills=repeated.slice(0,3).map(([sig,row])=>({
    id:`relearn-${sig}`,
    kind:'RELEARNING_REPLAY_DRILL',
    priority:'high',productionPreemptible:true,countsAsProductionPass:false,
    domains:row.domains,sourceFailure:sig
  }));
  const repeatedFailureDrills=repeated.map(([sig,row])=>({
    id:`review-${sig}`,
    kind:Number(row.count)>=3?'REPRO_DRILL':'FORCED_RETRIEVAL_REVIEW',
    priority:'high',productionPreemptible:true,countsAsProductionPass:false,
    domains:row.domains,sourceFailure:sig
  }));
  const libraryDrills=companyGraphicsLibraryDrills(roadmapInput);
  const robloxCurriculum=JSON.parse(fs.readFileSync(new URL('../company-learning/roblox-practice.json',import.meta.url),'utf8'));
  const robloxDrills=robloxCurriculum.drills.map(row=>({id:'roblox-'+row.id,kind:'ROBLOX_CODE_REPAIR',robloxCodePractice:true,robloxPracticeDrill:row.id,level:row.level,sourceFailure:row.failure,domains:row.domains,priority:'high',productionPreemptible:true,countsAsProductionPass:false}));
  const platformDrills=(robloxCurriculum.platformDrills||[]).map(row=>({id:row.id,kind:'PLATFORM_CODE_REPAIR',codingPracticeDrill:row.id,platformProfile:row.platform,level:row.level,sourceFailure:row.failure,domains:row.domains,priority:'high',productionPreemptible:true,countsAsProductionPass:false}));
  const curriculumById=new Map([...robloxCurriculum.drills.map(row=>({...row,platform:'roblox'})),...(robloxCurriculum.platformDrills||[])].map(row=>[row.id,row]));
  // [실행 훈련] 측정된 플랫폼과 능력에 맞는 기존 고장 코드 실습을 앞당긴다.
  // 원래 과제 ID와 검증기를 유지해 중복 배정 및 실패 후 무한 반복을 막는다.
  const targetedIds=new Set(),targetedDrills=[];
  const curriculum=[...robloxDrills.map(row=>({...row,platformProfile:'roblox'})),...platformDrills];
  for(const drill of adaptiveDrills){
    const platform=drill.measurement?.platform;
    if(!platform)continue;
    const matching=curriculum.filter(card=>lower(card.platformProfile)===platform&&
      card.domains.some(domain=>drill.domains.includes(domain)))
      .sort((a,b)=>b.domains.filter(domain=>drill.domains.includes(domain)).length-
        a.domains.filter(domain=>drill.domains.includes(domain)).length||a.id.localeCompare(b.id));
    const card=matching[0];
    if(!card||targetedIds.has(card.id))continue;
    targetedIds.add(card.id);
    targetedDrills.push({...card,improvementOnly:true,automaticPromotion:false,
      optimizationReason:drill.optimizationReason,measurement:drill.measurement});
  }
  const externalDrills=[];
  const seenExternal=new Set();
  for(const sample of externalRuntimeSamples||[]){
    const plan=sample?.implementationPractice,provenance=sample?.provenance||{};
    if(sample?.sourceKind!=='commercial-runtime-reference'||sample?.authority!=='PRACTICE_ONLY'||sample?.practiceOnly!==true||sample?.runtimePromotionAllowed!==false
      ||sample?.qa?.runtime!=='PASS'||provenance.observationKind!=='BLACK_BOX_RUNTIME_ONLY'||provenance.codeExtracted!==false||provenance.binaryRedistributed!==false
      ||plan?.authority!=='PRACTICE_ONLY'||plan?.practiceOnly!==true||plan?.runtimePromotionAllowed!==false||plan?.state!=='READY_FOR_INDEPENDENT_PRACTICE'
      ||!clean(sample.sourceRevision)||plan.sourceRevision!==sample.sourceRevision||!/^[a-z0-9._-]+$/i.test(plan.gameId||'')
      ||sample.project!=='external-commercial-'+plan.gameId
      ||plan?.comparison?.sourceGameplayEquivalenceVerified!==false||!(plan?.observation?.measuredInputCount>0)
      ||!['beforeScreenshotSha256','afterScreenshotSha256'].every(key=>/^[a-f0-9]{64}$/i.test(plan.observation[key]||'')&&plan.observation[key]===provenance[key])
      ||!(Array.isArray(provenance.inputTrace)&&provenance.inputTrace.some(event=>event?.inputDelivered===true&&event?.foreground===true&&/^[a-f0-9]{64}$/i.test(event.screenshotSha256||''))))continue;
    for(const exercise of (Array.isArray(plan.exercises)?plan.exercises:[]).slice(0,2)){
      if(!exercise||typeof exercise!=='object')continue;
      const card=curriculumById.get(exercise.drillId),platform=lower(exercise.platform);
      if(!card||card.platform!==platform||!['web','roblox'].includes(platform)||exercise.basis!=='INDEPENDENT_ENGINEERING_PROPOSAL')continue;
      const id='external-'+plan.gameId+'-'+platform;
      if(seenExternal.has(id))continue;
      seenExternal.add(id);
      externalDrills.push({id,kind:'EXTERNAL_OBSERVATION_CODE_PRACTICE',priority:'high',productionPreemptible:true,countsAsProductionPass:false,
        domains:card.domains,platformProfile:platform,
        ...(platform==='roblox'?{robloxCodePractice:true,robloxPracticeDrill:card.id}:{codingPracticeDrill:card.id}),
        externalGameplayPractice:{sourceRevision:sample.sourceRevision,gameId:plan.gameId,
          designAxes:{genre:{id:clean(plan.designAxes?.genre?.id).slice(0,120),subgenre:'',rules:[]},style:{id:'',visual:[],motion:[]},concept:{id:'',world:[],mood:[]},sourceRevision:sample.sourceRevision},
          observation:{scope:'APP_LAUNCH_AND_BOUNDED_INPUT_TRACE',beforeScreenshotSha256:plan.observation.beforeScreenshotSha256,afterScreenshotSha256:plan.observation.afterScreenshotSha256,
            measuredInputCount:Math.min(8,Math.max(0,Math.floor(Number(plan.observation.measuredInputCount)||0))),visualChange:plan.observation.visualChange===true},
          comparison:{scope:'INPUT_RESPONSE_CONTRACT_ONLY',sourceGameplayEquivalenceVerified:false,physicalParametersVerified:false,motionCurvesVerified:false,menuSemanticsVerified:false},
          basis:exercise.basis,practiceOnly:true,runtimePromotionAllowed:false}
      });
    }
  }
  const drills=[
    ...externalDrills,
    ...targetedDrills,
    ...repeatedFailureDrills,
    ...relearningDrills,
    ...adaptiveDrills,
    ...phase4Drills,
    ...robloxDrills.filter(row=>!targetedIds.has(row.id)),
    ...platformDrills.filter(row=>!targetedIds.has(row.id)),
    ...libraryDrills,
    ...hypothesisDrills,
    ...gaps.map(([domain,row])=>({id:`gap-${lower(domain)}-l${row.level}`,kind:idleDrillKindForDomain(domain),priority:'low',productionPreemptible:true,countsAsProductionPass:false,domains:[domain]}))
  ];
  return {
    version:4,kind:'vibe2-idle-practice-queue',
    productionWorkAlwaysPreemptsPractice:false,productionDefaultPriorityHigherThanPractice:true,
    companyGraphicsLibrary24h:{enabled:true,studioAssetUniverse:true,universalCoverageScanner:true,autonomousGapFill24h:true,drillCount:libraryDrills.length,platformProfiles:[...new Set(libraryDrills.map(drill=>drill.platformProfile))],productionPreemptible:true,noGenerationCap:true,learningLaneConcurrentWithProduction:true},
    practiceSignalGenerationAlwaysOn:true,practiceGenerationLimit:null,relearningGenerationLimit:null,
    hypothesisGenerationLimit:null,falsificationGenerationLimit:null,
    previousResultComparisonRequired:true,
    externalGameplayPracticeDrills:externalDrills.length,
    phase4GeneralizationDrills:phase4Drills.length,adaptiveImprovementDrills:adaptiveDrills.length,
    targetedCodingPracticeDrills:targetedDrills.length,drills
  };
}

function isIdlePracticeTask(task={}){
  return (task?.evidence||[]).some(x=>clean(x)==='learning-practice-only')||/^LEARNING-PRACTICE-/.test(clean(task?.id));
}
function idlePracticeBaseId(drill={}){
  return `LEARNING-PRACTICE-${clean(drill.id).replace(/[^A-Za-z0-9._-]+/g,'-').slice(0,72)}`;
}
function practiceTaskGeneration(taskId='',baseId=''){
  const id=clean(taskId),prefix=`${baseId}-g`;
  if(id===baseId)return 1;
  if(!id.startsWith(prefix))return 0;
  const value=Number(id.slice(prefix.length));
  return Number.isInteger(value)&&value>0?value:0;
}
function practiceArtifactScore(task={}){
  const marker=(task?.evidence||[]).map(clean).filter(x=>x.startsWith('practice-artifact-score:')).at(-1);
  return marker?Math.max(0,Number(marker.slice('practice-artifact-score:'.length))||0):null;
}
function nextPracticeGeneration(tasks=[],drill={}){
  const baseId=idlePracticeBaseId(drill);
  const rows=(tasks||[]).filter(isIdlePracticeTask).map(task=>({task,generation:practiceTaskGeneration(task?.id,baseId)})).filter(row=>row.generation>0).sort((a,b)=>a.generation-b.generation);
  if(!rows.length)return {baseId,generation:1,previousScore:null};
  const latest=rows[rows.length-1],status=lower(latest.task?.status);
  if(['queued','running','blocked'].includes(status))return null;
  // 같은 과제가 연속 두 차례 실패하고 개선도 없으면 새 원인/근거가 나오기 전에는 무한 재시도하지 않는다.
  const recent=rows.slice(-2);
  if(recent.length===2&&recent.every(row=>lower(row.task?.status)==='failed'&&
    (row.task?.evidence||[]).map(clean).includes('practice-artifact-improved:NO')))return null;
  const verifiedScores=rows
    .filter(row=>{
      const evidence=(row.task?.evidence||[]).map(clean);
      return ['verified','done'].includes(lower(row.task?.status))||evidence.includes('practice-artifact-improved:YES');
    })
    .map(row=>practiceArtifactScore(row.task))
    .filter(score=>score!==null);
  const previousScore=verifiedScores.length?Math.max(...verifiedScores):null;
  return {baseId,generation:latest.generation+1,previousScore};
}
function idlePracticeTaskId(drill={},generation=1){
  return `${idlePracticeBaseId(drill)}-g${Math.max(1,Number(generation)||1)}`;
}
function practiceStatusRank(status=''){
  return ({running:7,queued:6,blocked:5,verified:4,done:4,failed:3,cancelled:1})[lower(status)]||0;
}
export function dedupeIdlePracticeTasks(tasksInput=[]){
  const tasks=Array.isArray(tasksInput)?tasksInput:[];
  const groups=new Map(),firstIndex=new Map();
  for(let i=0;i<tasks.length;i++){
    const task=tasks[i];
    if(!isIdlePracticeTask(task)||!clean(task?.id))continue;
    const id=clean(task.id);
    if(!groups.has(id)){groups.set(id,[]);firstIndex.set(id,i);}
    groups.get(id).push(task);
  }
  let removed=0;
  const canonical=new Map();
  for(const [id,rows] of groups.entries()){
    if(rows.length<2){canonical.set(id,rows[0]);continue;}
    removed+=rows.length-1;
    const sorted=[...rows].sort((a,b)=>practiceStatusRank(b?.status)-practiceStatusRank(a?.status)||Number(b?.retries||0)-Number(a?.retries||0)||Number((b?.evidence||[]).length)-Number((a?.evidence||[]).length));
    const winner=sorted[0];
    canonical.set(id,{
      ...winner,
      retries:Math.max(...rows.map(row=>Number(row?.retries||0))),
      maxRetries:Math.max(...rows.map(row=>Number(row?.maxRetries||0))),
      evidence:[...new Set(rows.flatMap(row=>Array.isArray(row?.evidence)?row.evidence:[]).map(clean).filter(Boolean))]
    });
  }
  const next=[];
  for(let i=0;i<tasks.length;i++){
    const task=tasks[i];
    if(!isIdlePracticeTask(task)||!clean(task?.id)){next.push(task);continue;}
    const id=clean(task.id);
    if(firstIndex.get(id)!==i)continue;
    next.push(canonical.get(id)||task);
  }
  return {tasks:next,changed:removed>0,removed};
}

export function injectIdlePracticeTask(queueInput={},idlePracticeInput={}){
  const inputTasks=Array.isArray(queueInput?.tasks)?queueInput.tasks:[];
  const deduped=dedupeIdlePracticeTasks(inputTasks);
  const tasks=deduped.tasks;
  const normalizedQueue=deduped.changed?{...queueInput,tasks}:queueInput;
  const candidates=(idlePracticeInput?.drills||[])
    .map((drill,index)=>({drill,index,next:nextPracticeGeneration(tasks,drill)}))
    .filter(row=>row.next)
    .sort((a,b)=>a.next.generation-b.next.generation||a.index-b.index);
  if(!candidates.length)return {queue:normalizedQueue,added:false,changed:deduped.changed,deduped:deduped.removed,reason:'ALL_PRACTICE_GENERATIONS_ACTIVE'};
  const {drill,next}=candidates[0];
  const id=idlePracticeTaskId(drill,next.generation);
  const phase4=drill?.phase4Benchmark===true;
  const robloxCodePractice=drill?.robloxCodePractice===true;
  const codingPractice=Boolean(clean(drill?.codingPracticeDrill));
  const unityCodePractice=codingPractice&&lower(drill.platformProfile)==='unity';
  const artifactPractice=!unityCodePractice&&!robloxCodePractice&&!phase4&&(drill?.domains||[]).some(domain=>['CORE_LOOP','STATE_MACHINE','COMBAT','AI','PROGRESSION','ECONOMY','SAVE','MOBILE_INPUT','UI_STATE','PERFORMANCE','ASSET_PRODUCTION','ASSET_ADAPTATION','LIVING_MOTION','ANIMATION_FEEL','VFX','AUDIO_FEEL','CAMERA_LANGUAGE','CONCEPT_DIRECTION','WORLD_GENERATION','LEVEL_DESIGN','ROUTE_DESIGN','STREAMING_OPTIMIZATION','MAIN_STORY_GENERATION','QUEST_GRAPH','FORESHADOWING_PAYOFF','TWIST_EVIDENCE_CHAIN','CHARACTER_VOICE','CHARACTER_RELATIONSHIP_MEMORY','CHARACTER_BEHAVIOR','COMPANION_BEHAVIOR','NPC_BEHAVIOR','MONSTER_BEHAVIOR_PERSONALITY','WORLD_NARRATIVE_BINDING','WEB_RUNTIME'].includes(upper(domain)));
  const goal=[
    '[VIBE_LEARNING_PRACTICE]',
    `kind=${clean(drill.kind)}`,
    `domains=${(drill.domains||[]).join(',')||'GENERAL'}`,
    `practiceGeneration=${next.generation}`,
    next.previousScore!==null?`previousArtifactScore=${next.previousScore}`:'',
    unityCodePractice?'practiceMode=UNITY_CODE':robloxCodePractice?'practiceMode=ROBLOX_CODE':artifactPractice?'practiceMode=WEB_ARTIFACT':'practiceMode=ANALYSIS',
    robloxCodePractice?'robloxPracticeDrill='+clean(drill.robloxPracticeDrill):'',
    codingPractice?'codingPracticeDrill='+clean(drill.codingPracticeDrill):'',
    clean(drill.sourceFailure)?`sourceFailure=${clean(drill.sourceFailure)}`:'',
    drill.improvementOnly===true?`verifiedLearningGap=${clean(drill.optimizationReason)}; no production promotion`:'',
    drill.measurement?`measuredPracticeFocus=${clean(drill.measurement.focus)}; platform=${clean(drill.measurement.platform)}; samples=${drill.measurement.samples}`:'',
    drill.externalGameplayPractice?'APK 입력 관찰을 참고한 독립 엔진 실습이다. 동일 게임 행동·물리·모션·메뉴의 재현 성공은 별도 관찰 비교 전까지 미확인이다.':'',
    phase4?`phase4CapabilityId=${clean(drill.phase4CapabilityId)}`:'',
    phase4?`phase4BenchmarkCaseId=${clean(drill.phase4BenchmarkCaseId)}`:'',
    phase4?`phase4PairId=${clean(drill.phase4PairId)}`:'',
    phase4?`phase4Role=${upper(drill.phase4Role)}`:'',
    phase4?`phase4HoldoutGameId=${clean(drill.holdoutGameId)}`:'',
    phase4?`phase4UnseenProblemFingerprint=${clean(drill.unseenProblemFingerprint)}`:'',
    drill?.companyGraphicsLibrary===true?`companyGraphicsLibrary=YES`:'',
    clean(drill?.platformProfile)?`platformProfile=${upper(drill.platformProfile)}`:'',
    phase4?'phase4ScreenOnly=YES':'',
    '소스 파일을 수정하지 않는다. '+practiceInstructionForDrill(drill),
    '이 결과는 연습 전용이며 production PASS, QA PASS, release evidence로 사용할 수 없다.',
    phase4?'이 screen 결과 자체는 GENERALIZED_VERIFIED 증거로 사용할 수 없다. 실제 fresh QA/regression/native runtime 증거는 별도 기존 검증 경로가 필요하다.':''
  ].filter(Boolean).join('\n');
  const phase4Evidence=phase4?[
    'phase4-generalization-screen-only',
    `phase4-capability-id:${clean(drill.phase4CapabilityId)}`,
    `phase4-benchmark-case:${clean(drill.phase4BenchmarkCaseId)}`,
    `phase4-benchmark-pair:${clean(drill.phase4PairId)}`,
    `phase4-benchmark-role:${upper(drill.phase4Role)}`,
    `phase4-unseen-game:${clean(drill.holdoutGameId)}`,
    `phase4-unseen-problem-fingerprint:${clean(drill.unseenProblemFingerprint)}`,
    'phase4-strong-generalization-evidence:NO'
  ]:[];
  const task={
    id,gameId:phase4?(clean(drill.holdoutGameId)||null):null,target:unityCodePractice?'unity':robloxCodePractice?'roblox':phase4?(lower(drill.targetEngine)||'web'):'web',robloxPracticeDrill:robloxCodePractice?clean(drill.robloxPracticeDrill):null,codingPracticeDrill:codingPractice?clean(drill.codingPracticeDrill):null,department:'learning',type:'research',goal,
    ...(drill.externalGameplayPractice?{externalGameplayPractice:drill.externalGameplayPractice}:{}),
    responsibleFiles:[],dependencies:[],priority:robloxCodePractice||codingPractice?'high':'low',releaseState:'other',status:'queued',
    retries:0,maxRetries:1,ownerDirective:false,requiresOwnerDecision:false,protectedChange:false,
    paidResourceRequired:false,sourceRoot:`learning-practice:${clean(drill.id)}`,
    speculativeEligible:false,estimatedRisk:'low',
    evidence:['learning-practice-only','production-pass:NO',`practice-kind:${clean(drill.kind)}`,`practice-generation:${next.generation}`,artifactPractice?'learning-web-artifact-practice':'learning-analysis-practice',...(drill?.companyGraphicsLibrary===true?['company-graphics-library-24h','company-graphics-library-prepared-not-promoted',`company-graphics-platform:${upper(drill.platformProfile)}`]:[]),...(drill.domains||[]).map(d=>`practice-domain:${clean(d)}`),...phase4Evidence].filter(Boolean),
    completionCriteria:[unityCodePractice?'PRACTICE_CSHARP_VARIANTS_EXECUTED':robloxCodePractice?'PRACTICE_LUAU_VARIANTS_EXECUTED':artifactPractice?'PRACTICE_WEB_ARTIFACT_VERIFIED':'PRACTICE_ANALYSIS_COMPLETED','REPOSITORY_SOURCE_WRITE_ZERO','PRODUCTION_PASS_NO',...(phase4?['PHASE4_SCREEN_ONLY_NO_GENERALIZATION_PROMOTION']:[])]
  };
  return {queue:{...queueInput,tasks:[...tasks,task]},added:true,changed:true,deduped:deduped.removed,reason:'PRACTICE_SIGNAL_ENQUEUED',task,practiceGeneration:next.generation,previousArtifactScore:next.previousScore,artifactPractice};
}

function get(item,...keys){for(const k of keys){const v=item?.[k];if(v!==undefined&&v!==null&&v!=='')return v;}return null;}
function verifiedWebSemanticContext(experienceInput={},gameId=''){
  const records=(experienceInput?.records||[]).filter(record=>record?.verified===true&&record?.reusable===true&&upper(record?.outcome)==='PASS'&&lower(record?.engine)==='web'&&clean(record?.gameId)===clean(gameId)).sort((a,b)=>String(b?.lastVerifiedAt||b?.createdAt||'').localeCompare(String(a?.lastVerifiedAt||a?.createdAt||'')));
  const values={},sourceExperienceIds=[];
  let runtimeEvidence=null;
  for(const record of records){
    sourceExperienceIds.push(clean(record.id));
    if(!runtimeEvidence){const marker=(record.evidence||[]).map(clean).find(value=>value.startsWith('web-runtime-evidence:'));if(marker)runtimeEvidence=marker.slice('web-runtime-evidence:'.length);}
    for(const pattern of record.reusablePatterns||[]){
      const match=/^WEB_SEMANTIC:([A-Z_]+):(.+)$/.exec(clean(pattern));
      if(!match||values[match[1]])continue;
      values[match[1]]=clean(match[2]);
    }
  }
  return{values,sourceExperienceIds:uniq(sourceExperienceIds),runtimeEvidence};
}
const PROJECT_MACHINE_FIELDS=Object.freeze(["PROJECT_PHASE","PLATFORM","GENRE","WEB_BASELINE","ROBLOX_HANDOFF","POST_RELEASE_FOCUS_RUNNER","LEARNING_CONTEXT","NEXT_MACHINE_ACTION"]);
const PROJECT_MACHINE_STAGES=Object.freeze(new Set([
  'PLATFORM_AND_GENRE_LOCKED','WEB_BASE_IMPLEMENTATION','WEB_RUNTIME_VALIDATION','WEB_DEVELOPMENT_BASELINE_READY',
  'TARGET_PLATFORM_SOURCE_BIND','TARGET_PLATFORM_RUNTIME','TARGET_PLATFORM_INDEPENDENT_QA',
  'TARGET_PLATFORM_REGRESSION','RELEASE_PROMOTION','POST_RELEASE_FOCUSED_DEVELOPMENT'
]));
function permanentProjectIds(roadmapInput={}){
  return new Set((Array.isArray(roadmapInput?.permanentProjectRemoval?.ids)?roadmapInput.permanentProjectRemoval.ids:[]).map(clean).filter(Boolean));
}
function webBaselinePassed(item={}){
  return Boolean(item.webValidationPassedAt||item.webPromotionRevalidationPassed===true||item.formalImplementationPassed===true);
}
function releasedRobloxProject(item={}){
  const platform=upper(get(item,'selectedPlatform','targetPlatform','INITIAL_TARGET_PLATFORM'));
  const evidence=item.robloxReleaseEvidence||{};
  const sourceRevision=clean(item.robloxSourceCommit);
  const artifactIdentity=clean(item.robloxBuildArtifactIdentity);
  return platform==='ROBLOX'
    &&item.robloxReleaseClaim===true
    &&evidence.published===true
    &&clean(evidence.sourceRevision)===sourceRevision
    &&clean(evidence.artifactIdentity)===artifactIdentity
    &&Number(evidence.versionNumber||0)>0
    &&item.robloxFinalReviewPassed===true
    &&item.robloxRegressionPassed===true
    &&item.robloxExactRevisionPassed===true
    &&/^[a-f0-9]{40}$/i.test(sourceRevision)
    &&/^sha256:[a-f0-9]{64}$/i.test(artifactIdentity);
}
function projectGenre(item={}){
  return clean(get(item,'genre','selectedGenre','gameGenre')||item?.robloxBuildProfile?.genre||item?.designBaseline?.robloxBuildProfile?.genre)||null;
}
function buildWebBaselineState(item={},verifiedSemantic={}){
  const semantic=verifiedSemantic.values||{};
  const passed=webBaselinePassed(item);
  const numberOrNull=value=>value===null||value===undefined||value===''?null:(Number.isFinite(Number(value))?Number(value):null);
  return {
    required:true,
    state:passed?'VERIFIED':'PENDING',
    sourcePath:clean(get(item,'webSourcePath','webPath','sourcePath'))||null,
    evidencePath:clean(get(item,'webValidationEvidencePath','webRuntimeEvidence'))||verifiedSemantic.runtimeEvidence||null,
    sourceIndexSha256:clean(get(item,'webSourceIndexSha256'))||null,
    designBaselineSha256:clean(get(item,'webDesignBaselineSha256'))||null,
    validationSchemaVersion:numberOrNull(get(item,'webValidationSchemaVersion')),
    strictScore:numberOrNull(get(item,'webStrictScore')),
    promotionRevalidationPassed:item.webPromotionRevalidationPassed===true,
    CORE_LOOP:get(item,'coreLoop','webCoreLoop','gameplayLoop')||semantic.CORE_LOOP||null,
    STATE_MODEL:get(item,'stateModel','webStateModel')||semantic.STATE_MODEL||null,
    PROGRESSION_MODEL:get(item,'progressionModel')||semantic.PROGRESSION_MODEL||null,
    UI_FLOW:get(item,'uiFlow')||semantic.UI_FLOW||null,
    INPUT_INTENT:get(item,'inputIntent')||semantic.INPUT_INTENT||null,
    SAVE_MEANING:get(item,'saveMeaning','saveModel')||semantic.SAVE_MEANING||null,
    CONTENT_STRUCTURE:get(item,'contentStructure')||semantic.CONTENT_STRUCTURE||null,
    BALANCE_INTENT:get(item,'balanceIntent')||semantic.BALANCE_INTENT||null
  };
}
function derivedProjectPhase(item={},platform='',genre=null){
  if(releasedRobloxProject(item))return'POST_RELEASE_FOCUSED_DEVELOPMENT';
  const explicit=upper(get(item,'PROJECT_PHASE','projectPhase','developmentStage'));
  if(PROJECT_MACHINE_STAGES.has(explicit))return explicit;

  // Downstream machine evidence is monotonic authority. Missing descriptive metadata
  // must never project an already-built/runtime-tested project back to initial locking.
  const execution=item?.executionEvidence&&typeof item.executionEvidence==='object'?item.executionEvidence:{};
  if(platform==='ROBLOX'){
    const sourceRevision=clean(item.robloxSourceCommit||execution.sourceRevision);
    const runtimePassed=item.robloxRuntimePassed===true||execution.runtimePassed===true;
    const independentQaPassed=item.robloxIndependentQaPassed===true||execution.independentQaPassed===true;
    const regressionPassed=item.robloxRegressionPassed===true||execution.regressionPassed===true;
    if(regressionPassed&&item.robloxExactRevisionPassed===true)return'RELEASE_PROMOTION';
    if(independentQaPassed)return'TARGET_PLATFORM_REGRESSION';
    if(runtimePassed)return'TARGET_PLATFORM_INDEPENDENT_QA';
    if(sourceRevision)return'TARGET_PLATFORM_RUNTIME';
    const currentStep=upper(get(item,'currentStep','resumeStage'));
    if(currentStep==='TARGET_PLATFORM_SOURCE_BIND'||currentStep==='TARGET_PLATFORM_TECHNICAL_VALIDATION'||currentStep==='TARGET_PLATFORM_RUNTIME_FOUNDATION'){
      return'TARGET_PLATFORM_SOURCE_BIND';
    }
  }

  if(!platform||!genre)return'AWAITING_PLATFORM_AND_GENRE_LOCK';
  if(!webBaselinePassed(item)){
    if(item.webRuntimeValidationStartedAt||item.webValidationStartedAt)return'WEB_RUNTIME_VALIDATION';
    return'WEB_BASE_IMPLEMENTATION';
  }
  if(platform!=='ROBLOX')return'TARGET_PLATFORM_SOURCE_BIND';
  return'TARGET_PLATFORM_SOURCE_BIND';
}
function nextMachineAction(item={},phase='',handoff=null){
  if(phase==='AWAITING_PLATFORM_AND_GENRE_LOCK')return'LOCK_PLATFORM_AND_GENRE_AFTER_VERIFICATION';
  if(phase==='WEB_BASE_IMPLEMENTATION')return'IMPLEMENT_WEB_CORE_LOOP_AND_BASE_SYSTEMS';
  if(phase==='WEB_RUNTIME_VALIDATION')return'VALIDATE_WEB_BASELINE';
  if(phase==='WEB_DEVELOPMENT_BASELINE_READY')return'BIND_WEB_BASELINE_TO_TARGET_PLATFORM';
  if(phase==='TARGET_PLATFORM_SOURCE_BIND'){
    if(upper(get(item,'selectedPlatform','targetPlatform','INITIAL_TARGET_PLATFORM'))==='ROBLOX'&&handoff?.complete!==true)return'COMPLETE_VERIFIED_WEB_TO_ROBLOX_HANDOFF_CONTEXT';
    return'BUILD_TARGET_PLATFORM_FROM_WEB_AND_LEARNING_CONTEXT';
  }
  if(phase==='TARGET_PLATFORM_RUNTIME')return'RUN_TARGET_PLATFORM_RUNTIME';
  if(phase==='TARGET_PLATFORM_INDEPENDENT_QA')return'RUN_TARGET_PLATFORM_INDEPENDENT_QA';
  if(phase==='TARGET_PLATFORM_REGRESSION')return'RUN_TARGET_PLATFORM_REGRESSION';
  if(phase==='RELEASE_PROMOTION')return'PROMOTE_EXACT_VERIFIED_RELEASE';
  if(phase==='POST_RELEASE_FOCUSED_DEVELOPMENT')return'CONTINUE_ONE_FOCUSED_VERIFIED_DEVELOPMENT_CYCLE';
  return'REEVALUATE_CANONICAL_PROJECT_PHASE';
}
function projectMachineState(item={},experienceInput={},handoff=null){
  const gameId=clean(get(item,'gameId','id'));
  const platform=upper(get(item,'selectedPlatform','targetPlatform','INITIAL_TARGET_PLATFORM'))||null;
  const genre=projectGenre(item);
  const verifiedSemantic=verifiedWebSemanticContext(experienceInput,gameId);
  const phase=derivedProjectPhase(item,platform,genre);
  const released=releasedRobloxProject(item);
  return {
    gameId,
    PROJECT_PHASE:phase,
    PLATFORM:platform,
    GENRE:genre,
    WEB_BASELINE:buildWebBaselineState(item,verifiedSemantic),
    ROBLOX_HANDOFF:platform==='ROBLOX'?(handoff||{required:true,ready:false,reason:webBaselinePassed(item)?'VERIFIED_SEMANTIC_CONTEXT_INCOMPLETE':'WEB_BASELINE_NOT_VERIFIED'}):null,
    POST_RELEASE_FOCUS_RUNNER:{
      eligibleAfterRelease:platform==='ROBLOX',
      assigned:released,
      state:released?'ASSIGNED':'WAITING_FOR_VERIFIED_RELEASE',
      logicalRunnerPerProject:1,
      activeTaskMaxPerProject:1,
      sharedProtectedRunnerSlots:1,
      scheduler:'vibe2-24h-runner',
      worker:'vibe2-continuous-core',
      continuousRefill:true
    },
    LEARNING_CONTEXT:{
      authority:'VERIFIED_PLUS_TRANSFORMATIVE_RECOMBINATION_CONTEXT',
      verifiedSemanticExperienceIds:verifiedSemantic.sourceExperienceIds,
      canonicalDistillation:'vibe2-learning-runtime:company-learning/distillation-status.json',
      transformativeRecombination:'vibe2-learning-runtime:company-learning/vibe3-recombination-memory.json',
      webBaselinePortableToRoblox:true,
      rawSourceCopyAllowed:false,
      rawAssetCopyAllowed:false,
      gateBypass:false,
      continuousLearning:true
    },
    NEXT_MACHINE_ACTION:nextMachineAction(item,phase,handoff)
  };
}
function postReleaseFocusQueueTask(task={},removedIds=new Set()){
  const gameId=clean(task.gameId);
  if(!gameId||removedIds.has(gameId)||clean(task.blocker)==='lifecycle-inactive:REMOVED_PERMANENTLY')return false;
  const evidence=new Set((task.evidence||[]).map(clean));
  const historical=task.historicalDeploymentRecovery===true||evidence.has('historical-deployment-recovery:yes');
  const status=lower(task.status);
  const retryableFailed=status==='failed'&&Number(task.retries||0)<=Number(task.maxRetries??2);
  const legacyLifecycleSync=historical&&status==='cancelled'&&clean(task.blocker)==='lifecycle-inactive:MISSING_FROM_CATALOG';
  return lower(task.target)==='roblox'
    &&lower(task.department)==='development'
    &&lower(task.type)==='implementation'
    &&task.postReleaseFocused===true
    &&(['queued','running','blocked'].includes(status)||retryableFailed||legacyLifecycleSync);
}
function postReleaseFocusProjectState(task={},experienceInput={}){
  const gameId=clean(task.gameId);
  const evidence=(task.evidence||[]).map(clean);
  const evidenceSet=new Set(evidence);
  const historical=task.historicalDeploymentRecovery===true||evidenceSet.has('historical-deployment-recovery:yes');
  const status=lower(task.status);
  const verifiedSemantic=verifiedWebSemanticContext(experienceInput,gameId);
  const recipe=evidence.find(value=>value.startsWith('recombination-recipe:'))?.slice('recombination-recipe:'.length)||null;
  const runnerState=status==='running'?'RUNNING'
    :status==='queued'?'ASSIGNED'
    :status==='blocked'?'BLOCKED'
    :status==='failed'?'RECOVERY_PENDING'
    :'WAITING_FOR_LIFECYCLE_SYNC';
  const nextAction=status==='running'?'CONTINUE_POST_RELEASE_FOCUSED_GAP'
    :status==='queued'?'EXECUTE_POST_RELEASE_FOCUSED_GAP'
    :status==='blocked'?'RECOVER_OR_RESUME_POST_RELEASE_FOCUSED_GAP'
    :status==='failed'?'REQUEUE_RETRYABLE_POST_RELEASE_FOCUSED_GAP'
    :'SYNC_HISTORICAL_MAINTENANCE_LIFECYCLE';
  return {
    gameId,
    PROJECT_PHASE:'POST_RELEASE_FOCUSED_DEVELOPMENT',
    PLATFORM:'ROBLOX',
    GENRE:projectGenre(task),
    WEB_BASELINE:{
      requiredForNewPlatformLifecycle:true,
      requiredForThisMaintenanceCycle:historical?false:true,
      state:'NOT_BOUND_IN_CURRENT_COMPANY_QUEUE_SNAPSHOT',
      verified:false,
      sourcePath:null,
      evidencePath:null,
      currentCompanyWebBaselineBound:false,
      historicalDeploymentRecovery:historical,
      reason:historical?'HISTORICAL_NATIVE_MAINTENANCE_DOES_NOT_CLAIM_CURRENT_WEB_BASELINE':'CURRENT_COMPANY_WEB_BASELINE_NOT_PRESENT_IN_QUEUE_SNAPSHOT'
    },
    ROBLOX_HANDOFF:historical?{
      requiredForThisMaintenanceCycle:false,
      ready:false,
      historicalDeploymentRecovery:true,
      currentWebHandoffClaim:false,
      nativeReverificationRequired:true,
      webEvidenceSubstitutesRobloxQa:false,
      reason:'HISTORICAL_NATIVE_MAINTENANCE_USES_EXISTING_VERIFIED_ROBLOX_LINEAGE'
    }:{
      required:true,
      ready:false,
      currentWebHandoffClaim:false,
      webEvidenceSubstitutesRobloxQa:false,
      reason:'CURRENT_COMPANY_WEB_HANDOFF_NOT_PRESENT_IN_QUEUE_SNAPSHOT'
    },
    POST_RELEASE_FOCUS_RUNNER:{
      eligibleAfterRelease:true,
      assigned:['queued','running','blocked'].includes(status),
      state:runnerState,
      queueTaskId:clean(task.id)||null,
      queueStatus:status||null,
      logicalRunnerPerProject:1,
      activeTaskMaxPerProject:1,
      sharedProtectedRunnerSlots:1,
      scheduler:'vibe2-24h-runner',
      worker:'vibe2-continuous-core',
      continuousRefill:true,
      historicalDeploymentRecovery:historical
    },
    LEARNING_CONTEXT:{
      authority:'VERIFIED_PLUS_TRANSFORMATIVE_RECOMBINATION_CONTEXT',
      verifiedSemanticExperienceIds:verifiedSemantic.sourceExperienceIds,
      canonicalDistillation:'vibe2-learning-runtime:company-learning/distillation-status.json',
      transformativeRecombination:'vibe2-learning-runtime:company-learning/vibe3-recombination-memory.json',
      recombinationRecipeId:recipe,
      rawSourceCopyAllowed:false,
      rawAssetCopyAllowed:false,
      gateBypass:false,
      continuousLearning:true
    },
    NEXT_MACHINE_ACTION:nextAction
  };
}
export function buildWebRobloxHandoffs(companyQueueInput={},experienceInput={},queueInput={},roadmapInput={}){
  const removedIds=permanentProjectIds(roadmapInput);
  const items=(companyQueueInput?.items||companyQueueInput?.projects||[]).filter(item=>!removedIds.has(clean(get(item,'gameId','id'))));
  const handoffs=[];
  const handoffByGameId=new Map();
  for(const item of items){
    const platform=upper(get(item,'selectedPlatform','targetPlatform','INITIAL_TARGET_PLATFORM'));
    if(platform!=='ROBLOX'||!webBaselinePassed(item))continue;
    const gameId=clean(get(item,'gameId','id'));if(!gameId)continue;
    const verifiedSemantic=verifiedWebSemanticContext(experienceInput,gameId);
    const semantic=verifiedSemantic.values;
    const handoff={
      gameId,selectedPlatform:'ROBLOX',sourceStage:'WEB_VALIDATED_EXECUTABLE_BLUEPRINT',
      CORE_LOOP:get(item,'coreLoop','webCoreLoop','gameplayLoop')||semantic.CORE_LOOP||null,
      STATE_MODEL:get(item,'stateModel','webStateModel')||semantic.STATE_MODEL||null,
      COMBAT_AI_INTENT:get(item,'combatAiIntent','combatModel','aiModel')||semantic.COMBAT_AI_INTENT||null,
      PROGRESSION_MODEL:get(item,'progressionModel')||semantic.PROGRESSION_MODEL||null,
      ECONOMY_MEANING:get(item,'economyMeaning','economyModel')||semantic.ECONOMY_MEANING||null,
      UI_FLOW:get(item,'uiFlow')||semantic.UI_FLOW||null,
      INPUT_INTENT:get(item,'inputIntent')||semantic.INPUT_INTENT||null,
      SAVE_MEANING:get(item,'saveMeaning','saveModel')||semantic.SAVE_MEANING||null,
      CONTENT_STRUCTURE:get(item,'contentStructure')||semantic.CONTENT_STRUCTURE||null,
      BALANCE_INTENT:get(item,'balanceIntent')||semantic.BALANCE_INTENT||null,
      VERIFIED_FAILURES:get(item,'verifiedFailures','webVerifiedFailures')||[],
      VERIFIED_FIXES:get(item,'verifiedFixes','webVerifiedFixes')||[],
      WEB_RUNTIME_EVIDENCE:get(item,'webValidationPassedAt','webRuntimeEvidence')||verifiedSemantic.runtimeEvidence||null,
      discardAsImplementation:['DOM_STRUCTURE','CSS_IMPLEMENTATION','WEB_RENDERING_HACKS','WEB_ONLY_STORAGE_CODE'],
      robloxNativeReimplementationRequired:true,
      webEvidenceSubstitutesRobloxQa:false,
      verifiedSemanticExperienceIds:verifiedSemantic.sourceExperienceIds
    };
    handoff.complete=['CORE_LOOP','STATE_MODEL','PROGRESSION_MODEL','UI_FLOW','INPUT_INTENT','SAVE_MEANING','CONTENT_STRUCTURE','BALANCE_INTENT','WEB_RUNTIME_EVIDENCE'].every(k=>handoff[k]!=null);
    handoffs.push(handoff);
    handoffByGameId.set(gameId,handoff);
  }
  const companyProjects=items.map(item=>{
    const gameId=clean(get(item,'gameId','id'));
    return projectMachineState(item,experienceInput,handoffByGameId.get(gameId)||null);
  }).filter(project=>project.gameId);
  const companyProjectIds=new Set(companyProjects.map(project=>project.gameId));
  const focusStatusRank={running:0,queued:1,blocked:2,failed:3,cancelled:4};
  const focusByGameId=new Map();
  for(const task of queueInput?.tasks||[]){
    if(!postReleaseFocusQueueTask(task,removedIds))continue;
    const gameId=clean(task.gameId);
    if(companyProjectIds.has(gameId))continue;
    const existing=focusByGameId.get(gameId);
    if(!existing||Number(focusStatusRank[lower(task.status)]??99)<Number(focusStatusRank[lower(existing.status)]??99))focusByGameId.set(gameId,task);
  }
  const projects=[
    ...companyProjects,
    ...[...focusByGameId.values()].map(task=>postReleaseFocusProjectState(task,experienceInput))
  ];
  return {
    version:1,
    projectStateVersion:1,
    kind:'vibe2-web-roblox-handoffs',
    requiredProjectFields:[...PROJECT_MACHINE_FIELDS],
    projects,
    handoffs,
    gateBypass:false,
    authority:'verified-handoff-context-only'
  };
}

const SPECIALIZED_QUEUE_POSITIVE_EVIDENCE=freeze({
  VERIFIED_GAME_VISUAL_DNA_COMPATIBILITY_PASS:'concept direction visual identity environment composition game visual dna compatibility',
  VERIFIED_WORLD_ROUTE_NAVIGATION_PASS:'world generation level design route design navigation objective reachability',
  VERIFIED_STREAMING_MOBILE_BUDGET_PASS:'streaming optimization chunk budget lod mobile world performance',
  VERIFIED_NARRATIVE_GAMEPLAY_CAUSALITY_PASS:'storytelling narrative structure main story generation story transition causality',
  VERIFIED_QUEST_GRAPH_PASS:'quest design quest graph prerequisite consequence',
  VERIFIED_CHARACTER_PERSONA_VOICE_MEMORY_PASS:'character persona character voice relationship memory character behavior',
  VERIFIED_WORLD_NARRATIVE_STATE_PASS:'world narrative world narrative binding faction state world state consistency'
});
const SPECIALIZED_QUEUE_NEGATIVE_EVIDENCE=freeze({
  VERIFIED_CONCEPT_CONFLICT:'concept direction visual identity concept conflict style conflict',
  VERIFIED_NAVIGATION_REACHABILITY_FAILURE:'world generation level design route design navigation unreachable objective',
  VERIFIED_STREAMING_HITCH:'streaming optimization streaming hitch chunk budget performance',
  VERIFIED_MOBILE_WORLD_BUDGET_FAILURE:'streaming optimization mobile world performance budget failure',
  VERIFIED_KNOWLEDGE_LEAK:'dialogue character voice relationship memory knowledge boundary leak',
  VERIFIED_PAYOFF_MISS:'storytelling narrative structure foreshadow payoff miss',
  VERIFIED_VOICE_COLLAPSE:'dialogue character voice persona voice collapse',
  VERIFIED_QUEST_REPETITION:'quest design quest graph repetitive quest structure',
  VERIFIED_RELATIONSHIP_INCONSISTENCY:'relationship memory character relationship memory inconsistency',
  VERIFIED_WORLD_STATE_CONTRADICTION:'world narrative binding world state contradiction faction state inconsistency',
  VERIFIED_STORY_SOFTLOCK:'narrative structure quest graph story softlock state machine',
  VERIFIED_FACTION_RELATIONSHIP_INCONSISTENCY:'faction relationship relationship memory world narrative binding inconsistency',
  VERIFIED_STORY_TRANSITION_CAUSALITY_FAILURE:'story transition narrative structure main story generation causality failure'
});

function specializedNativePositiveProof(engine='',evidence=[]){
  const target=lower(engine);
  const nativeDomains=nativeDomainsForEngine(target);
  if(!nativeDomains)return{required:false,pass:true,evidence:null,blockedReason:null};
  if(['uefn','fortnite_uefn','fortnite-uefn','fortnite'].includes(target)){
    return{required:true,pass:false,evidence:null,blockedReason:'UEFN_AUTHORITATIVE_EXECUTOR_EVIDENCE_CONTRACT_MISSING'};
  }
  const prefix=target==='roblox'?'roblox-verification-run:':target==='unity'?'unity-verification-run:':'';
  if(!prefix)return{required:true,pass:false,evidence:null,blockedReason:'TARGET_ENGINE_QA_EVIDENCE_PATTERN_MISSING'};
  const rows=(evidence||[]).map(clean).filter(Boolean);
  const direct=rows.find(value=>value.toLowerCase().startsWith(prefix)&&value.slice(prefix.length).trim())||null;
  const fanInPrefix='specialized-native-runtime-evidence:'+prefix;
  const fanIn=rows.find(value=>value.toLowerCase().startsWith(fanInPrefix)&&value.slice(fanInPrefix.length).trim())||null;
  const hit=direct||fanIn;
  return{required:true,pass:Boolean(hit),evidence:hit,blockedReason:hit?null:'AUTHORITATIVE_TARGET_ENGINE_QA_MISSING'};
}

export function collectVerifiedSpecializedQueueExperience(queueInput={}){
  const records=[];
  const positiveStatuses=new Set(['verified','done']);
  const negativeStatuses=new Set(['failed','verified','done']);
  for(const task of queueInput?.tasks||[]){
    const status=lower(task?.status);
    const evidence=(task?.evidence||[]).map(clean).filter(Boolean);
    if(!positiveStatuses.has(status)&&!negativeStatuses.has(status))continue;
    const normalized=new Set(evidence.map(upper));
    const exactMarker=marker=>normalized.has(marker);
    const fanInProvenance=
      normalized.has('SPECIALIZED-FINAL-VERIFICATION:PASS')
      &&normalized.has('SPECIALIZED-FINAL-AUTHORITY:FAN_IN_AFTER_FULL_REGRESSION');
    const gameId=clean(task?.gameId)||'unknown';
    const engine=lower(task?.target||task?.engine);
    const gameTargetEligible=['web','unity','roblox','uefn','fortnite','fortnite_uefn','fortnite-uefn'].includes(engine);
    const nativeProof=specializedNativePositiveProof(engine,evidence);
    const positiveMarkers=gameTargetEligible&&fanInProvenance&&nativeProof.pass
      ?Object.keys(SPECIALIZED_QUEUE_POSITIVE_EVIDENCE).filter(exactMarker)
      :[];
    const negativeVerification=normalized.has('SPECIALIZED-NEGATIVE-VERIFICATION:FAIL');
    const negativeAuthority=[
      'SPECIALIZED-NEGATIVE-AUTHORITY:FOCUSED_QA',
      'SPECIALIZED-NEGATIVE-AUTHORITY:RUNTIME_QA',
      'SPECIALIZED-NEGATIVE-AUTHORITY:FAN_IN_RUNTIME_FAILURE'
    ].find(token=>normalized.has(token))||null;
    const negativeProvenance=gameTargetEligible&&negativeVerification&&Boolean(negativeAuthority);
    const negativeMarkers=negativeProvenance
      ?Object.keys(SPECIALIZED_QUEUE_NEGATIVE_EVIDENCE).filter(exactMarker)
      :[];
    const infrastructureFailure=task?.infrastructureFailure===true||evidence.some(value=>/infrastructure[ _-]?failure\s*[:=]\s*(?:true|yes|1)|infra[ _-]?failure\s*[:=]\s*(?:true|yes|1)/i.test(value));
    const runIdentity=evidence.find(value=>value.startsWith('actions-run:'))||evidence.find(value=>value.startsWith('qa-run:'))||evidence.filter(value=>value.startsWith('vibe2/candidate/')).at(-1)||clean(task?.id)||'unknown-run';
    const traceEvidence=evidence.filter(value=>/^(?:actions-run:|qa-run:|vibe2\/candidate\/|candidate-sha:|source-revision:|artifact-id:|runtime-evidence-ref:|qa-evidence-ref:|roblox-verification-run:|unity-verification-run:|specialized-native-runtime-evidence:(?:roblox-verification-run:|unity-verification-run:))/i.test(value)).slice(-20);
    const base={
      gameId,engine,verified:true,reusable:true,
      taskType:'specialized-game-development',
      problem:clean(task?.goal),
      goal:clean(task?.goal),
      evidence:[...traceEvidence,'source-task:'+clean(task?.id),'source-run:'+runIdentity],
      syntheticVerifiedQueueEvidence:true,
      sourceTaskId:clean(task?.id)||null,
      sourceRun:runIdentity,
      gameTargetEligible
    };
    if(positiveStatuses.has(status)&&positiveMarkers.length){
      const patterns=uniq(positiveMarkers.map(marker=>SPECIALIZED_QUEUE_POSITIVE_EVIDENCE[marker]));
      const id='specialized_queue_'+hash([clean(task?.id),runIdentity,'PASS',positiveMarkers.slice().sort().join('|')].join('|'));
      records.push({
        ...base,
        id,
        evidence:[...base.evidence,...positiveMarkers.map(marker=>'verified-marker:'+marker),...(nativeProof.evidence?['target-engine-qa-ref:'+nativeProof.evidence]:[]),'specialized-outcome-id:'+id],
        outcome:'PASS',
        change:patterns.join(' | '),
        reusablePatterns:patterns,
        verifiedEvidenceMarkers:positiveMarkers
      });
    }
    if(negativeStatuses.has(status)&&negativeMarkers.length&&!infrastructureFailure){
      const patterns=uniq(negativeMarkers.map(marker=>SPECIALIZED_QUEUE_NEGATIVE_EVIDENCE[marker]));
      const id='specialized_queue_'+hash([clean(task?.id),runIdentity,'FAIL',negativeMarkers.slice().sort().join('|')].join('|'));
      records.push({
        ...base,
        id,
        evidence:[...base.evidence,...negativeMarkers.map(marker=>'verified-marker:'+marker),'specialized-negative-verification:FAIL',`specialized-negative-authority:${negativeAuthority.split(':').at(-1)}`,'specialized-outcome-id:'+id],
        outcome:'FAIL',
        failureCause:negativeMarkers.join(' | '),
        avoidPatterns:patterns,
        verifiedEvidenceMarkers:negativeMarkers
      });
    }
  }
  return {
    version:1,
    kind:'verified-specialized-queue-experience',
    records,
    positive:records.filter(row=>upper(row.outcome)==='PASS').length,
    negative:records.filter(row=>upper(row.outcome)!=='PASS').length,
    authority:'verified-queue-evidence-to-existing-learning-motor-only'
  };
}

export function applyVerifiedSpecializedQueueOutcomes(stateInput={},queueInput={}){
  const state=createMasteryState(stateInput);
  const seen=new Set(state.seenExperienceIds||[]);
  const extracted=collectVerifiedSpecializedQueueExperience(queueInput);
  const fresh=extracted.records.filter(row=>!seen.has(clean(row.id)));
  const applied=applyVerifiedExperienceToMastery(state,extracted);
  return{
    state:applied.state,
    added:applied.added,
    positive:fresh.filter(row=>upper(row.outcome)==='PASS').length,
    negative:fresh.filter(row=>upper(row.outcome)!=='PASS').length,
    candidates:extracted.records.length
  };
}

export function mergeVerifiedSpecializedQueueExperienceMemory(experienceInput={},queueInput={}){
  const current=createVibeExperienceMemory(experienceInput);
  const extracted=collectVerifiedSpecializedQueueExperience(queueInput);
  const persistedOutcomeTokens=new Set(
    (current.records||[])
      .flatMap(row=>row?.evidence||[])
      .map(clean)
      .filter(value=>value.startsWith('specialized-outcome-id:'))
  );
  const fresh=extracted.records.filter(row=>!persistedOutcomeTokens.has('specialized-outcome-id:'+clean(row.id)));
  if(!fresh.length)return{
    memory:current,
    changed:false,
    added:0,
    positive:0,
    negative:0,
    candidates:extracted.records.length
  };
  const memory=createVibeExperienceMemory({records:[...(current.records||[]),...fresh]});
  return{
    memory,
    changed:true,
    added:fresh.length,
    positive:fresh.filter(row=>upper(row.outcome)==='PASS').length,
    negative:fresh.filter(row=>upper(row.outcome)!=='PASS').length,
    candidates:extracted.records.length
  };
}


function verifiedRobloxStudioPlayBinding(item={}){
  const evidence=item?.robloxInternalVibePlayEvidence||{};
  const candidate=item?.robloxRuntimeCandidateEvidence||item?.robloxInternalReleaseEvidence||{};
  const actions=Array.isArray(evidence?.actions)?evidence.actions:[];
  const checkpoints=Array.isArray(evidence?.checkpoints)?evidence.checkpoints:[];
  const requiredCheckpoints=checkpoints.filter(row=>row?.required!==false);
  const errors=Array.isArray(evidence?.errors)?evidence.errors:[];
  const sourceRevision=clean(item?.robloxSourceCommit);
  const artifactIdentity=clean(item?.robloxBuildArtifactIdentity);
  const artifactRunId=Number(item?.robloxFoundationF0Evidence?.artifactRunId||candidate?.artifactRunId||0);
  const exactArtifact=Boolean(
    sourceRevision&&artifactIdentity&&artifactRunId>0
    &&clean(evidence?.sourceRevision)===sourceRevision
    &&clean(evidence?.artifactIdentity)===artifactIdentity
    &&Number(evidence?.artifactRunId||0)===artifactRunId
    &&clean(candidate?.sourceRevision)===sourceRevision
    &&clean(candidate?.artifactIdentity)===artifactIdentity
    &&Number(candidate?.artifactRunId||0)===artifactRunId
  );
  const publishedCrossCheck=Boolean(
    candidate?.published===true
    &&/^[1-9]\d*$/.test(String(candidate?.universeId||''))
    &&/^[1-9]\d*$/.test(String(candidate?.placeId||''))
    &&Number(candidate?.versionNumber||0)>0
    &&evidence?.publishedCandidateCrossCheckPassed===true
    &&clean(evidence?.publishedCandidateCrossCheckAuthority)==='OPEN_CLOUD'
    &&String(evidence?.universeId||'')===String(candidate?.universeId||'')
    &&String(evidence?.placeId||'')===String(candidate?.placeId||'')
    &&Number(evidence?.versionNumber||0)===Number(candidate?.versionNumber||0)
  );
  const trustedObservation=Boolean(
    evidence?.actualPlay===true
    &&evidence?.localPlaceFile===true
    &&evidence?.onlinePlaceDirectOpen===false
    &&evidence?.robloxPlayerAutomation===false
    &&evidence?.rawSourceIncluded===false
    &&evidence?.rawGameplayValuesIncluded===false
    &&clean(evidence?.authority)==='vibe2-roblox-studio-runtime'
    &&exactArtifact
    &&publishedCrossCheck
    &&evidence?.capabilities?.studioTestService===true
  );
  const pass=Boolean(
    trustedObservation
    &&evidence?.pass===true
    &&evidence?.runtimeVerified===true
    &&evidence?.learningReusable===true
    &&evidence?.capabilities?.virtualInput===true
    &&actions.some(row=>row?.dispatched===true&&row?.ok===true)
    &&requiredCheckpoints.length>0
    &&requiredCheckpoints.every(row=>row?.pass===true)
    &&errors.length===0
  );
  const verifiedFailure=Boolean(
    trustedObservation
    &&!pass
    &&(
      errors.length>0
      ||requiredCheckpoints.some(row=>row?.pass!==true)
    )
  );
  return{pass,verifiedFailure,trustedObservation,evidence,candidate,actions,checkpoints,requiredCheckpoints,sourceRevision,artifactIdentity,artifactRunId,exactArtifact,publishedCrossCheck};
}
function verifiedRobloxStudioReusablePatterns(binding={}){
  const evidence=binding?.evidence||{};
  const semanticText=[
    'roblox studio local runtime virtual input actual play',
    ...(evidence?.learningSignals||[]),
    clean(evidence?.robloxFailureClass),
    ...(evidence?.scenarioCoverage||[]).filter(row=>row?.pass===true).map(row=>clean(row?.id)),
    ...(binding?.actions||[]).filter(row=>row?.ok===true).flatMap(row=>[row?.id,row?.type]),
    ...(binding?.checkpoints||[]).filter(row=>row?.pass===true).flatMap(row=>[row?.id,row?.name])
  ].map(clean).filter(Boolean).join(' ');
  const domains=uniq(inferDomains(semanticText,'roblox')).filter(domain=>MASTERY_DOMAINS.includes(domain));
  return uniq(domains.map(domain=>'verified-studio-local-play:'+lower(domain).replaceAll('_','-')));
}
export function collectVerifiedRobloxStudioPlayExperience(companyQueueInput={}){
  const records=[];
  for(const item of companyQueueInput?.items||companyQueueInput?.projects||[]){
    const gameId=clean(item?.gameId||item?.id);
    if(!gameId)continue;
    const binding=verifiedRobloxStudioPlayBinding(item);
    if(!binding.pass&&!binding.verifiedFailure)continue;
    const evidence=binding.evidence;
    const patterns=verifiedRobloxStudioReusablePatterns(binding);
    const failedCheckpoints=binding.requiredCheckpoints.filter(row=>row?.pass!==true).map(row=>clean(row?.name||row?.id)).filter(Boolean);
    const errorTypes=(Array.isArray(evidence?.errors)?evidence.errors:[]).map(row=>clean(row?.type||row?.name||'runtime-error')).filter(Boolean);
    const failureCause=uniq([clean(evidence?.robloxFailureClass),...errorTypes,...failedCheckpoints]).join(' | ');
    if(binding.pass&&!patterns.length)continue;
    if(binding.verifiedFailure&&!failureCause)continue;
    const runIdentity=clean(evidence?.runId)||clean(evidence?.workflowRunId)||[
      binding.sourceRevision,binding.artifactIdentity,String(binding.artifactRunId)
    ].join('|');
    const outcome=binding.pass?'PASS':'FAIL';
    const outcomeId='roblox_studio_local_play_'+hash([
      gameId,binding.sourceRevision,binding.artifactIdentity,String(binding.artifactRunId),runIdentity,outcome,failureCause
    ].join('|'));
    const baseEvidence=[
      'roblox-studio-local-runtime:'+(binding.pass?'PASS':'FAIL'),
      'roblox-studio-local-exact-artifact:PASS',
      'published-candidate-crosscheck:OPEN_CLOUD',
      'roblox-player-automation:NO',
      'online-place-direct-open:NO',
      'raw-source-stored:NO',
      'raw-gameplay-values-stored:NO',
      'source-revision:'+binding.sourceRevision,
      'artifact-id:'+binding.artifactIdentity,
      'artifact-run-id:'+String(binding.artifactRunId),
      'roblox-studio-local-outcome-id:'+outcomeId,
      'roblox-native-actual-play-feedback:'+(binding.pass?'PASS':'FAIL'),
      ...(clean(evidence?.robloxFailureClass)?['roblox-native-failure-class:'+clean(evidence.robloxFailureClass)]:[]),
      ...(clean(evidence?.workflowRunId)?['actions-run:'+clean(evidence.workflowRunId)]:[])
    ];
    records.push({
      id:outcomeId,
      gameId,
      engine:'roblox',
      departments:['development','qa','learning'],
      taskType:'roblox-studio-local-internal-play',
      problem:'exact local Roblox build artifact runtime behavior must be observed through StudioTestService and VirtualInput',
      goal:'reuse only verified local Roblox Studio play behavior and checkpoint outcomes for future Roblox development',
      change:binding.pass?patterns.join(' | '):'verified local Studio runtime failure captured for causal repair',
      outcome,
      failureCause:binding.pass?'':failureCause,
      qa:['ROBLOX_STUDIO_TEST_SERVICE','LOCAL_EXACT_ARTIFACT_BINDING','OPEN_CLOUD_PUBLISHED_CANDIDATE_CROSSCHECK',...(binding.pass?['VIRTUAL_INPUT']:[])],
      build:binding.artifactIdentity,
      evidence:baseEvidence,
      reusablePatterns:binding.pass?patterns:[],
      avoidPatterns:binding.pass?[]:uniq([...patterns,...errorTypes.map(x=>'verified-studio-error:'+lower(x).replace(/[^a-z0-9-]+/g,'-'))]),
      verified:true,
      reusable:true,
      confirmations:1,
      createdAt:clean(evidence?.testedAt)||clean(evidence?.observedAt)||null,
      lastVerifiedAt:clean(evidence?.testedAt)||clean(evidence?.observedAt)||null
    });
  }
  return{
    version:1,
    kind:'verified-roblox-studio-local-play-experience',
    records,
    positive:records.filter(row=>upper(row.outcome)==='PASS').length,
    negative:records.filter(row=>upper(row.outcome)==='FAIL').length,
    authority:'local-exact-artifact-studio-runtime-to-existing-learning-motor-only'
  };
}
export function mergeVerifiedRobloxStudioPlayExperienceMemory(experienceInput={},companyQueueInput={}){
  const current=createVibeExperienceMemory(experienceInput);
  const extracted=collectVerifiedRobloxStudioPlayExperience(companyQueueInput);
  const persistedOutcomeTokens=new Set(
    (current.records||[])
      .flatMap(row=>row?.evidence||[])
      .map(clean)
      .filter(value=>value.startsWith('roblox-studio-local-outcome-id:'))
  );
  const fresh=extracted.records.filter(row=>!persistedOutcomeTokens.has('roblox-studio-local-outcome-id:'+clean(row.id)));
  if(!fresh.length)return{memory:current,changed:false,added:0,positive:0,negative:0,candidates:extracted.records.length};
  const memory=createVibeExperienceMemory({records:[...(current.records||[]),...fresh]});
  return{
    memory,
    changed:true,
    added:fresh.length,
    positive:fresh.filter(row=>upper(row.outcome)==='PASS').length,
    negative:fresh.filter(row=>upper(row.outcome)==='FAIL').length,
    candidates:extracted.records.length
  };
}


function verifiedRobloxCloudRuntimeBinding(item={}){
  const candidate=item?.robloxRuntimeCandidateEvidence||item?.robloxInternalReleaseEvidence||{};
  const runtime=item?.robloxRuntimeEvidence||item?.robloxRuntimeFoundationEvidence||{};
  const sourceRevision=clean(item?.robloxSourceCommit);
  const artifactIdentity=clean(item?.robloxBuildArtifactIdentity);
  const artifactRunId=Number(item?.robloxFoundationF0Evidence?.artifactRunId||candidate?.artifactRunId||runtime?.artifactRunId||0);
  const universeId=clean(candidate?.universeId);
  const placeId=clean(candidate?.placeId);
  const versionNumber=Number(candidate?.versionNumber||0);
  const exactCandidate=Boolean(
    candidate?.published===true
    &&/^[0-9a-f]{40}$/i.test(sourceRevision)
    &&/^sha256:[0-9a-f]{64}$/i.test(artifactIdentity)
    &&clean(candidate?.sourceRevision)===sourceRevision
    &&clean(candidate?.artifactIdentity)===artifactIdentity
    &&/^[1-9][0-9]*$/.test(universeId)
    &&/^[1-9][0-9]*$/.test(placeId)
    &&Number.isInteger(versionNumber)&&versionNumber>0
    &&(!Number(candidate?.artifactRunId)||Number(candidate.artifactRunId)===artifactRunId)
  );
  const runtimeAuthority=lower(runtime?.authority);
  const cloudObserved=Boolean(
    (runtime?.validationProvider==='ROBLOX_OFFICIAL_CLOUD_API_ONLY'&&runtime?.actualPlatformRuntime===true)
    ||runtime?.provider==='ROBLOX_OFFICIAL_CLOUD_API_ONLY'
    ||(runtime?.actualRuntimeEvidence===true&&/roblox-(?:runtime-foundation-sentinel|open-cloud)/i.test(runtimeAuthority))
    ||/roblox-open-cloud/i.test(runtimeAuthority)
  );
  const runtimePlace=clean(runtime?.placeId||runtime?.candidatePlaceId);
  const runtimeVersion=Number(runtime?.placeVersion||runtime?.versionNumber||runtime?.candidateVersionNumber||0);
  const exactRuntimeIdentity=(!runtimePlace||runtimePlace===placeId)&&(!runtimeVersion||runtimeVersion===versionNumber);
  const foundationPassed=item?.robloxRuntimeFoundationPassed===true||runtime?.runtimeFoundationPassed===true;
  const runtimePassed=item?.robloxRuntimePassed===true||runtime?.runtimeAcceptancePassed===true;
  const serverClientPassed=item?.robloxServerClientBoundaryPassed===true;
  const mobileUiPassed=item?.robloxMobileControlUiPassed===true;
  const independentQaPassed=item?.robloxIndependentQaPassed===true;
  const regressionPassed=item?.robloxRegressionPassed===true;
  const datastorePassed=item?.robloxDatastoreRejoinPassed===true;
  const multiplayerPassed=item?.robloxMultiplayerQaPassed===true;
  const saveRequired=runtime?.requirements?.saveEnabled===true;
  const multiplayerRequired=runtime?.requirements?.multiplayerRequired===true;
  const assetBindingRequired=runtime?.studioAssetBindingRequired===true;
  // [실제 자산 검증] The existing post-runtime QA persists the exact engine binding separately.
  const asset=item?.robloxStudioAssetRuntimeBindingEvidence;
  const exactAsset=Boolean(asset&&asset.authority==='roblox-exact-runtime-studio-asset-binding-v1'
    &&asset.actualPlatformRuntime===true&&asset.exactRevision===true
    &&clean(asset.gameId)===clean(item.gameId||item.id)
    &&clean(asset.sourceRevision)===sourceRevision&&clean(asset.artifactIdentity)===artifactIdentity
    &&Number(asset.candidateVersionNumber)===versionNumber
    &&asset.targetEngineExecuted===true&&asset.targetEngineExactPlace===true&&asset.targetEngineExactVersion===true);
  const assetBindingPassed=!assetBindingRequired||(asset?exactAsset
    &&item.robloxStudioAssetRuntimeBindingPassed===true
    &&asset.marker==='ROBLOX_STUDIO_ASSET_RUNTIME_BINDING_PASS'
    &&asset.targetEngineSelectionMatched===true&&asset.targetEngineStudioAssetApplied===true
    :runtime?.studioAssetSelectionMatched===true);
  const expectedAtoms=uniq(asset?.expectedStudioAssetAtoms||[]).sort();
  const observedAtoms=uniq(asset?.observedStudioAssetAtoms||[]).sort();
  // 자산 학습은 일반 실행 통과와 분리한다. 실제 선택 원자, 선택 지문, 라이브러리 판본,
  // 동일 실행 리비전/아티팩트까지 일치한 경우만 기존 자산 경험치/재사용 근거로 인정한다.
  const exactAssetLearning=Boolean(assetBindingRequired&&exactAsset&&assetBindingPassed
    &&asset.targetEngineAtomMatch===true&&asset.targetEngineFingerprintMatch===true
    &&asset.targetEngineLibraryVersionMatch===true
    &&expectedAtoms.length>0&&expectedAtoms.every(v=>/^[A-Z0-9_]{1,100}$/.test(v))
    &&JSON.stringify(expectedAtoms)===JSON.stringify(observedAtoms)
    &&clean(asset.expectedSelectionFingerprint)&&clean(asset.expectedSelectionFingerprint)===clean(asset.observedSelectionFingerprint)
    &&Number.isSafeInteger(Number(asset.expectedLibraryVersion))&&Number(asset.expectedLibraryVersion)>0
    &&Number(asset.expectedLibraryVersion)===Number(asset.observedLibraryVersion)
    &&clean(runtime.sourceRevision)===sourceRevision&&clean(runtime.artifactIdentity)===artifactIdentity
    &&Number.isSafeInteger(artifactRunId)&&artifactRunId>0&&Number(runtime.artifactRunId)===artifactRunId
    &&clean(runtime.universeId)===universeId&&Number(runtime.candidateVersionNumber)===versionNumber);
  const exactAssetMismatch=Boolean(exactCandidate&&cloudObserved&&exactRuntimeIdentity&&assetBindingRequired&&exactAsset
    &&asset.targetEngineStudioAssetApplied===true&&asset.targetEngineSelectionMatched===false
    &&asset.targetEngineAtomMatch===false&&expectedAtoms.length>0&&observedAtoms.length>0
    &&expectedAtoms.every(v=>/^[A-Z0-9_]{1,100}$/.test(v))&&observedAtoms.every(v=>/^[A-Z0-9_]{1,100}$/.test(v))
    &&JSON.stringify(expectedAtoms)!==JSON.stringify(observedAtoms)
    &&clean(runtime.sourceRevision)===sourceRevision&&clean(runtime.artifactIdentity)===artifactIdentity
    &&Number(runtime.artifactRunId)===artifactRunId&&clean(runtime.universeId)===universeId
    &&Number(runtime.candidateVersionNumber)===versionNumber);
  const pass=Boolean(
    exactCandidate&&cloudObserved&&exactRuntimeIdentity&&foundationPassed&&runtimePassed
    &&serverClientPassed&&mobileUiPassed&&independentQaPassed&&regressionPassed
    &&(!saveRequired||datastorePassed)&&(!multiplayerRequired||multiplayerPassed)&&assetBindingPassed
  );
  return{pass,candidate,runtime,sourceRevision,artifactIdentity,artifactRunId,universeId,placeId,versionNumber,datastorePassed,multiplayerPassed,saveRequired,multiplayerRequired,assetBindingRequired,assetBindingPassed,exactAssetLearning,exactAssetMismatch,expectedAtoms,observedAtoms,asset};
}
function verifiedRobloxCloudReusablePatterns(binding={}){
  const domains=['ROBLOX_REMOTE_SECURITY','ROBLOX_REPLICATION','ROBLOX_CHARACTER_STATE','ROBLOX_TOUCH_INPUT','ROBLOX_UI_STATE'];
  if(binding?.datastorePassed===true)domains.push('ROBLOX_DATASTORE');
  if(binding?.multiplayerPassed===true)domains.push('ROBLOX_MULTIPLAYER');
  // 기존 공식 클라우드 자산 연결 증거가 있을 때만 자산 제작·가공 학습으로 환류한다.
  if(binding?.pass===true&&binding.exactAssetLearning===true)domains.push('ASSET_PRODUCTION','ASSET_ADAPTATION');
  return uniq(domains.map(domain=>'verified-open-cloud-runtime:'+lower(domain).replaceAll('_','-')));
}
export function collectVerifiedRobloxCloudRuntimeExperience(companyQueueInput={},assetRegistryInput={}){
  const records=[];
  for(const item of companyQueueInput?.items||companyQueueInput?.projects||[]){
    const gameId=clean(item?.gameId||item?.id);
    if(!gameId)continue;
    const binding=verifiedRobloxCloudRuntimeBinding(item);
    if(!binding.pass&&!binding.exactAssetMismatch)continue;
    if(binding.exactAssetMismatch){
      // Exact observed atom mismatch is a runtime loadout failure, not a visual clothing/clipping verdict.
      const expected=binding.expectedAtoms.join(','),observed=binding.observedAtoms.join(',');
      const outcomeId='roblox_open_cloud_asset_failure_'+hash([gameId,binding.sourceRevision,binding.artifactIdentity,
        binding.universeId,binding.placeId,String(binding.versionNumber),expected,observed].join('|'));
      records.push({
        id:outcomeId,gameId,engine:'roblox',departments:['development','qa','learning'],
        taskType:'roblox-open-cloud-runtime-asset-binding',
        problem:'asset adaptation runtime loadout mismatch',goal:'bind the exact selected asset atoms on the published candidate',
        change:'compare actual runtime asset atoms against the expected selection before reuse',
        outcome:'FAIL',failureCause:'VERIFIED_ASSET_LOADOUT_MISMATCH',
        qa:['ROBLOX_OFFICIAL_CLOUD_API_ONLY','EXACT_SOURCE_ARTIFACT_UNIVERSE_PLACE_VERSION','OBSERVED_ASSET_ATOM_MISMATCH'],
        build:binding.artifactIdentity,
        evidence:['verified-marker:VERIFIED_ASSET_LOADOUT_MISMATCH','roblox-open-cloud-exact-candidate:PASS',
          'source-revision:'+binding.sourceRevision,'artifact-id:'+binding.artifactIdentity,
          'artifact-run-id:'+String(binding.artifactRunId),'universe-id:'+binding.universeId,
          'place-id:'+binding.placeId,'place-version:'+String(binding.versionNumber),
          'expected-asset-atoms:'+expected,'observed-asset-atoms:'+observed,'roblox-open-cloud-outcome-id:'+outcomeId],
        reusablePatterns:[],avoidPatterns:['asset adaptation: never substitute a mismatched runtime asset loadout'],
        verified:true,reusable:true,confirmations:1,
        createdAt:clean(binding.runtime.observedAt)||null,lastVerifiedAt:clean(binding.runtime.observedAt)||null
      });
      continue;
    }
    const patterns=verifiedRobloxCloudReusablePatterns(binding);
    const outcomeId='roblox_open_cloud_runtime_'+hash([
      gameId,binding.sourceRevision,binding.artifactIdentity,String(binding.artifactRunId),
      binding.universeId,binding.placeId,String(binding.versionNumber)
    ].join('|'));
    // 기존 공용 자산 승격의 실물 검증과 정확한 클라우드 실행이 모두 확인된 경우만 제작 수치를 학습한다.
    const recipeEvidence=[];
    if(gameId==='mare-essentia'&&binding.exactAssetLearning){
      const plan=item.robloxAssetRuntimePromotionPlan,studio=item.robloxInternalVibePlayEvidence||{};
      const runtimeEvidenceId=clean(studio.sessionId||studio.workflowRunId||item.robloxInternalPlaytestPassedAt||binding.sourceRevision);
      if(plan?.status==='PENDING_EXACT_NATIVE_RUNTIME'&&plan.gameId===gameId&&plan.promotedMainSha===binding.sourceRevision
        &&item.robloxInternalPlaytestPassed===true&&studio.pass===true&&studio.currentSourceArtifactBinding===true
        &&studio.sourceRevision===binding.sourceRevision&&studio.artifactIdentity===binding.artifactIdentity
        &&(studio.scenarioCoverage||[]).some(row=>row?.id==='adaptive-performance-budget'&&row.pass===true)){
        const candidates=(Array.isArray(plan.candidates)?plan.candidates:[]).filter(row=>
          row?.generatedByDeclaredRecipe===true&&row.persistedForCandidate===true&&row.candidateSourceBindingVerified===true
          &&/^assets\/generated\/roblox\/mare-essentia\/(?:item|prop)-hair-[0-9a-f]{16}\/asset\.glb$/.test(clean(row.path))
          &&/^[0-9a-f]{64}$/.test(clean(row.sourceHash))&&/^[0-9a-f]{64}$/.test(clean(row.artifactHash))
          &&lower(row.license)==='project-original');
        const verified=[];
        for(const row of candidates){
          const matches=(Array.isArray(assetRegistryInput.assets)?assetRegistryInput.assets:[]).filter(asset=>asset.id===row.assetId);
          if(matches.length!==1)continue;
          const asset=matches[0],proof=asset.promotionEvidence||{},render=proof.nativeRenderInspection||{};
          if(asset.path!==row.path||upper(asset.platform)!=='ROBLOX'||lower(asset.license)!=='project-original'
            ||asset.productionVerified!==true||asset.verifiedCompanyReusable!==true
            ||asset.runtimeVerificationState!=='VERIFIED_NATIVE_RUNTIME'
            ||!(asset.consumerGameIds||[]).includes(gameId)||asset.sourceHash!==row.sourceHash||asset.artifactHash!==row.artifactHash
            ||proof.assetId!==row.assetId||proof.sourceHash!==row.sourceHash||proof.artifactHash!==row.artifactHash
            ||proof.runtimeEvidenceId!==runtimeEvidenceId
            ||['nativeBindingPass','visualRuntimePass','mobilePerformancePass','regressionPass','licenseProvenancePass'].some(k=>proof[k]!==true)
            ||render.inspector!=='ROBLOX_STUDIO_RUNTIME'||!clean(render.sceneId)
            ||!/^[0-9a-f]{64}$/i.test(clean(render.captureSha256))
            ||!Number.isSafeInteger(render.meshCount)||render.meshCount<1
            ||!Number.isSafeInteger(render.triangleCount)||render.triangleCount<1)continue;
          verified.push(row);
        }
        if(verified.length===1){
          const row=verified[0];
          recipeEvidence.push('asset-source-sha256:'+row.artifactHash,
            'asset-authoring-evidence:'+row.path.replace(/asset\.glb$/,'evidence.json'),
            'runtime-evidence-ref:company-asset-library.json#'+row.assetId);
        }
      }
    }
    const evidence=[
      'roblox-open-cloud-runtime:PASS',
      'roblox-open-cloud-exact-candidate:PASS',
      'provider:ROBLOX_OFFICIAL_CLOUD_API_ONLY',
      'roblox-runtime-foundation:PASS',
      'roblox-server-client-boundary:PASS',
      binding.datastorePassed?'roblox-datastore-rejoin:PASS':'roblox-datastore-rejoin:NOT_REQUIRED',
      'roblox-mobile-control-ui:PASS',
      binding.multiplayerPassed?'roblox-multiplayer:PASS':'roblox-multiplayer:NOT_REQUIRED',
      'roblox-independent-qa:PASS',
      'roblox-regression:PASS',
      binding.exactAssetLearning?'ROBLOX_OPEN_CLOUD_ASSET_RUNTIME_BINDING_PASS':null,
      ...(binding.exactAssetLearning?['expected-asset-atoms:'+binding.expectedAtoms.join(','),'observed-asset-atoms:'+binding.observedAtoms.join(','),
        'asset-selection-fingerprint:'+clean(binding.asset.expectedSelectionFingerprint),'asset-library-version:'+String(binding.asset.expectedLibraryVersion)]:[]),
      'source-revision:'+binding.sourceRevision,
      'artifact-id:'+binding.artifactIdentity,
      'artifact-run-id:'+String(binding.artifactRunId),
      'universe-id:'+binding.universeId,
      'place-id:'+binding.placeId,
      'place-version:'+String(binding.versionNumber),
      'roblox-open-cloud-outcome-id:'+outcomeId,
      ...recipeEvidence
    ].filter(Boolean);
    records.push({
      id:outcomeId,gameId,engine:'roblox',departments:['development','qa','learning'],
      taskType:'roblox-open-cloud-runtime',
      problem:'exact Roblox cloud candidate must preserve server authority, replication, persistence, mobile UI, QA, and regression on the published version',
      goal:'reuse only verified Open Cloud runtime and QA/regression coding outcomes for future Roblox development',
      change:patterns.join(' | ')+(recipeEvidence.length?' | verified hair asset recipe '+outcomeId:''),outcome:'PASS',failureCause:null,
      qa:['ROBLOX_OFFICIAL_CLOUD_API_ONLY','EXACT_SOURCE_ARTIFACT_UNIVERSE_PLACE_VERSION','SERVER_CLIENT_BOUNDARY','MOBILE_UI','INDEPENDENT_QA','REGRESSION'],
      build:binding.artifactIdentity,evidence,reusablePatterns:patterns,avoidPatterns:[],
      verified:true,reusable:true,confirmations:1,nativeRuntimeVerified:true,runtimeVerified:true,cloudRuntimeVerified:true,
      cloudAssetRuntimeBindingPassed:binding.exactAssetLearning===true,
      createdAt:clean(item?.robloxRegressionPassedAt)||clean(item?.robloxRuntimePassedAt)||clean(item?.updatedAt)||null,
      lastVerifiedAt:clean(item?.robloxRegressionPassedAt)||clean(item?.robloxRuntimePassedAt)||clean(item?.updatedAt)||null
    });
  }
  return{version:1,kind:'verified-roblox-open-cloud-runtime-experience',records,positive:records.filter(row=>row.outcome==='PASS').length,negative:records.filter(row=>row.outcome==='FAIL').length,authority:'roblox-official-cloud-runtime-to-existing-learning-motor-only'};
}
export function mergeVerifiedRobloxCloudRuntimeExperienceMemory(experienceInput={},companyQueueInput={},assetRegistryInput={}){
  const current=createVibeExperienceMemory(experienceInput);
  const extracted=collectVerifiedRobloxCloudRuntimeExperience(companyQueueInput,assetRegistryInput);
  const persisted=new Set((current.records||[]).flatMap(row=>row?.evidence||[]).map(clean).filter(value=>value.startsWith('roblox-open-cloud-outcome-id:')));
  const fresh=extracted.records.filter(row=>!persisted.has('roblox-open-cloud-outcome-id:'+clean(row.id)));
  // 늦게 도착한 실물 증빙은 기존 동일 실행의 기록만 보강한다. 중복 XP는 금지한다.
  let enriched=0;
  const updated=(current.records||[]).map(row=>{
    const markers=(row.evidence||[]).filter(value=>value.startsWith('roblox-open-cloud-outcome-id:'));
    if(markers.length!==1||row.outcome!=='PASS'||(row.evidence||[]).some(value=>value.startsWith('asset-authoring-evidence:')))return row;
    const exact=extracted.records.find(candidate=>markers[0]==='roblox-open-cloud-outcome-id:'+candidate.id
      &&candidate.outcome==='PASS'&&candidate.gameId===row.gameId);
    const additions=(exact?.evidence||[]).filter(value=>/^(?:asset-source-sha256:|asset-authoring-evidence:|runtime-evidence-ref:)/.test(value));
    if(additions.length!==3||!additions.some(value=>value.startsWith('asset-authoring-evidence:')))return row;
    enriched++;
    return {...row,evidence:uniq([...row.evidence,...additions]),change:exact.change};
  });
  if(!fresh.length&&!enriched)return{memory:current,changed:false,added:0,positive:0,negative:0,candidates:extracted.records.length};
  return{memory:createVibeExperienceMemory({records:[...updated,...fresh]}),changed:true,added:fresh.length,positive:fresh.filter(row=>row.outcome==='PASS').length,negative:fresh.filter(row=>row.outcome==='FAIL').length,candidates:extracted.records.length};
}

function lastGraphicsEvolutionMarker(evidence=[],prefix=''){
  return (evidence||[]).map(clean).filter(value=>value.startsWith(prefix)).at(-1)?.slice(prefix.length)||'';
}
export function applyVerifiedGraphicsEvolutionOutcomes(stateInput={},queueInput={}){
  const state=createMasteryState(stateInput);
  const memory=normalizeGraphicsEvolutionMemory(state.graphicsEvolutionMemory);
  const seen=new Set(memory.seenOutcomeIds||[]);
  let added=0,positive=0,negative=0,repeatedOwnerInsufficient=0;
  for(const task of queueInput?.tasks||[]){
    const evidence=(task?.evidence||[]).map(clean).filter(Boolean);
    if(!evidence.includes('graphics-evolution:evidence-driven'))continue;
    const status=lower(task.status);
    const verifiedPass=['verified','done'].includes(status);
    const verifiedRegression=status==='failed'&&evidence.some(value=>/failure-cause:fan-in-regression-failed|role-result:regression:FAIL/i.test(value));
    if(!verifiedPass&&!verifiedRegression)continue;
    const outcome=verifiedPass?'PASS':'REGRESSION_FAIL';
    const pass=upper(lastGraphicsEvolutionMarker(evidence,'presentation-pass:'))||'UNKNOWN';
    const source=upper(lastGraphicsEvolutionMarker(evidence,'graphics-evolution-trigger-source:'))||'UNKNOWN';
    const score=Math.max(0,Number(lastGraphicsEvolutionMarker(evidence,'graphics-evolution-priority-score:'))||0);
    const repeatCount=Math.max(0,Number(lastGraphicsEvolutionMarker(evidence,'graphics-evolution-owner-repeat-count:'))||0);
    const alternatives=upper(lastGraphicsEvolutionMarker(evidence,'graphics-evolution-alternatives-required:'))==='YES';
    const approach=clean(lastGraphicsEvolutionMarker(evidence,'graphics-evolution-selected-approach:'));
    const eventIdentity=lastGraphicsEvolutionMarker(evidence,'graphics-evolution-signal-event:')||clean(task.id);
    const runIdentity=evidence.find(value=>value.startsWith('actions-run:'))||evidence.filter(value=>value.startsWith('vibe2/candidate/')).at(-1)||eventIdentity;
    const outcomeId='graphics_evolution_'+hash([clean(task.id),runIdentity,outcome].join('|'));
    if(seen.has(outcomeId))continue;
    const gameId=clean(task.gameId)||'unknown';
    const key=[gameId,pass,source].join('|');
    const row=memory.entries[key]||{
      gameId,pass,signalSource:source,verifiedPasses:0,verifiedRegressions:0,
      ownerRepeatInsufficientSignals:0,highestPriorityScore:0,alternativesRequiredCount:0,
      lastSelectedApproach:null,lastOutcome:null,lastEvidence:null,lastUpdatedAt:null
    };
    if(outcome==='PASS'){row.verifiedPasses+=1;positive+=1;}
    else{row.verifiedRegressions+=1;negative+=1;}
    if(source==='OWNER_CHANGE_REQUEST'&&repeatCount>=2){
      row.ownerRepeatInsufficientSignals+=1;
      repeatedOwnerInsufficient+=1;
    }
    if(alternatives)row.alternativesRequiredCount+=1;
    row.highestPriorityScore=Math.max(row.highestPriorityScore,score);
    if(approach)row.lastSelectedApproach=approach;
    row.lastOutcome=outcome;
    row.lastEvidence=outcomeId;
    row.lastUpdatedAt=new Date().toISOString();
    memory.entries[key]=row;
    seen.add(outcomeId);added+=1;
  }
  memory.seenOutcomeIds=[...seen].slice(-5000);
  state.graphicsEvolutionMemory=memory;
  state.updatedAt=new Date().toISOString();
  return{state,added,positive,negative,repeatedOwnerInsufficient};
}

function learningStateSemanticSnapshot(input={}){
  const value=JSON.parse(JSON.stringify(input&&typeof input==='object'?input:{}));
  delete value.updatedAt;
  if(value.codingConstitution&&typeof value.codingConstitution==='object')delete value.codingConstitution.lastBuiltAt;
  return JSON.stringify(value);
}

export function mergeNativeMotionEvolutionEvidence({history=[],queueInput={},companyQueueInput={}}={}){
  // Native QA 산출물이 motionEvolutionEvidence로 제공될 때만 결합한다.
  // 스스로 증거를 생성하거나 source-only 결과로 PASS를 올리지 않는다.
  const signals=[
    ...(Array.isArray(queueInput?.motionEvolutionEvidence)?queueInput.motionEvolutionEvidence:[]),
    ...(Array.isArray(companyQueueInput?.motionEvolutionEvidence)?companyQueueInput.motionEvolutionEvidence:[]),
  ];
  let records=[...history],accepted=0,rejected=0;
  for(const item of signals){
    const result=recordVerifiedMotionEvolution(records,item);
    if(result.accepted){records=[...result.records];accepted++;}else rejected++;
  }
  return {records,accepted,rejected,changed:accepted>0&&JSON.stringify(records)!==JSON.stringify(history)};
}
export function refreshLearningMotor({stateInput={},experienceInput={},codePatternsInput={},companyQueueInput={},queueInput={},roadmapInput={},externalRuntimeSamples=[],motionHistoryInput=[],assetRegistryInput={}}={}){
  const motionEvolution=mergeNativeMotionEvolutionEvidence({history:motionHistoryInput,queueInput,companyQueueInput});
  const priorStateSemantic=learningStateSemanticSnapshot(stateInput);
  const specializedExperience=mergeVerifiedSpecializedQueueExperienceMemory(experienceInput,queueInput);
  const cloudExperience=mergeVerifiedRobloxCloudRuntimeExperienceMemory(specializedExperience.memory,companyQueueInput,assetRegistryInput);
  const cloudExtracted=collectVerifiedRobloxCloudRuntimeExperience(companyQueueInput,assetRegistryInput);
  const applied=applyVerifiedExperienceToMastery(stateInput,experienceInput);
  const cloudApplied=applyVerifiedExperienceToMastery(applied.state,cloudExtracted);
  const specializedApplied=applyVerifiedSpecializedQueueOutcomes(cloudApplied.state,queueInput);
  const patternApplied=applyVerifiedCodePatternsToMastery(specializedApplied.state,codePatternsInput);
  const strategyApplied=applyVerifiedCodingStrategyOutcomes(patternApplied.state,queueInput);
  const calibrationApplied=applyVerifiedCodingCalibration(strategyApplied.state,queueInput);
  const driftApplied=applyVerifiedArchitectureDriftOutcomes(calibrationApplied.state,queueInput);
  const knowledgeApplied=applyVerifiedKnowledgeOutcomes(driftApplied.state,queueInput);
  const graphicsApplied=applyVerifiedGraphicsEvolutionOutcomes(knowledgeApplied.state,queueInput);
  const algorithmApplied=applyVerifiedAlgorithmEvolution(graphicsApplied.state,queueInput);
  const learningState=algorithmApplied.state;
  const constitution=buildCodingConstitution(learningState);
  learningState.codingConstitution=constitution;
  learningState.updatedAt=new Date().toISOString();
  const stateChanged=learningStateSemanticSnapshot(learningState)!==priorStateSemantic;
  if(!stateChanged){
    learningState.updatedAt=clean(stateInput?.updatedAt)||null;
    learningState.codingConstitution.lastBuiltAt=clean(stateInput?.codingConstitution?.lastBuiltAt)||null;
  }
  const benchmark=buildBenchmarkLadder(learningState,cloudExperience.memory,companyQueueInput,queueInput?.capabilityEvidence);
  const idlePractice=buildIdlePracticeQueue(learningState,{...benchmark,capabilityEvidence:queueInput?.capabilityEvidence},externalRuntimeSamples,roadmapInput);
  const tournament=enrichQueueForCandidateTournaments(queueInput,learningState);
  const practice=injectIdlePracticeTask(tournament.queue,idlePractice);
  return {
    state:learningState,
    stateChanged,
    motionEvolution,
    addedExperience:(applied.added||0)+(cloudApplied.added||0),
    addedRobloxCloudVerifiedOutcomes:cloudApplied.added||0,
    addedRobloxStudioVerifiedOutcomes:0,
    addedSpecializedVerifiedOutcomes:specializedApplied.added||0,
    specializedVerifiedPositiveOutcomes:specializedApplied.positive||0,
    specializedVerifiedNegativeOutcomes:specializedApplied.negative||0,
    specializedVerifiedOutcomeCandidates:specializedApplied.candidates||0,
    addedCodePatterns:patternApplied.added,
    addedVerifiedAlgorithms:algorithmApplied.added,
    addedVerifiedAlgorithmCounterexamples:algorithmApplied.negative,
    rejectedAlgorithmEvidence:algorithmApplied.rejected,
    addedCodingStrategyOutcomes:strategyApplied.added,
    addedCodingStrategyNegativeOutcomes:strategyApplied.negativeAdded||0,
    addedCodingCalibrationOutcomes:calibrationApplied.added||0,
    addedRegressionHotspotEvents:calibrationApplied.hotspotEventsAdded||0,
    addedArchitectureDriftOutcomes:driftApplied.added||0,
    addedKnowledgeAttributionOutcomes:knowledgeApplied.added||0,
    knowledgePositiveApplications:knowledgeApplied.positive||0,
    knowledgeNegativeApplications:knowledgeApplied.negative||0,
    addedGraphicsEvolutionOutcomes:graphicsApplied.added||0,
    graphicsEvolutionPositiveOutcomes:graphicsApplied.positive||0,
    graphicsEvolutionNegativeOutcomes:graphicsApplied.negative||0,
    graphicsEvolutionRepeatedOwnerInsufficientSignals:graphicsApplied.repeatedOwnerInsufficient||0,
    codingConstitutionRuleCount:constitution.rules.length,
    benchmark,
    idlePractice,
    experience:cloudExperience.memory,
    experienceChanged:specializedExperience.changed===true||cloudExperience.changed===true,
    specializedExperienceChanged:specializedExperience.changed===true,
    cloudExperienceChanged:cloudExperience.changed===true,
    cloudExperiencePersisted:cloudExperience.added||0,
    cloudExperiencePersistedPositive:cloudExperience.positive||0,
    cloudExperiencePersistedNegative:cloudExperience.negative||0,
    studioExperienceChanged:false,
    studioExperiencePersisted:0,
    studioExperiencePersistedPositive:0,
    studioExperiencePersistedNegative:0,
    specializedExperiencePersisted:specializedExperience.added||0,
    specializedExperiencePersistedPositive:specializedExperience.positive||0,
    specializedExperiencePersistedNegative:specializedExperience.negative||0,
    handoffs:buildWebRobloxHandoffs(companyQueueInput,cloudExperience.memory,practice.queue,roadmapInput),
    queue:practice.queue,
    tournamentTasksChanged:tournament.changed,
    idlePracticeTaskAdded:practice.added,
    idlePracticeQueueChanged:practice.changed===true,
    idlePracticeDeduped:practice.deduped||0,
    idlePracticeReason:practice.reason
  };
}

function args(argv=process.argv.slice(2)){const out={};for(const raw of argv){if(!raw.startsWith('--'))continue;const i=raw.indexOf('=');if(i<0)out[raw.slice(2)]=true;else out[raw.slice(2,i)]=raw.slice(i+1);}return out;}

if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
  const a=args();
  const stateFile=clean(a.state)||'.vibe2/learning-motor-state.json';
  const experienceFile=clean(a.experience)||'.vibe2/experience.json';
  const companyQueueFile=clean(a['company-queue'])||'development-queue.json';
  const queueFile=clean(a.queue);
  const roadmapFile=clean(a.roadmap)||clean(process.env.COMPANY_VERIFIED_POLICY_PATH);
  const codePatternsFile=clean(a['code-patterns'])||'.vibe2/code-pattern-library.json';
  const motionHistoryFile=clean(a['motion-history'])||'company-learning/motion-evolution-history.json';
  const motionHistoryInput=loadVerifiedMotionHistory(process.cwd());
  // This is the same verified-sample ingest used by the existing library CLI.
  // New verified gameplay functions become reusable, and superseded proof is
  // quarantined before both mastery accounting and the next source candidate.
  const previousPatterns=readJson(codePatternsFile,{patterns:[]});
  const refreshedPatterns=ingestVerifiedCodePatterns({
    samplesDir:new URL('../company-learning/training-samples',import.meta.url).pathname,
    libraryInput:previousPatterns
  });
  const patternDelta=JSON.stringify(refreshedPatterns.patterns)!==JSON.stringify(previousPatterns.patterns||[]);
  const patternLibrary=patternDelta?{...previousPatterns,...refreshedPatterns}:previousPatterns;
  if(patternDelta)writeJson(codePatternsFile,patternLibrary);
  console.log('VIBE2_VERIFIED_PATTERN_REFRESH='+ (patternDelta?'EVIDENCE_DELTA':'NO_SUBSTANTIVE_CHANGE'));
  console.log('VIBE2_VERIFIED_PATTERN_ACTIVE='+ (patternLibrary.patterns||[]).filter(row=>row.retrievalEligible!==false).length);
  const result=refreshLearningMotor({stateInput:readJson(stateFile,{}),experienceInput:readJson(experienceFile,{records:[]}),codePatternsInput:patternLibrary,companyQueueInput:readJson(companyQueueFile,{items:[]}),queueInput:queueFile?readJson(queueFile,{tasks:[]}):{tasks:[]},roadmapInput:readJson(roadmapFile,{}),externalRuntimeSamples:readExternalGameplayPracticeSamples(clean(a['external-samples'])||new URL('../company-learning/training-samples',import.meta.url).pathname),motionHistoryInput,assetRegistryInput:readJson(new URL('../company-asset-library.json',import.meta.url),{})});
  if(result.motionEvolution.changed){
    const candidatePath=path.resolve(motionHistoryFile),repoRoot=path.resolve('.');
    if(!candidatePath.startsWith(repoRoot+path.sep)||!candidatePath.endsWith('/company-learning/motion-evolution-history.json'))
      throw new Error('MOTION_HISTORY_CANONICAL_PATH_REQUIRED');
    writeJson(motionHistoryFile,{version:1,status:'VERIFIED_RESULTS_ONLY',
      authority:'NATIVE_RUNTIME_AND_INDEPENDENT_QA_MOTION_EVIDENCE',
      records:result.motionEvolution.records});
  }
  console.log('VIBE2_MOTION_EVOLUTION_VERIFIED_RECORDS_ADDED='+result.motionEvolution.accepted);
  console.log('VIBE2_MOTION_EVOLUTION_REJECTED='+result.motionEvolution.rejected);
  if(result.stateChanged) writeJson(stateFile,result.state);
  else console.log('VIBE2_LEARNING_STATE_WRITE=SKIPPED_NO_SUBSTANTIVE_CHANGE');
  if(result.experienceChanged) writeJson(experienceFile,result.experience);
  if(queueFile&&(result.tournamentTasksChanged>0||result.idlePracticeQueueChanged)) writeJson(queueFile,result.queue);
  if(clean(a.benchmark)) writeJson(a.benchmark,result.benchmark);
  if(clean(a.practice)) writeJson(a.practice,result.idlePractice);
  if(clean(a.handoff)) writeJson(a.handoff,result.handoffs);
  console.log(`VIBE2_LEARNING_MOTOR=PASS`);
  console.log(`VIBE2_LEARNING_STATE_CHANGED=${result.stateChanged?'YES':'NO'}`);
  console.log(`VIBE2_MASTERY_NEW_EXPERIENCE=${result.addedExperience}`);
  console.log(`VIBE2_SPECIALIZED_EXPERIENCE_PERSISTED=${result.specializedExperiencePersisted||0}`);
  console.log(`VIBE2_ROBLOX_OPEN_CLOUD_EXPERIENCE_PERSISTED=${result.cloudExperiencePersisted||0}`);
  console.log(`VIBE2_ROBLOX_OPEN_CLOUD_VERIFIED_OUTCOMES_ADDED=${result.addedRobloxCloudVerifiedOutcomes||0}`);
  console.log(`VIBE2_ROBLOX_STUDIO_EXPERIENCE_PERSISTED=0`);
  console.log(`VIBE2_ROBLOX_STUDIO_NEW_INGRESS=DISABLED_CLOUD_RUNTIME_ACTIVE`);
  console.log(`ROBLOX_NATIVE_LEARNING_REUSE=PASS:positive=${result.cloudExperiencePersistedPositive||0}:negative=${result.cloudExperiencePersistedNegative||0}:authority=ROBLOX_OFFICIAL_CLOUD_API_ONLY`);
  console.log(`VIBE2_MASTERY_NEW_CODE_PATTERNS=${result.addedCodePatterns}`);
  console.log(`VIBE2_CODING_STRATEGY_OUTCOMES_ADDED=${result.addedCodingStrategyOutcomes||0}`);
  console.log(`VIBE2_CODING_STRATEGY_NEGATIVE_OUTCOMES_ADDED=${result.addedCodingStrategyNegativeOutcomes||0}`);
  console.log(`VIBE2_CODING_CALIBRATION_OUTCOMES_ADDED=${result.addedCodingCalibrationOutcomes||0}`);
  console.log(`VIBE2_REGRESSION_HOTSPOT_EVENTS_ADDED=${result.addedRegressionHotspotEvents||0}`);
  console.log(`VIBE2_ARCHITECTURE_DRIFT_OUTCOMES_ADDED=${result.addedArchitectureDriftOutcomes||0}`);
  console.log(`VIBE2_KNOWLEDGE_ATTRIBUTION_OUTCOMES_ADDED=${result.addedKnowledgeAttributionOutcomes||0}`);
  console.log(`VIBE2_KNOWLEDGE_POSITIVE_APPLICATIONS=${result.knowledgePositiveApplications||0}`);
  console.log(`VIBE2_KNOWLEDGE_NEGATIVE_APPLICATIONS=${result.knowledgeNegativeApplications||0}`);
  console.log(`VIBE2_SPECIALIZED_VERIFIED_OUTCOMES_ADDED=${result.addedSpecializedVerifiedOutcomes||0}`);
  console.log(`VIBE2_SPECIALIZED_VERIFIED_POSITIVE=${result.specializedVerifiedPositiveOutcomes||0}`);
  console.log(`VIBE2_SPECIALIZED_VERIFIED_NEGATIVE=${result.specializedVerifiedNegativeOutcomes||0}`);
  console.log(`VIBE2_GRAPHICS_EVOLUTION_OUTCOMES_ADDED=${result.addedGraphicsEvolutionOutcomes||0}`);
  console.log(`VIBE2_GRAPHICS_EVOLUTION_POSITIVE=${result.graphicsEvolutionPositiveOutcomes||0}`);
  console.log(`VIBE2_GRAPHICS_EVOLUTION_NEGATIVE=${result.graphicsEvolutionNegativeOutcomes||0}`);
  console.log(`VIBE2_GRAPHICS_EVOLUTION_REPEATED_OWNER_INSUFFICIENT=${result.graphicsEvolutionRepeatedOwnerInsufficientSignals||0}`);
  console.log(`VIBE2_CODING_CONSTITUTION_RULES=${result.codingConstitutionRuleCount||0}`);
  console.log(`VIBE2_BENCHMARK_CASES=${result.benchmark.cases.length}`);
  console.log(`VIBE2_PHASE4_GENERALIZATION_BENCHMARK_CASES=${result.benchmark.phase4GeneralizationCases||0}`);
  console.log(`VIBE2_IDLE_PRACTICE_DRILLS=${result.idlePractice.drills.length}`);
  console.log(`VIBE2_EXTERNAL_GAMEPLAY_PRACTICE_DRILLS=${result.idlePractice.externalGameplayPracticeDrills||0}`);
  console.log(`VIBE2_PHASE4_GENERALIZATION_PRACTICE_DRILLS=${result.idlePractice.phase4GeneralizationDrills||0}`);
  console.log(`VIBE2_WEB_ROBLOX_HANDOFFS=${result.handoffs.handoffs.length}`);
  console.log(`VIBE2_CANDIDATE_TOURNAMENT_TASKS=${result.tournamentTasksChanged}`);
  console.log(`VIBE2_IDLE_PRACTICE_TASK_ADDED=${result.idlePracticeTaskAdded?'YES':'NO'}`);
  console.log(`VIBE2_IDLE_PRACTICE_QUEUE_CHANGED=${result.idlePracticeQueueChanged?'YES':'NO'}`);
  console.log(`VIBE2_IDLE_PRACTICE_DEDUPED=${result.idlePracticeDeduped||0}`);
  console.log(`VIBE2_IDLE_PRACTICE_REASON=${result.idlePracticeReason}`);
  console.log('VIBE2_GATE_WEAKENED=NO');
}

