// 파일명: tools/award-department-experience.mjs
// 역할: Vibe QA PASS가 확인된 source commit의 변경 경로를 부서에 매핑해 검증 XP를 1회만 누적한다.

import fs from 'node:fs';
import { execFileSync } from 'node:child_process';

const sourceCommit = String(process.argv[2] || '').trim();
const runId = String(process.argv[3] || '').trim();
if (!sourceCommit) throw new Error('source commit required');

const ledgerPath = 'department-experience.json';
const runtimeStatePath = 'assets/department-experience-state.js';
const ledger = JSON.parse(fs.readFileSync(ledgerPath, 'utf8'));
ledger.history = Array.isArray(ledger.history) ? ledger.history : [];
ledger.departments = ledger.departments || {};

if (ledger.history.some((event) => event.sourceCommit === sourceCommit)) {
  console.log(`XP_ALREADY_RECORDED=${sourceCommit}`);
  process.exit(0);
}

// [변경 파일] 일반 커밋·병합 커밋 모두 첫 부모와 실제 소스 변경만 비교한다.
const changed = execFileSync('git', ['diff', '--name-only', `${sourceCommit}^1`, sourceCommit], { encoding: 'utf8' })
  .split(/\r?\n/)
  .map((value) => value.trim())
  .filter(Boolean)
  .filter((path) => path !== ledgerPath && path !== runtimeStatePath);

const matchers = {
  planning: [
    /^COMPANY_FLOW\.md$/,
    /^assets\/vibe-company-development-flow\.js$/,
    /^assets\/game-blueprint\.js$/,
    /^\.github\/agents\/planning\.agent\.md$/,
    /(^|\/)(balance|progression|economy|d20|game-content)(-|_|\/|\.)/i
  ],
  development: [
    /^roblox-games\//,
    /^unity-games\//,
    /^godot-games\//,
    /^assets\/.*\.js$/,
    /^tools\/.*\.(mjs|js|ps1)$/,
    /^\.github\/agents\/development\.agent\.md$/
  ],
  qa: [
    /^qa\//,
    /^\.github\/workflows\/vibe-(qa|regression)\.yml$/,
    /^\.github\/agents\/qa\.agent\.md$/,
    /(^|\/)(balance|progression|economy|d20|game-content)(-|_|\/|\.)/i
  ],
  graphics: [
    /(^|\/)(graphics|visual|ui|animation|animated|asset|art)(-|_|\/|\.)/i,
    // [바이브 3D 제작기] 2026-12-22 오너 "바이브 제작 경험치 축적": 생성기·자산(glb·검수 영수증·매니페스트)도 그래픽 경험.
    /^tools\/vibe_[a-z0-9_]+\.py$/,
    /\.glb(\.license\.json)?$/i,
    /(^|\/)vibe-field-manifest\.json$/,
    /^roblox-games\/[^/]+\/assets\/(animals|town|naval|terrain|cardart|people|cargo|interior)\//,
    /^ASSET_RULES\.md$/,
    /^\.github\/agents\/graphics\.agent\.md$/
  ],
  // [정식 오디오] 수치/밸런스 XP는 신규 지급하지 않고 기존 기록만 보존한다.
  audio: [
    /(^|\/)(audio|sound|sfx|music|bgm|mixer)(-|_|\/|\.)/i,
    // [로블록스 오디오] AudioController.client.luau 같은 기존 PascalCase 책임 파일도 인식한다.
    /(^|\/)(?:Audio|Sound|Sfx|SFX|Music|Bgm|BGM|Mixer)(?:Controller|Manager|Service|System|Handler|Player|Engine|Module)(?=\.|[-_/]|$)/,
    /\.(?:wav|ogg|mp3|flac|aiff?)$/i,
    /^\.github\/agents\/audio\.agent\.md$/
  ],
  homepage: [
    /^index\.html$/,
    /^company\.html$/,
    /^game-catalog\.json$/,
    /^HOMEPAGE_OPERATIONS\.md$/,
    /^\.github\/agents\/homepage\.agent\.md$/
  ],
  release: [
    /^\.build-requests\//,
    /^\.github\/workflows\/unity-cloud-android-test\.yml$/,
    /^\.github\/agents\/release\.agent\.md$/
  ],
  director: [
    /^company-directive\.json$/,
    /^company-status\.json$/,
    /^assets\/vibe-company-orchestration-bridge\.js$/,
    /^\.github\/agents\/director\.agent\.md$/
  ]
};

const departments = Object.entries(matchers)
  .filter(([, patterns]) => changed.some((path) => patterns.some((pattern) => pattern.test(path))))
  .map(([department]) => department);

if (!departments.length) {
  console.log(`XP_NO_DEPARTMENT_MATCH=${sourceCommit}`);
  process.exit(0);
}

const thresholds = [0, 100, 250, 500, 900, 1400, 2100, 3000, 4200, 6000];
const levelForXp = (xp) => {
  let level = 1;
  thresholds.forEach((threshold, index) => {
    if (xp >= threshold) level = index + 1;
  });
  return Math.min(10, level);
};

const XP_PER_VERIFIED_QA_PASS = 40;
// [제작·가공 경험치] 2026-12-22 오너 "경험치도 먹으면서 제작 경험치 가공 경험치 포함":
// QA PASS 된 커밋이 새로 추가한 3D 원본(.glb) 수만큼 그래픽 부서에 추가 경험치. 생성기 제작 10, 가공 개정판(_rN) 5, 커밋당 최대 400.
const added = execFileSync('git', ['diff', '--name-status', '--diff-filter=A', `${sourceCommit}^1`, sourceCommit], { encoding: 'utf8' })
  .split(/\r?\n/).map((l) => l.split('\t').pop()).filter((p) => /^roblox-games\/[^/]+\/assets\/.+\.glb$/.test(p || ''));
const refined = added.filter((p) => /_r[2-9]\.glb$/.test(p)).length;
const produced = added.length - refined;
const productionXp = Math.min(400, produced * 10 + refined * 5);
ledger.production = ledger.production || { produced: 0, refined: 0, xp: 0 };
ledger.production.produced += produced;
ledger.production.refined += refined;
ledger.production.xp += productionXp;
if (productionXp && !departments.includes('graphics')) departments.push('graphics');
for (const department of departments) {
  const current = ledger.departments[department] || { xp: 0, level: 1, verifiedCompletions: 0, learningEvents: 0, lastEvidence: null };
  const xp = Math.max(0, Number(current.xp) || 0) + XP_PER_VERIFIED_QA_PASS + (department === 'graphics' ? productionXp : 0);
  ledger.departments[department] = {
    ...current,
    xp,
    level: levelForXp(xp),
    verifiedCompletions: Math.max(0, Number(current.verifiedCompletions) || 0) + 1,
    learningEvents: Math.max(0, Number(current.learningEvents) || 0) + 1,
    lastEvidence: `Vibe QA run ${runId || 'unknown'} PASS · ${sourceCommit}`
  };
}

ledger.updatedAt = new Date().toISOString().slice(0, 10);
ledger.history.push({
  type: 'verified-qa-pass',
  sourceCommit,
  runId: runId || null,
  xpPerDepartment: XP_PER_VERIFIED_QA_PASS,
  productionAssets: produced,
  refinedAssets: refined,
  productionXp,
  departments,
  changedFilesCount: changed.length,
  evidence: `Vibe QA PASS for ${sourceCommit}`,
  recordedAt: new Date().toISOString()
});
if (ledger.history.length > 300) ledger.history = ledger.history.slice(-300);

function jsValue(value) {
  if (value === null || value === undefined) return 'null';
  if (typeof value === 'number' || typeof value === 'boolean') return String(value);
  return JSON.stringify(String(value));
}

const orderedDepartments = ['planning','development','qa','graphics','audio','balance','homepage','release','director'];
const runtimeLines = orderedDepartments.map((id) => {
  const item = ledger.departments[id] || { xp:0, level:1, verifiedCompletions:0, learningEvents:0, lastEvidence:null };
  return `    ${id}: Object.freeze({ xp: ${Number(item.xp)||0}, level: ${Number(item.level)||1}, verifiedCompletions: ${Number(item.verifiedCompletions)||0}, learningEvents: ${Number(item.learningEvents)||0}, lastEvidence: ${jsValue(item.lastEvidence)} })`;
});
const runtimeState = `// AUTO-GENERATED FROM department-experience.json. Do not hand-edit.\nexport const DEFAULT_DEPARTMENT_EXPERIENCE_STATE = Object.freeze({\n  version: 1,\n  departments: Object.freeze({\n${runtimeLines.join(',\n')}\n  })\n});\n`;

fs.writeFileSync(ledgerPath, `${JSON.stringify(ledger, null, 2)}\n`);
fs.writeFileSync(runtimeStatePath, runtimeState);
console.log(`XP_AWARDED=${departments.join(',')} XP=${XP_PER_VERIFIED_QA_PASS} PRODUCTION_XP=${productionXp} (made ${produced}, refined ${refined}) SOURCE=${sourceCommit}`);
