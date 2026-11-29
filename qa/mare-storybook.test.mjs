// [저널 소설처럼 읽기 + 자동 읽기] (2026-11-29 오너 지시)
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia';
const game = fs.readFileSync(`${root}/src/StarterPlayer/Game.client.luau`, 'utf8');
const nv = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/StoryNovel.luau`, 'utf8');
const book = game.split('function H.openStoryBook()')[1].split('\nend\n')[0];
test('저널 버튼과 이야기책', () => {
  assert.match(game, /지금까지의 이야기 · 소설처럼 읽기/);
  assert.match(book, /text\.Name = "StoryText"/);
});
test('소설 문장: 장면·대사·원인·행동·선택·결말·이음말', () => {
  for (const k of ['N.OPEN_PORT', 'N.OPEN_SEA', 'N.SPEAK', 'N.CAUSE', 'N.ACT', 'N.CHOSE', 'N.AFTER', 'N.BRIDGE', 'function N.questScene', 'function N.chapterOpen']) assert.ok(nv.includes(k), k);
  assert.match(book, /NV\.questScene\(q, i,/);
});
test('자동 읽기: 한 자씩·따라 내려가기·다음 장·속도·멈춤', () => {
  assert.match(book, /autoBtn = mkButton\(book, "▶ 자동 읽기"/);
  assert.match(book, /text\.MaxVisibleGraphemes = math\.floor\(shown\)/);
  assert.match(book, /page\.CanvasPosition = Vector2\.new\(0, page\.CanvasPosition\.Y \+/);
  assert.match(book, /if current < #groups then showChapter\(current \+ 1\) else stopAuto\(\) end/);
  assert.match(nv, /N\.SPEEDS = \{ \{ name = "느리게"/);
  assert.match(book, /page\.InputBegan:Connect/);
});
