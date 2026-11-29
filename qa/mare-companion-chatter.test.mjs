// [동료 잡담 팝업] 초상 옆 대사: 개인사·농담·분야·교역·의뢰·메인 이야기 (2026-11-29 오너 지시)
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia';
const talk = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/CompanionChatter.luau`, 'utf8');
const game = fs.readFileSync(`${root}/src/StarterPlayer/Game.client.luau`, 'utf8');
const spec = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/Specialties.luau`, 'utf8');
test('시작 국가 첫 동료 15명 모두 개인 대사(개인사·농담·분야·교역·메인)', () => {
  const ids = [...spec.matchAll(/id = "(n_[a-z_]+)"/g)].map((m) => m[1]);
  assert.ok(ids.length >= 15);
  for (const id of ids) {
    const block = talk.split(`\t${id} = {`)[1];
    assert.ok(block, `${id} 개인 대사 없음`);
    const body = block.split('\n\t},')[0];
    for (const k of ['history', 'joke', 'field', 'trade', 'main']) assert.match(body, new RegExp(`${k} = \\{`), `${id}.${k}`);
  }
});
test('모든 동료 역할이 역할 묶음에 연결', () => {
  const roles = new Set([...spec.matchAll(/role = "([^"]+)"/g)].map((m) => m[1]));
  for (const r of roles) assert.ok(talk.includes(`["${r}"] =`) || talk.includes(`\t${r} = "`) || talk.includes(` ${r} = "`), `역할 ${r}`);
});
test('상황 대사: 의뢰·메인·교역(싸게/팔기/추세)·항구', () => {
  for (const k of ['Quest', 'MainQuest', 'TradeCheap', 'TradeSell', 'TradeTrend', 'Port', 'Discipline']) assert.match(talk, new RegExp(`T\\.${k} = \\{`));
});
test('화면: 초상+말풍선·눌러서 다음·창/장면 중 숨김·개발 호출', () => {
  const c = game.split('[동료 잡담 팝업')[1].split('-- 개발 캡처용: 로컬에서 "DevCall"')[0];
  assert.match(c, /root\.Name = "CompanionChatter"/);
  assert.match(c, /H\.portraitFor\(\{ key = "comp:"/);
  assert.match(c, /not main\.Visible and not newGameMode and not inField and not sailingNow/);
  assert.match(c, /rng:NextInteger\(75, 140\)/);
  assert.match(c, /"Chatter"/);
  assert.match(c, /ReducedMotionEnabled/);
});

test('동료 대화는 선장 정보 바로 아래에 배치하고 화면 크기에 맞춰 다시 배치한다', () => {
  const c = game.split('[동료 잡담 팝업')[1].split('-- 개발 캡처용: 로컬에서 "DevCall"')[0];
  assert.match(c, /root\.AnchorPoint = Vector2\.new\(0, 0\)/);
  assert.match(c, /local card = H\.hudCard/);
  assert.match(c, /local y = pos\.Y \+ card\.AbsoluteSize\.Y \+ 6/);
  assert.match(c, /root\.Position = UDim2\.fromOffset\(x, y\)/);
  assert.match(c, /vp\.X < 600 or vp\.Y < 500/);
  assert.match(c, /gui:GetPropertyChangedSignal\("AbsoluteSize"\)/);
});
test('항구 추종 동료만 제외하고 영입 및 지상 전투 동료는 보존한다', () => {
  const port = game.split('syncScene = function()')[1].split('pcall(PortScene.build, {')[1].split('}, function(tab, facility)')[0];
  assert.match(port, /companions = \{\}/);
  assert.doesNotMatch(game.split('syncScene = function()')[1].split('pcall(PortScene.build')[0], /crewIds/);
  assert.match(game, /if c\.joined and #allyNames < 2 then/);
});
