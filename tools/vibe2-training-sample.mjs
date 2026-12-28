// 파일명: tools/vibe2-training-sample.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const TRAINING_SAMPLE_VERSION = 3;
const MAX_PATCH_BYTES = 120_000;
// [모든 플랫폼] 오너 2026-12-26 "공용에 고도나 어떤 플랫폼이나 모두 적용". 브라우저가 없는 플랫폼은 브라우저 QA 대신
// 그 플랫폼의 실제 실행(runtime PASS)과 독립 QA PASS 를 요구한다(증거 요구를 줄이지 않고 종류만 넓힘).
const NATIVE_PLATFORM_TASK_TYPES = new Set(['godot', 'steam', 'android', 'ios', 'desktop']);
const PLATFORM_TASK_TYPES = new Set(['unity', 'roblox', 'fortnite_uefn', ...NATIVE_PLATFORM_TASK_TYPES]);
const ALLOWED_TASK_TYPES = new Set(['coding', 'bugfix', ...PLATFORM_TASK_TYPES, 'qa', 'planning', 'general']);
const INVALID_TRACE_STATES = new Set(['FAIL', 'STALLED', 'NO_ACTIONABLE_WORK', 'INCOMPLETE_PROGRESS', 'FLAKY', 'STALE', 'SHA_MISMATCH']);
const EXTERNAL_BLACK_BOX_QA_MARKER = 'BLACK_BOX_EVIDENCE_PASS';
const AUTHORIZED_SOURCE_QA_MARKER = 'AUTHORIZED_SOURCE_EVIDENCE_PASS';

const clean = (value) => String(value ?? '').trim();
const clamp01 = (value) => Math.max(0, Math.min(1, Number(value) || 0));
const upper = (value) => clean(value).toUpperCase();
const isPlatformTask = (taskType) => PLATFORM_TASK_TYPES.has(clean(taskType).toLowerCase());

function readJson(file) { return JSON.parse(fs.readFileSync(file, 'utf8')); }

function inferTaskType(evidence) {
  const sourcePath = clean(evidence?.sourcePath).toLowerCase();
  const role = clean(evidence?.role).toLowerCase();
  const goal = clean(evidence?.goal).toLowerCase();
  const summary = clean(evidence?.summary).toLowerCase();
  const diagnostic = evidence?.diagnosticFocus;
  const changedFiles = Array.isArray(evidence?.changedFiles) ? evidence.changedFiles.map((file) => clean(file).toLowerCase()).filter(Boolean) : [];
  const allQaFiles = changedFiles.length > 0 && changedFiles.every((file) => /(^|\/)(qa|tests?|test)(\/|$)|\.(test|spec)\./.test(file));
  if (sourcePath.startsWith('unity-games/')) return 'unity';
  if (sourcePath.startsWith('godot-games/')) return 'godot';
  if (sourcePath.startsWith('roblox-games/')) return 'roblox';
  if (sourcePath.startsWith('fortnite-uefn-games/') || sourcePath.startsWith('uefn-games/')) return 'fortnite_uefn';
  if (/\b(uefn|fortnite|verse)\b/.test(`${goal} ${summary}`)) return 'fortnite_uefn';
  if (allQaFiles || role === 'qa') return 'qa';
  if (diagnostic?.type || diagnostic?.file || diagnostic?.needle) return 'bugfix';
  if (/\[(bugfix|repair|regression)\]|\bbug\b|\bfix\b|\brepair\b|버그|오류|회귀|크래시/.test(goal)) return 'bugfix';
  if (/\[(feature_development|web_first_implementation|implementation)\]|기능|구현|개발|vertical slice|플레이어블/.test(goal)) return 'coding';
  if (role === 'development' || role === 'graphics' || role === 'balance') return 'coding';
  if (/implement|implementation|integrat|code change|기능|구현|개발/.test(summary)) return 'coding';
  if (/^(web-games|godot-games)\//.test(sourcePath) && changedFiles.length > 0) return 'coding';
  if (/기획|설계|planning|artbook/.test(goal) && changedFiles.length === 0) return 'planning';
  return 'general';
}

function inferDifficulty(evidence, taskType) {
  if (taskType === 'unity') return 'unity-build';
  if (taskType === 'roblox') return 'roblox-release';
  if (taskType === 'fortnite_uefn') return 'uefn-release';
  if (taskType === 'qa') return 'regression';
  if (taskType === 'bugfix' || evidence?.diagnosticFocus?.type) return 'bug';
  return 'simple';
}

function buildInput(evidence) {
  return JSON.stringify({
    gameId: clean(evidence.gameId), sourcePath: clean(evidence.sourcePath), role: clean(evidence.role) || 'development',
    diagnostic: evidence.diagnosticFocus ?? null,
    responsibilityFiles: Array.isArray(evidence.responsibilityFiles) ? evidence.responsibilityFiles : [],
    browserFailureFeedbackUsed: evidence.browserFailureFeedbackUsed === true,
    protectedValues: ['save keys', 'progression meaning', 'public stable behavior'],
  }, null, 2);
}

function buildOutput(evidence, patch) {
  return [`요약: ${clean(evidence.summary) || '검증된 최소 수정'}`, clean(evidence.expectedEffect) ? `기대 효과: ${clean(evidence.expectedEffect)}` : '',
    Array.isArray(evidence.changedFiles) && evidence.changedFiles.length ? `변경 파일: ${evidence.changedFiles.join(', ')}` : '', '', '검증된 패치:', patch.trim()]
    .filter((line, index, rows) => line || (index > 0 && rows[index - 1])).join('\n').trim();
}

export function qaRequirementsForTask(taskType, sourceKind = '') {
  const type = clean(taskType).toLowerCase();
  const source = clean(sourceKind).toLowerCase();
  if (source === 'authorized-source') return { independentQa: AUTHORIZED_SOURCE_QA_MARKER, browserQa: 'NOT_APPLICABLE', runtime: 'STATIC_VERIFIED', authorizedSourceEvidenceRequired: true, androidRuntimeRequired: false, robloxRuntimeRequired: false, uefnRuntimeRequired: false };
  if (type === 'unity') return { independentQa: 'PASS', browserQa: 'NOT_APPLICABLE', runtime: 'PASS', androidRuntimeRequired: true, robloxRuntimeRequired: false, uefnRuntimeRequired: false };
  if (type === 'roblox') return { independentQa: 'PASS', browserQa: 'NOT_APPLICABLE', runtime: 'PASS', androidRuntimeRequired: false, robloxRuntimeRequired: true, uefnRuntimeRequired: false };
  if (type === 'fortnite_uefn') return { independentQa: 'PASS', browserQa: 'NOT_APPLICABLE', runtime: 'PASS', androidRuntimeRequired: false, robloxRuntimeRequired: false, uefnRuntimeRequired: true };
  if (NATIVE_PLATFORM_TASK_TYPES.has(type)) return { independentQa: 'PASS', browserQa: 'NOT_APPLICABLE', runtime: 'PASS', androidRuntimeRequired: type === 'android', robloxRuntimeRequired: false, uefnRuntimeRequired: false, platformRuntimeRequired: type };
  if (type === 'qa') return {
    independentQa: `PASS_OR_${EXTERNAL_BLACK_BOX_QA_MARKER}`,
    browserQa: 'PASS_OR_NOT_APPLICABLE_FOR_EXTERNAL_BLACK_BOX',
    runtime: 'PASS',
    androidRuntimeRequired: false,
    robloxRuntimeRequired: false,
    uefnRuntimeRequired: false,
  };
  return { independentQa: 'PASS', browserQa: 'PASS', runtime: 'PASS', androidRuntimeRequired: false, robloxRuntimeRequired: false, uefnRuntimeRequired: false };
}

export function qaEvidencePasses({ taskType, independentQa, browserQa, runtime, sourceKind = '' }) {
  const type = clean(taskType).toLowerCase();
  const source = clean(sourceKind).toLowerCase();
  const independent = upper(independentQa);
  const browser = upper(browserQa);
  const runtimeState = upper(runtime);
  if (source === 'authorized-source') return independent === AUTHORIZED_SOURCE_QA_MARKER && browser === 'NOT_APPLICABLE' && runtimeState === 'STATIC_VERIFIED';
  if (runtimeState !== 'PASS') return false;
  // [외부 블랙박스 실증] 출처와 QA 증거가 함께 일치할 때만 브라우저 예외를 허용한다.
  if (type === 'qa' && source === 'external-black-box' && independent === EXTERNAL_BLACK_BOX_QA_MARKER && browser === 'NOT_APPLICABLE') return true;
  if (independent !== 'PASS') return false;
  if (!isPlatformTask(type) && browser !== 'PASS') return false;
  return true;
}

export function validatePositiveTrace(trace, sourceRevision) {
  if (!trace || typeof trace !== 'object') throw new Error('완결 verificationTrace 필요');
  const state = upper(trace.state);
  if (!state || INVALID_TRACE_STATES.has(state) || state !== 'PASS') throw new Error(`성공 trace 상태가 아님: ${state || 'MISSING'}`);
  const revision = clean(sourceRevision);
  const traceRevision = clean(trace.sourceRevision ?? trace.sha);
  if (!revision || !traceRevision || revision !== traceRevision) throw new Error('verificationTrace SHA mismatch');
  if (!clean(trace.commitSha)) throw new Error('검증 commit SHA 필요');
  if (!Number.isInteger(Number(trace.pullRequest)) || Number(trace.pullRequest) <= 0) throw new Error('검증 PR 번호 필요');
  if (upper(trace.ci) !== 'PASS') throw new Error('CI PASS evidence 필요');
  if (upper(trace.independentQa) !== 'PASS') throw new Error('독립 QA trace PASS 필요');
  if (upper(trace.runtime) !== 'PASS') throw new Error('runtime PASS evidence 필요');
  if (trace.stale === true) throw new Error('stale evidence는 학습 금지');
  if (trace.flaky === true) throw new Error('flaky evidence는 학습 금지');
  return { state: 'PASS', sourceRevision: traceRevision, commitSha: clean(trace.commitSha), pullRequest: Number(trace.pullRequest), ci: 'PASS', independentQa: 'PASS', runtime: 'PASS', stale: false, flaky: false };
}

export function buildVerifiedTrainingSample({ evidence, patch, sourceRevision, independentQa = 'PASS', browserQa = 'PASS', performance = null, taskType = '' }) {
  if (!evidence || typeof evidence !== 'object') throw new Error('candidate evidence 필요');
  const instruction = clean(evidence.goal);
  if (!instruction) throw new Error('candidate goal이 없어 학습 샘플을 만들 수 없음');
  const verifiedPatch = String(patch ?? '').trim();
  if (!verifiedPatch) throw new Error('검증된 patch가 없어 학습 샘플을 만들 수 없음');
  if (Buffer.byteLength(verifiedPatch, 'utf8') > MAX_PATCH_BYTES) throw new Error(`patch가 학습 샘플 한도 ${MAX_PATCH_BYTES} bytes를 초과함`);
  const resolvedTaskType = clean(taskType).toLowerCase() || inferTaskType(evidence);
  if (!ALLOWED_TASK_TYPES.has(resolvedTaskType)) throw new Error(`지원하지 않는 taskType: ${resolvedTaskType}`);
  const revision = clean(sourceRevision);
  if (!revision) throw new Error('검증 sourceRevision 필요');
  const verificationTrace = validatePositiveTrace(evidence.verificationTrace, revision);
  const requirements = qaRequirementsForTask(resolvedTaskType);
  if (!qaEvidencePasses({ taskType: resolvedTaskType, independentQa, browserQa, runtime: verificationTrace.runtime })) {
    if (upper(independentQa) !== 'PASS') throw new Error('독립 QA PASS 필요');
    if (!isPlatformTask(resolvedTaskType) && upper(browserQa) !== 'PASS') throw new Error('브라우저 QA PASS 필요');
    throw new Error('runtime PASS evidence 필요');
  }
  const normalizedBrowserQa = isPlatformTask(resolvedTaskType) ? 'NOT_APPLICABLE' : 'PASS';
  const playerImpactScore = clamp01(Number(performance?.playerImpactScore ?? 0) / 5);
  // 메인: 게임 QA가 실제로 관찰한 재현 결과만 정확한 소스 리비전에 결속한다.
  // 성공 판정·진행도·전투 수치는 여기서 만들어내거나 수정하지 않는다.
  if (evidence.replayEvidence != null && !Array.isArray(evidence.replayEvidence)) throw new Error('replayEvidence must be an array');
  const replayEvidence = (evidence.replayEvidence || []).map(row => {
    const horizons = ['IMMEDIATE','NEXT_STATE_TRANSITION','SAVE_LOAD_CYCLE','LONG_SESSION','NEXT_STAGE'];
    if (!row || !clean(row.scenarioId) || !horizons.includes(clean(row.horizon)) ||
      clean(row.sourceRevision) !== revision || row.actualPlatformRuntime !== true ||
      row.independentQaPass !== true || row.expectedObservationMet !== true ||
      row.gameplaySemanticsPreserved !== true) throw new Error('actual replay evidence must match verified source revision and runtime QA');
    return {
      scenarioId: clean(row.scenarioId), horizon: clean(row.horizon), sourceRevision: revision,
      actualPlatformRuntime: true, independentQaPass: true,
      expectedObservationMet: true, gameplaySemanticsPreserved: true
    };
  });
  // [검증된 자가학습] 승인된 CI 증거에 실제 소스 변경·보안 스캔이 결속될 때만 전략을 보존한다.
  // 누락되거나 불일치하면 기존 학습 샘플은 유지하되 전략 증거는 기록하지 않는다.
  const laboratory=evidence.codeLaboratory;
  const proof=laboratory?.proof;
  const security=evidence.securityScan;
  const platform=clean(evidence.sourcePath).startsWith('web-games/')?'WEB':
    clean(evidence.sourcePath).startsWith('roblox-games/')?'ROBLOX':'';
  const evidenceId=clean(laboratory?.evidenceId),securityEvidenceId=clean(laboratory?.securityEvidenceId);
  const domain=upper(laboratory?.domain),gameId=clean(evidence.gameId);
  // [실행 학습] 원본 실행 증거에 들어 있는 필드만 정규화한다. 정적 검사를 실제 플레이로 승격하지 않는다.
  const completeLaboratory=Boolean(laboratory&&proof&&platform&&/^[a-f0-9]{40}$/i.test(revision)&&
    clean(laboratory.gameId)===gameId&&gameId&&upper(laboratory.platform)===platform&&
    /^[A-Z][A-Z0-9_]{0,79}$/.test(domain)&&
    /^[A-Za-z0-9._:-]{1,160}$/.test(evidenceId)&&/^[A-Za-z0-9._:-]{1,160}$/.test(securityEvidenceId)&&
    securityEvidenceId===clean(security?.evidenceId)&&
    laboratory.outcome==='PASS'&&laboratory.gameSourceChanged===true&&laboratory.actualGamePlaytest===true&&
    laboratory.saveAndBalancePreserved===true&&laboratory.playtestSourceRevision===revision&&
    Number.isSafeInteger(laboratory.playtestRunId)&&laboratory.playtestRunId>0&&
    Number.isInteger(laboratory.heldOutCases)&&laboratory.heldOutCases>=2&&laboratory.regressionCount===0&&
    ['independentQa','regression','runtime','security'].every(key=>laboratory[key]==='PASS'&&proof[key]==='PASS')&&
    proof.evidenceId===evidenceId&&proof.sourceRevision===revision&&proof.securityEvidenceId===securityEvidenceId&&
    proof.playtestRunId===laboratory.playtestRunId&&proof.actualPlatformRuntime===true&&
    proof.actualGamePlaytest===true&&proof.gameSourceChanged===true&&
    proof.stale!==true&&proof.flaky!==true&&laboratory.stale!==true&&laboratory.flaky!==true&&
    evidence.replayEvidence?.some(row=>row.sourceRevision===revision&&row.actualPlatformRuntime===true&&
      row.independentQaPass===true&&row.expectedObservationMet===true&&row.gameplaySemanticsPreserved===true));
  const strategyProof=laboratory&&
    ['lean','balanced','deep'].includes(clean(laboratory.strategy))&&
    laboratory.sourceChanged===true&&laboratory.modelUsed===false&&
    clean(laboratory.sourceRevision)===revision&&
    clean(evidence?.securityScan?.sourceRevision)===revision&&
    upper(evidence?.securityScan?.conclusion)==='PASS'&&
    Array.isArray(evidence.changedFiles)&&evidence.changedFiles.length>0&&
    clean(evidence?.sourcePath)&&
    evidence.changedFiles.some(file=>clean(file).startsWith(clean(evidence.sourcePath).replace(/\/+$/,'')+'/'))
    ?{strategy:clean(laboratory.strategy),sourceChanged:true,modelUsed:false,
      ...(completeLaboratory?{evidenceId,securityEvidenceId,platform,gameId,domain,sourceRevision:revision,
        outcome:laboratory.outcome,gameSourceChanged:laboratory.gameSourceChanged,
        actualGamePlaytest:laboratory.actualGamePlaytest,saveAndBalancePreserved:laboratory.saveAndBalancePreserved,
        playtestSourceRevision:laboratory.playtestSourceRevision,playtestRunId:laboratory.playtestRunId,
        heldOutCases:laboratory.heldOutCases,regressionCount:laboratory.regressionCount,
        independentQa:proof.independentQa,regression:proof.regression,runtime:proof.runtime,security:proof.security,
        proof:{evidenceId,sourceRevision:revision,securityEvidenceId,playtestRunId:proof.playtestRunId,
          independentQa:proof.independentQa,regression:proof.regression,runtime:proof.runtime,security:proof.security,
          actualPlatformRuntime:proof.actualPlatformRuntime,actualGamePlaytest:proof.actualGamePlaytest,
          gameSourceChanged:proof.gameSourceChanged}}:{})}:null;
  return {
    version: TRAINING_SAMPLE_VERSION, instruction, input: buildInput(evidence), output: buildOutput(evidence, verifiedPatch),
    taskType: resolvedTaskType, difficulty: inferDifficulty(evidence, resolvedTaskType), lifecycle: 'active', sourceKind: 'vibe2',
    project: clean(evidence.gameId) || 'shared', gameId: clean(evidence.gameId) || null, candidateId: clean(evidence.candidateId) || null,
    sourceCommit: revision, sourceRevision: revision, independentQa: 'PASS', browserQa: normalizedBrowserQa,
    quality: { codeQuality: 1, noRegression: true, playImprovement: playerImpactScore, ruleCompliance: 1 },
    provenance: { sourceKind: 'vibe2', sourceRevision: revision, gameId: clean(evidence.gameId) || null, candidateId: clean(evidence.candidateId) || null, verificationTrace },
    verification: { independentQa: 'PASS', browserQa: normalizedBrowserQa, runtime: 'PASS', androidRuntimeRequired: requirements.androidRuntimeRequired, robloxRuntimeRequired: requirements.robloxRuntimeRequired, uefnRuntimeRequired: requirements.uefnRuntimeRequired, fullRegression: 'PASS', saveKeyValidation: clean(evidence.saveKeyValidation) || null,
      syntaxChecks: Array.isArray(evidence.syntaxChecks) ? evidence.syntaxChecks : [], proposedTests: Array.isArray(evidence.proposedTests) ? evidence.proposedTests : [], trace: verificationTrace,
      ...(replayEvidence.length ? { replayEvidence } : {}),
      ...(strategyProof?{security:'PASS',codeLaboratory:strategyProof}:{}) },
  };
}

function parseArgs(argv) { const args = {}; for (let i = 0; i < argv.length; i += 1) { const arg = argv[i]; if (!arg.startsWith('--')) continue; const [key, inline] = arg.slice(2).split('=', 2); args[key] = inline ?? argv[++i]; } return args; }
function main() {
  const args = parseArgs(process.argv.slice(2));
  if (!args.evidence || !args.patch || !args.output) throw new Error('--evidence, --patch, --output 필요');
  const evidence = readJson(args.evidence); const patch = fs.readFileSync(args.patch, 'utf8');
  const performance = args.performance && fs.existsSync(args.performance) ? readJson(args.performance) : null;
  const sample = buildVerifiedTrainingSample({ evidence, patch, performance, sourceRevision: args['source-revision'], independentQa: args['independent-qa'] || 'PASS', browserQa: args['browser-qa'] || 'PASS', taskType: args['task-type'] || '' });
  fs.mkdirSync(path.dirname(args.output), { recursive: true }); fs.writeFileSync(args.output, `${JSON.stringify(sample, null, 2)}\n`);
  console.log(JSON.stringify({ output: args.output, taskType: sample.taskType, project: sample.project, bytes: Buffer.byteLength(sample.output) }));
}
const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) { try { main(); } catch (error) { console.error(error.message); process.exitCode = 1; } }
export { TRAINING_SAMPLE_VERSION, MAX_PATCH_BYTES, EXTERNAL_BLACK_BOX_QA_MARKER, AUTHORIZED_SOURCE_QA_MARKER, PLATFORM_TASK_TYPES, NATIVE_PLATFORM_TASK_TYPES };
