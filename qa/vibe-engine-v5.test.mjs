// [바이브 엔진 v5] 코드 함정·글자·묶음 정리·실패 이유·사진 검토·영향 미리보기·그림판 정보표·자동 플레이·저장 호환·불안정 시험
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync, spawnSync } from 'node:child_process';
const rd = (p) => fs.readFileSync(p, 'utf8');
const game = rd('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau');
test('코드 함정 검사: 실제 사고 모양을 잡고, 지금 저장소엔 0건', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'pit-'));
  const f = path.join(dir, 'a.luau');
  fs.writeFileSync(f, 'local img, off, size = H.portraitFor and H.portraitFor({})\nlocal a, b = x, y and f()\nlocal ok, v = pcall(function() return H.a and H.a() end)\n');
  const r = spawnSync('python3', ['tools/devloop/luau_pitfalls.py', f]);
  const out = r.stdout.toString();
  assert.match(out, /a\.luau:1:/);
  assert.doesNotMatch(out, /a\.luau:2:|a\.luau:3:/);
  const all = spawnSync('python3', ['tools/devloop/luau_pitfalls.py']);
  assert.equal(all.status, 0, all.stdout.toString().slice(-600));
});
test('화면 글자 검사: 네모 기호·받침 뒤 를, 지금 저장소엔 0건', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'txt-'));
  const f = path.join(dir, 'b.luau');
  fs.writeFileSync(f, 'local a = "선장님를 도와"\nlocal b = "다음 ▸"\nlocal c = "선장을 도와 ▶"\n');
  const out = spawnSync('python3', ['tools/devloop/text_check.py', f]).stdout.toString();
  assert.match(out, /님를/);
  assert.match(out, /▸/);
  assert.doesNotMatch(out, /b\.luau:3:/);
  assert.equal(spawnSync('python3', ['tools/devloop/text_check.py']).status, 0);
});
test('묶음 사이 정리·실패 이유·검토판 첨부·시간 초과 재시도', () => {
  const q = rd('tools/devloop/studio_queue.py');
  assert.match(q, /DevCall','ResetUI'/);
  assert.match(q, /STUDIO_MCP_TOOL_TIMEOUT/);
  assert.match(q, /def attach_sheet\(tag, path, rid\)/);
  assert.match(game, /H\.devCalls\.ResetUI = function\(\)/);
  assert.match(game, /g:SetAttribute\("MareOverlay", true\)/);
  assert.match(game, /H\.overlayBoot = false/);
  const r = rd('tools/devloop/studio_report.py');
  assert.match(r, /def failure_reason\(src, repo\)/);
  assert.match(r, /실행 실패 이유/);
  assert.match(rd('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau'), /AddTag\(fig, "MareResident"\)/);
});
test('사진 검토 답·장부 반영·영향 미리보기', () => {
  assert.match(rd('tools/devloop/review_answer.py'), /🔎 사진 검토/);
  assert.match(rd('tools/devloop/verify_ledger.py'), /△ 판정만\(사진 미검토\)/);
  assert.match(rd('tools/devloop/impact_preview.py'), /깨질 시험/);
});
test('그림판 칸 정보표와 코드의 칸 번호가 맞는다', () => {
  const spec = JSON.parse(rd('roblox-games/mare-essentia/docs/data/atlas_spec.json')).sheets;
  for (const m of game.matchAll(/\{ "([a-z_]+)", (\d+) \}/g)) {
    const sheet = spec['companions_' + m[1]];
    if (!sheet) continue;
    assert.ok(Number(m[2]) < sheet.cols * sheet.rows, `${m[1]} 칸 ${m[2]} 은 그림판 밖`);
  }
  assert.match(game, /return 1024 \/ 1344/);
  assert.equal(Math.abs(spec.companions_mediterranean.scale - 1024 / 1344) < 0.001, true);
  const nations = game.match(/crew_nations = \{([^}]*)\}/)[1].match(/"n_\w+"/g).length;
  assert.ok(nations <= spec.crew_nations.cols * spec.crew_nations.rows);
});
test('자동 플레이 로봇·저장 호환·불안정 시험', () => {
  const bot = JSON.parse(rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-playbot.json'));
  const codes = bot.map((s) => s.code || '').join('\n');
  for (const a of ["'Buy'", "'Sell'", "'WaitDay'", "'Sail'"]) assert.ok(codes.includes(a), a);
  assert.ok(bot.some((s) => s.type === 'capture' && s.expect));
  assert.ok(fs.existsSync('roblox-games/mare-essentia/tests/save_fixtures.luau'));
  assert.match(rd('roblox-games/mare-essentia/tests/run.sh'), /save_compat\.test\.luau/);
  assert.match(rd('tools/devloop/flaky_finder.py'), /불안정/);
  assert.match(rd('AGENTS.md'), /바이브 엔진 v5/);
});
