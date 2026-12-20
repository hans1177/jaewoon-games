// 파일명: tools/vibe2-experience-control.mjs
// 역할: 엔진 QA와 리뷰로 검증된 결과만 Vibe2 Experience Memory에 승격한다.
// 원칙: candidate 생성이나 빌드 성공만으로 학습하지 않으며 경험은 승인 권한을 확대하지 않는다.

import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { createVibeExperienceMemory, addVibeExperience } from '../assets/vibe-experience-memory.js';
import { validateDesignAwareExperience } from './vibe2-design-intelligence.mjs';
import { applyCapabilityApplicationReviews, applyCapabilityBenchmarkReviews } from './vibe2-capability-distillation.mjs';

const clean = (value) => String(value ?? '').trim();
const unique = (values = []) => [...new Set((values || []).map(clean).filter(Boolean))];
const REVOTE_ROLES = Object.freeze(['planning', 'development', 'qa', 'graphics', 'balance']);

function readJson(file, fallback = {}) {
  if (!file || !fs.existsSync(file)) return fallback;
  return JSON.parse(fs.readFileSync(file, 'utf8'));
}
function writeJson(file, value) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, `${JSON.stringify(value, null, 2)}\n`, 'utf8');
}
function parseArgs(argv = process.argv.slice(2)) {
  const args = {};
  for (const raw of argv) {
    if (!raw.startsWith('--')) continue;
    const body = raw.slice(2);
    const at = body.indexOf('=');
    if (at < 0) args[body] = true;
    else args[body.slice(0, at)] = body.slice(at + 1);
  }
  return args;
}
function normalizeDecision(value) {
  const decision = clean(value).toUpperCase();
  return ['PASS', 'REVISE', 'DROP'].includes(decision) ? decision : 'REVISE';
}
function normalizeOutcome(value) {
  const outcome = clean(value).toUpperCase();
  return ['PASS', 'FAIL', 'REVISE'].includes(outcome) ? outcome : 'REVISE';
}
function sameValue(a, b) { return clean(a) === clean(b); }
function sameOptionalNumber(a, b) { return clean(a) === clean(b); }
const VERIFIED_EXTERNAL_LEARNING_AXES=Object.freeze([
  'MENU_FLOW_AND_INFORMATION_ARCHITECTURE',
  'UI_UX_LAYOUT_FEEDBACK_AND_TOUCH_READABILITY',
  'GRAPHICS_ART_DIRECTION_MATERIAL_LIGHTING_AND_COMPOSITION',
  'MOTION_ANIMATION_TRANSITIONS_IMPACT_AND_SECONDARY_MOTION',
  'ENVIRONMENT_WORLD_DENSITY_LANDMARK_AND_READABILITY',
  'VFX_CAMERA_AUDIO_VISUAL_FEEDBACK_LANGUAGE',
  'GAMEPLAY_SYSTEM_IMPLEMENTATION_WHEN_CAUSALLY_RELEVANT'
]);

function verifiedExternalLearningApplicationFromResult(result = {}) {
  const application=result?.knowledgeApplication&&typeof result.knowledgeApplication==='object'?result.knowledgeApplication:null;
  if(!application||application.verifiedExternalLearningFirst!==true)return null;
  return Object.freeze({
    version:1,
    sourceAuthority:'VERIFIED_MEMORY_ONLY',
    verifiedExternalLearningFirst:true,
    verifiedExternalLearningIds:Object.freeze(unique(application.verifiedExternalLearningIds||[])),
    verifiedExternalLearningRetrievedCount:Math.max(0,Number(application.verifiedExternalLearningRetrievedCount||0)),
    verifiedExternalLearningAppliedCount:Math.max(0,Number(application.verifiedExternalLearningAppliedCount||0)),
    verifiedExternalLearningCoveragePct:Math.max(0,Math.min(100,Number(application.verifiedExternalLearningCoveragePct||0))),
    verifiedExternalLearningApplyAxes:Object.freeze(unique(application.verifiedExternalLearningApplyAxes||[])),
    retrievedVerifiedExternalLearningTruncationForbidden:application.retrievedVerifiedExternalLearningTruncationForbidden===true,
    verifiedLearningMemorySha:clean(application.verifiedLearningMemorySha)||null,
    rawCommercialCodeCopy:false,
    rawCommercialAssetCopy:false,
    distinctiveExpressionClone:false,
    authorityExpanded:false
  });
}

function validateVerifiedExternalLearningApplication(value = null) {
  if(!value||typeof value!=='object')return[];
  const issues=[];
  const ids=unique(value.verifiedExternalLearningIds||[]);
  const axes=unique(value.verifiedExternalLearningApplyAxes||[]);
  const retrieved=Math.max(0,Number(value.verifiedExternalLearningRetrievedCount||0));
  const applied=Math.max(0,Number(value.verifiedExternalLearningAppliedCount||0));
  if(clean(value.sourceAuthority)!=='VERIFIED_MEMORY_ONLY')issues.push('verified-external-learning-authority-required');
  if(value.verifiedExternalLearningFirst!==true||!ids.length)issues.push('verified-external-learning-required');
  if(retrieved!==ids.length||applied!==retrieved||Number(value.verifiedExternalLearningCoveragePct||0)!==100)issues.push('verified-external-learning-100-coverage-required');
  if(value.retrievedVerifiedExternalLearningTruncationForbidden!==true)issues.push('verified-external-learning-truncation-forbidden');
  for(const axis of VERIFIED_EXTERNAL_LEARNING_AXES)if(!axes.includes(axis))issues.push('verified-external-learning-axis-required:'+axis);
  if(value.rawCommercialCodeCopy===true||value.rawCommercialAssetCopy===true||value.distinctiveExpressionClone===true)issues.push('raw-commercial-expression-copy-forbidden');
  return unique(issues);
}
function verifiedEvidence(value) {
  if (value === true) return true;
  if (!value || typeof value !== 'object') return false;
  return value.verified === true && Boolean(clean(value.evidence || value.id || value.runId || value.path));
}

export function validateVibeExperiencePromotion(review = {}) {
  const outcome = normalizeOutcome(review.outcome);
  const reviewDecision = normalizeDecision(review.reviewDecision);
  const evidence = unique(review.evidence || []);
  const designValidation = validateDesignAwareExperience(review);
  const issues = [...designValidation.issues,...validateVerifiedExternalLearningApplication(review.verifiedExternalLearningApplication)];
  if (!clean(review.gameId)) issues.push('game-id-required');
  if (!clean(review.engine)) issues.push('engine-required');
  if (!clean(review.taskType)) issues.push('task-type-required');
  if (!clean(review.problem || review.goal)) issues.push('problem-or-goal-required');
  if (!clean(review.change)) issues.push('change-required');
  if (!review.reviewVerified) issues.push('verified-review-required');
  if (reviewDecision !== 'PASS') issues.push('review-pass-required');
  if (evidence.length < 2) issues.push('minimum-two-evidence-items-required');
  if (outcome === 'PASS' && !review.engineQaVerified) issues.push('engine-qa-required-for-success-learning');
  if (outcome !== 'PASS' && !clean(review.failureCause)) issues.push('failure-cause-required-for-failure-learning');
  if (review.authorityExpanded === true) issues.push('experience-must-not-expand-authority');
  // [마레 원본 단위 복장 학습] 일반 외형 진단과 실제 관통 실패의 가공 근거를 구분한다.
  // 기존 검증 리뷰 승격 경로에서만 처리하며 촬영 목록/등록 ID만으로 판정을 생성하지 않는다.
  const clippingMarker = evidence.some(value => /^(?:verified-marker:)?VERIFIED_CLOTHING_CLIPPING_FAILURE$/i.test(value));
  const sourceMarkers = evidence.filter(value => /^(?:asset-source-sha256|asset-sha256):/i.test(value));
  const sourceSpecificClipping = clean(review.gameId) === 'mare-essentia' &&
    clean(review.engine).toLowerCase() === 'roblox' && outcome === 'FAIL' &&
    (clippingMarker || (sourceMarkers.length > 0 && /clothing[ _-]*clipping|garment[ _-]*clipping|wardrobe[ _-]*clipping|복장[ \t]*관통|의상[ \t]*관통/i.test(clean(review.failureCause))));
  if (sourceSpecificClipping) {
    const sourceHashes = unique(sourceMarkers.map(value => value.match(/^(?:asset-source-sha256|asset-sha256):([0-9a-f]{64})$/)?.[1] || ''));
    if (!clippingMarker || !/clothing[ _-]*clipping|garment[ _-]*clipping|wardrobe[ _-]*clipping|복장[ \t]*관통|의상[ \t]*관통/i.test(clean(review.failureCause))) issues.push('verified-clothing-clipping-cause-required');
    if (sourceHashes.length !== 1 || sourceMarkers.some(value => !/^(?:asset-source-sha256|asset-sha256):[0-9a-f]{64}$/.test(value))) issues.push('single-exact-garment-source-sha256-required');
    if (evidence.filter(value => value.startsWith('source-revision:')).length !== 1 || !evidence.some(value => /^source-revision:[0-9a-f]{40}$/.test(value))) issues.push('garment-source-revision-required');
    if (!evidence.some(value => /^artifact-id:\S+$/.test(value)) || !evidence.some(value => /^(?:actions-run|qa-run):[1-9][0-9]*$/.test(value)) ||
        !evidence.some(value => /^(?:runtime-evidence-ref|qa-evidence-ref):\S+$/.test(value))) issues.push('garment-verified-artifact-and-qa-reference-required');
    if (review.infrastructureFailure === true || evidence.some(value => /^(?:infrastructure|infra)[ _-]?failure\s*[:=]\s*(?:true|yes|1)$/i.test(value))) issues.push('garment-infrastructure-failure-not-learning');
    if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/.test(clean(review.createdAt)) || !Number.isFinite(Date.parse(clean(review.createdAt)))) issues.push('garment-verification-timestamp-required');
  }
  // [건축 제작 증빙] 기존 독립 검증 리뷰에서 확인된 후보 해시만 경험 장부에 전달한다.
  // 제작기의 stdout이나 자체 정적 영수증은 성공 검증 권한이 아니다.
  const buildingMarker=evidence.some(v=>/^(?:verified-marker:)?VERIFIED_BUILDING_GRAMMAR_FAILURE$/i.test(v));
  const buildingReview=clean(review.gameId)==='mare-essentia'&&clean(review.engine).toLowerCase()==='roblox'
    &&(clean(review.taskType)==='building-authoring'||buildingMarker
      ||evidence.some(v=>v.startsWith('asset-authoring-evidence-sha256:')));
  if(buildingReview){
    const exactMarker=(prefix,pattern)=>{
      const rows=evidence.filter(v=>v.startsWith(prefix));
      return rows.length===1&&pattern.test(rows[0]);
    };
    if(!exactMarker('asset-sha256:',/^asset-sha256:[0-9a-f]{64}$/)
      ||!exactMarker('asset-authoring-evidence-sha256:',/^asset-authoring-evidence-sha256:[0-9a-f]{64}$/)
      ||!exactMarker('source-revision:',/^source-revision:[0-9a-f]{40}$/)
      ||!exactMarker('artifact-id:',/^artifact-id:\S+$/))
      issues.push('building-exact-asset-receipt-revision-artifact-required');
    if(!evidence.some(v=>/^(?:actions-run|qa-run|artifact-run-id):[1-9][0-9]*$/.test(v))
      ||!evidence.some(v=>/^(?:runtime-evidence-ref|qa-evidence-ref):\S+$/.test(v)))
      issues.push('building-independent-qa-reference-required');
    if(review.infrastructureFailure===true||evidence.some(v=>/^(?:infrastructure|infra)[ _-]?failure\s*[:=]\s*(?:true|yes|1)$/i.test(v)))
      issues.push('building-infrastructure-failure-not-learning');
    if(!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/.test(clean(review.createdAt))
      ||!Number.isFinite(Date.parse(clean(review.createdAt))))issues.push('building-verification-timestamp-required');
    if(outcome==='PASS'){
      if(!['ROBLOX_OPEN_CLOUD_ASSET_RUNTIME_BINDING_PASS','roblox-open-cloud-runtime:PASS',
        'roblox-open-cloud-exact-candidate:PASS','provider:ROBLOX_OFFICIAL_CLOUD_API_ONLY',
        'roblox-independent-qa:PASS','roblox-regression:PASS'].every(v=>evidence.includes(v)))
        issues.push('building-exact-roblox-runtime-asset-review-required');
      if(buildingMarker)issues.push('building-conflicting-failure-marker');
    }else if(outcome!=='FAIL'||!buildingMarker||!clean(review.failureCause)){
      issues.push('building-verified-failure-cause-required');
    }
  }
  return Object.freeze({
    valid: issues.length === 0,
    issues: Object.freeze(unique(issues)),
    outcome,
    reviewDecision,
    evidence: Object.freeze(evidence),
    designValidation
  });
}

export function promoteVibeReviewedExperience(memoryInput, review = {}) {
  const memory = createVibeExperienceMemory(memoryInput);
  const validation = validateVibeExperiencePromotion(review);
  if (!validation.valid) {
    return Object.freeze({
      promoted: false,
      reason: 'reviewed-experience-gate-failed',
      validation,
      memory,
      authority: 'unchanged'
    });
  }
  const result = addVibeExperience(memory, {
    id: clean(review.id),
    gameId: clean(review.gameId),
    engine: clean(review.engine),
    departments: unique(review.departments || []),
    taskType: clean(review.taskType),
    problem: clean(review.problem),
    goal: clean(review.goal),
    change: clean(review.change),
    outcome: validation.outcome,
    failureCause: clean(review.failureCause),
    qa: unique(review.qa || []),
    build: clean(review.build),
    evidence: validation.evidence,
    reusablePatterns: unique(review.reusablePatterns || []),
    avoidPatterns: unique(review.avoidPatterns || []),
    verifiedExternalLearningApplication: review.verifiedExternalLearningApplication || null,
    verified: true,
    createdAt: clean(review.createdAt)
  });
  return Object.freeze({
    promoted: result.added,
    reason: result.reinforced ? result.reason : (result.added ? 'verified-reviewed-experience-promoted' : result.reason),
    validation,
    record: result.record,
    memory: result.memory,
    authority: 'unchanged',
    mayChangeProtectedGameplayValues: false
  });
}

function expectedDirectorDecision(votes) {
  const decisions = votes.map((vote) => normalizeDecision(vote?.decision));
  if (decisions.includes('DROP')) return 'DROP';
  if (decisions.includes('REVISE')) return 'REVISE';
  return 'PASS';
}

function revoteIntegrity(request, votes, director) {
  const issues = [];
  if (!request || request.version !== 1) issues.push('revote-request-invalid');
  if (!director || director.version !== 1 || clean(director.role) !== 'director') issues.push('director-review-invalid');
  if (votes.length !== REVOTE_ROLES.length) issues.push('five-department-revotes-required');
  const requestId = clean(request?.requestId);
  const gameId = clean(request?.gameId);
  const modificationCommit = clean(request?.modificationCommit);
  const buildRunId = request?.buildRunId;
  for (let index = 0; index < REVOTE_ROLES.length; index += 1) {
    const role = REVOTE_ROLES[index];
    const vote = votes[index];
    if (!vote || clean(vote.role) !== role || vote.independent !== true) issues.push(`independent-${role}-review-required`);
    if (vote && (!sameValue(vote.requestId, requestId) || !sameValue(vote.gameId, gameId))) issues.push(`${role}-review-request-mismatch`);
    if (vote && modificationCommit && !sameValue(vote.modificationCommit, modificationCommit)) issues.push(`${role}-review-commit-mismatch`);
    if (vote && buildRunId != null && !sameOptionalNumber(vote.buildRunId, buildRunId)) issues.push(`${role}-review-build-run-mismatch`);
  }
  if (director) {
    if (!sameValue(director.requestId, requestId) || !sameValue(director.gameId, gameId)) issues.push('director-review-request-mismatch');
    if (modificationCommit && !sameValue(director.modificationCommit, modificationCommit)) issues.push('director-review-commit-mismatch');
    if (buildRunId != null && !sameOptionalNumber(director.buildRunId, buildRunId)) issues.push('director-review-build-run-mismatch');
    if (director.inventedDepartmentContent !== false) issues.push('director-must-not-invent-department-content');
    if (votes.length === REVOTE_ROLES.length && normalizeDecision(director.decision) !== expectedDirectorDecision(votes)) issues.push('director-aggregation-mismatch');
  }
  return Object.freeze({ valid: issues.length === 0, issues: Object.freeze(unique(issues)) });
}

export function buildVibeExperienceReviewFromRevote({ request = {}, departmentVotes = [], director = {} } = {}) {
  const votesByRole = new Map((departmentVotes || []).map((vote) => [clean(vote?.role), vote]));
  const votes = REVOTE_ROLES.map((role) => votesByRole.get(role) || null);
  const integrity = revoteIntegrity(request, votes, director);
  const requestId = clean(request.requestId);
  const gameId = clean(request.gameId);
  const modificationCommit = clean(request.modificationCommit);
  const buildRunId = clean(request.buildRunId);
  const buildConclusion = clean(request.buildConclusion).toLowerCase();
  const directorDecision = normalizeDecision(director?.decision);
  const engineQaVerified = buildConclusion === 'success'
    && normalizeDecision(votesByRole.get('development')?.decision) === 'PASS'
    && normalizeDecision(votesByRole.get('qa')?.decision) === 'PASS';
  const verifiedBuildFailure = ['failure', 'timed_out', 'startup_failure'].includes(buildConclusion)
    && Boolean(buildRunId && clean(request.buildStage) && clean(request.buildError));
  const outcome = directorDecision === 'PASS' ? 'PASS' : 'FAIL';
  const failureCause = outcome === 'FAIL' && verifiedBuildFailure
    ? `${clean(request.buildStage)}: ${clean(request.buildError)}`
    : '';
  const designIntelligenceRequired = request.designIntelligenceRequired === true || request?.designIntelligence?.required === true;
  const autoPlayerVerified = verifiedEvidence(request?.designEvidence?.autoPlayer);
  const telemetryVerified = verifiedEvidence(request?.designEvidence?.telemetry);
  const designReviewEvidence = request?.designEvidence?.designReview || null;
  const designReviewVerified = verifiedEvidence(designReviewEvidence);
  const designReviewDecision = normalizeDecision(designReviewEvidence?.decision);
  const evidence = unique([
    requestId ? `revote-request:${requestId}` : '',
    modificationCommit ? `modification-commit:${modificationCommit}` : '',
    buildRunId && buildConclusion ? `engine-build-run:${buildRunId}:${buildConclusion}` : '',
    integrity.valid ? `department-revotes:${requestId}:5/5` : '',
    integrity.valid ? `director-aggregation:${requestId}:${directorDecision}` : '',
    autoPlayerVerified ? `design-auto-player:${clean(request?.designEvidence?.autoPlayer?.evidence || request?.designEvidence?.autoPlayer?.runId || requestId)}` : '',
    telemetryVerified ? `design-telemetry:${clean(request?.designEvidence?.telemetry?.evidence || request?.designEvidence?.telemetry?.runId || requestId)}` : '',
    designReviewVerified ? `design-review:${clean(designReviewEvidence?.evidence || designReviewEvidence?.id || requestId)}:${designReviewDecision}` : ''
  ]);
  const scope = clean(request.scope);
  const problem = failureCause || clean(request.buildStage) || scope || `post-modification review ${requestId}`;
  const change = [scope, modificationCommit ? `commit ${modificationCommit}` : ''].filter(Boolean).join(' | ');
  return Object.freeze({
    id: requestId ? `revote_${requestId}` : '',
    gameId,
    engine: 'unity',
    departments: Object.freeze([...REVOTE_ROLES]),
    taskType: 'post-modification',
    problem,
    goal: scope || `verified post-modification result for ${gameId}`,
    change,
    outcome,
    failureCause,
    qa: Object.freeze(unique([
      integrity.valid ? 'five-independent-department-revotes' : '',
      engineQaVerified ? 'engine-build-and-qa-pass' : '',
      verifiedBuildFailure ? 'engine-build-failure-cause-verified' : '',
      autoPlayerVerified ? 'design-auto-player-verified' : '',
      telemetryVerified ? 'design-telemetry-verified' : '',
      designReviewVerified ? `design-review-${designReviewDecision.toLowerCase()}` : ''
    ])),
    build: buildRunId ? `run ${buildRunId} ${buildConclusion || 'unknown'}` : '',
    evidence: Object.freeze(evidence),
    reusablePatterns: Object.freeze([]),
    avoidPatterns: Object.freeze(failureCause ? [failureCause] : []),
    engineQaVerified,
    reviewVerified: integrity.valid,
    reviewDecision: integrity.valid ? 'PASS' : 'REVISE',
    designIntelligenceRequired,
    autoPlayerVerified,
    telemetryVerified,
    designReviewVerified,
    designReviewDecision,
    authorityExpanded: false,
    revoteDecision: directorDecision,
    integrity
  });
}

export function buildSupervisedWebExperienceReview({ task = {}, candidateResult = {}, supervisionReview = {} } = {}) {
  const decision=normalizeDecision(supervisionReview.decision);
  const verified=supervisionReview.verified===true;
  const rationale=clean(supervisionReview.rationale||supervisionReview.reason);
  const candidateBranch=clean(candidateResult.candidateBranch||supervisionReview.candidateBranch);
  const resultOutcome=normalizeOutcome(candidateResult.outcome);
  const evidence=unique([
    ...(Array.isArray(supervisionReview.evidence)?supervisionReview.evidence:[]),
    candidateBranch?`candidate-branch:${candidateBranch}`:'',
    clean(candidateResult.baseMainSha)?`candidate-base-main:${clean(candidateResult.baseMainSha)}`:'',
    verified?`supervised-review:${clean(task.id)}:${decision}`:'',
    candidateResult?.candidateIdentity?.manifestPath?`candidate-manifest:${clean(candidateResult.candidateIdentity.manifestPath)}`:''
  ]);
  const pass=decision==='PASS'&&resultOutcome==='PASS';
  const reusable=unique(supervisionReview.reusablePatterns||[]);
  const verifiedExternalLearningApplication=verifiedExternalLearningApplicationFromResult(candidateResult);
  const avoid=unique([
    ...(Array.isArray(supervisionReview.avoidPatterns)?supervisionReview.avoidPatterns:[]),
    ...(!pass&&rationale?[rationale]:[])
  ]);
  return Object.freeze({
    id:`supervised_${clean(task.id)||'unknown'}_${clean(candidateBranch).replace(/[^A-Za-z0-9._-]+/g,'_').slice(-80)||'candidate'}`,
    gameId:clean(task.gameId),
    engine:clean(task.target)||'web',
    departments:Object.freeze(['planning','development','qa']),
    taskType:'supervised-web-coauthoring',
    problem:clean(supervisionReview.problem)||rationale||clean(task.goal),
    goal:clean(task.goal),
    change:[
      candidateBranch?`candidate ${candidateBranch}`:'',
      `supervised decision ${decision}`,
      rationale
    ].filter(Boolean).join(' | '),
    outcome:pass?'PASS':'FAIL',
    failureCause:pass?'':(rationale||`SUPERVISED_${decision}`),
    qa:Object.freeze(unique([
      'supervised-diff-review',
      'supervised-playability-review',
      'mobile-runtime-review',
      ...(Array.isArray(supervisionReview.qa)?supervisionReview.qa:[])
    ])),
    build:clean(supervisionReview.build),
    evidence:Object.freeze(evidence),
    reusablePatterns:Object.freeze(reusable),
    avoidPatterns:Object.freeze(avoid),
    engineQaVerified:pass&&resultOutcome==='PASS',
    reviewVerified:verified,
    reviewDecision:verified?'PASS':'REVISE',
    designIntelligenceRequired:false,
    authorityExpanded:false,
    verifiedExternalLearningApplication,
    supervisionDecision:decision,
    supervisionRationale:rationale,
    candidateBranch:candidateBranch||null
  });
}
export function runExperiencePromotion({
  memoryFile = '.vibe2/experience.json',
  reviewFile = '',
  review = null,
  writeMemory = writeJson
} = {}) {
  const memory = readJson(memoryFile, { records: [] });
  const resolvedReview = review || readJson(reviewFile, null);
  if (!resolvedReview) throw new Error('review file required');
  const result = promoteVibeReviewedExperience(memory, resolvedReview);
  if (!result.promoted) return Object.freeze({ ...result, persisted: false, storageError: null });
  try {
    writeMemory(memoryFile, result.memory);
    return Object.freeze({ ...result, persisted: true, storageError: null });
  } catch (error) {
    return Object.freeze({
      ...result,
      promoted: false,
      persisted: false,
      reason: 'experience-storage-failed',
      storageError: clean(error?.message || error),
      memory
    });
  }
}

export function runExperiencePromotionBatch({
  memoryFile = '.vibe2/experience.json',
  reviewsFile = '',
  reviews = null,
  writeMemory = writeJson
} = {}) {
  const payload=reviews||(clean(reviewsFile)?readJson(reviewsFile,null):null);
  const rows=Array.isArray(payload)?payload:(Array.isArray(payload?.experienceReviews)?payload.experienceReviews:[]);
  const capabilityApplicationRows=Array.isArray(payload?.capabilityApplicationReviews)?payload.capabilityApplicationReviews:[];
  const capabilityBenchmarkRows=Array.isArray(payload?.capabilityBenchmarkReviews)?payload.capabilityBenchmarkReviews:[];
  let memory=readJson(memoryFile,{records:[]});
  const results=[];
  for(const review of rows){
    const result=promoteVibeReviewedExperience(memory,review);
    results.push({id:clean(review?.id)||null,promoted:result.promoted,reason:result.reason,validation:result.validation});
    if(result.promoted)memory=result.memory;
  }
  const promotedCount=results.filter(row=>row.promoted).length;
  const capabilityApplications=applyCapabilityApplicationReviews(memory,capabilityApplicationRows);
  if(capabilityApplications.applied>0)memory=capabilityApplications.memory;
  const capabilityBenchmarks=applyCapabilityBenchmarkReviews(memory,capabilityBenchmarkRows);
  if(capabilityBenchmarks.applied>0)memory=capabilityBenchmarks.memory;
  const changed=promotedCount>0||capabilityApplications.applied>0||capabilityBenchmarks.applied>0;
  if(changed){
    try{writeMemory(memoryFile,memory);}catch(error){
      return Object.freeze({
        promoted:false,persisted:false,promotedCount:0,total:rows.length,results:Object.freeze(results),
        capabilityApplicationTotal:capabilityApplicationRows.length,capabilityApplicationApplied:0,
        capabilityApplicationDuplicates:capabilityApplications.duplicates,capabilityApplicationMissing:capabilityApplications.missing,
        capabilityBenchmarkTotal:capabilityBenchmarkRows.length,capabilityBenchmarkApplied:0,
        capabilityBenchmarkDuplicates:capabilityBenchmarks.duplicates,capabilityBenchmarkMissing:capabilityBenchmarks.missing,
        reason:'experience-storage-failed',storageError:clean(error?.message||error),memory
      });
    }
  }
  return Object.freeze({
    promoted:promotedCount>0,
    persisted:changed,
    promotedCount,
    total:rows.length,
    results:Object.freeze(results),
    capabilityApplicationTotal:capabilityApplicationRows.length,
    capabilityApplicationApplied:capabilityApplications.applied,
    capabilityApplicationDuplicates:capabilityApplications.duplicates,
    capabilityApplicationMissing:capabilityApplications.missing,
    capabilityBenchmarkTotal:capabilityBenchmarkRows.length,
    capabilityBenchmarkApplied:capabilityBenchmarks.applied,
    capabilityBenchmarkDuplicates:capabilityBenchmarks.duplicates,
    capabilityBenchmarkMissing:capabilityBenchmarks.missing,
    reason:changed?'verified-reviewed-experience-batch-updated':'no-reviewed-experience-promoted',
    authority:'unchanged',
    memory
  });
}
export function runRevoteExperiencePromotion({
  memoryFile = '.vibe2/experience.json',
  requestFile = '',
  votesRoot = '',
  directorFile = '',
  writeMemory = writeJson
} = {}) {
  const request = readJson(requestFile, null);
  if (!request) throw new Error('revote request file required');
  const root = clean(votesRoot);
  if (!root) throw new Error('revote votes root required');
  const departmentVotes = REVOTE_ROLES.map((role) => readJson(path.join(root, `${role}.json`), null));
  const director = readJson(directorFile || path.join(root, 'director.json'), null);
  const review = buildVibeExperienceReviewFromRevote({ request, departmentVotes, director });
  const result = runExperiencePromotion({ memoryFile, review, writeMemory });
  return Object.freeze({ ...result, review });
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const args = parseArgs();
  const autoRevote = String(args['auto-revote'] || '').toLowerCase() === 'true';
  const batchReview = clean(args['batch-review']);
  const result = batchReview
    ? runExperiencePromotionBatch({
        memoryFile: clean(args.memory) || '.vibe2/experience.json',
        reviewsFile: batchReview
      })
    : autoRevote
      ? runRevoteExperiencePromotion({
          memoryFile: clean(args.memory) || '.vibe2/experience.json',
          requestFile: clean(args.request),
          votesRoot: clean(args['votes-root']),
          directorFile: clean(args.director)
        })
      : runExperiencePromotion({
          memoryFile: clean(args.memory) || '.vibe2/experience.json',
          reviewFile: clean(args.review)
        });
  console.log(`VIBE2_EXPERIENCE_PROMOTED=${result.promoted ? 'YES' : 'NO'}`);
  console.log(`VIBE2_EXPERIENCE_PERSISTED=${result.persisted ? 'YES' : 'NO'}`);
  console.log(`VIBE2_EXPERIENCE_REASON=${result.reason}`);
  console.log(`VIBE2_EXPERIENCE_AUTHORITY=${result.authority}`);
  if(batchReview){
    console.log(`VIBE2_EXPERIENCE_BATCH_TOTAL=${result.total||0}`);
    console.log(`VIBE2_EXPERIENCE_BATCH_PROMOTED=${result.promotedCount||0}`);
    console.log(`VIBE2_CAPABILITY_APPLICATION_TOTAL=${result.capabilityApplicationTotal||0}`);
    console.log(`VIBE2_CAPABILITY_APPLICATION_APPLIED=${result.capabilityApplicationApplied||0}`);
    console.log(`VIBE2_CAPABILITY_APPLICATION_DUPLICATES=${result.capabilityApplicationDuplicates||0}`);
    console.log(`VIBE2_CAPABILITY_APPLICATION_MISSING=${result.capabilityApplicationMissing||0}`);
    console.log(`VIBE2_CAPABILITY_BENCHMARK_TOTAL=${result.capabilityBenchmarkTotal||0}`);
    console.log(`VIBE2_CAPABILITY_BENCHMARK_APPLIED=${result.capabilityBenchmarkApplied||0}`);
    console.log(`VIBE2_CAPABILITY_BENCHMARK_DUPLICATES=${result.capabilityBenchmarkDuplicates||0}`);
    console.log(`VIBE2_CAPABILITY_BENCHMARK_MISSING=${result.capabilityBenchmarkMissing||0}`);
  }
  if (result.review) {
    console.log(`VIBE2_EXPERIENCE_REVOTE_DECISION=${result.review.revoteDecision}`);
    console.log(`VIBE2_EXPERIENCE_REVIEW_VERIFIED=${result.review.reviewVerified ? 'YES' : 'NO'}`);
    console.log(`VIBE2_EXPERIENCE_ENGINE_QA_VERIFIED=${result.review.engineQaVerified ? 'YES' : 'NO'}`);
    console.log(`VIBE2_EXPERIENCE_DESIGN_REQUIRED=${result.review.designIntelligenceRequired ? 'YES' : 'NO'}`);
    if (result.review.designIntelligenceRequired) {
      console.log(`VIBE2_EXPERIENCE_AUTO_PLAYER_VERIFIED=${result.review.autoPlayerVerified ? 'YES' : 'NO'}`);
      console.log(`VIBE2_EXPERIENCE_TELEMETRY_VERIFIED=${result.review.telemetryVerified ? 'YES' : 'NO'}`);
      console.log(`VIBE2_EXPERIENCE_DESIGN_REVIEW=${result.review.designReviewDecision}`);
    }
  }
  if (result.storageError) console.log(`VIBE2_EXPERIENCE_STORAGE_ERROR=${result.storageError}`);
  if (!autoRevote && !batchReview && !result.promoted && result.reason !== 'duplicate-experience') process.exitCode = 2;
}
