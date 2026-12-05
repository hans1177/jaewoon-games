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


test('동일 컴파일러의 린터 R5 범위만 중복 컴파일 제거', () => {
  const v = rd('tools/devloop/vibe_check.py');
  const lint = rd('tools/devloop/lint_luau.py');
  assert.ok(lint.includes('root + "/src"'));
  assert.ok(lint.includes('[compiler, "--null", path]'));
  assert.ok(v.includes('shutil.which("luau-compile", path=env["PATH"])'));
  assert.ok(v.includes('os.path.realpath(lint_compiler) == os.path.realpath(COMPILE)'));
  assert.ok(v.includes('if same_compiler and f.startswith("roblox-games/mare-essentia/src/"):\n            continue\n        ok &= run(f"컴파일'));
});
