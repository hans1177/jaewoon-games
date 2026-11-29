// [주민 개인 생활] 심즈처럼: 이름·성격·요일별 일정·욕구·욕구 행동·정보 말풍선 (2026-11-29 오너 지시)
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia';
const life = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/ResidentLife.luau`, 'utf8');
const ps = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/PortScene.luau`, 'utf8');
const pose = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/Pose.luau`, 'utf8');
const run = fs.readFileSync(`${root}/tests/run.sh`, 'utf8');
test('일정·욕구 모듈과 단위 테스트가 연결됨', () => {
  for (const f of ['function L.profile', 'function L.schedule', 'function L.needs', 'function L.urge', 'function L.describe']) assert.ok(life.includes(f), f);
  assert.match(run, /resident_life\.test\.luau/);
});
test('일정 동작은 모두 실제 Pose 동작', () => {
  const block = life.split('local ROUTINE_KINDS = {')[1].split('\n}')[0];
  const kinds = new Set([...block.matchAll(/"([a-z_]+)"/g)].map((m) => m[1]));
  for (const k of ['taste', 'wipe_brow', 'lean', 'gossip', 'stretch', 'yawn']) kinds.add(k);
  for (const k of kinds) assert.ok(pose.includes(`kind == "${k}"`), `Pose 에 ${k} 없음`);
});
test('항구 장면: 일정표·욕구 걸음·욕구 행동·말풍선·클릭', () => {
  assert.match(ps, /local ResidentLife = require\(script\.Parent:WaitForChild\("ResidentLife"\)\)/);
  assert.match(ps, /w\.lifeRows = ResidentLife\.schedule\(w\.life, w\.lifeTimes, weekday\)/);
  assert.match(ps, /ResidentLife\.walkPace\(lifeNeeds, w\.life\)/);
  assert.match(ps, /ResidentLife\.urge\(lifeNeeds, routine/);
  assert.match(ps, /bb\.Name = "ResidentBubble"/);
  assert.match(ps, /click\.Name = "ResidentClick"/);
  assert.match(ps, /ResidentBubblesAll/);
  // 새 길을 만들지 않고 검사된 4곳만 쓴다
  assert.match(ps, /local stops = \{ home = home, work = w\.morning, market = w\.market, evening = w\.evening \}/);
});
