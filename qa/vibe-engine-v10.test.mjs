// [바이브 엔진 v10] 검사의 검사 (2026-11-29 오너: "게속 엔진 고도화")
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const rd = (p) => fs.readFileSync(p, 'utf8');
const rep = rd('tools/devloop/studio_report.py');

test('모두 실패면 검사 자체를 의심한다', () => {
  assert.match(rep, /len\(rs\) >= 5 and all\(r == "FAIL" for r in rs\)/);
  assert.match(rep, /검사 자체 의심/);
});

test('확인된 헛경보 장부: 실패로 세지 않고 따로 보인다', () => {
  const fa = JSON.parse(rd('tools/devloop/false_alarms.json'));
  assert.ok(fa.items.every((it) => it.check && it.match && it.why && it.since));
  for (const it of fa.items) new RegExp(it.match); // 정규식이 깨지지 않음
  assert.match(rep, /"KNOWN"/);
  assert.match(rep, /🟡 헛경보/);
});

test('같은 스크립트 같은 단계 반복 실패를 알린다', () => {
  assert.match(rep, /def repeated_abort\(reasons, script_path, run_id, steps=None\)/);
  assert.match(rep, /abort_history\.jsonl/);
  assert.ok(rep.includes('BATCH \\d+/\\d+ ([\\w.-]+)'));
});

test('vibe_check CI 흉내: 같은 임시 폴더·단계 출력·if 조건·PR 파일 목록 대역', () => {
  const v = rd('tools/devloop/vibe_check.py');
  for (const k of ['"GITHUB_OUTPUT": out_file', 'outputs.get(m.group(1)', '/pulls/local/files', '"RUNNER_TEMP": temp']) assert.ok(v.includes(k), k);
});

test('실제 화면 전후 비교는 유일한 촬영 번호와 화면 비율을 보존한다', () => {
  assert.match(rep, /len\(before\.get\(key, \[\]\)\) != 1 or len\(after\.get\(key, \[\]\)\) != 1/);
  assert.ok(rep.includes('old.width * new.height != new.width * old.height'));
  assert.ok(rep.includes('ImageOps.pad(im, (480, 270)'));
  assert.ok(rep.includes('전후 비교 미확인'));
  assert.ok(rep.includes('"review_sheet", "timeline_"'));
  assert.ok(rep.includes('return 1 if (bad or failed or reasons) else 0'));
});
test('주민 시간 경과는 실제 여섯 시각의 고유 사진만 표시하고 실시간 녹화와 구분한다', () => {
  assert.ok(rep.includes('life_timelapse_(065|095|125|155|185|215)-0'));
  assert.ok(rep.includes('len(timeline) == 6 and all(len(v) == 1 for v in timeline.values())'));
  assert.ok(rep.includes('for key in sorted(timeline)'));
  assert.ok(rep.includes('실시간 녹화·모션 검증 아님'));
  assert.ok(rep.includes('os.remove(timeline_path)'));
});

test('공용 Studio 대기는 수동·후보·모션까지 보호하고 수요 장부만으로 새 촬영을 만들지 않는다', () => {
  const workflow = rd('.github/workflows/studio-autoqa.yml');
  const pushPaths = workflow.slice(workflow.indexOf('    paths:'), workflow.indexOf('  schedule:'));
  assert.doesNotMatch(pushPaths, /- 'roblox-games\/mare-essentia\/assets-wanted\.json'/);
  for (const path of ['assets-registered.json', 'approved-assets.json', 'assets/**', 'src/**', 'default.project.json']) {
    assert.ok(pushPaths.includes("'roblox-games/mare-essentia/" + path + "'"), path);
  }
  const guard = workflow.slice(workflow.indexOf('# [공용 실행기 대기 보호]'), workflow.indexOf('# [배정 기회 보존]'));
  for (const state of ['queued', 'pending', 'requested', 'waiting']) assert.ok(guard.includes('.status == "' + state + '"'), state);
  assert.doesNotMatch(guard, /head_branch|display_title|head_sha ==/);
  assert.match(guard, /if \[ -n "\$shared_waiting" \]; then[\s\S]*?STUDIO_SHARED_QUEUE_RETAINED[\s\S]*?exit 0/);
  const final = workflow.slice(workflow.indexOf('# [최종 대기 확인]'), workflow.indexOf('# [단일 Studio 검사]'));
  assert.match(final, /for state in queued pending requested waiting; do/);
  assert.match(final, /gh api --paginate/);
  assert.match(final, /\|\| exit 1/);
  assert.match(final, /if \[ -n "\$shared_waiting" \]; then[\s\S]*?exit 0/);
  assert.ok(workflow.indexOf('# [최종 대기 확인]') < workflow.lastIndexOf('gh workflow run devloop-studio.yml'));
});


// [실제 촬영 중복 회귀] 서로 다른 시설 사진이 같은 바이트면 실패하며 오류 원본은 보존한다.
test('서로 다른 시설의 동일 화면은 촬영 성공이 아니다', () => {
  const workflow = rd('.github/workflows/devloop-studio.yml');
  const start = workflow.indexOf('const frameHashes = new Map(');
  const end = workflow.indexOf('const previousDir =', start);
  assert.ok(start >= 0 && end > start);
  const source = workflow.slice(start,end);
  const run = new Function('frameIntegrity','digest','path','out','deep',source+'\nreturn {frameIntegrity,duplicateGroups,duplicateSceneFrames};');
  const names = ['tab_map-0.jpg','tab_yard-0.jpg','tab_battle-0.jpg','failure_step_53-0.jpg','ui_main_menu_icons-0.jpg','tab_trade-0.jpg'];
  const rows = names.map(name=>({name,status:'PASS'}));
  const result = run(rows, file=>file==='tab_trade-0.jpg'?'b':'a',{join:(_dir,name)=>name},'',true);
  assert.equal(result.duplicateSceneFrames,4);
  assert.equal(result.duplicateGroups[0].conflicting,true);
  assert.deepEqual(result.frameIntegrity.map(row=>row.status),['FAIL','FAIL','FAIL','PASS','FAIL','PASS']);
  const legitimate = run([{name:'tab_route-0.jpg',status:'PASS'},{name:'tab_route-1.jpg',status:'PASS'},{name:'failure_step_8-0.jpg',status:'PASS'}],()=> 'same',{join:(_dir,name)=>name},'',true);
  assert.equal(legitimate.duplicateSceneFrames,0);
  assert.equal(legitimate.duplicateGroups[0].conflicting,false);
  assert.match(workflow,/captures\.some\(name => frameIntegrity\.find/);
  assert.match(workflow,/STUDIO_SCREENSHOT_DUPLICATE_SCENE/);
});

// [촬영 원본 보존] GitHub 응답이 비거나 실패해도 보관 단계가 예외로 중단되지 않는다.
test('메인 조회 실패는 촬영 원본을 보존하며 최신 승인만 차단한다', () => {
  const workflow = rd('.github/workflows/devloop-studio.yml');
  const lookup = workflow.split('    $mainResponse = & gh api "repos/$env:GITHUB_REPOSITORY/branches/main"');
  assert.equal(lookup.length, 3);
  for (const block of lookup.slice(1)) {
    assert.ok(block.indexOf('$mainLookupExit = $LASTEXITCODE') < block.indexOf('$null -ne $mainResponse'));
    assert.ok(block.indexOf('$null -ne $mainResponse') < block.indexOf('([string]$mainResponse).Trim()'));
    assert.ok(block.includes('if ($mainLookupExit -ne 0 -or $currentMain -cnotmatch'));
  }
  const archive = workflow.slice(workflow.indexOf("# [촬영 소스 증거]"));
  assert.ok(archive.includes("$env:STUDIO_MAIN_FRESHNESS = 'UNVERIFIED'"));
  assert.ok(archive.includes("$qaSignature = 'STUDIO_SOURCE_REVISION_' + $env:STUDIO_MAIN_FRESHNESS"));
  assert.ok(archive.indexOf("STUDIO_MAIN_FRESHNESS=") < archive.indexOf("fs.writeFileSync(path.join(out, 'checks.json')"));
  assert.ok(lookup[1].includes("throw 'STUDIO_MAIN_SHA_UNVERIFIED'"));
});

test('촬영 워크플로 루트와 SHA 정규식은 중복 삽입 없이 완전해야 한다', () => {
  const workflow = rd('.github/workflows/devloop-studio.yml');
  const root = workflow.split(/\r?\n/).filter(line => /^\S/.test(line) && !line.startsWith('#'));
  assert.deepEqual(root.map(line => line.split(':')[0]), ['name','run-name','on','permissions','concurrency','jobs']);
  assert.equal(workflow.split('\n  workflow_dispatch:').length, 2);
  assert.equal(workflow.split("if ($mainLookupExit -ne 0 -or $currentMain -cnotmatch '^[a-f0-9]{40}$')").length, 3);
  assert.equal(workflow.split("const frameHashes = new Map(").length, 2);
  assert.equal(workflow.split("fs.writeFileSync(path.join(out, 'checks.json')").length, 2);
});
