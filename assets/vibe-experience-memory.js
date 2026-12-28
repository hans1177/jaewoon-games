// 파일명: assets/vibe-experience-memory.js
// 역할: 검증된 성공/실패 경험을 저장하고 반복 검증된 경험을 더 빠르게 강화해 유사 작업에 재사용한다.
// 원칙: 검증되지 않은 시도는 재사용 경험으로 승격하지 않으며, 경험은 권한이나 게임 수치를 자동 변경하지 않는다.

const clean = (value) => String(value ?? '').trim();
const freeze = (value) => Object.freeze(value);
const unique = (values = []) => [...new Set(values.map(clean).filter(Boolean))];
const freezeList = (values = []) => freeze(unique(values));
const VERIFIED_EXTERNAL_APPLICATION_AXES = freeze([
  'MENU_FLOW_AND_INFORMATION_ARCHITECTURE',
  'UI_UX_LAYOUT_FEEDBACK_AND_TOUCH_READABILITY',
  'GRAPHICS_ART_DIRECTION_MATERIAL_LIGHTING_AND_COMPOSITION',
  'MOTION_ANIMATION_TRANSITIONS_IMPACT_AND_SECONDARY_MOTION',
  'ENVIRONMENT_WORLD_DENSITY_LANDMARK_AND_READABILITY',
  'VFX_CAMERA_AUDIO_VISUAL_FEEDBACK_LANGUAGE',
  'GAMEPLAY_SYSTEM_IMPLEMENTATION_WHEN_CAUSALLY_RELEVANT'
]);

function words(value) {
  return unique(clean(value)
    .toLowerCase()
    .replace(/[^0-9a-zA-Z가-힣_+.#-]+/g, ' ')
    .split(/\s+/)
    .filter((token) => token.length >= 2));
}

function hash(value = '') {
  let h = 2166136261;
  for (const ch of String(value)) {
    h ^= ch.charCodeAt(0);
    h = Math.imul(h, 16777619);
  }
  return (h >>> 0).toString(36);
}

function normalizeConfirmations(value = 1) {
  return Math.max(1, Math.min(1000000, Math.floor(Number(value) || 1)));
}

function confidenceFor(confirmations = 1) {
  const count = normalizeConfirmations(confirmations);
  return Number((1 - (1 / (count + 1))).toFixed(4));
}

function normalizeCapabilityApplications(values = []) {
  const rows = [];
  const seen = new Set();
  for (const raw of Array.isArray(values) ? values : []) {
    const applicationId = clean(raw?.applicationId);
    if (!applicationId || seen.has(applicationId)) continue;
    seen.add(applicationId);
    rows.push(freeze({
      version: 1,
      applicationId,
      taskId: clean(raw?.taskId) || null,
      workKey: clean(raw?.workKey) || null,
      gameId: clean(raw?.gameId) || null,
      engine: clean(raw?.engine) || null,
      outcome: clean(raw?.outcome).toUpperCase() || 'OBSERVED_NOT_FINAL',
      selected: raw?.selected === true,
      finalReviewPass: raw?.finalReviewPass === true,
      freshTaskQaPass: raw?.freshTaskQaPass === true,
      independent: raw?.independent === true,
      capabilitySpecificSupport: raw?.capabilitySpecificSupport === true,
      capabilitySpecificContradiction: raw?.capabilitySpecificContradiction === true,
      coAppliedCapabilityIds: freezeList(raw?.coAppliedCapabilityIds || []),
      evidence: freezeList(raw?.evidence || []),
      observedAt: clean(raw?.observedAt) || null,
      rawCodeStored: false,
      rawModelOutputStored: false,
      hiddenChainOfThoughtStored: false,
      authorityExpanded: false
    }));
  }
  return rows.slice(-64);
}

function normalizeCapabilityBenchmarks(values = []) {
  const rows = [];
  const seen = new Set();
  for (const raw of Array.isArray(values) ? values : []) {
    const benchmarkId = clean(raw?.benchmarkId);
    if (!benchmarkId || seen.has(benchmarkId)) continue;
    seen.add(benchmarkId);
    rows.push(freeze({
      version: 1,
      benchmarkId,
      caseId: clean(raw?.caseId) || null,
      pairId: clean(raw?.pairId) || null,
      gameId: clean(raw?.gameId) || null,
      engine: clean(raw?.engine) || null,
      unseenGame: raw?.unseenGame === true,
      unseenProblemFingerprint: clean(raw?.unseenProblemFingerprint) || null,
      independent: raw?.independent === true,
      pairedControlChallenger: raw?.pairedControlChallenger === true,
      controlFreshQaPass: raw?.controlFreshQaPass === true,
      challengerFreshQaPass: raw?.challengerFreshQaPass === true,
      freshIndependentQaPass: raw?.freshIndependentQaPass === true,
      fullRegressionPass: raw?.fullRegressionPass === true,
      nativeRuntimeRequired: raw?.nativeRuntimeRequired === true,
      nativeRuntimePass: raw?.nativeRuntimePass === true,
      nonTargetContextFixed: raw?.nonTargetContextFixed === true,
      writableScopeFixed: raw?.writableScopeFixed === true,
      modelBudgetFixed: raw?.modelBudgetFixed === true,
      qaContractFixed: raw?.qaContractFixed === true,
      capabilitySpecificPositiveSupport: raw?.capabilitySpecificPositiveSupport === true,
      capabilitySpecificContradiction: raw?.capabilitySpecificContradiction === true,
      evidence: freezeList(raw?.evidence || []),
      observedAt: clean(raw?.observedAt) || null,
      rawCodeStored: false,
      rawModelOutputStored: false,
      hiddenChainOfThoughtStored: false,
      authorityExpanded: false
    }));
  }
  return rows.slice(-64);
}

function normalizeCapabilityPortfolio(value = {}) {
  const state = clean(value?.state).toUpperCase();
  const normalizedState = ['DEPRECATED', 'SUPERSEDED'].includes(state) ? state : 'ACTIVE';
  return freeze({
    version: 1,
    state: normalizedState,
    decisionId: clean(value?.decisionId) || null,
    reason: clean(value?.reason) || null,
    reviewed: value?.reviewed === true,
    capabilitySpecificEvidence: value?.capabilitySpecificEvidence === true,
    supersededByCapabilityId: normalizedState === 'SUPERSEDED' ? (clean(value?.supersededByCapabilityId) || null) : null,
    evidence: freezeList(value?.evidence || []),
    observedAt: clean(value?.observedAt) || null,
    authorityExpanded: false
  });
}

function normalizeVerifiedExternalLearningApplication(value = null) {
  if (!value || typeof value !== 'object') return null;
  const ids = freezeList(value.verifiedExternalLearningIds || value.ids || []);
  const axes = freezeList(value.verifiedExternalLearningApplyAxes || value.applyAxes || []);
  const retrievedCount = Math.max(0, Math.floor(Number(value.verifiedExternalLearningRetrievedCount ?? value.retrievedCount ?? ids.length) || 0));
  const appliedCount = Math.max(0, Math.floor(Number(value.verifiedExternalLearningAppliedCount ?? value.appliedCount ?? ids.length) || 0));
  const applicationCoveragePct = Math.max(0, Math.min(100, Number(value.verifiedExternalLearningCoveragePct ?? value.applicationCoveragePct ?? 0) || 0));
  const verifiedExternalLearningFirst = value.verifiedExternalLearningFirst === true;
  const truncationForbidden = value.retrievedVerifiedExternalLearningTruncationForbidden === true || value.truncationForbidden === true;
  const sourceAuthority = clean(value.sourceAuthority);
  const allRequiredAxesPresent = VERIFIED_EXTERNAL_APPLICATION_AXES.every(axis=>axes.includes(axis));
  const rawCommercialCodeCopy = value.rawCommercialCodeCopy === true;
  const rawCommercialAssetCopy = value.rawCommercialAssetCopy === true;
  const distinctiveExpressionClone = value.distinctiveExpressionClone === true;
  const fullCoverageVerified = sourceAuthority === 'VERIFIED_MEMORY_ONLY'
    && verifiedExternalLearningFirst
    && ids.length > 0
    && retrievedCount === appliedCount
    && retrievedCount === ids.length
    && applicationCoveragePct === 100
    && allRequiredAxesPresent
    && truncationForbidden
    && !rawCommercialCodeCopy
    && !rawCommercialAssetCopy
    && !distinctiveExpressionClone;
  return freeze({
    version: 1,
    sourceAuthority: sourceAuthority || null,
    verifiedExternalLearningFirst,
    verifiedExternalLearningIds: ids,
    verifiedExternalLearningRetrievedCount: retrievedCount,
    verifiedExternalLearningAppliedCount: appliedCount,
    verifiedExternalLearningCoveragePct: applicationCoveragePct,
    verifiedExternalLearningApplyAxes: axes,
    retrievedVerifiedExternalLearningTruncationForbidden: truncationForbidden,
    verifiedLearningMemorySha: clean(value.verifiedLearningMemorySha) || null,
    requiredApplyAxes: VERIFIED_EXTERNAL_APPLICATION_AXES,
    allRequiredAxesPresent,
    fullCoverageVerified,
    rawCommercialCodeCopy,
    rawCommercialAssetCopy,
    distinctiveExpressionClone,
    authorityExpanded: false
  });
}

function mergeVerifiedExternalLearningApplication(left = null, right = null) {
  const a = normalizeVerifiedExternalLearningApplication(left);
  const b = normalizeVerifiedExternalLearningApplication(right);
  if (!a) return b;
  if (!b) return a;
  const ids = freezeList([...(a.verifiedExternalLearningIds || []), ...(b.verifiedExternalLearningIds || [])]);
  const axes = freezeList([...(a.verifiedExternalLearningApplyAxes || []), ...(b.verifiedExternalLearningApplyAxes || [])]);
  const bothFull = a.fullCoverageVerified === true && b.fullCoverageVerified === true;
  return normalizeVerifiedExternalLearningApplication({
    sourceAuthority: 'VERIFIED_MEMORY_ONLY',
    verifiedExternalLearningFirst: a.verifiedExternalLearningFirst === true && b.verifiedExternalLearningFirst === true,
    verifiedExternalLearningIds: ids,
    verifiedExternalLearningRetrievedCount: ids.length,
    verifiedExternalLearningAppliedCount: bothFull ? ids.length : Math.min(ids.length, Math.max(a.verifiedExternalLearningAppliedCount || 0, b.verifiedExternalLearningAppliedCount || 0)),
    verifiedExternalLearningCoveragePct: bothFull ? 100 : Math.min(a.verifiedExternalLearningCoveragePct || 0, b.verifiedExternalLearningCoveragePct || 0),
    verifiedExternalLearningApplyAxes: axes,
    retrievedVerifiedExternalLearningTruncationForbidden: a.retrievedVerifiedExternalLearningTruncationForbidden === true && b.retrievedVerifiedExternalLearningTruncationForbidden === true,
    verifiedLearningMemorySha: clean(b.verifiedLearningMemorySha) || clean(a.verifiedLearningMemorySha) || null
  });
}

function capabilityLifecycleFor(taskType = '', applications = [], benchmarks = [], portfolio = {}) {
  if (clean(taskType) !== 'coding-capability-distillation') return null;
  const rows = normalizeCapabilityApplications(applications);
  const benchmarkRows = normalizeCapabilityBenchmarks(benchmarks);
  const portfolioState = normalizeCapabilityPortfolio(portfolio);
  const verifiedApplications = rows.filter((row) =>
    row.independent === true
    && row.selected === true
    && row.finalReviewPass === true
    && row.freshTaskQaPass === true
  );
  const uniqueTasks = new Set(verifiedApplications.map((row) => [row.gameId, row.taskId, row.workKey].filter(Boolean).join('|')).filter(Boolean));
  const independentPassCount = uniqueTasks.size;
  const crossGameVerifiedApplicationCount = new Set(verifiedApplications.map((row) => clean(row.gameId)).filter(Boolean)).size;
  const contradictionCount = rows.filter((row) => row.capabilitySpecificContradiction === true).length;
  const directSupportCount = rows.filter((row) => row.capabilitySpecificSupport === true).length;
  const generalizationCandidate = independentPassCount >= 2 && crossGameVerifiedApplicationCount >= 2;

  const qualifyingBenchmarks = benchmarkRows.filter((row) =>
    row.unseenGame === true
    && Boolean(row.unseenProblemFingerprint)
    && row.independent === true
    && row.pairedControlChallenger === true
    && row.controlFreshQaPass === true
    && row.challengerFreshQaPass === true
    && row.freshIndependentQaPass === true
    && row.fullRegressionPass === true
    && (!row.nativeRuntimeRequired || row.nativeRuntimePass === true)
    && row.nonTargetContextFixed === true
    && row.writableScopeFixed === true
    && row.modelBudgetFixed === true
    && row.qaContractFixed === true
    && row.capabilitySpecificPositiveSupport === true
    && row.capabilitySpecificContradiction === false
  );
  const benchmarkCaseKeys = new Set(qualifyingBenchmarks.map((row) =>
    clean(row.caseId) || [clean(row.gameId), clean(row.unseenProblemFingerprint), clean(row.pairId)].join('|')
  ).filter(Boolean));
  const unseenBenchmarkPassCount = benchmarkCaseKeys.size;
  const unseenBenchmarkDistinctGameCount = new Set(qualifyingBenchmarks.map((row) => clean(row.gameId)).filter(Boolean)).size;
  const benchmarkContradictionCount = benchmarkRows.filter((row) => row.capabilitySpecificContradiction === true).length;
  const strongGeneralizationVerified = generalizationCandidate
    && unseenBenchmarkPassCount >= 2
    && unseenBenchmarkDistinctGameCount >= 2
    && benchmarkContradictionCount === 0;

  let state = generalizationCandidate
    ? 'GENERALIZATION_CANDIDATE'
    : independentPassCount >= 2
      ? 'REPEATED_APPLICATION_VERIFIED'
      : independentPassCount >= 1
        ? 'APPLICATION_OBSERVED'
        : 'VERIFIED_REUSABLE';
  if (strongGeneralizationVerified) state = 'GENERALIZED_VERIFIED';
  if (portfolioState.state === 'DEPRECATED') state = 'DEPRECATED';
  if (portfolioState.state === 'SUPERSEDED') state = 'SUPERSEDED';

  const confidence = independentPassCount >= 2
    ? Number((1 - (1 / (independentPassCount + 2))).toFixed(4))
    : 0.5;
  return freeze({
    version: 2,
    state,
    applicationCount: rows.length,
    independentPassCount,
    crossGameVerifiedApplicationCount,
    directSupportCount,
    contradictionCount,
    confidence,
    generalizationCandidate,
    benchmarkCount: benchmarkRows.length,
    unseenBenchmarkPassCount,
    unseenBenchmarkDistinctGameCount,
    benchmarkContradictionCount,
    strongGeneralizationVerified,
    portfolioState: portfolioState.state,
    retrievalEligible: !['DEPRECATED', 'SUPERSEDED'].includes(portfolioState.state),
    singlePassAutomaticPromotion: false,
    singleFailureAutomaticDeprecation: false,
    unrelatedFailurePenaltyApplied: false,
    confidenceDecayApplied: false,
    unseenProblemBenchmarkRequired: !strongGeneralizationVerified,
    automaticDeprecation: false,
    automaticSupersession: false,
    authorityExpanded: false
  });
}

function laterTimestamp(...values) {
  return values.map(clean).filter(Boolean).sort().at(-1) || null;
}

// Source-bound production lessons must not blend geometry/texture proof from separate assets.
// Keep both role-labelled hashes and the original source revision/artifact identity;
// the run/ref pair is intentionally excluded from the binding to allow fresh observations.
function assetEvidenceBinding(evidence = []) {
  const proof = unique(evidence);
  if (!proof.some(value => /^asset-(?:source-)?sha256:/i.test(value))) return null;
  return JSON.stringify(proof.filter(value => /^(?:asset-(?:source-)?sha256|source-revision|artifact-id|asset-authoring-evidence):/i.test(value)).sort());
}

function hasFreshAssetVerification(left = [], right = []) {
  const previous = new Set(unique(left));
  const incoming = unique(right);
  return incoming.some(value => /^(?:actions-run|qa-run|artifact-run-id):[1-9][0-9]*$/.test(value) && !previous.has(value))
    && incoming.some(value => /^(?:runtime-evidence-ref|qa-evidence-ref):\S+$/.test(value) && !previous.has(value));
}

function experienceFingerprint({ gameId = '', engine = '', taskType = '', problem = '', goal = '', change = '', outcome = '', failureCause = '', evidence = [] } = {}) {
  const binding = assetEvidenceBinding(evidence);
  return `fp_${hash([
    clean(gameId).toLowerCase(),
    clean(engine).toLowerCase(),
    clean(taskType).toLowerCase(),
    clean(problem),
    clean(goal),
    clean(change),
    clean(outcome).toUpperCase(),
    clean(failureCause),
    ...(binding === null ? [] : [binding])
  ].join('::'))}`;
}

export function createVibeExperienceRecord({
  id = '',
  gameId = '',
  engine = '',
  departments = [],
  taskType = '',
  problem = '',
  goal = '',
  change = '',
  outcome = 'PASS',
  failureCause = '',
  qa = [],
  build = '',
  evidence = [],
  reusablePatterns = [],
  avoidPatterns = [],
  verified = false,
  confirmations = 1,
  createdAt = '',
  lastVerifiedAt = '',
  capabilityApplications = [],
  capabilityBenchmarks = [],
  capabilityPortfolio = {},
  verifiedExternalLearningApplication = null
} = {}) {
  const normalizedOutcome = ['PASS', 'FAIL', 'REVISE'].includes(clean(outcome).toUpperCase()) ? clean(outcome).toUpperCase() : 'REVISE';
  const proof = freezeList(evidence);
  const failure = clean(failureCause);
  const validEvidence = Boolean(verified && proof.length > 0);
  const learningValid = validEvidence && (normalizedOutcome === 'PASS' || Boolean(failure));
  const fingerprint = experienceFingerprint({ gameId, engine, taskType, problem, goal, change, outcome: normalizedOutcome, failureCause: failure, evidence: proof });
  const seed = [fingerprint, proof.join('|')].join('::');
  const confirmationCount = normalizeConfirmations(confirmations);
  const firstVerifiedAt = clean(createdAt) || null;
  const normalizedCapabilityApplications = normalizeCapabilityApplications(capabilityApplications);
  const normalizedCapabilityBenchmarks = normalizeCapabilityBenchmarks(capabilityBenchmarks);
  const normalizedCapabilityPortfolio = normalizeCapabilityPortfolio(capabilityPortfolio);
  const normalizedVerifiedExternalLearningApplication = normalizeVerifiedExternalLearningApplication(verifiedExternalLearningApplication);
  const capabilityLifecycle = capabilityLifecycleFor(clean(taskType), normalizedCapabilityApplications, normalizedCapabilityBenchmarks, normalizedCapabilityPortfolio);
  return freeze({
    version: 3,
    id: clean(id) || `exp_${hash(seed)}`,
    fingerprint,
    gameId: clean(gameId) || null,
    engine: clean(engine) || null,
    departments: freezeList(departments),
    taskType: clean(taskType) || 'general',
    problem: clean(problem),
    goal: clean(goal),
    change: clean(change),
    outcome: normalizedOutcome,
    failureCause: failure || null,
    qa: freezeList(qa),
    build: clean(build) || null,
    evidence: proof,
    reusablePatterns: freezeList(reusablePatterns),
    avoidPatterns: freezeList(avoidPatterns),
    verified: validEvidence,
    reusable: learningValid,
    confirmations: confirmationCount,
    confidence: confidenceFor(confirmationCount),
    capabilityApplications: freeze(normalizedCapabilityApplications),
    capabilityBenchmarks: freeze(normalizedCapabilityBenchmarks),
    capabilityPortfolio: normalizedCapabilityPortfolio,
    verifiedExternalLearningApplication: normalizedVerifiedExternalLearningApplication,
    capabilityLifecycle,
    capabilityConfidence: capabilityLifecycle?.confidence ?? null,
    createdAt: firstVerifiedAt,
    lastVerifiedAt: clean(lastVerifiedAt) || firstVerifiedAt,
    authority: 'retrieval-context-only-no-automatic-gameplay-mutation'
  });
}

function mergeVerifiedExperience(left, right) {
  const assetBound = assetEvidenceBinding(left?.evidence || []) !== null;
  const addedConfirmations = assetBound ? (hasFreshAssetVerification(left?.evidence, right?.evidence) ? 1 : 0) : (right?.confirmations || 1);
  const confirmations = normalizeConfirmations((left?.confirmations || 1) + addedConfirmations);
  const capabilityApplications = normalizeCapabilityApplications([...(left?.capabilityApplications || []), ...(right?.capabilityApplications || [])]);
  const capabilityBenchmarks = normalizeCapabilityBenchmarks([...(left?.capabilityBenchmarks || []), ...(right?.capabilityBenchmarks || [])]);
  const rightPortfolio = normalizeCapabilityPortfolio(right?.capabilityPortfolio || {});
  const leftPortfolio = normalizeCapabilityPortfolio(left?.capabilityPortfolio || {});
  const capabilityPortfolio = rightPortfolio.decisionId ? rightPortfolio : leftPortfolio;
  const verifiedExternalLearningApplication = mergeVerifiedExternalLearningApplication(left?.verifiedExternalLearningApplication, right?.verifiedExternalLearningApplication);
  const capabilityLifecycle = capabilityLifecycleFor(clean(left?.taskType || right?.taskType), capabilityApplications, capabilityBenchmarks, capabilityPortfolio);
  return freeze({
    ...left,
    version: 3,
    departments: freezeList([...(left?.departments || []), ...(right?.departments || [])]),
    qa: freezeList([...(left?.qa || []), ...(right?.qa || [])]),
    evidence: freezeList([...(left?.evidence || []), ...(right?.evidence || [])]),
    reusablePatterns: freezeList([...(left?.reusablePatterns || []), ...(right?.reusablePatterns || [])]),
    avoidPatterns: freezeList([...(left?.avoidPatterns || []), ...(right?.avoidPatterns || [])]),
    confirmations,
    confidence: confidenceFor(confirmations),
    capabilityApplications: freeze(capabilityApplications),
    capabilityBenchmarks: freeze(capabilityBenchmarks),
    capabilityPortfolio,
    verifiedExternalLearningApplication,
    capabilityLifecycle,
    capabilityConfidence: capabilityLifecycle?.confidence ?? null,
    createdAt: clean(left?.createdAt) || clean(right?.createdAt) || null,
    lastVerifiedAt: laterTimestamp(left?.lastVerifiedAt, left?.createdAt, right?.lastVerifiedAt, right?.createdAt),
    verified: true,
    reusable: true
  });
}

export function createVibeExperienceMemory(seed = {}) {
  const input = Array.isArray(seed) ? seed : Array.isArray(seed?.records) ? seed.records : [];
  const records = [];
  const indexById = new Map();
  const indexByFingerprint = new Map();
  for (const inputRecord of input) {
    const record = createVibeExperienceRecord(inputRecord);
    if (!record.reusable) continue;
    const existingIndex = indexByFingerprint.get(record.fingerprint) ?? indexById.get(record.id);
    if (existingIndex != null) {
      const existing = records[existingIndex];
      if (existing.fingerprint === record.fingerprint && assetEvidenceBinding(existing.evidence) === assetEvidenceBinding(record.evidence)) records[existingIndex] = mergeVerifiedExperience(existing, record);
      continue;
    }
    const index = records.length;
    records.push(record);
    indexById.set(record.id, index);
    indexByFingerprint.set(record.fingerprint, index);
  }
  return freeze({
    version: 3,
    policy: freeze({
      verifiedEvidenceRequired: true,
      verifiedFailureMayTeach: true,
      unverifiedAttemptReusable: false,
      exactDuplicateSuppressed: true,
      duplicateVerificationReinforces: true,
      repeatedVerificationRaisesConfidence: true,
      mayExpandAuthority: false,
      mayAutoCopyGameplayValues: false
    }),
    records: freeze(records)
  });
}

export function recordVibeCapabilityApplication(memory, application = {}) {
  const current = createVibeExperienceMemory(memory);
  const capabilityId = clean(application?.capabilityId);
  const applicationId = clean(application?.applicationId);
  if (!capabilityId || !applicationId) {
    return freeze({ updated: false, duplicate: false, reason: 'capability-and-application-id-required', memory: current, record: null });
  }
  const target = current.records.find((item) => item.id === capabilityId && item.taskType === 'coding-capability-distillation');
  if (!target) {
    return freeze({ updated: false, duplicate: false, reason: 'capability-not-found', memory: current, record: null });
  }
  if ((target.capabilityApplications || []).some((row) => row.applicationId === applicationId)) {
    return freeze({ updated: false, duplicate: true, reason: 'capability-application-duplicate', memory: current, record: target });
  }
  const nextRecord = createVibeExperienceRecord({
    ...target,
    capabilityApplications: [...(target.capabilityApplications || []), application]
  });
  const nextRecords = current.records.map((item) => item.id === target.id ? nextRecord : item);
  const nextMemory = createVibeExperienceMemory(nextRecords);
  const record = nextMemory.records.find((item) => item.id === target.id) || nextRecord;
  return freeze({ updated: true, duplicate: false, reason: 'capability-application-recorded', memory: nextMemory, record });
}

export function recordVibeCapabilityBenchmark(memory, benchmark = {}) {
  const current = createVibeExperienceMemory(memory);
  const capabilityId = clean(benchmark?.capabilityId);
  const benchmarkId = clean(benchmark?.benchmarkId);
  if (!capabilityId || !benchmarkId) {
    return freeze({ updated: false, duplicate: false, reason: 'capability-and-benchmark-id-required', memory: current, record: null });
  }
  const target = current.records.find((item) => item.id === capabilityId && item.taskType === 'coding-capability-distillation');
  if (!target) {
    return freeze({ updated: false, duplicate: false, reason: 'capability-not-found', memory: current, record: null });
  }
  if ((target.capabilityBenchmarks || []).some((row) => row.benchmarkId === benchmarkId)) {
    return freeze({ updated: false, duplicate: true, reason: 'capability-benchmark-duplicate', memory: current, record: target });
  }
  const nextRecord = createVibeExperienceRecord({
    ...target,
    capabilityBenchmarks: [...(target.capabilityBenchmarks || []), benchmark]
  });
  const nextMemory = createVibeExperienceMemory(current.records.map((item) => item.id === target.id ? nextRecord : item));
  const record = nextMemory.records.find((item) => item.id === target.id) || nextRecord;
  return freeze({ updated: true, duplicate: false, reason: 'capability-benchmark-recorded', memory: nextMemory, record });
}

export function recordVibeCapabilityPortfolioDecision(memory, decision = {}) {
  const current = createVibeExperienceMemory(memory);
  const capabilityId = clean(decision?.capabilityId);
  const decisionId = clean(decision?.decisionId);
  const state = clean(decision?.state).toUpperCase();
  const evidence = freezeList(decision?.evidence || []);
  if (!capabilityId || !decisionId) {
    return freeze({ updated: false, reason: 'capability-and-decision-id-required', memory: current, record: null });
  }
  if (!['DEPRECATED', 'SUPERSEDED'].includes(state)) {
    return freeze({ updated: false, reason: 'unsupported-portfolio-state', memory: current, record: null });
  }
  if (decision?.reviewed !== true || decision?.capabilitySpecificEvidence !== true || evidence.length < 2) {
    return freeze({ updated: false, reason: 'reviewed-capability-specific-evidence-required', memory: current, record: null });
  }
  const supersededByCapabilityId = clean(decision?.supersededByCapabilityId);
  if (state === 'SUPERSEDED' && (!supersededByCapabilityId || supersededByCapabilityId === capabilityId)) {
    return freeze({ updated: false, reason: 'valid-superseding-capability-required', memory: current, record: null });
  }
  const target = current.records.find((item) => item.id === capabilityId && item.taskType === 'coding-capability-distillation');
  if (!target) {
    return freeze({ updated: false, reason: 'capability-not-found', memory: current, record: null });
  }
  if (target.capabilityPortfolio?.decisionId === decisionId) {
    return freeze({ updated: false, duplicate: true, reason: 'capability-portfolio-decision-duplicate', memory: current, record: target });
  }
  const capabilityPortfolio = normalizeCapabilityPortfolio({
    state,
    decisionId,
    reason: clean(decision?.reason) || null,
    reviewed: true,
    capabilitySpecificEvidence: true,
    supersededByCapabilityId,
    evidence,
    observedAt: clean(decision?.observedAt) || null
  });
  const nextRecord = createVibeExperienceRecord({ ...target, capabilityPortfolio });
  const nextMemory = createVibeExperienceMemory(current.records.map((item) => item.id === target.id ? nextRecord : item));
  const record = nextMemory.records.find((item) => item.id === target.id) || nextRecord;
  return freeze({ updated: true, duplicate: false, reason: 'capability-portfolio-decision-recorded', memory: nextMemory, record });
}

export function addVibeExperience(memory, recordInput = {}) {
  const current = createVibeExperienceMemory(memory);
  const record = createVibeExperienceRecord(recordInput);
  if (!record.reusable) {
    return freeze({
      added: false,
      reinforced: false,
      reason: record.verified ? 'verified-failure-cause-or-success-required' : 'verified-evidence-required',
      record,
      memory: current
    });
  }
  const duplicate = current.records.find((item) => item.id === record.id || item.fingerprint === record.fingerprint);
  if (duplicate) {
    const assetBound = assetEvidenceBinding(duplicate.evidence) !== null || assetEvidenceBinding(record.evidence) !== null;
    if (assetBound && (duplicate.fingerprint !== record.fingerprint || assetEvidenceBinding(duplicate.evidence) !== assetEvidenceBinding(record.evidence))) {
      return freeze({ added: false, reinforced: false, reason: 'asset-experience-identity-conflict', record: duplicate, memory: current });
    }
    if (assetBound && record.evidence.every(value => duplicate.evidence.includes(value))
      && record.reusablePatterns.every(value => duplicate.reusablePatterns.includes(value))
      && record.avoidPatterns.every(value => duplicate.avoidPatterns.includes(value))
      && record.qa.every(value => duplicate.qa.includes(value))
      && record.departments.every(value => duplicate.departments.includes(value))
      && !record.capabilityApplications.length && !record.capabilityBenchmarks.length
      && !record.capabilityPortfolio.decisionId && !record.verifiedExternalLearningApplication) {
      return freeze({ added: false, reinforced: false, reason: 'asset-experience-replay-suppressed', record: duplicate, memory: current });
    }
    const reinforced = mergeVerifiedExperience(duplicate, record);
    const nextRecords = current.records.map((item) => item.id === duplicate.id ? reinforced : item);
    return freeze({
      added: true,
      reinforced: !assetBound || reinforced.confirmations > duplicate.confirmations,
      reason: !assetBound || reinforced.confirmations > duplicate.confirmations ? 'experience-reinforced' : 'asset-experience-evidence-enriched',
      record: reinforced,
      memory: createVibeExperienceMemory(nextRecords)
    });
  }
  return freeze({ added: true, reinforced: false, reason: 'experience-added', record, memory: createVibeExperienceMemory([...current.records, record]) });
}

function scoreRecord(record, query) {
  let score = 0;
  const reasons = [];
  const queryGameId = clean(query.gameId).toLowerCase();
  const queryEngine = clean(query.engine).toLowerCase();
  const queryTaskType = clean(query.taskType).toLowerCase();
  if (queryGameId && clean(record.gameId).toLowerCase() === queryGameId) {
    score += 7;
    reasons.push('same-game');
  }
  if (queryEngine && clean(record.engine).toLowerCase() === queryEngine) {
    score += 5;
    reasons.push('same-engine');
  }
  if (queryTaskType && clean(record.taskType).toLowerCase() === queryTaskType) {
    score += 4;
    reasons.push('same-task-type');
  }
  const queryDepartments = new Set(unique(query.departments || []).map((item) => item.toLowerCase()));
  const departmentOverlap = record.departments.filter((item) => queryDepartments.has(item.toLowerCase())).length;
  if (departmentOverlap) {
    score += departmentOverlap * 2;
    reasons.push('department-overlap');
  }
  const queryWords = new Set(words([query.problem, query.goal, query.text].filter(Boolean).join(' ')));
  const recordWords = new Set(words([record.problem, record.goal, record.change, record.failureCause, ...record.reusablePatterns, ...record.avoidPatterns].filter(Boolean).join(' ')));
  let overlap = 0;
  for (const token of queryWords) if (recordWords.has(token)) overlap += 1;
  if (overlap) {
    score += Math.min(10, overlap);
    reasons.push(`keyword-overlap:${overlap}`);
  }
  const confirmations = normalizeConfirmations(record.confirmations);
  if (confirmations > 1) {
    score += Math.min(8, Math.log2(confirmations + 1) * 2);
    reasons.push(`repeated-verification:${confirmations}`);
  }
  if (record.outcome === 'PASS') score += 1;
  else if (record.failureCause) score += 0.5;
  return freeze({ record, score: Number(score.toFixed(4)), reasons: freezeList(reasons) });
}

// A caller with an exact source must never retrieve unrelated asset evidence as proof.
// Omission preserves the existing broad semantic planning search; malformed explicit
// hashes and conflicting/missing source markers fail closed.
function matchesExactAssetSource(record, sourceSha256) {
  if (!/^[0-9a-f]{64}$/.test(sourceSha256)) return false;
  const markers = unique(record.evidence).filter(value => /^asset-source-sha256:/i.test(value));
  return markers.length === 1 && markers[0] === `asset-source-sha256:${sourceSha256}`;
}

export function searchVibeExperience(memory, query = {}, { limit = 5, minimumScore = 1 } = {}) {
  const current = createVibeExperienceMemory(memory);
  const exactAssetSource = Object.prototype.hasOwnProperty.call(query, 'assetSourceSha256');
  const assetSourceSha256 = clean(query.assetSourceSha256).toLowerCase();
  const max = Math.max(1, Math.floor(Number(limit) || 5));
  const minimum = Math.max(0, Number(minimumScore) || 0);
  const matches = current.records
    .filter(record => !exactAssetSource || matchesExactAssetSource(record, assetSourceSha256))
    .map((record) => scoreRecord(record, query))
    .filter((match) => match.score >= minimum)
    .sort((a, b) => b.score - a.score || b.record.confidence - a.record.confidence || String(b.record.lastVerifiedAt || b.record.createdAt || '').localeCompare(String(a.record.lastVerifiedAt || a.record.createdAt || '')) || a.record.id.localeCompare(b.record.id))
    .slice(0, max);
  return freeze({
    version: 2,
    query: freeze({
      gameId: clean(query.gameId) || null,
      engine: clean(query.engine) || null,
      taskType: clean(query.taskType) || null,
      departments: freezeList(query.departments || []),
      problem: clean(query.problem),
      goal: clean(query.goal),
      text: clean(query.text),
      ...(exactAssetSource ? { assetSourceSha256: assetSourceSha256 || null } : {})
    }),
    matches: freeze(matches),
    count: matches.length,
    authority: 'planning-context-only'
  });
}

export function createVibeLearningContext(memory, query = {}, options = {}) {
  const result = searchVibeExperience(memory, query, options);
  return freeze({
    version: 2,
    records: freeze(result.matches.map(({ record, score, reasons }) => freeze({
      id: record.id,
      fingerprint: record.fingerprint,
      gameId: record.gameId,
      engine: record.engine,
      taskType: record.taskType,
      outcome: record.outcome,
      problem: record.problem,
      change: record.change,
      failureCause: record.failureCause,
      reusablePatterns: record.reusablePatterns,
      avoidPatterns: record.avoidPatterns,
      verifiedExternalLearningApplication: record.verifiedExternalLearningApplication,
      evidence: record.evidence,
      confirmations: record.confirmations,
      confidence: record.confidence,
      relevance: score,
      reasons
    }))),
    acceleratedByRepeatedVerification: true,
    mayAutoExecute: false,
    mustReviewBeforeReuse: true,
    mayChangeProtectedGameplayValues: false
  });
}

if (typeof window !== 'undefined') {
  window.JaewoonVibeExperienceMemory = freeze({
    createVibeExperienceRecord,
    createVibeExperienceMemory,
    addVibeExperience,
    searchVibeExperience,
    createVibeLearningContext
  });
}
