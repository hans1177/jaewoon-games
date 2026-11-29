// [흥정 미니게임] 오너 확정 5종(동전·산지·저울·화물·기억) · 3판 승부 · 시간 넉넉히 · 서버 판정 (2026-11-29 갱신)
// 2026-11-29 오너: "교역 미니게임 제대로 구현. 5가지인데 시간 너무 짧고 재미도 없어."
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia';
const trade = fs.readFileSync(`${root}/src/ServerScriptService/Services/Trade.luau`, 'utf8');
const game = fs.readFileSync(`${root}/src/StarterPlayer/Game.client.luau`, 'utf8');
const view = fs.readFileSync(`${root}/src/ServerScriptService/Services/View.luau`, 'utf8');

test('서버 판정 5종·판당 4~12%·누적 최대 25%', () => {
  assert.match(trade, /function handlers\.HaggleStart\(state, p, ctx\)/);
  assert.match(trade, /function handlers\.HagglePlay\(state, p, ctx\)/);
  assert.match(trade, /function handlers\.HaggleNext\(state, p, ctx\)/);
  assert.match(trade, /local HAGGLE_GAMES = \{ "coin", "quiz", "balance", "cargo", "memory" \}/);
  assert.match(trade, /pct = math\.clamp\(pct, 0, 12\)/);
  assert.match(trade, /total = math\.min\(25, total \+ pct\)/);
  assert.match(trade, /h\.tried\[pend\.goodId\] = true/);
});

test('시간 넉넉히: 동전·퀴즈 20초, 저울 30초, 화물 45초, 기억 5초 공개+30초', () => {
  const make = trade.split('local function makeHagglePending(')[1].split('return pending')[0];
  const durations = [...make.matchAll(/pending\.duration = (\d+)/g)].map((m) => Number(m[1]));
  assert.deepEqual(durations, [20, 20, 30, 45, 35]);
  assert.match(make, /pending\.reveal = 5/);
  for (const d of durations) assert.ok(d >= 20, `너무 짧음 ${d}`);
});

test('3판 승부: 이기면 다음 판 제안, 2판째부터 지면 절반', () => {
  assert.match(trade, /nextPend\.offered = true/);
  assert.match(trade, /if pend\.offered then return false, "다음 판을 먼저 시작해요" end/);
  assert.match(trade, /local keep = math\.floor\(total \/ 2\)/);
  assert.match(trade, /pickHaggleGame\(quiz, ctx, pend\.game\)/); // 같은 게임 연속 출제 피함
});

test('화면에 정답을 보내지 않음(동전 진짜 번호·퀴즈 답)', () => {
  const pend = view.split('pending = (function()')[1].split('end)(),\n\t\t\t}')[0];
  assert.doesNotMatch(pend, /answer =|real =|quiz =/);
  assert.match(pend, /round = pend\.round or 1, total = pend\.total or 0, offered = pend\.offered == true, reveal = pend\.reveal/);
});

test('교역소 화면: 5종 화면·판 표시·한 판 더/받고 끝내기·그냥 사기', () => {
  assert.match(game, /function H\.openHaggle\(goodId, goodName, continuing\)/);
  for (const g of ['balance', 'cargo', 'memory', 'coin', 'quiz']) assert.match(game, new RegExp(`pend\\.game == "${g}"`));
  assert.match(game, /"그냥 사기"/);
  assert.match(game, /%d\/3판/);
  assert.match(game, /"받고 끝내기"/);
  assert.match(game, /"한 판 더!"/);
  assert.match(game, /H\.call\("HaggleNext", \{ goodId = goodId, stop = true \}\)/);
  assert.match(game, /local revealSec = pend\.reveal or 3/);
  assert.ok(fs.existsSync(`${root}/docs/HAGGLE_MINIGAME_BRIEF.md`));
});
