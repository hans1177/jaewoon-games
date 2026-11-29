// [바이브 엔진 v3] 확인 줄 묶기·커밋 고정·재사용, 자동 판정, 개발 호출 등록표, 순서대로 합치기, 새 실패만, 주민 미리 돌리기
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
const q = fs.readFileSync('tools/devloop/studio_queue.py', 'utf8');
const rep = fs.readFileSync('tools/devloop/studio_report.py', 'utf8');
const chk = fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/DevChecks.luau', 'utf8');
const game = fs.readFileSync('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau', 'utf8');
const agents = fs.readFileSync('AGENTS.md', 'utf8');
test('확인 줄: 묶기·전용 가지·재사용·중복 방지·강제 올리기 없음', () => {
  assert.match(q, /def merge_scripts\(paths, read=None\)/);
  assert.match(q, /return f"studio-run\/\{base_sha\[:12\]\}-\{h\}"/);
  assert.match(q, /if r\.get\("conclusion"\) == "success":/);
  assert.match(q, /live = \[r for r in runs_for\(tag\) if r\.get\("status"\) != "completed"\]/);
  assert.doesNotMatch(q, /"-f"\]\)\s*$/m);
  assert.doesNotMatch(q, /--force-with-lease|push.*-f"/);
  assert.doesNotMatch(fs.readdirSync('.github/workflows').join(','), /studio-queue|vibe-v3/);
});
test('묶기 결과: 사진 이름 겹치면 번호, 두 번째부터 부팅 대기 단축', () => {
  const out = execFileSync('python3', ['-c', `
import sys, json; sys.path.insert(0, 'tools/devloop')
import studio_queue as s
a=[{"type":"wait","ms":35000},{"type":"capture","name":"x"}]
m=s.merge_scripts(["a.json","b.json"], read=lambda p: a)
print(json.dumps([st.get("name") or st.get("ms") for st in m if st.get("type") in ("capture","wait")]))`]).toString();
  assert.deepEqual(JSON.parse(out), [35000, 'x', 3000, 'b2_x']);
});
test('자동 판정: 5가지 검사·CHECK 줄·보고서 집계·검토판', () => {
  for (const f of ['function C.ui', 'function C.props', 'function C.joints', 'function C.feet', 'function C.inside', 'function C.all']) assert.ok(chk.includes(f), f);
  assert.match(chk, /string\.format\("CHECK %s=%s %s"/);
  assert.match(rep, /CHECK \(\\w\+\)=\(PASS\|FAIL\)/);
  assert.match(rep, /def review_sheet\(paths, out/);
  assert.match(rep, /REVIEW\.md/);
  assert.match(rep, /return 1 if \(bad or failed\) else 0/);
});
test('개발 호출 등록표: 처리기 한 곳 + 기능 옆 등록, HudOnly 는 열린 창도 닫음', () => {
  assert.match(game, /H\.devCalls = \{\}/);
  assert.match(game, /local fn = name and H\.devCalls\[name\]/);
  for (const n of ['StoryBookSample', 'TalkCheck', 'TalkNext', 'HudOnly']) assert.match(game, new RegExp(`H\\.devCalls\\.${n} = function`));
  assert.doesNotMatch(game, /GetAttribute\("DevCall"\) == "(StoryBookSample|TalkCheck|TalkNext|HudOnly)"/);
  assert.match(game.split('H.devCalls.HudOnly = function()')[1].split('\nend\n')[0], /if main\.Visible then main\.Visible = false end/);
});
test('순서대로 합치기·새 실패만·주민 미리 돌리기·문서', () => {
  const mt = fs.readFileSync('tools/devloop/merge_train.py', 'utf8');
  assert.match(mt, /update-branch/);
  assert.match(mt, /flagged = \{i \+ 1 for i, a in enumerate\(argv\) if a\.startswith\("--"\)\}/);
  assert.match(fs.readFileSync('roblox-games/mare-essentia/tests/run.sh', 'utf8'), /Shared\/DevChecks\.luau/);
  assert.match(mt, /"merge_method": "squash"/);
  assert.ok(fs.existsSync('qa/KNOWN_FAILURES.txt'));
  assert.match(fs.readFileSync('tools/devloop/qa_new_failures.py', 'utf8'), /새 실패/);
  assert.match(fs.readFileSync('roblox-games/mare-essentia/tests/run.sh', 'utf8'), /resident_sim\.test\.luau/);
  assert.match(agents, /바이브 엔진 v3/);
});
