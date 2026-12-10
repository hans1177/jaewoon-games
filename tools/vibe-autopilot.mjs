#!/usr/bin/env node
// 파일명: tools/vibe-autopilot.mjs
// 바이브 자동 판단기: Studio 점검 결과(신호)를 읽고 "지금 무엇을 점검·조치할지" 스스로 고른다.
// 외부 AI 없이 규칙 + 점수 + 지난 결과 학습(원장)으로 정한다. 고른 일은 기존 워크플로(Studio 캡처, 에셋 재등록)로 실행한다.
// 코드 수정이 필요한 발견은 "작업 지시서(orders)"로 남겨 사람이나 Claude 세션이 이어받는다(여기서 코드를 마구 고치지 않는다).
import fs from 'fs';
import path from 'path';
import { createHash } from 'node:crypto';
import { spawnSync } from 'child_process';

const DAY = 24 * 60;
export const MIN_GAP_MIN = 5;

// 게임별 점검 목록. studio 는 devloop-studio.yml 로, workflow 는 해당 워크플로 dispatch 로 실행한다.
const F = 'roblox-games/fantasy-survival/tools/devloop/studio-scripts/';
const M = 'roblox-games/mare-essentia/tools/devloop/studio-scripts/';
export const GAMES = {
  'fantasy-survival': {
    framesBranch: 'fantasy-survival-studio-frames',
    scripts: {
      health: F + 'fantasy-autopilot-health.json',
      ui: F + 'fantasy-qa-click.json',
      combat: F + 'fantasy-mob-motion-check.json',
      mobrig: F + 'fantasy-mob-rigs.json',
      mobgallery: F + 'fantasy-mob-gallery.json',
      wolf: F + 'fantasy-wolf-motion.json',
      region: F + 'fantasy-region-survey.json',
      sky: F + 'fantasy-verify-sky.json',
      light: F + 'fantasy-light-diag.json',
      visual: F + 'fantasy-visual-check.json',
      ladder: F + 'fantasy-verify-ladder.json'
    }
  },
  'mare-essentia': {
    framesBranch: 'mare-essentia-studio-frames',
    scripts: {
      health: M + 'mare-autopilot-health.json',
      ui: M + 'mare-qa-click.json',
      ui2: M + 'mare-ui.json',
      combat: M + 'mare-battle.json',
      trade: M + 'mare-trade.json',
      voyage: M + 'mare-voyage.json',
      field: M + 'mare-field.json',
      europe: M + 'mare-europe.json',
      ports: M + 'mare-startports.json',
      portcompare: M + 'mare-portcompare.json',
      town: M + 'mare-town.json',
      cards: M + 'mare-cards.json',
      facilities: M + 'mare-facilities.json',
      holes: M + 'mare-holes.json',
      poselab: M + 'mare-poselab.json',
      assetsizes: M + 'asset-sizes.json',
      regions: M + 'mare-regions.json',
      ships: M + 'mare-ships.json',
      weapons: M + 'mare-weapons.json'
    }
  }
};

// 점검 종류: base=기본 가치, cooldown=다시 하기 전 최소 분, area=사람이 읽는 이름, area 가 같은 종류끼리 같은 영역으로 센다
export const KINDS = {
  health: { base: 5, cooldown: 90, area: '종합 점검(오류·자산·UI·몹·조명)', group: 'health' },
  ui: { base: 3, cooldown: 6 * 60, area: '퀘스트·메뉴 UI 점검', group: 'ui' },
  ui2: { base: 2.5, cooldown: 8 * 60, area: '화면 UI 구성 점검', group: 'ui' },
  combat: { base: 3, cooldown: 8 * 60, area: '전투·몹 동작 점검', group: 'combat' },
  mobrig: { base: 2.5, cooldown: 10 * 60, area: '몹 뼈대·관절 점검', group: 'combat' },
  mobgallery: { base: 2, cooldown: 12 * 60, area: '몹 모습 갤러리 점검', group: 'combat' },
  wolf: { base: 2, cooldown: 12 * 60, area: '늑대 동작 점검', group: 'combat' },
  trade: { base: 3, cooldown: 8 * 60, area: '교역 화면 점검', group: 'economy' },
  voyage: { base: 3, cooldown: 8 * 60, area: '항해 점검', group: 'voyage' },
  field: { base: 2.5, cooldown: 10 * 60, area: '필드 점검', group: 'world' },
  europe: { base: 2, cooldown: 12 * 60, area: '유럽 항구 점검', group: 'world' },
  ports: { base: 2, cooldown: 12 * 60, area: '시작 항구 점검', group: 'world' },
  portcompare: { base: 2, cooldown: 12 * 60, area: '항구 비교 점검', group: 'world' },
  cards: { base: 4, cooldown: 3 * 60, area: '카드 화면(덱·연습전·지상전 손패) 점검', group: 'cards' },
  facilities: { base: 4, cooldown: 4 * 60, area: '시설 창 6개 열어 글자 잘림·겹침 점검', group: 'ui' },
  holes: { base: 6, cooldown: 6 * 60, area: '마을 바닥 구멍 위치 탐지', group: 'background' },
  poselab: { base: 6, cooldown: 6 * 60, area: 'NPC 관절 방향 측정', group: 'combat' },
  town: { base: 2.5, cooldown: 10 * 60, area: '마을 배경 점검', group: 'background' },
  region: { base: 2.5, cooldown: 10 * 60, area: '지역별 배경 점검', group: 'background' },
  sky: { base: 2, cooldown: 12 * 60, area: '하늘·대기 점검', group: 'background' },
  light: { base: 2, cooldown: 12 * 60, area: '조명 진단', group: 'background' },
  visual: { base: 2, cooldown: 12 * 60, area: '화면 연출 점검', group: 'background' },
  ladder: { base: 2, cooldown: 12 * 60, area: '비주얼 단계 점검', group: 'background' },
  assetsizes: { base: 2, cooldown: 12 * 60, area: '에셋 크기 점검', group: 'assets' },
  regions: { base: 4, cooldown: 4 * 60, area: '7대륙 지역·항구 실제 플레이 점검', group: 'regions' },
  ships: { base: 5, cooldown: 4 * 60, area: '대륙별 36척 실물 선박 점검', group: 'ships' },
  weapons: { base: 4, cooldown: 4 * 60, area: '무기별 전투·모션 점검', group: 'weapons' }
};

// ---- Studio 단계 단언 실패 → 실제 책임 함수 ---------------------------------------------------
// 예: "step230:...AssistantCommand:57: MOTION_FOOTPLANT_STATIC:0.0591"
// 검사 스크립트의 해당 단계 코드에서 단언 직전에 호출한 게임 모듈 함수(Pose.makeR15Action 등)를 찾아
// 실제 src 파일과 함수 줄을 묶는다. 게임 코드 오류인지 검사 측정 오류인지는 단언 코드와 함께 넘겨 판단하게 한다.
const STEP_CATEGORY = [
  [/^(MOTION|R15|ANIM|GAIT|POSE)_/, 'animation', 'error'],
  [/^NPC_/, 'npc', 'error'],
  [/^(UI|CLICK|BUTTON|MENU|HUD|QA_NAV|FIELD_ENTRY)_/, 'ui', 'ui'],
  [/^(ASSET|MEDIA|IMAGE|SOUND|MODEL)_/, 'asset', 'asset_link'],
  [/^(STUDIO|MCP|ROBLOX_STUDIO)_/, 'runtime', 'infra']
];
export function studioStepFailure(errorText, root = process.cwd(), script = M + 'mare-qa-click.json', sourceVerified = false) {
  const m = String(errorText || '').match(/^step(\d+):.*AssistantCommand:\d+:\s*([A-Z][A-Z0-9_]{3,80})(?::([^\s]{0,60}))?/);
  if (!m) return null;
  const step = Number(m[1]), marker = m[2];
  const [, category, kind] = STEP_CATEGORY.find(([re]) => re.test(marker)) || [null, 'game', 'error'];
  const out = { step, marker, value: m[3] || '', category, kind, script, qaAssert: '', sourceFile: '', sourceLine: 0, sourceFunction: '' };
  let code = '';
  try { code = String(JSON.parse(fs.readFileSync(path.join(root, script), 'utf8'))[step]?.code || ''); } catch { return out; }
  const lines = code.split('\n');
  const at = lines.findIndex(l => l.includes('"' + marker) || l.includes("'" + marker));
  if (at < 0) return out;
  out.qaAssert = lines[at].trim().slice(0, 300);
  // require(...WaitForChild("Pose")) 로 받은 지역 변수 → 모듈 이름
  const modules = {};
  for (const r of code.matchAll(/local\s+([A-Za-z_]\w*)\s*=\s*require\([^\n]*WaitForChild\(["']([A-Za-z_]\w*)["']\)\s*\)/g)) modules[r[1]] = r[2];
  let call = null;
  for (let i = at; i >= 0 && !call; i--) {
    const calls = [...lines[i].matchAll(/\b([A-Za-z_]\w*)\.([A-Za-z_]\w*)\s*\(/g)].filter(c => modules[c[1]]);
    if (calls.length) call = calls[calls.length - 1];
  }
  if (!call && sourceVerified && kind === 'ui') {
    // 실제 UI 단언의 인스턴스명·속성·버튼 문구가 같은 책임 파일에서 생성되는 경우만 연결한다.
    // 흔한 GUI 이름 하나나 가장 가까운 문자열만으로 수리 파일을 추정하지 않는다.
    const section = lines.slice(0, at + 1).join('\n');
    const attrs = [...new Set([...section.matchAll(/:GetAttribute\(\s*["']([A-Za-z_]\w*)["']\s*\)/g)].map(m=>m[1]))];
    const names = [...new Set([...section.matchAll(/:(?:FindFirstChild|WaitForChild)\(\s*["']([A-Za-z_]\w*)["']/g)].map(m=>m[1]))];
    const labels = [...new Set([...section.matchAll(/\.Text\s*==\s*["']([^"'\r\n]+)["']/g)].map(m=>m[1]))];
    const candidates = [];
    const scope = path.join(root, 'roblox-games', script.split('/')[1], 'src');
    const escape = value=>value.replace(/[.*+?^$\x7b\x7d()|[\]\\]/g, ch => '\\' + ch);
    const visit = dir => {
      for (const e of fs.readdirSync(dir, {withFileTypes:true})) {
        const f = path.join(dir,e.name);
        if (e.isDirectory()) { visit(f); continue; }
        if (!e.isFile() || !e.name.endsWith('.luau')) continue;
        const src = fs.readFileSync(f,'utf8').split('\n');
        const hits = [];
        for (const attr of attrs) {
          const re = new RegExp(':SetAttribute\\(\\s*["\\x27]'+escape(attr)+'["\\x27]');
          const n = src.findIndex(l=>re.test(l) && !l.trimStart().startsWith('--'));
          if (n >= 0) hits.push({key:'attr:'+attr,line:n+1});
        }
        for (const name of names) {
          const re = new RegExp('\\.Name\\s*=\\s*["\\x27]'+escape(name)+'["\\x27]');
          const prefix = name.match(/^([A-Za-z][A-Za-z0-9]*_)[a-z][a-z0-9_]*$/)?.[1];
          const dynamic = prefix && new RegExp('\\.Name\\s*=\\s*["\\x27]'+escape(prefix)+'["\\x27]\\s*\\.\\.');
          const n = src.findIndex(l=>(re.test(l) || (dynamic && dynamic.test(l))) && !l.trimStart().startsWith('--'));
          if (n >= 0) hits.push({key:'name:'+(dynamic?prefix:name),line:n+1});
        }
        for (const label of labels) {
          const re = new RegExp('\\b(?:text|Text)\\s*=.*["\\x27]'+escape(label)+'["\\x27]');
          const n = src.findIndex(l=>re.test(l) && !l.trimStart().startsWith('--'));
          if (n >= 0) hits.push({key:'label:'+label,line:n+1});
        }
        const unique = [...new Map(hits.map(h=>[h.key,h])).values()];
        if (unique.length >= 2 && unique.some(h=>h.key.startsWith('attr:')) &&
            unique.some(h=>!h.key.startsWith('attr:'))) {
          const nearest = unique.find(h=>h.key.startsWith('label:')) || unique.find(h=>h.key.startsWith('name:') && h.key.endsWith('_')) || unique.find(h=>h.key.startsWith('name:'));
          candidates.push({file:f,line:nearest.line,anchors:unique.map(h=>h.key)});
        }
      }
    };
    try { visit(scope); } catch { return out; }
    if (candidates.length === 1) {
      const hit = candidates[0];
      out.sourceFile = path.relative(root,hit.file).replace(/\\/g,'/');
      out.sourceLine = hit.line;
      out.sourceFunction = 'UI creation';
      out.sourceAnchors = hit.anchors;
    }
    return out;
  }
  if (!call) return out;
  const mod = modules[call[1]], fn = call[2];
  const game = script.split('/')[1];
  const find = dir => {
    let hit = '';
    try {
      for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
        if (hit) break;
        const f = path.join(dir, e.name);
        if (e.isDirectory()) hit = find(f);
        else if (e.name === mod + '.luau') hit = f;
      }
    } catch {}
    return hit;
  };
  const file = find(path.join(root, 'roblox-games', game, 'src'));
  if (!file) return out;
  const src = fs.readFileSync(file, 'utf8').split('\n');
  const line = src.findIndex(l => new RegExp('^\\s*function\\s+' + mod + '[.:]' + fn + '\\s*\\(').test(l));
  out.sourceFile = path.relative(root, file).replace(/\\/g, '/');
  out.sourceLine = line >= 0 ? line + 1 : 1;
  out.sourceFunction = mod + '.' + fn;
  return out;
}

// ---- 신호 읽기: Studio report.json 의 HEALTH_* 줄을 구조로 바꾼다 -----------------------------
export function parseReport(report, root = process.cwd()) {
  const s = { ok: false, err: 0, errFirst: '', assetFail: 0, assetTotal: 0, failedIds: [], mobs: null, mobHp: null, parts: null, cardIssues: [], cardErr: 0, ui: {}, light: null, aborted: false, captured: 0, studioErrors: [] };
  if (!report || typeof report !== 'object') return s;
  s.aborted = !!report.summary?.abortedEarly;
  s.captured = Number(report.summary?.capturedFrames || 0);
  s.studioErrors = (report.errors || []).map(e => String(e).slice(0, 200)).slice(0, 5);
  // [단계 단언] 잘리기 전 원문으로 실패 단계·마커·책임 함수를 찾는다.
  const evidence = report.autopilotEvidence;
  const script = String(evidence?.scriptPath || '');
  const validScript = Object.values(GAMES).some(game => Object.values(game.scripts).includes(script)) ||
    /^roblox-games\/mare-essentia\/tools\/devloop\/studio-scripts\/mare-[a-z0-9-]+\.json$/.test(script);
  let exactScript = false;
  if (evidence && evidence.sourceTreeMatch !== false && validScript && /^[a-f0-9]{64}$/.test(String(evidence.scriptSha256 || ''))) {
    try {
      const raw = fs.readFileSync(path.join(root, script));
      exactScript = createHash('sha256').update(raw).digest('hex') === evidence.scriptSha256;
    } catch {}
  }
  // 원본 검사 해시가 같을 때만 책임 파일을 찾는다. 첫 실패가 다른 실패를 가리지 않는다.
  const seenFailures = new Set();
  s.stepFailures = [];
  s.exactScript = exactScript;
  for (const error of (Array.isArray(report.errors) ? report.errors : [])) {
    const sf = evidence ? (exactScript ? studioStepFailure(error, root, script, evidence.sourceTreeMatch === true) : null) : studioStepFailure(error, root);
    if (!sf) continue;
    const key = sf.step + ':' + sf.marker + ':' + sf.sourceFile;
    if (seenFailures.has(key)) continue;
    seenFailures.add(key);
    if (exactScript && /^[1-9]\d{4,14}$/.test(String(evidence.runId || '')))
      sf.retestScript = {path:script,sha256:evidence.scriptSha256,runId:String(evidence.runId)};
    s.stepFailures.push(sf);
  }
  s.stepFailure = s.stepFailures[0] || null;
  // [지시서 증거] 동일 회차·스크립트가 검증된 검사 결과만 작업에 연결한다.
  // 문서 불일치/미실행은 구현 실패로 추정하지 않는다.
  s.directiveChecks = [];
  const coverage = evidence?.directiveCoverage;
  if (exactScript && coverage?.exactScript === true && coverage.sourceRevision === report.sourceRevision &&
      /^[a-f0-9]{40}$/.test(String(report.sourceRevision || '')) &&
      /^[1-9]\d{4,14}$/.test(String(evidence.runId || '')) &&
      /^roblox-games\/mare-essentia\/tools\/devloop\/studio-scripts\/mare-[a-z0-9-]+\.json$/.test(script)) {
    const seen = new Set();
    for (const row of (Array.isArray(coverage.requirements) ? coverage.requirements : []).slice(0,200)) {
      const document = String(row?.document || ''), marker = String(row?.marker || '');
      if (!/^roblox-games\/mare-essentia\/docs\/[A-Za-z0-9_./-]+\.md$/.test(document) ||
          document.includes('..') || !/^[A-Z][A-Z0-9_]{3,100}$/.test(marker) ||
          !['CHECK_OBSERVED','CHECK_FAILED','CHECK_NOT_RUN','CHECK_MISSING','EVIDENCE_MISSING','DOCUMENT_CHANGED_REVIEW_REQUIRED','DOCUMENT_UNVERIFIED'].includes(row.status)) continue;
      const key = document + ':' + marker;
      if (seen.has(key)) continue;
      seen.add(key);
      const steps = (Array.isArray(row.steps) ? row.steps : []).filter(x=>Number.isInteger(x?.step)&&x.step>=0);
      const failedSteps = steps.filter(x=>x.status==='FAIL').map(x=>x.step);
      const matched = s.stepFailures.filter(sf=>failedSteps.includes(sf.step)&&sf.sourceFile&&['error','ui'].includes(sf.kind));
      const requirement = String(row.requirement || '').slice(0,180);
      const item = {document,marker,requirement,status:row.status,steps:steps.map(x=>x.step),
        matchedMarkers:matched.map(sf=>sf.marker),retestScript:{path:script,sha256:evidence.scriptSha256,runId:String(evidence.runId)}};
      s.directiveChecks.push(item);
      if (row.status==='CHECK_FAILED') for(const sf of matched) {
        sf.directiveRequirements ||= [];
        sf.directiveRequirements.push({document,marker,requirement});
      }
    }
  }

  // [실물 Studio] HEALTH_* 로그가 없는 241단계 점검도 콘솔 오류를 작업으로 인식한다.
  const capturedConsole = Array.isArray(report.consoleCapture?.errors)
    ? report.consoleCapture.errors.filter(e => e?.type === 'studio-console-error' && String(e.signature || '').trim())
    : [];
  if (capturedConsole.length && s.captured > 0 && report.consoleCapture?.captured === true) {
    s.ok = true;
    s.err = capturedConsole.length;
    s.errFirst = String(capturedConsole[0].signature).slice(0, 200);
  }
  const text = (report.log || []).map(r => (typeof r.out === 'string' ? r.out : '')).join('\n');
  // 마지막 값(두 번 측정했으면 나중 값)을 쓴다
  const last = re => { let m, v = null; const g = new RegExp(re, 'g'); while ((m = g.exec(text))) v = m; return v; };
  let m = last('HEALTH_ERR n=(\\d+) first=([^\\n]*)');
  if (m) {
    s.ok = true;
    // [중복 제외] 같은 콘솔 실패를 HEALTH_ERR와 공식 콘솔에서 두 번 세지 않는다.
    if (+m[1] > s.err) { s.err = +m[1]; s.errFirst = m[2].trim(); }
  }
  for (const mm of text.matchAll(/CHK (\w+) view=(\S+) texts=\d+ issues=(\d+)([^\n]*)/g)) {
    s.ok = true;
    if (+mm[3] > 0) s.cardIssues.push(`${mm[1]}(${mm[2]}): ${mm[4].replace(/^\s*;\s*/, '').slice(0, 160)}`);
  }
  for (const mm of text.matchAll(/ERR (Client|Server) count=(\d+)/g)) s.cardErr += +mm[2];
  m = last('HEALTH_ASSET fail=(\\d+) total=(\\d+) ids=([^\\n]*)');
  if (m) { s.ok = true; s.assetFail = +m[1]; s.assetTotal = +m[2]; s.failedIds = m[3].split(',').map(x => x.replace(/\D/g, '')).filter(Boolean); }
  m = last('HEALTH_WORLD mobs=(\\d+) mobhp=(\\d+) parts=(\\d+)');
  if (m) { s.mobs = +m[1]; s.mobHp = +m[2]; s.parts = +m[3]; }
  m = last('HEALTH_UI ([^\\n]*)');
  if (m) for (const kv of m[1].trim().split(/\s+/)) { const [k, v] = kv.split('='); if (k) s.ui[k] = +v || 0; }
  m = last('HEALTH_LIGHT clock=([\\d.]+) bright=([\\d.]+) atmos=(true|false) sky=(true|false)');
  if (m) s.light = { clock: +m[1], bright: +m[2], atmos: m[3] === 'true', sky: m[4] === 'true' };
  return s;
}

// ---- 발견(작업 지시서): 신호에서 "무엇이 잘못됐거나 약한지"를 뽑는다 ------------------------------
const FALLBACK_GROUP = { background: ['background'], combat: ['combat'], ui: ['ui'] };
export function findingsFrom(game, s) {
  const f = [];
  // [단계 단언 중단] 단언 실패로 멈춘 회차는 Studio 연결 불가가 아니라 책임 함수 작업이다.
  const failures = s.stepFailures || (s.stepFailure ? [s.stepFailure] : []);
  const repairable = failures.filter(sf => sf.sourceFile && (sf.kind === 'error' || sf.kind === 'ui'));
  if (!failures.length && (s.aborted || (!s.ok && s.captured === 0 && s.studioErrors.length)))
    f.push({ id: 'studio-unreachable', kind: 'infra', task: 'health', text: 'Studio 점검이 중간에 멈춤: ' + (s.studioErrors[0] || '원인 불명') });
  if (s.err > 0) f.push({ id: 'console-errors', kind: 'error', task: 'health', text: '콘솔 오류 '+s.err+'건. 첫 오류: '+s.errFirst });
  for (const sf of repairable) {
    const exactId = sf.retestScript ? '-' + createHash('sha256').update(sf.retestScript.path).digest('hex').slice(0,12) + '-' + sf.step : '';
    f.push({ id: 'studio-step-' + sf.marker.toLowerCase().replace(/_/g, '-') + exactId, kind: sf.kind, task: 'health',
      qaStep: sf.step, qaMarker: sf.marker,
      sourceFile: sf.sourceFile, sourceLine: sf.sourceLine, category: sf.category, retestScript:sf.retestScript || null,
      directiveRequirements:sf.directiveRequirements || [],
      text: 'Studio 검사 '+sf.step+'단계 실패 '+sf.marker+(sf.value?':'+sf.value:'')+' ('+sf.category+'). '+
        '검사 단언: '+sf.qaAssert+'. 단언 직전 호출한 게임 함수: '+sf.sourceFunction+' ('+sf.sourceFile+':'+sf.sourceLine+'). '+
        (sf.directiveRequirements || []).map(row=>'정본 지시서: '+row.document+' / '+row.requirement+'. ').join('') +
        (sf.sourceAnchors?.length ? '실제 UI 생성 근거: '+sf.sourceAnchors.join(', ')+'. ' : '') +
        '게임 함수의 실제 동작이 틀린 경우에만 고친다. 검사 측정 시점·위상 문제로 보이면 수정하지 않는다(cannot fix).' });
  }
  // 책임 코드 미확인, 자산, 실행 오류는 코드 자동수리 대상이 아니다.
  for (const sf of failures.filter(sf => !repairable.includes(sf))) {
    f.push({id:'studio-unbound-'+sf.marker.toLowerCase().replace(/_/g,'-'),kind:sf.kind==='asset_link'?'asset_link':'infra',task:'health',
      text:'Studio 검사 '+sf.step+'단계 '+sf.marker+' 실패. 책임 코드 또는 자산 연결 확인 필요.'});
  }
  if (!failures.length && !s.ok && !s.aborted && s.studioErrors.length && s.captured > 0)
    f.push({ id: 'studio-qa-incomplete', kind: 'infra', task: 'health',
      text: 'Studio 원본 보고서에 정상 판정 없음: ' + s.studioErrors[0] });
  // [미검증 지시서] 기존 원장에 증거 누락을 남긴다. 책임 코드가 없는 항목은 두뇌의 코드 수리 대상으로 보내지 않는다.
  for(const row of s.directiveChecks || []){
    if(row.status==='CHECK_OBSERVED'||(row.status==='CHECK_FAILED'&&row.matchedMarkers.length))continue;
    const id='directive-gap-'+row.marker.toLowerCase().replace(/_/g,'-');
    f.push({id,kind:'infra',task:'health',directiveMarker:row.marker,directiveDocument:row.document,
      retestScript:row.retestScript,text:'지시서 '+row.document+' / '+row.requirement+' : '+row.status+' (검사 증거 보강 필요)'});
  }
  if (s.cardErr > 0) f.push({ id: 'card-console-errors', kind: 'error', task: 'cards', text: `카드 화면 점검 중 콘솔 오류 ${s.cardErr}건` });
  if (s.cardIssues.length) f.push({ id: 'card-ui-issues', kind: 'ui', task: 'cards', text: '카드 화면 글자 잘림/겹침: ' + s.cardIssues.slice(0, 3).join(' | ') });
  if (s.assetFail > 0) f.push({ id: 'asset-fail', kind: 'asset_link', task: 'health', text: `화면 이미지 ${s.assetFail}/${s.assetTotal} 불러오기 실패. ID: ${s.failedIds.slice(0, 8).join(',')}`, ids: s.failedIds });
  if (s.ok && s.mobs === 0) f.push({ id: 'no-mobs', kind: 'combat', task: 'combat', text: '월드에 몹이 하나도 없음(전투 점검 필요)' });
  const ui = Object.entries(s.ui).filter(([, v]) => v === 0).map(([k]) => k);
  if (s.ok && ui.length && Object.keys(s.ui).length) f.push({ id: 'ui-missing', kind: 'ui', task: 'ui', text: '화면에 없는 UI 글자: ' + ui.join(', ') });
  if (s.light && (!s.light.atmos || !s.light.sky)) f.push({ id: 'sky-missing', kind: 'background', task: 'background', text: `배경 연출 약함: 대기 ${s.light.atmos ? '있음' : '없음'}, 하늘 ${s.light.sky ? '있음' : '없음'}` });
  if (s.parts !== null && s.parts < 300) f.push({ id: 'sparse-world', kind: 'background', task: 'background', text: `월드 부품이 적음(${s.parts})` });
  return f.map(x => ({ ...x, game, fingerprint: game + ':' + x.id }));
}

// ---- 점수와 선택 -------------------------------------------------------------------------------
export function emptyLedger() { return { v: 1, tasks: {}, lastReport: {}, orders: {} }; }

// [수동 호출] 기존 소유자 전용 댓글창의 최신 미처리 요청 한 건만 선택한다.
// 이전 미검증 호출은 재생하지 않고 새 댓글만 처리한다. 최대 1시간 유효, 수정 댓글은 거부한다.
const MANUAL_COMMENT_BASELINE = 7352315546;
export function selectManualRequest(comments, ledger, now = Date.now()) {
  if (!Array.isArray(comments) || !ledger || typeof ledger.tasks !== 'object') return null;
  const last = ledger.manualRequestId ?? MANUAL_COMMENT_BASELINE;
  if (!Number.isSafeInteger(last) || last < MANUAL_COMMENT_BASELINE) return null;
  let selected = null;
  for (const c of comments) {
    if (!Number.isSafeInteger(c?.id) || c.id <= last ||
        c.user?.login !== 'hans1177' || c.user?.id !== 229349415 ||
        c.user?.type !== 'User' || c.author_association !== 'OWNER' ||
        c.issue_url !== 'https://api.github.com/repos/hans1177/jaewoon-games/issues/16816' ||
        !c.created_at || c.created_at !== c.updated_at) continue;
    const created = Date.parse(c.created_at);
    if (!Number.isFinite(created) || created > now || now-created > 3600000) continue;
    const match = /^\/studio-run(?: ([a-z][a-z0-9]*))?$/.exec(c.body || '');
    const kind = match?.[1] || 'health';
    if (!match || match[0] !== c.body || !Object.hasOwn(GAMES['mare-essentia'].scripts, kind)) continue;
    if (!selected || c.id > selected.id) selected = {id:c.id,kind};
  }
  return selected;
}

const taskKey = (game, kind) => game + ':' + kind;

export function payoff(rec) {
  // 발견이 있었던 비율(최근 값에 더 가중). 처음엔 0.5 로 시작해 탐색한다.
  if (!rec || !rec.runs) return 0.5;
  return rec.ema ?? 0.5;
}

export function scoreTasks({ signals, ledger, now = Date.now(), queued = 0, heads = {}, gameId = '' }) {
  const rows = [];
  const hist = ledger.history || [];
  for (const game of Object.keys(GAMES)) {
    if (gameId && game !== gameId) continue;
    const s = signals[game] || parseReport(null);
    const found = findingsFrom(game, s);
    for (const kind of Object.keys(GAMES[game].scripts)) {
      const k = KINDS[kind], rec = ledger.tasks[taskKey(game, kind)] || {};
      const sinceMin = rec.lastAt ? (now - rec.lastAt) / 60000 : Infinity;
      const due = Math.min(2, sinceMin / k.cooldown);          // 오래 안 했을수록 가산(최대 2)
      const urgency = found.filter(x => x.task === kind || (x.task === k.group && kind === groupLead(game, k.group))).reduce((a, x) => a + (x.kind === 'error' || x.kind === 'infra' ? 4 : 3), 0);
      const learned = payoff(rec) * 2;
      // 같은 점검을 연달아 하지 않는다: 직전 선택 -4, 최근 4번 안 -2, 같은 영역(group)이 최근 3번 안에 있으면 -1.5
      const recent = hist.slice(-4);
      let repeat = 0;
      if (hist.length && hist[hist.length - 1] === taskKey(game, kind)) repeat += 4;
      else if (recent.includes(taskKey(game, kind))) repeat += 2;
      const lastGroups = hist.slice(-3).map(h => KINDS[h.split(':')[1]]?.group);
      if (lastGroups.includes(k.group)) repeat += 1.5;
      // 아직 한 번도 안 해 본 점검은 가산: 다양하게 훑는다
      const fresh = rec.runs || rec.lastAt ? 0 : 2.5;
      // 코드가 마지막 점검 이후 안 바뀌었고 결과가 깨끗했으면 3일간 건너뛴다(같은 것만 되풀이하지 않음)
      const head = heads[game];
      const unchanged = !!(head && rec.lastSha === head && rec.lastResult === 'CLEAN' && sinceMin < 3 * DAY && urgency === 0);
      const blocked = (sinceMin < k.cooldown && urgency < 6) || unchanged;
      const penalty = Math.min(4, rec.failStreak || 0) * 1.5;    // 점검 자체가 계속 실패하면 쉬어 간다
      const score = k.base + due * 2 + urgency + learned + fresh - repeat - penalty;
      rows.push({ game, kind, area: k.area, group: k.group, score: +score.toFixed(2), blocked, unchanged, sinceMin: Number.isFinite(sinceMin) ? Math.round(sinceMin) : null, urgency, why: why({ sinceMin, found: found.filter(x => x.task === kind), penalty, repeat, fresh, unchanged }) });
    }
  }
  rows.sort((a, b) => b.score - a.score);
  return rows;
}

// 신호가 "background" 같은 영역만 가리킬 때, 그 게임에서 그 영역의 첫 종류가 맡는다.
function groupLead(game, group) {
  return Object.keys(GAMES[game].scripts).find(k => KINDS[k].group === group);
}

function why({ sinceMin, found, penalty, repeat, fresh, unchanged }) {
  const p = [];
  if (found.length) p.push('발견: ' + found.map(x => x.id).join(','));
  p.push(Number.isFinite(sinceMin) ? `마지막 점검 ${Math.round(sinceMin)}분 전` : '아직 점검한 적 없음');
  if (fresh) p.push('새 영역 가산');
  if (repeat) p.push('최근에 해서 감점');
  if (unchanged) p.push('코드 변화 없음(건너뜀)');
  if (penalty) p.push('점검이 연속 실패해 감점');
  return p.join(' · ');
}

// Studio 는 한 대뿐이라 한 번에 하나만 보낸다. 대기열이 2개 이상이면 쉰다.
export function decide({ signals, ledger, now = Date.now(), queued = 0, budget = 1, heads = {}, gameId = '', manualKind = '' }) {
  const rows = scoreTasks({ signals, ledger, now, queued, heads, gameId });
  if (manualKind && (!Number.isSafeInteger(queued) || queued < 0 || queued > 0)) return { picks: [], rows, skipped: 'STUDIO_MANUAL_REQUEST=BUSY_OR_QUEUE_UNVERIFIED' };
  if (queued >= 2) return { picks: [], rows, skipped: `Studio 대기열이 ${queued}개라 이번엔 쉰다` };
  // 점검이 연달아 실패해도 계속 돌지 않게, 방금 보냈으면 10분은 쉰다(점검이 끝날 때마다 이어 실행되는 구조의 안전판)
  if (ledger.lastDispatchAt && (now - ledger.lastDispatchAt) / 60000 < MIN_GAP_MIN) return { picks: [], rows, skipped: `방금 점검을 보냈다(${MIN_GAP_MIN}분 간격)` };
  // 소유자 수동 요청은 지정된 기존 검사만 선택한다. 공용 대기열·발송 간격 제한은 유지한다.
  if (manualKind) {
    const pick = gameId === 'mare-essentia' && Object.hasOwn(GAMES[gameId].scripts, manualKind) && heads[gameId] && rows.find(r => r.game === gameId && r.kind === manualKind);
    return { picks: pick ? [pick] : [], rows, skipped: pick ? '' : 'STUDIO_MANUAL_REQUEST=INVALID_KIND_OR_SOURCE' };
  }
  const picks = rows.filter(r => !r.blocked).slice(0, budget);
  return { picks, rows, skipped: picks.length ? '' : '모든 점검이 쿨다운 중' };
}

// ---- 원장 갱신: 지난번에 보낸 점검의 결과를 새 report 로 평가해 학습한다 ------------------------
export function reportHash(r) {
  if (!r) return '';
  const runId = String(r.autopilotEvidence?.runId || '');
  if (/^[1-9]\d{4,14}$/.test(runId) && /^[a-f0-9]{40}$/.test(String(r.sourceRevision || '')))
    return 'studio:' + runId + ':' + r.sourceRevision;
  return JSON.stringify([r.summary, (r.errors || []).length, (r.log || []).length, (r.log || []).slice(-1)]);
}

export function learn({ ledger, reports, signals, now = Date.now() }) {
  const out = JSON.parse(JSON.stringify(ledger));
  for (const game of Object.keys(GAMES)) {
    const h = reportHash(reports[game]);
    if (!h || out.lastReport[game] === h) continue;                 // 새 결과가 아니면 건너뜀
    const previousRun = /^studio:(\d+):/.exec(out.lastReport[game] || '');
    const observedRun = /^studio:(\d+):/.exec(h);
    // 최신 검사를 이미 반영했다면 오래된 보고서나 출처 미확인 보고서로 원장을 되돌리지 않는다.
    if (previousRun && (!observedRun || Number(observedRun[1]) <= Number(previousRun[1]))) continue;
    out.lastReport[game] = h;
    const evidence = reports[game]?.autopilotEvidence;
    const script = String(evidence?.scriptPath || '');
    const matchedKind = Object.keys(GAMES[game].scripts).find(kind => GAMES[game].scripts[kind] === script);
    const candidates = Object.entries(out.tasks).filter(([k, r]) => k.startsWith(game + ':') && r.pending);
    // [작업 일치] 실제 출처가 있는 결과는 같은 검사에만 연결한다. 기존 시험용 보고서 형식은 보존한다.
    const pending = evidence
      ? (matchedKind && /^[a-f0-9]{64}$/.test(String(evidence.scriptSha256 || ''))
        ? candidates.find(([k]) => k === taskKey(game, matchedKind)) : null)
      : candidates.sort((a, b) => b[1].lastAt - a[1].lastAt)[0];
    const s = signals[game];
    const found = findingsFrom(game, s);
    // 새 지시서 등록(같은 지문은 한 번만, 해결되면 사라짐)
    const now_ids = new Set(found.map(x => x.fingerprint));
    for (const x of found) {
      const prior = out.orders[x.fingerprint];
      const order = { ...prior, ...x, firstAt: prior?.firstAt ?? now, lastAt: now, seen: (prior?.seen || 0) + 1 };
      // [재발] 동일 지문을 유지하되 과거 해결 판정은 현재 발견을 덮을 수 없다.
      delete order.resolvedAt;
      out.orders[x.fingerprint] = order;
    }
    // [성공 학습] 실패·중단·사진 없는 결과는 이전 오류를 해결한 근거가 아니다.
    const report = reports[game] || {};
    const summary = report.summary || {};
    const exactRun = s.exactScript && evidence?.sourceTreeMatch === true && evidence.result === 'PASS' &&
      /^[1-9]\d{4,14}$/.test(String(evidence.runId || '')) && Array.isArray(evidence.steps) &&
      Number.isInteger(summary.plannedSteps) && summary.plannedSteps > 0 && summary.completedSteps === summary.plannedSteps &&
      evidence.steps.length === summary.plannedSteps && evidence.steps.every((row,i)=>row.step===i && ['PASS','SKIPPED'].includes(row.status)) &&
      Number.isInteger(summary.plannedFrames) && summary.plannedFrames > 0 && s.captured >= summary.plannedFrames &&
      report.consoleCapture?.captured === true && Array.isArray(report.consoleCapture.errors) && report.consoleCapture.errors.length === 0;
    const complete = (s.ok || exactRun) && evidence?.sourceTreeMatch !== false && !s.aborted && s.captured > 0
      && (!report.autopilotEvidence || report.autopilotEvidence.result === 'PASS')
      && !(Array.isArray(report.errors) && report.errors.length)
      && !(Number(summary.plannedSteps || 0) > Number(summary.completedSteps || 0))
      && !(Number(summary.plannedFrames || 0) > s.captured)
      && !['models', 'registered', 'features'].some(key =>
        String(report.assetAudit?.[key]?.status || '').toUpperCase() === 'FAIL');
    if (complete) {
      // [재검증] 실제 측정한 항목만 해결할 수 있다. 다른 장면의 성공·누락된 신호는 해결 증거가 아니다.
      const measured = (report.log || []).map(row => row.out || '').join('\n');
      for (const [fp, o] of Object.entries(out.orders)) {
        if (o.game !== game || now_ids.has(fp) || o.resolvedAt) continue;
        const missingUi = o.id === 'ui-missing' && String(o.text || '').startsWith('화면에 없는 UI 글자: ')
          ? o.text.slice('화면에 없는 UI 글자: '.length).split(', ').filter(Boolean) : [];
        const verified = {
          'console-errors': /HEALTH_ERR n=0(?:\s|$)/.test(measured) && s.err === 0,
          'asset-fail': /HEALTH_ASSET fail=0 total=[1-9]\d*(?:\s|$)/.test(measured),
          'no-mobs': s.mobs > 0,
          'ui-missing': missingUi.length > 0 && missingUi.every(key => s.ui[key] > 0),
          'sky-missing': s.light?.atmos === true && s.light?.sky === true,
          'sparse-world': s.parts !== null && s.parts >= 300
        }[o.id] === true;
        const directiveVerified = o.directiveMarker && o.directiveDocument && (s.directiveChecks || []).some(row =>
          row.marker === o.directiveMarker && row.document === o.directiveDocument && row.status === 'CHECK_OBSERVED' &&
          row.retestScript.path === o.retestScript?.path && row.retestScript.sha256 === o.retestScript?.sha256);
        const stepVerified = exactRun && Number.isInteger(o.qaStep) && o.qaStep >= 0 && o.qaMarker &&
          o.retestScript?.path === script && o.retestScript?.sha256 === evidence.scriptSha256 &&
          Number(evidence.runId) > Number(o.retestScript.runId) &&
          evidence.steps[o.qaStep]?.status === 'PASS' && evidence.steps[o.qaStep]?.type === 'luau' &&
          (report.log || []).some(row=>row.step === o.qaStep && typeof row.out === 'string' && row.out.trim() && row.at !== 'OPTIONAL_SKIPPED');
        if (verified || directiveVerified || stepVerified) o.resolvedAt = now;
      }
    }
    if (pending) {
      const [k, rec] = pending;
      const hit = found.length > 0 ? 1 : 0;
      const failed = evidence ? !complete : s.aborted || !s.ok;
      rec.runs = (rec.runs || 0) + 1;
      rec.ema = +(0.7 * (rec.ema ?? 0.5) + 0.3 * hit).toFixed(3);
      rec.failStreak = failed ? (rec.failStreak || 0) + 1 : 0;
      rec.lastResult = failed ? 'FAILED' : (hit ? 'FOUND' : 'CLEAN');
      rec.pending = false;
    }
  }
  return out;
}

export function markDispatched(ledger, pick, now = Date.now(), head = '') {
  const out = JSON.parse(JSON.stringify(ledger));
  const k = taskKey(pick.game, pick.kind);
  out.tasks[k] = { ...(out.tasks[k] || {}), lastAt: now, pending: true, lastSha: head || (out.tasks[k] || {}).lastSha || '' };
  out.history = [...(out.history || []), k].slice(-12);
  out.lastDispatchAt = now;
  return out;
}

export function openOrders(ledger) {
  return Object.values(ledger.orders || {}).filter(o => !o.resolvedAt).sort((a, b) => (b.seen - a.seen) || (a.firstAt - b.firstAt));
}

// ---- 실행 ---------------------------------------------------------------------------------------
export function dispatchPlan(pick) {
  const g = GAMES[pick.game];
  const script = pick.script || g.scripts[pick.kind];
  if (pick.script && (pick.game !== 'mare-essentia' || !/^roblox-games\/mare-essentia\/tools\/devloop\/studio-scripts\/mare-[a-z0-9-]+\.json$/.test(script))) throw new Error('STUDIO_QA_SYNC_REPLAY_PATH_INVALID');
  return ['api', '-X', 'POST', 'repos/hans1177/jaewoon-games/actions/workflows/devloop-studio.yml/dispatches', '-f', 'ref=main', '-f', 'inputs[game]=' + pick.game, '-f', 'inputs[script]=' + script];
}

// [격리 후보 실패] 기존 자동 판단 원장에만 남긴다. 정상 게임 보고서와 해결 판정에는 사용하지 않는다.
export function syncRecovery(ledger, incoming, queued, now, { exec = spawnSync, root = process.cwd(), run = false } = {}) {
  const records = ledger.syncRecoveries || {};
  const sha = value=>/^[a-f0-9]{40}$/.test(String(value || ''));
  const read = args => {
    const result = exec(args[0], args.slice(1), {cwd:root,encoding:'utf8'});
    if (result.status !== 0) throw new Error('STUDIO_QA_SYNC_RECOVERY_READ_FAILED');
    return String(result.stdout || '').trim();
  };
  const policyPaths=['roblox-games/mare-essentia','company-learning/platform-release-roadmap.json','company-learning/company-log-map.json',
    'company-learning/company-architecture-map.json','company-learning/security-immune-system.json'];
  if (incoming && /^[1-9]\d{4,14}$/.test(incoming.runId || '') && Number.isInteger(incoming.attempt) && incoming.attempt > 0 &&
      sha(incoming.head) && sha(incoming.base) && sha(incoming.main) && policyPaths.every(p=>sha(incoming.hashes?.[p]))) {
    const key=incoming.runId+':'+incoming.attempt;
    if (!records[key]) records[key]={...incoming,at:now,status:['RETRY_INFRA','REPLAY_CANONICAL'].includes(incoming.action)?'PENDING':'UNRESOLVED'};
  }
  ledger.syncRecoveries=Object.fromEntries(Object.entries(records).sort((a,b)=>b[1].at-a[1].at).slice(0,32));
  const pending=Object.values(ledger.syncRecoveries).filter(r=>r.status==='PENDING').sort((a,b)=>a.at-b.at);
  for (const r of pending) {
    try {
      if (now-r.at>24*3600000) {r.status='UNRESOLVED_EXPIRED';continue;}
      const main=read(['gh','api','repos/hans1177/jaewoon-games/branches/main','--jq','.commit.sha']);
      const local=read(['git','rev-parse','HEAD']);
      if (!sha(main) || main!==local) return {handled:false,reason:'MAIN_MOVED'};
      if (!policyPaths.every(p=>read(['git','rev-parse','HEAD:'+p])===r.hashes?.[p])) {
        r.status='UNRESOLVED_SOURCE_CHANGED';continue;
      }
      if (queued>0 || (ledger.lastDispatchAt && (now-ledger.lastDispatchAt)/60000<MIN_GAP_MIN)) return {handled:true,reason:'WAITING_FOR_STUDIO'};
      let command;
      if (r.action==='RETRY_INFRA') {
        const original=JSON.parse(read(['gh','api','repos/hans1177/jaewoon-games/actions/runs/'+r.runId]));
        if (original.run_attempt!==1 || r.attempt!==1 || original.head_sha!==r.head ||
            original.head_repository?.full_name!=='hans1177/jaewoon-games' ||
            original.path!=='.github/workflows/devloop-studio.yml' || original.status!=='completed' || original.conclusion!=='failure') {
          r.status='UNRESOLVED_RETRY_NOT_ELIGIBLE';continue;
        }
        command=['gh','run','rerun',r.runId,'--failed','-R','hans1177/jaewoon-games'];
      } else if (r.action==='REPLAY_CANONICAL') {
        if (!/^roblox-games\/mare-essentia\/tools\/devloop\/studio-scripts\/mare-[a-z0-9-]+\.json$/.test(r.script || '') ||
            !/^[a-f0-9]{64}$/.test(r.scriptSha256 || '') ||
            createHash('sha256').update(fs.readFileSync(path.join(root,r.script))).digest('hex')!==r.scriptSha256) {
          r.status='UNRESOLVED_SCRIPT_CHANGED';continue;
        }
        command=['gh',...dispatchPlan({game:'mare-essentia',script:r.script})];
      } else {r.status='UNRESOLVED';continue;}
      if (!run) return {handled:true,reason:'PLAN_ONLY'};
      // 마지막 main 확인 뒤 기존 공식 요청만 사용. API 요청 실패는 자동 반복하지 않는다.
      if (read(['gh','api','repos/hans1177/jaewoon-games/branches/main','--jq','.commit.sha'])!==main) return {handled:false,reason:'MAIN_MOVED'};
      const result=exec(command[0],command.slice(1),{cwd:root,encoding:'utf8'});
      r.status=result.status===0?'REQUESTED':'UNRESOLVED_DISPATCH_FAILED';
      r.requestedAt=now;
      if (result.status===0) ledger.lastDispatchAt=now;
      return {handled:true,reason:r.status+':'+r.action+':'+r.runId};
    } catch {
      r.status='UNRESOLVED_EVIDENCE';
    }
  }
  return {handled:false,reason:''};
}

function readJson(f, dflt) { try { return JSON.parse(fs.readFileSync(f, 'utf8')); } catch { return dflt; } }

if (import.meta.url === `file://${process.argv[1]}`) {
  const a = process.argv.slice(2);
  const arg = n => { const i = a.indexOf('--' + n); return i >= 0 ? a[i + 1] : ''; };
  const ledgerFile = arg('ledger') || 'build/autopilot-ledger.json';
  const reportsDir = arg('reports') || 'build/reports';
  const queued = Number(arg('queued') || 0);
  const heads = readJson(arg('heads') || 'build/heads.json', {});
  const run = a.includes('--run');
  let ledger = readJson(ledgerFile, emptyLedger());
  const reports = {}, signals = {};
  for (const g of Object.keys(GAMES)) { reports[g] = readJson(path.join(reportsDir, g + '.json'), null); signals[g] = parseReport(reports[g]); }
  ledger = learn({ ledger, reports, signals });
  const decisionAt = Date.now();
  const manualKind = process.env.AUTOPILOT_MANUAL_KIND || '';
  const manualId = Number(process.env.AUTOPILOT_MANUAL_ID || 0);
  const recovery = manualKind ? {handled:false,reason:''} : syncRecovery(ledger, arg('sync-recovery') ? readJson(arg('sync-recovery'), null) : null, queued, decisionAt, {run});
  if (recovery.reason) console.log('STUDIO_QA_SYNC_RECOVERY='+recovery.reason);
  const d = recovery.handled ? {picks:[], rows:[], skipped:recovery.reason} : decide({ signals, ledger, now: decisionAt, queued, heads, gameId: arg('game'), budget: Number(arg('budget') || 1), manualKind });
  console.log('상위 점검 후보:');
  for (const r of d.rows.slice(0, 6)) console.log(` ${r.blocked ? '·' : '▶'} ${r.game} ${r.kind} 점수 ${r.score} — ${r.why}`);
  if (d.skipped) console.log('건너뜀:', d.skipped);
  if (manualKind && d.skipped) console.log('STUDIO_MANUAL_REQUEST=NOT_DISPATCHED reason=' + d.skipped);
  for (const p of d.picks) {
    console.log(`선택: ${p.game} / ${p.area}`);
    if (run) {
      // [중복 차단] 실제 호출보다 먼저 같은 원장에 요청 ID를 조건부 저장한다.
      // 저장 충돌이나 전달 결과 불명은 자동 재호출하지 않는다. 새 소유자 댓글로 다시 요청한다.
      if (manualKind) {
        const ledgerSha = process.env.AUTOPILOT_LEDGER_SHA || '';
        if (!Number.isSafeInteger(manualId) || manualId <= (ledger.manualRequestId ?? MANUAL_COMMENT_BASELINE) ||
            !/^[a-f0-9]{40}$/.test(ledgerSha)) {
          console.error('STUDIO_MANUAL_REQUEST=CLAIM_INVALID');
          process.exitCode = 1;
          break;
        }
        const claimed = {...ledger, manualRequestId:manualId, manualRequestStatus:'CLAIMED'};
        const claim = spawnSync('gh',['api','-X','PUT','repos/hans1177/jaewoon-games/contents/autopilot-ledger.json','--input','-'],{
          encoding:'utf8',input:JSON.stringify({message:'autopilot: claim owner studio request',branch:'vibe-gym-data',
            sha:ledgerSha,content:Buffer.from(JSON.stringify(claimed,null,2)+'\n').toString('base64')})
        });
        if (claim.status !== 0) {
          console.error('STUDIO_MANUAL_REQUEST=CLAIM_UNVERIFIED');
          process.exitCode = 1;
          break;
        }
        ledger = claimed;
        console.log('STUDIO_MANUAL_REQUEST=CLAIMED id='+manualId);
      }
      const r = spawnSync('gh', dispatchPlan(p), { encoding: 'utf8' });
      if (r.status === 0) {
        ledger = markDispatched(ledger, p, decisionAt, heads[p.game] || '');
        if (manualKind) ledger.manualRequestStatus = 'DISPATCH_ACCEPTED';
        console.log('AUTOPILOT_STUDIO_DISPATCH=PASS game=' + p.game + ' script=' + GAMES[p.game].scripts[p.kind]);
      } else {
        console.error('AUTOPILOT_STUDIO_DISPATCH=FAIL status=' + r.status + ' error=' + (r.stderr || r.error?.message || 'unknown').slice(0, 400));
        process.exitCode = 1;
      }
    }
  }
  // [상태] 같은 원장에 마지막 판단 시각을 보존한다. 게임 세이브 및 기존 키는 변경하지 않는다.
  ledger.lastDecisionAt = decisionAt;
  fs.mkdirSync(path.dirname(ledgerFile), { recursive: true });
  fs.writeFileSync(ledgerFile, JSON.stringify(ledger, null, 2) + '\n');
  const orders = openOrders(ledger);
  fs.writeFileSync(path.join(path.dirname(ledgerFile), 'autopilot-orders.json'), JSON.stringify(orders, null, 2) + '\n');
  console.log(`열린 작업 지시서 ${orders.length}건`);
  for (const o of orders.slice(0, 8)) console.log(` - [${o.game}/${o.kind}] ${o.text}`);
}
