import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { GAMES, KINDS, parseReport, findingsFrom, decide, scoreTasks, markDispatched, learn, openOrders, emptyLedger, dispatchPlan, selectManualRequest } from '../tools/vibe-autopilot.mjs';

const none = { 'fantasy-survival': parseReport(null), 'mare-essentia': parseReport(null) };
const heads = { 'fantasy-survival': 'a', 'mare-essentia': 'b' };
const mkReport = out => ({ log: [{ step: 5, out }], errors: [], summary: { abortedEarly: false, capturedFrames: 3 } });

test('모든 점검 종류에는 실제 Studio 스크립트 파일과 설명이 있다', () => {
  for (const [g, def] of Object.entries(GAMES)) for (const [k, f] of Object.entries(def.scripts)) {
    assert.ok(KINDS[k], g + ':' + k + ' KINDS 없음');
    assert.ok(fs.existsSync(f), f + ' 없음');
    assert.match(f, /^roblox-games\/[a-z0-9-]+\/[A-Za-z0-9_./-]+\.json$/);   // devloop-studio.yml 의 경로 규칙
    assert.ok(Array.isArray(JSON.parse(fs.readFileSync(f, 'utf8'))));
  }
});

test('결과가 계속 깨끗해도 같은 점검을 되풀이하지 않고 여러 영역을 훑는다(24번 중 대부분 서로 다름)', () => {
  let L = emptyLedger(), now = Date.parse('2026-11-11T03:00:00Z');
  const seq = [];
  for (let i = 0; i < 24; i++) {
    const p = decide({ signals: none, ledger: L, now, heads }).picks[0];
    if (!p) { now += 30 * 60000; continue; }
    seq.push(p.game + ':' + p.kind);
    L = markDispatched(L, p, now, heads[p.game]);
    const r = L.tasks[p.game + ':' + p.kind]; r.pending = false; r.runs = 1; r.ema = 0.35; r.lastResult = 'CLEAN';
    now += 30 * 60000;
  }
  assert.ok(new Set(seq).size >= 20, '서로 다른 점검 ' + new Set(seq).size);
  for (let i = 1; i < seq.length; i++) assert.notEqual(seq[i], seq[i - 1], '연속 같은 점검');
  assert.ok(new Set(seq.map(x => x.split(':')[0])).size === 2);              // 두 게임 모두
  assert.ok(new Set(seq.map(x => KINDS[x.split(':')[1]].group)).size >= 6);  // 영역도 다양
});

test('코드가 안 바뀌었고 결과가 깨끗하면 3일간 건너뛰고, 코드가 바뀌면 다시 점검한다', () => {
  const now = Date.parse('2026-11-11T12:00:00Z');
  const L = emptyLedger();
  L.tasks['fantasy-survival:health'] = { lastAt: now - 5 * 3600000, runs: 3, ema: 0.1, lastResult: 'CLEAN', lastSha: 'a' };
  const same = scoreTasks({ signals: none, ledger: L, now, heads }).find(r => r.game === 'fantasy-survival' && r.kind === 'health');
  assert.equal(same.unchanged, true);
  assert.equal(same.blocked, true);
  const changed = scoreTasks({ signals: none, ledger: L, now, heads: { ...heads, 'fantasy-survival': 'newsha' } }).find(r => r.game === 'fantasy-survival' && r.kind === 'health');
  assert.equal(changed.unchanged, false);
  assert.equal(changed.blocked, false);
});

test('신호 해석: HEALTH 줄에서 오류·자산 실패·몹·UI·조명을 읽고 발견(지시서)으로 만든다', () => {
  const s = parseReport(mkReport('HEALTH_ERR n=3 first=Game:12: attempt to index nil\nHEALTH_ASSET fail=2 total=9 ids=111111,222222\nHEALTH_WORLD mobs=0 mobhp=0 parts=120\nHEALTH_UI 퀘스트=0 체력=2\nHEALTH_LIGHT clock=14.0 bright=2.00 atmos=false sky=true'));
  assert.equal(s.err, 3);
  assert.deepEqual(s.failedIds, ['111111', '222222']);
  const ids = findingsFrom('fantasy-survival', s).map(f => f.id).sort();
  assert.deepEqual(ids, ['asset-fail', 'console-errors', 'no-mobs', 'sky-missing', 'sparse-world', 'ui-missing']);
});

test('발견이 있는 영역은 점수가 올라 쿨다운 중이어도 급하면 먼저 점검한다', () => {
  const now = Date.parse('2026-11-11T12:00:00Z');
  const L = emptyLedger();
  for (const k of Object.keys(GAMES['fantasy-survival'].scripts)) L.tasks['fantasy-survival:' + k] = { lastAt: now - 20 * 60000, runs: 1, ema: 0.3, lastResult: 'CLEAN', lastSha: 'old' };
  const sig = { ...none, 'fantasy-survival': parseReport(mkReport('HEALTH_ERR n=5 first=x\nHEALTH_ASSET fail=3 total=9 ids=1\nHEALTH_WORLD mobs=2 mobhp=10 parts=900')) };
  const d = decide({ signals: sig, ledger: L, now, heads });
  const top = d.rows.filter(r => r.game === 'fantasy-survival')[0];
  assert.equal(top.kind, 'health');
  assert.equal(top.blocked, false);
});

test('학습: 새 결과가 오면 직전에 보낸 점검의 성과(발견/깨끗/실패)를 기록하고 해결된 지시서는 닫는다', () => {
  const now = Date.now();
  let L = emptyLedger();
  L = markDispatched(L, { game: 'fantasy-survival', kind: 'health' }, now - 1000, 'a');
  const rep = { 'fantasy-survival': mkReport('HEALTH_ERR n=2 first=boom\nHEALTH_ASSET fail=0 total=4 ids=\nHEALTH_WORLD mobs=3 mobhp=9 parts=900'), 'mare-essentia': null };
  const sig = { 'fantasy-survival': parseReport(rep['fantasy-survival']), 'mare-essentia': parseReport(null) };
  L = learn({ ledger: L, reports: rep, signals: sig, now });
  assert.equal(L.tasks['fantasy-survival:health'].lastResult, 'FOUND');
  assert.equal(L.tasks['fantasy-survival:health'].pending, false);
  assert.equal(openOrders(L).length, 1);
  // 같은 report 는 다시 평가하지 않는다
  const again = learn({ ledger: L, reports: rep, signals: sig, now: now + 1 });
  assert.equal(again.tasks['fantasy-survival:health'].runs, 1);
  // 오류가 사라진 새 report → 지시서 해결
  const rep2 = { ...rep, 'fantasy-survival': mkReport('HEALTH_ERR n=0 first=\nHEALTH_ASSET fail=0 total=4 ids=\nHEALTH_WORLD mobs=3 mobhp=9 parts=900') };
  const sig2 = { ...sig, 'fantasy-survival': parseReport(rep2['fantasy-survival']) };
  const fixed = learn({ ledger: L, reports: rep2, signals: sig2, now: now + 5 });
  assert.equal(openOrders(fixed).length, 0);
});

test('대기열이 2개 이상이면 쉬고, 연속 실패한 점검은 감점되며, 실행 명령은 devloop-studio 만 부른다', () => {
  assert.match(decide({ signals: none, ledger: emptyLedger(), queued: 2, heads }).skipped, /대기열/);
  const now = Date.now();
  const L = emptyLedger(); L.tasks['mare-essentia:ui'] = { lastAt: now - 99 * 3600000, runs: 4, ema: 0.5, failStreak: 4, lastResult: 'FAILED' };
  const a = scoreTasks({ signals: none, ledger: emptyLedger(), now, heads }).find(r => r.kind === 'ui' && r.game === 'mare-essentia');
  const b = scoreTasks({ signals: none, ledger: L, now, heads }).find(r => r.kind === 'ui' && r.game === 'mare-essentia');
  assert.ok(b.score < a.score);
  const plan = dispatchPlan({ game: 'mare-essentia', kind: 'combat' });
  assert.ok(plan.join(' ').includes('devloop-studio.yml/dispatches'));
  assert.ok(plan.includes('inputs[script]=' + GAMES['mare-essentia'].scripts.combat));
});

test('워크플로: 10분 주기, 끄는 변수, 결과·원장 수집, main 이 아닌 데이터 브랜치에만 저장(API)', () => {
  const y = fs.readFileSync('.github/workflows/vibe-autopilot.yml', 'utf8');
  assert.match(y, /cron: '8-58\/10 \* \* \* \*'/);
  assert.match(y, /vars\.VIBE_AUTOPILOT != 'off'/);
  assert.match(y, /actions: write/);
  assert.match(y, /node tools\/vibe-autopilot\.mjs --run --game mare-essentia --queued "\$QUEUED"/);
  assert.match(y, /-studio-frames/);
  assert.match(y, /branch=vibe-gym-data/);
  assert.doesNotMatch(y, /git push/);
  assert.match(y, /cancel-in-progress: false/);
});

test('종합 점검 스크립트는 시작 버튼이 없어도 멈추지 않는다(click_text 대신 없으면 모서리 점을 쓰는 click_from_luau)', () => {
  const d = JSON.parse(fs.readFileSync(GAMES['fantasy-survival'].scripts.health, 'utf8'));
  assert.equal(d.some(s => s.type === 'click_text'), false);
  const clicks = d.filter(s => s.type === 'click_from_luau');
  assert.ok(clicks.length >= 1);
  for (const c of clicks) { assert.match(c.code, /이어하기/); assert.match(c.code, /모험 시작/); assert.match(c.code, /out="6,6"/); }
  assert.ok(d.some(s => s.type === 'luau' && /HEALTH_ERR/.test(s.code)));
});

test('Studio 완료와 System AI 완료로 10분 예약 누락을 복구하고 5분 재발송을 막는다', () => {
  const y = fs.readFileSync('.github/workflows/vibe-autopilot.yml', 'utf8');
  assert.match(y, /workflow_run:\s*\n\s*workflows: \['Devloop Studio Capture', 'Company System AI Workers'\]\s*\n\s*types: \[requested, completed\]/);
  assert.match(y, /cron: '8-58\/10 \* \* \* \*'/);                          // 안전망은 그대로
  assert.match(y, /AUTOPILOT_FALLBACK_SKIP=RECENT_DECISION/);
  assert.match(y, /github.event.action == 'requested'/);
  assert.match(y, /lastDecisionAt/);
  assert.match(y, /if: env\.AUTOPILOT_SKIP != 'true'/);
  assert.match(fs.readFileSync('tools/vibe-autopilot.mjs', 'utf8'), /ledger\.lastDecisionAt = decisionAt/);
  const b = fs.readFileSync('.github/workflows/vibe-brain.yml', 'utf8');
  // [완료 이벤트] 기존 분석 신호와 병합 열차의 완료 신호를 모두 보호한다.
  const completed = b.match(/workflow_run:\s*\n\s*workflows: \[([^\n]+)\]\s*\n\s*types: \[completed\]/);
  assert.ok(completed, '기존 완료 이벤트 목록');
  const names = completed[1].split(',').map(s => s.trim().replace(/^'|'$/g, ''));
  assert.deepEqual(names, ['Vibe Autopilot', 'Devloop Studio Capture', 'All Games Development Sync', 'Vibe QA', 'Vibe Integrated Regression', 'Devloop Gates (Mare Essentia)', 'Owner Roblox Dedicated Private Experiences', 'Company Security Immune System', 'Main Write Guard', 'Vibe Variation Practice']);
  const now = Date.now();
  let L = emptyLedger();
  L = markDispatched(L, { game: 'fantasy-survival', kind: 'health' }, now - 2 * 60000, 'a');
  assert.match(decide({ signals: none, ledger: L, now, heads }).skipped, /방금 점검을 보냈다/);
  assert.equal(decide({ signals: none, ledger: L, now: now + 8 * 60000, heads }).skipped.includes('방금'), false);
});

test('Studio 저장 스크립트는 UTF-8 파일로 실행하고 실패 원본 및 검사표를 보존한다', async () => {
  const {default:os}=await import('node:os');
  const {default:path}=await import('node:path');
  const {execFileSync}=await import('node:child_process');
  const workflow=fs.readFileSync('.github/workflows/devloop-studio.yml','utf8');
  assert.match(workflow, /WriteAllText\(\$archiveFile, \$archive, \[System\.Text\.UTF8Encoding\]::new\(\$false\)\)/);
  assert.match(workflow, /& node \$archiveFile \$dst \$out/);
  assert.doesNotMatch(workflow, /\$archive \| & node -/);
  const start=workflow.indexOf("          $archive = @'");
  const end=workflow.indexOf("          '@",start);
  assert.ok(start>=0 && end>start);
  const program=workflow.slice(start,end).split('\n').slice(1).map(line=>line.replace(/^ {10}/,'')).join('\n');
  // Windows PowerShell의 코드페이지 변환에도 실행 문자열은 ASCII로 보존한다.
  for(const line of program.split('\n').filter(line=>!/^\s*\/\//.test(line)&&!line.includes('/*'))) assert.doesNotMatch(line,/[^\x00-\x7f]/);
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'studio-archive-'));
  try {
    const dst=path.join(root,'archive'),out=path.join(root,'out'),file=path.join(root,'archive.cjs'),script=path.join(root,'script.json');
    fs.mkdirSync(dst);fs.mkdirSync(out);
    fs.writeFileSync(file,program,'utf8');
    fs.writeFileSync(script,JSON.stringify([{type:'luau',code:"assert(false,'QA_NAV_FAILED')"}]));
    const revision='a'.repeat(40),errors=['step0:AssistantCommand:1: QA_NAV_FAILED'];
    const raw={sourceRevision:revision,errors,log:[],summary:{plannedSteps:1,completedSteps:1,plannedFrames:1,capturedFrames:0,abortedEarly:true}};
    fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(raw));
    execFileSync(process.execPath,[file,dst,out,'12345','roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-qa-click.json',script,'hans1177/jaewoon-games','STUDIO_EXECUTION','QA_NAV_FAILED'],
      {env:{...process.env,CAP_GAME:'mare-essentia',STUDIO_PORT_BATCH:'0',GITHUB_SHA:revision,GITHUB_WORKSPACE:root},stdio:'pipe'});
    const saved=JSON.parse(fs.readFileSync(path.join(dst,'runs','12345','checks.json'),'utf8'));
    assert.equal(saved.result,'FAIL');
    assert.equal(saved.runId,'12345');
    assert.equal(saved.sourceRevision,revision);
    assert.deepEqual(saved.errors,errors);
    assert.equal(saved.steps[0].status,'FAIL');
    assert.ok(saved.directiveCoverage.requirements.some(row=>row.requirement==='시설 메뉴 실제 전환'));
    assert.ok(saved.directiveCoverage.unmapped.includes('마을 건물 간격과 전 구획 실측'));
    assert.deepEqual(JSON.parse(fs.readFileSync(path.join(dst,'runs','12345','report.json'),'utf8')),raw);
    assert.deepEqual(JSON.parse(fs.readFileSync(path.join(dst,'checks.json'),'utf8')),saved);
  } finally {fs.rmSync(root,{recursive:true,force:true});}
});

test('autopilot 점검 결과는 별도 브랜치에 보관되고 판단기가 그걸 먼저 읽는다', () => {
  const d = fs.readFileSync('.github/workflows/devloop-studio.yml', 'utf8');
  assert.match(d, /CAP_SCRIPT -match 'autopilot'/);
  assert.match(d, /-autopilot-report/);
  const y = fs.readFileSync('.github/workflows/vibe-autopilot.yml', 'utf8');
  assert.ok(y.indexOf('-autopilot-report') < y.indexOf('-studio-frames'));
});

// [대항해시대] 같은 화면 반복 대신 대륙·선박·무기를 독립 영역으로 순회한다.
test('대항해시대 Studio 10분 자동점검은 7대륙·36척 선박·무기를 서로 다른 영역으로 순회한다', () => {
  const m = GAMES['mare-essentia'].scripts;
  assert.ok(m.regions.endsWith('mare-regions.json'));
  assert.ok(m.ships.endsWith('mare-ships.json'));
  assert.ok(m.weapons.endsWith('mare-weapons.json'));
  assert.equal(new Set(['regions', 'ships', 'weapons'].map(kind => KINDS[kind].group)).size, 3);
  for (const kind of ['regions', 'ships', 'weapons']) {
    assert.ok(KINDS[kind].cooldown >= 60, kind + ': 재검사 제한 누락');
    assert.ok(JSON.parse(fs.readFileSync(m[kind], 'utf8')).length >= 20, kind + ': 실제 시나리오 누락');
    assert.ok(dispatchPlan({ game: 'mare-essentia', kind }).includes('inputs[script]=' + m[kind]));
  }
});

test('실제 Studio 콘솔 실패는 HEALTH 없이도 지시서를 만들고 실패 결과로 해결 처리하지 않는다', () => {
  const report = {
    summary: { capturedFrames: 2, abortedEarly: false },
    log: [{ capture: 'start' }],
    consoleCapture: { captured: true, errors: [{ type: 'studio-console-error', signature: 'Game:45: index nil' }] },
    errors: []
  };
  const state = parseReport(report);
  assert.equal(state.err, 1);
  assert.equal(state.errFirst, 'Game:45: index nil');
  assert.ok(findingsFrom('mare-essentia', state).some(x => x.id === 'console-errors'));
  const now = Date.now();
  let ledger = learn({
    ledger: emptyLedger(), reports: { 'mare-essentia': report }, signals: { 'mare-essentia': state }, now
  });
  assert.equal(openOrders(ledger).length, 1);
  const incomplete = {
    summary: { capturedFrames: 0, abortedEarly: true },
    log: [], errors: ['STUDIO_MCP_TOOL_TIMEOUT']
  };
  ledger = learn({
    ledger, reports: { 'mare-essentia': incomplete },
    signals: { 'mare-essentia': parseReport(incomplete) }, now: now + 1000
  });
  assert.ok(openOrders(ledger).some(x => x.id === 'console-errors'));
  assert.ok(openOrders(ledger).some(x => x.id === 'studio-unreachable'));
});


// [스튜디오 자체 복구] 기존 Windows 인증 실행기 복구 정본만 재사용하고 중복 실행을 막는다.
test('바이브 자동 판단은 Studio 실행기 오프라인에만 기존 복구 워크플로를 호출한다',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe-autopilot.yml',import.meta.url),'utf8');
  assert.ok(workflow.includes('VIBE_STUDIO_RUNNER=UNVERIFIED_API_ACCESS'));
  assert.ok(workflow.includes('STALE_QUEUE_CONFIRMED'));
  assert.ok(workflow.includes('NO_STALE_QUEUE_OR_STUDIO_RUNNING'));
  assert.ok(workflow.includes('now - 900'));
  assert.ok(workflow.includes('status == "in_progress"'));
  assert.ok(workflow.includes('"$status" != "offline"'));
  assert.ok(workflow.includes('company-roblox-runner-pwsh-bootstrap.yml'));
  assert.ok(workflow.includes('now - 1800'));
  assert.ok(workflow.includes('ALREADY_RUNNING_OR_COOLDOWN'));
  assert.doesNotMatch(workflow,/config.cmd|New-ScheduledTask/);
});

test('Studio 단계 단언 실패를 실제 책임 함수와 분류로 묶는다', async () => {
  const { studioStepFailure } = await import('../tools/vibe-autopilot.mjs');
  const motion = 'step230:ROBLOX_STUDIO_MCP_TOOL_ERROR:execute_luau:x:101: y:54: AssistantCommand:57: MOTION_FOOTPLANT_STATIC:0.0591';
  const sf = studioStepFailure(motion);
  assert.equal(sf.step, 230);
  assert.equal(sf.marker, 'MOTION_FOOTPLANT_STATIC');
  assert.equal(sf.category, 'animation');
  assert.equal(sf.sourceFile, 'roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau');
  assert.match(sf.sourceFunction, /^Pose\./);
  const src = fs.readFileSync(sf.sourceFile, 'utf8').split('\n');
  assert.match(src[sf.sourceLine - 1], new RegExp('function ' + sf.sourceFunction.replace('.', '\\.')));
  // 실제 회차처럼 단언 실패로 중단(abortedEarly)되어도 Studio 연결 불가로 오분류하지 않는다.
  const found = findingsFrom('mare-essentia', parseReport({ errors: [motion], log: [], summary: { capturedFrames: 57, abortedEarly: true } }));
  assert.equal(found.length, 1);
  assert.equal(found[0].kind, 'error');
  assert.equal(found[0].sourceFile, sf.sourceFile);
  assert.equal(found[0].fingerprint, 'mare-essentia:studio-step-motion-footplant-static');
  // 자산·Studio 실행 문제는 코드 작업으로 보내지 않는다.
  const asset = studioStepFailure('step9:E:AssistantCommand:3: ASSET_TIMEOUT:1');
  assert.equal(asset.kind, 'asset_link');
  assert.equal(studioStepFailure('STUDIO_ASSET_AUDIT_FAILED'), null);
});


test('재발 오류는 기존 지문으로 다시 열리고 다른 검사 성공으로 닫히지 않는다', () => {
  const game = 'mare-essentia', fp = game + ':console-errors';
  const issue = mkReport('HEALTH_ERR n=2 first=boom');
  const clean = mkReport('HEALTH_ERR n=0 first=');
  const unrelated = mkReport('HEALTH_ASSET fail=0 total=9 ids=');
  let ledger = emptyLedger();
  function apply(report, now) {
    ledger = learn({ ledger, reports: { [game]: report }, signals: { [game]: parseReport(report) }, now });
  }
  apply(issue, 1);
  apply(clean, 2);
  assert.equal(ledger.orders[fp].resolvedAt, 2);
  apply(issue, 3);
  assert.equal(ledger.orders[fp].resolvedAt, undefined);
  assert.equal(ledger.orders[fp].firstAt, 1);
  assert.equal(ledger.orders[fp].seen, 2);
  assert.equal(openOrders(ledger).length, 1);
  apply(unrelated, 4);
  assert.equal(openOrders(ledger).length, 1);
  apply(clean, 5);
  assert.equal(openOrders(ledger).length, 0);
});

test('최신 실행만 학습하고 오래된 결과나 실패 검사로 해결 판정을 바꾸지 않는다', () => {
  const game = 'mare-essentia', fp = game + ':console-errors';
  const revision = 'a'.repeat(40);
  const report = (runId, out, result = 'PASS') => ({
    ...mkReport(out), sourceRevision: revision, autopilotEvidence: {runId, result}
  });
  let ledger = emptyLedger();
  const apply = (r, now) => {
    ledger = learn({ledger, reports:{[game]:r}, signals:{[game]:parseReport(r)}, now});
  };
  apply(report('10002','HEALTH_ERR n=2 first=boom','FAIL'), 1);
  apply(report('10001','HEALTH_ERR n=0 first='), 2);
  apply(mkReport('HEALTH_ERR n=0 first='), 3);
  assert.equal(ledger.orders[fp].resolvedAt, undefined);
  assert.equal(ledger.lastReport[game], 'studio:10002:' + revision);
  apply(report('10003','HEALTH_ERR n=0 first=','FAIL'), 4);
  assert.equal(ledger.orders[fp].resolvedAt, undefined);
  apply(report('10004','HEALTH_ERR n=0 first='), 5);
  assert.equal(ledger.orders[fp].resolvedAt, 5);
});

test('출처가 있는 검사 결과는 동일 작업만 완료 처리한다',()=>{
  const game='mare-essentia', now=Date.now(), revision='a'.repeat(40);
  let ledger=markDispatched(emptyLedger(),{game,kind:'health'},now-2000,revision);
  ledger=markDispatched(ledger,{game,kind:'cards'},now-1000,revision);
  const make=(runId,scriptPath,result='PASS')=>({
    ...mkReport('HEALTH_ERR n=0 first='),sourceRevision:revision,
    autopilotEvidence:{runId,scriptPath,scriptSha256:'b'.repeat(64),result}
  });
  const apply=r=>{ledger=learn({ledger,reports:{[game]:r},signals:{[game]:parseReport(r)},now});};
  apply(make('20001','unknown'));
  assert.equal(ledger.tasks[game+':health'].pending,true);
  assert.equal(ledger.tasks[game+':cards'].pending,true);
  apply(make('20002',GAMES[game].scripts.health,'FAIL'));
  assert.equal(ledger.tasks[game+':health'].pending,false);
  assert.equal(ledger.tasks[game+':health'].lastResult,'FAILED');
  assert.equal(ledger.tasks[game+':cards'].pending,true);
  apply(make('20003',GAMES[game].scripts.cards));
  assert.equal(ledger.tasks[game+':cards'].pending,false);
  assert.equal(ledger.tasks[game+':cards'].lastResult,'CLEAN');
});


test('지시서의 실제 실패와 미실행을 구별하고 원본이 다른 보고서는 수리하지 않는다', async()=>{
  const {createHash}=await import('node:crypto');
  const game='mare-essentia',script=GAMES[game].scripts.ui,revision='a'.repeat(40);
  const hash=createHash('sha256').update(fs.readFileSync(script)).digest('hex');
  const document='roblox-games/mare-essentia/docs/residents/README.md';
  const error='step230:ROBLOX_STUDIO_MCP_TOOL_ERROR:execute_luau:x:101: y:54: AssistantCommand:57: MOTION_FOOTPLANT_STATIC:0.0591';
  const row={document,marker:'MOTION_WALK_CONTRALATERAL_PASS',requirement:'모션 검사',status:'CHECK_FAILED',steps:[{step:230,status:'FAIL'}]};
  const report={errors:[error,error],log:[],summary:{capturedFrames:57,abortedEarly:true},sourceRevision:revision,
    autopilotEvidence:{runId:'12345',scriptPath:script,scriptSha256:hash,directiveCoverage:{exactScript:true,sourceRevision:revision,requirements:[row,row,{...row,marker:'NPC_FACE_FRONT_PASS',status:'CHECK_NOT_RUN',steps:[]}]}}};
  const signals=parseReport(report);
  assert.equal(signals.stepFailures.length,1);
  assert.equal(signals.directiveChecks.length,2);
  const findings=findingsFrom(game,signals);
  const repair=findings.find(o=>o.kind==='error');
  assert.equal(repair.directiveRequirements[0].document,document);
  assert.equal(repair.retestScript.sha256,hash);
  assert.ok(findings.some(o=>o.kind==='infra'&&o.directiveMarker==='NPC_FACE_FRONT_PASS'));
  const stale=parseReport({...report,autopilotEvidence:{...report.autopilotEvidence,scriptSha256:'b'.repeat(64)}});
  assert.equal(stale.stepFailures.length,0);
  assert.equal(stale.directiveChecks.length,0);
  assert.ok(findingsFrom(game,stale).every(o=>o.kind!=='error'));
});


test('UI 단언을 두 가지 실제 생성 근거로 연결하고 모호한 파일은 수리하지 않는다', async()=>{
  const {studioStepFailure}=await import('../tools/vibe-autopilot.mjs');
  const {default:os}=await import('node:os');
  const {default:path}=await import('node:path');
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-ui-'));
  try {
    const game='mare-essentia', script='roblox-games/'+game+'/tools/devloop/studio-scripts/mare-fixture.json';
    const src='roblox-games/'+game+'/src/Client.luau';
    fs.mkdirSync(path.dirname(path.join(root,script)),{recursive:true});
    fs.mkdirSync(path.dirname(path.join(root,src)),{recursive:true});
    fs.writeFileSync(path.join(root,script),JSON.stringify([{type:'luau',code:"local b=gui:FindFirstChild('FacilityTab_tech',true)\nassert(b:GetAttribute('SelectedTab'),'QA_NAV_AFTER_TARGET_NOT_SELECTED')"}]));
    const source='button.Name = "FacilityTab_" .. id\nbutton:SetAttribute("SelectedTab", selected)\n';
    fs.writeFileSync(path.join(root,src),source);
    const error='step0:E:AssistantCommand:2: QA_NAV_AFTER_TARGET_NOT_SELECTED';
    const bound=studioStepFailure(error,root,script,true);
    assert.equal(bound.sourceFile,src);
    assert.equal(bound.sourceLine,1);
    assert.equal(bound.kind,'ui');
    assert.deepEqual(bound.sourceAnchors,['attr:SelectedTab','name:FacilityTab_']);
    assert.equal(studioStepFailure(error,root,script,false).sourceFile,'');
    fs.writeFileSync(path.join(root,'roblox-games/'+game+'/src/Duplicate.luau'),source);
    assert.equal(studioStepFailure(error,root,script,true).sourceFile,'');
  } finally {fs.rmSync(root,{recursive:true,force:true});}
});

test('실제 동일 검사 단계의 독립 성공만 수리 원장을 닫는다',async()=>{
  const {createHash}=await import('node:crypto');
  const {default:os}=await import('node:os');
  const {default:path}=await import('node:path');
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-retest-'));
  try {
    const game='mare-essentia', script='roblox-games/'+game+'/tools/devloop/studio-scripts/mare-fixture.json';
    const src='roblox-games/'+game+'/src/Client.luau';
    fs.mkdirSync(path.dirname(path.join(root,script)),{recursive:true});
    fs.mkdirSync(path.dirname(path.join(root,src)),{recursive:true});
    fs.writeFileSync(path.join(root,src),'button.Name = "FacilityTab_" .. id\nbutton:SetAttribute("SelectedTab", selected)\n');
    fs.writeFileSync(path.join(root,script),JSON.stringify([{type:'luau',code:"local b=gui:FindFirstChild('FacilityTab_tech',true)\nassert(b:GetAttribute('SelectedTab'),'QA_NAV_AFTER_TARGET_NOT_SELECTED')\nreturn 'NAV_PASS'"},{type:'capture',name:'tab'}]));
    const hash=createHash('sha256').update(fs.readFileSync(path.join(root,script))).digest('hex');
    const make=(runId,result='PASS')=>({sourceRevision:'a'.repeat(40),errors:[],log:[{step:0,out:'NAV_PASS'}],
      summary:{plannedSteps:2,completedSteps:2,plannedFrames:1,capturedFrames:1,abortedEarly:false},
      consoleCapture:{captured:true,errors:[]},
      autopilotEvidence:{runId,scriptPath:script,scriptSha256:hash,result,sourceTreeMatch:true,
        steps:[{step:0,type:'luau',status:'PASS'},{step:1,type:'capture',status:'PASS'}]}});
    const failure=make('30001','FAIL');
    failure.errors=['step0:E:AssistantCommand:2: QA_NAV_AFTER_TARGET_NOT_SELECTED'];
    failure.log=[]; failure.summary.abortedEarly=true;failure.autopilotEvidence.steps[0].status='FAIL';
    const apply=(ledger,r,now)=>learn({ledger,reports:{[game]:r},signals:{[game]:parseReport(r,root)},now});
    const ledger=apply(emptyLedger(),failure,1);
    const order=Object.values(ledger.orders).find(o=>o.kind==='ui');
    assert.ok(order);
    assert.equal(order.qaStep,0);
    assert.equal(order.sourceFile,src);
    for(const mutate of [
      r=>r.autopilotEvidence.sourceTreeMatch=false,
      r=>r.autopilotEvidence.scriptSha256='b'.repeat(64),
      r=>r.autopilotEvidence.scriptPath='other.json',
      r=>r.autopilotEvidence.steps[0].status='SKIPPED',
      r=>r.autopilotEvidence.steps.pop(),
      r=>r.log=[],
      r=>r.consoleCapture.errors.push({type:'studio-console-error',signature:'error'}),
      r=>r.summary.completedSteps=1,
      r=>r.autopilotEvidence.result='FAIL'
    ]) {
      const r=make('30002');mutate(r);
      assert.equal(apply(ledger,r,2).orders[order.fingerprint].resolvedAt,undefined);
    }
    assert.equal(apply(ledger,make('30002'),2).orders[order.fingerprint].resolvedAt,2);
  } finally {fs.rmSync(root,{recursive:true,force:true});}
});


test('격리 실패 복구는 기존 공식 실행만 요청하고 중복 및 바뀐 정본을 차단한다',async()=>{
  const {syncRecovery}=await import('../tools/vibe-autopilot.mjs');
  const {createHash}=await import('node:crypto');
  const {default:os}=await import('node:os');
  const {default:path}=await import('node:path');
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-recovery-'));
  try {
    const script='roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-fixture.json';
    fs.mkdirSync(path.dirname(path.join(root,script)),{recursive:true});
    fs.writeFileSync(path.join(root,script),'[]');
    const hashes=Object.fromEntries(['roblox-games/mare-essentia','company-learning/platform-release-roadmap.json','company-learning/company-log-map.json','company-learning/company-architecture-map.json','company-learning/security-immune-system.json'].map(p=>[p,'a'.repeat(40)]));
    const sha='b'.repeat(40),head='c'.repeat(40);
    const incoming={action:'REPLAY_CANONICAL',runId:'12345',attempt:1,head,base:sha,main:sha,hashes,script,scriptSha256:createHash('sha256').update('[]').digest('hex')};
    const calls=[];
    let changed=false,attempt=1;
    const exec=(cmd,args)=>{
      const line=args.join(' ');
      if(cmd==='git') return {status:0,stdout:line==='rev-parse HEAD'?sha:changed?'d'.repeat(40):'a'.repeat(40)};
      if(line.includes('branches/main')) return {status:0,stdout:sha};
      if(line.includes('/actions/runs/12345')) return {status:0,stdout:JSON.stringify({run_attempt:attempt,head_sha:head,head_repository:{full_name:'hans1177/jaewoon-games'},path:'.github/workflows/devloop-studio.yml',status:'completed',conclusion:'failure'})};
      calls.push(line);return {status:0,stdout:''};
    };
    const opts={root,exec,run:true};
    const now=Date.now(),ledger=emptyLedger();
    assert.equal(syncRecovery(ledger,incoming,1,now,opts).reason,'WAITING_FOR_STUDIO');
    assert.equal(calls.length,0);
    assert.match(syncRecovery(ledger,null,0,now+1,opts).reason,/REQUESTED:REPLAY_CANONICAL/);
    assert.equal(calls.length,1);
    assert.match(calls[0],/devloop-studio.yml\/dispatches/);
    assert.ok(calls[0].includes('inputs[script]='+script));
    assert.equal(syncRecovery(ledger,incoming,0,now+360000,opts).handled,false);
    assert.equal(calls.length,1);
    changed=true;
    const stale=emptyLedger();
    syncRecovery(stale,incoming,0,now,opts);
    assert.equal(stale.syncRecoveries['12345:1'].status,'UNRESOLVED_SOURCE_CHANGED');
    assert.equal(calls.length,1);
    changed=false;
    const retry=emptyLedger();
    assert.match(syncRecovery(retry,{...incoming,action:'RETRY_INFRA'},0,now,opts).reason,/REQUESTED:RETRY_INFRA/);
    assert.match(calls[1],/run rerun 12345 --failed/);
    attempt=2;
    const twice=emptyLedger();
    syncRecovery(twice,{...incoming,action:'RETRY_INFRA'},0,now,opts);
    assert.equal(twice.syncRecoveries['12345:1'].status,'UNRESOLVED_RETRY_NOT_ELIGIBLE');
    assert.equal(calls.length,2);
  } finally {fs.rmSync(root,{recursive:true,force:true});}
});


test('소유자 수동 Studio 요청은 지정된 기존 검사만 선택하고 공용 대기열과 간격을 지킨다', () => {
  const now = Date.now(), ledger = emptyLedger();
  ledger.tasks['mare-essentia:ui'] = {lastAt: now-600000, lastSha: heads['mare-essentia'], lastResult: 'CLEAN', runs:1};
  const input = {signals:none, ledger, now, heads, gameId:'mare-essentia', manualKind:'ui'};
  assert.equal(decide(input).picks[0].kind,'ui');
  assert.equal(decide(input).picks.length,1);
  assert.equal(decide({...input, queued:1}).picks.length,0);
  assert.equal(decide({...input, queued:NaN}).picks.length,0);
  assert.equal(decide({...input, manualKind:'constructor'}).picks.length,0);
  assert.equal(decide({...input, manualKind:'../../other'}).picks.length,0);
  assert.equal(decide({...input, heads:{}}).picks.length,0);
  assert.equal(decide({...input, gameId:'fantasy-survival'}).picks.length,0);
  assert.equal(decide({...input, ledger:{...ledger,lastDispatchAt:now-1000}}).picks.length,0);
  assert.ok(dispatchPlan(decide(input).picks[0]).includes('inputs[script]='+GAMES['mare-essentia'].scripts.ui));
  const y=fs.readFileSync('.github/workflows/vibe-autopilot.yml','utf8');
  assert.match(y,/issue_comment:\s*\n\s*types: \[created\]/);
  assert.match(y,/github.run_attempt == 1 && github.actor == 'hans1177'/);
  assert.match(y,/github.event.comment.user.id == 229349415/);
  assert.match(y,/github.event.comment.user.type == 'User' && github.event.comment.author_association == 'OWNER'/);
  assert.match(y,/ref: \$\{\{ github.event_name == 'issue_comment' && 'main'/);
  assert.match(y,/STUDIO_MANUAL_REQUEST=QUEUE_UNVERIFIED/);
  assert.match(y,/STUDIO_MANUAL_REQUEST=DEFERRED_MAIN_MOVED/);
  assert.ok(y.includes('git checkout --detach "$latest"'));
  assert.ok(y.includes('STUDIO_MANUAL_REQUEST=MAIN_REFRESHED'));
  assert.ok(y.includes('git diff --quiet "$previous" "$latest" -- .github/workflows/vibe-autopilot.yml tools/vibe-autopilot.mjs'));
  assert.ok(y.includes('rm -f build/reports/mare-essentia.json'));
  assert.ok(y.includes('for attempt in 1 2 3; do'));
  assert.ok(y.includes('git diff --quiet "$latest" "$current" -- . \':(exclude)roblox-games/mare-essentia/assets-wanted.json\''));
  assert.ok(y.includes('STUDIO_MANUAL_REQUEST=UNRELATED_QUEUE_CHANGE'));
  assert.ok(y.includes('if [[ "$ready" != true ]]; then'));
  assert.ok(y.indexOf('git checkout --detach "$latest"') < y.indexOf('node tools/company-shared-context.mjs'));
  assert.doesNotMatch(y,/run:.*\$\{\{ github.event.comment.body/);
});


test('수동 댓글 누락 복구는 최신 소유자 요청만 선택하고 과거·수정·중복 요청을 차단한다', () => {
  const now=Date.parse('2026-12-03T01:00:00Z'), at=new Date(now-60000).toISOString();
  const row=(id,body,extra={})=>({id,body,created_at:at,updated_at:at,
    user:{login:'hans1177',id:229349415,type:'User'},author_association:'OWNER',issue_url:'https://api.github.com/repos/hans1177/jaewoon-games/issues/16816',...extra});
  const ledger=emptyLedger(), old=row(7352315546,'/studio-run');
  const first=row(7352315547,'/studio-run'), latest=row(7352315548,'/studio-run ui');
  const unauthorized=row(7352315549,'/studio-run',{author_association:'MEMBER'});
  const edited=row(7352315550,'/studio-run',{updated_at:new Date(now).toISOString()});
  const bad=row(7352315551,'/studio-run constructor');
  const expired=row(7352315552,'/studio-run',{created_at:new Date(now-3600001).toISOString(),updated_at:new Date(now-3600001).toISOString()});
  assert.deepEqual(selectManualRequest([old,first,latest,unauthorized,edited,bad,expired],ledger,now),{id:latest.id,kind:'ui'});
  assert.deepEqual(selectManualRequest([first],ledger,now),{id:first.id,kind:'health'});
  assert.equal(selectManualRequest([row(7352315553,'/studio-run ui\n')],ledger,now),null);
  assert.equal(selectManualRequest([row(7352315554,'/studio-run',{issue_url:'https://api.github.com/repos/hans1177/jaewoon-games/issues/16817'})],ledger,now),null);
  assert.equal(selectManualRequest([old,first,latest,unauthorized,edited,bad,expired],{...ledger,manualRequestId:latest.id},now),null);
  assert.equal(selectManualRequest([first],{...ledger,manualRequestId:'invalid'},now),null);
  const y=fs.readFileSync('.github/workflows/vibe-autopilot.yml','utf8');
  assert.ok(y.includes('issues/16816/comments?per_page=100'));
  assert.ok(y.includes('AUTOPILOT_MANUAL_ID='));
  assert.ok(y.includes('node tools/company-shared-context.mjs'));
  const source=fs.readFileSync('tools/vibe-autopilot.mjs','utf8');
  assert.ok(source.indexOf('STUDIO_MANUAL_REQUEST=CLAIMED id=')<source.indexOf("const r = spawnSync('gh', dispatchPlan(p)"));
});


test('central registered asset review runs at the end of canonical full QA in one session', () => {
  const root = 'roblox-games/mare-essentia/tools/devloop/studio-scripts/';
  const full = JSON.parse(fs.readFileSync(root+'mare-qa-click.json','utf8'));
  const probe = JSON.parse(fs.readFileSync(root+'mare-poselab.json','utf8'));
  const finalPlay = full.findIndex(s=>s.code?.includes('STUDIO_1000_FINAL_STATE_PASS'));
  const central = full.findIndex(s=>s.code?.includes('REVIEW_REGISTERED_ONLY_READY'));
  assert.ok(finalPlay>=0 && central>finalPlay,'기존 실플레이 검사 이후 중앙검수 시작');
  assert.ok(full[central].code.includes('REVIEW_STUDIO_ONLY') && full[central].code.includes('folder.Name="PoseLab"'));
  const cleanup=full.findIndex(s=>s.code?.includes('REVIEW_STAGE_CLEANED'));
  assert.ok(cleanup>central,'중앙검수 정리 필수');
  // 실제 회차 47044830786: 검수 중 새 세계 사건 GUI가 60장에 덮여 나왔다.
  assert.match(full[central].code,/local reviewHiddenGuis=\{\}/);
  const renderGuard=full[central].code.split('run:BindToRenderStep("MareShot"')[1];
  assert.ok(renderGuard.includes('for _,g in reviewPlayerGui:GetChildren()') && renderGuard.includes('g.Enabled=false'));
  assert.ok(full[cleanup].code.indexOf('UnbindFromRenderStep("MareShot")') < full[cleanup].code.indexOf('g.Enabled=true'));
  assert.ok(full[cleanup].code.includes('_G.ReviewHiddenGuis=nil'));
  // 실제 회차 47054033417: 중복 0건이나 114장 중 대부분 검수 불가능한 밤 화면.
  assert.ok(full[central].code.includes('local reviewLightTarget={ClockTime=12,Brightness=2.5'));
  assert.ok(full[central].code.includes('reviewLightSaved[k]=reviewLighting[k]'));
  assert.ok(renderGuard.includes('if reviewLighting[k]~=v then reviewLighting[k]=v end'));
  assert.ok(renderGuard.includes('cam.Focus=subject:GetBoundingBox()'));
  assert.ok(full[cleanup].code.indexOf('UnbindFromRenderStep("MareShot")')<full[cleanup].code.indexOf('lighting[k]=v'));
  assert.ok(full[cleanup].code.includes('_G.ReviewLightingSaved=nil'));
  for (let i=central+1;i<cleanup;i++) {
    if (full[i].type!=='capture' || !full[i].name?.startsWith('review_')) continue;
    const previous=full[i-1].type==='wait'?full[i-2]:full[i-1];
    assert.equal(previous.type,'luau');
    assert.ok(previous.code.includes('REVIEW_GUI_OCCLUSION:'),full[i].name+' 화면층 가림 검사 누락');
  }
  assert.ok(!probe.some(s=>s.name?.startsWith('review_')||s.code?.includes('REVIEW_REGISTERED_ONLY_READY')));
  const allCaptures = full.filter(s=>s.type==='capture').map(s=>s.name);
  assert.equal(new Set(allCaptures).size, allCaptures.length);
  const review=full.slice(central,cleanup+1);
  assert.ok(full.every((row,i)=>!row.name?.startsWith('review_') || (i>central && i<cleanup)),'중앙검수 사진은 시작·정리 사이에 존재해야 한다');
  const captures = review.filter(s => s.type === 'capture').map(s => s.name);
  assert.equal(new Set(captures).size, captures.length);
  for (const culture of ['china_female','china_male','korea_female','colonial_female','nordic_female','nordic_male']) {
    for (const view of ['front','side','back','face','idle','walk','run','attack','hurt']) assert.ok(captures.includes('review_resident_'+culture+'_'+view));
  }
  for (const group of ['naval','town','castle','interior','terrain','cargo','relics','monsters','animals']) assert.ok(captures.some(n=>n.startsWith('review_'+group+'_')));
  const source = fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/DevChecks.luau','utf8');
  assert.ok(source.includes('REVIEW_STUDIO_ONLY'));
  assert.ok(source.includes('REVIEW_REGISTERED_MODEL_MISSING'));
  assert.ok(!JSON.stringify(review).includes('APPROVED_SOURCE_VISUAL_FIT'));
});

test('36척 Studio 검사는 기기 유형 대신 실측 품질을 사용하고 일반·경량 모델을 모두 검증한다', () => {
  const steps = JSON.parse(fs.readFileSync(GAMES['mare-essentia'].scripts.ships, 'utf8'));
  const groups = steps.filter(s => s.code?.includes('SHIP_V5_RENDER_FALLBACK'));
  const portScene = fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau', 'utf8');
  assert.match(portScene, /\(visualQuality or Pose\.visualTier\(\)\) <= 2/);
  assert.equal(steps.length, 24);
  assert.equal(groups.length, 7);
  assert.equal(steps.filter(s => s.type === 'capture').length, 7);
  for (const {code} of groups) {
    assert.match(code, /local tier=Pose\.visualTier\(\)/);
    assert.match(code, /local expected=if tier<=2 then mobile else full/);
    assert.doesNotMatch(code, /TouchEnabled/);
    assert.match(code, /PS\.makeShip\(folder,bp\.id,pos\)/);
    assert.match(code, /local otherTier=if tier<=2 then 3 else 2/);
    assert.match(code, /PS\.makeShip\(folder,bp\.id,pos,nil,otherTier,true\)/);
    assert.ok(code.includes('SHIP_EXACT_VARIANT_MISMATCH'));
    assert.ok(code.includes('SHIP_EXACT_VARIANT_LENGTH'));
    assert.ok(code.includes('other:Destroy()'));
    assert.ok(code.includes('SHIP_MODEL_NOT_A_REAL_MESH'));
    assert.ok(code.includes('SHIP_V5_RENDER_FALLBACK'));
  }
});

