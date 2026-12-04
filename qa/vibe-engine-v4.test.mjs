// [바이브 엔진 v4] 우편함·바뀐 파일로 고르기·게임 시각 고정·오류 기록·성능·손 물건 자동 맞춤·쌓인 작업·고정값·쪼개기 계획·장부·요약
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
const rd = (p) => fs.readFileSync(p, 'utf8');
const ps = rd('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau');
test('우편함·자동 고르기', () => {
  const q = rd('tools/devloop/studio_queue.py');
  assert.match(q, /if a\.get\("enqueue"\):/);
  assert.match(q, /if a\.get\("drain"\):/);
  assert.match(q, /import studio_pick/);
  const map = JSON.parse(rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/_map.json'));
  for (const r of map.rules) for (const s of r.scripts) assert.ok(fs.existsSync(`roblox-games/mare-essentia/tools/devloop/studio-scripts/${s}`), s);
});
test('게임 시각 고정: 속성으로 시각·날짜, 촬영 중에도 적용', () => {
  assert.match(ps, /local function portDayIndex\(\): number/);
  assert.match(ps, /GetAttribute\("PortClockHour"\)/);
  assert.match(ps, /if type\(pinnedHour\) == "number" and not workspace:GetAttribute\("VoyageActive"\) then Lighting\.ClockTime = pinnedHour % 24 end/);
  assert.doesNotMatch(ps, /local dayIndex = math\.floor\(\(os\.clock\(\) - PORT_CLOCK_EPOCH/);
  const shots = rd('roblox-games/mare-essentia/tools/devloop/studio_shots.py');
  assert.match(shots, /def clock_step\(hour=None, day=None\)/);
  assert.match(shots, /def timelapse_steps\(/);
});
test('오류 기록 판정·성능 예산', () => {
  assert.match(rd('tools/devloop/studio_report.py'), /def console_check\(src, repo\)/);
  assert.ok(fs.existsSync('tools/devloop/console_noise.txt'));
  const chk = rd('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/DevChecks.luau');
  assert.match(chk, /function C\.perf\(\)/);
  assert.match(chk, /C\.ui, C\.readable, C\.props, C\.joints, C\.feet, C\.inside, C\.perf/);
});
test('손 물건 자동 맞춤: 도구류 긴 축·창은 세워 들기', () => {
  assert.match(ps, /held:SetAttribute\("PropAutoFit", "long-axis"\)/);
  assert.match(ps, /patrol = \{ "Relics", "weapon-spear".*"tool", Vector3\.yAxis \}/);
  assert.match(ps, /local toV = spec\[7\] or Vector3\.new\(0, 0, -1\)/);
});
test('쌓인 작업·고정값 찾기·쪼개기 계획·장부·요약', () => {
  assert.match(rd('tools/devloop/restack.py'), /blob\("origin\/main", f\) == blob\(parent_sha, f\)/);
  assert.match(rd('tools/devloop/pin_doctor.py'), /did not match the regular expression/);
  assert.ok(fs.existsSync('roblox-games/mare-essentia/docs/GAME_CLIENT_SPLIT.md'));
  assert.match(rd('tools/devloop/verify_ledger.py'), /🎬 Studio 확인/);
  assert.match(rd('tools/devloop/daily_summary.py'), /import verify_ledger/);
  assert.match(rd('AGENTS.md'), /바이브 엔진 v4/);
});
test('쪼개기 계획 도구가 실제로 표를 만든다', () => {
  const out = execFileSync('python3', ['tools/devloop/client_sections.py']).toString();
  assert.match(out, /\| 순서 \| 구역 \|/);
});


test('전체 메뉴 연결과 주민·마을 실화면 검사는 기존 Studio 경로에서 실행한다',()=>{
 const root='roblox-games/mare-essentia/tools/devloop/studio-scripts/';
 const menu=JSON.parse(rd(root+'mare-menus.json'));
 const names=menu.filter(s=>s.type==='capture').map(s=>s.name);
 assert.equal(names.filter(n=>n.startsWith('m_')).length,20);
 const canonical=['route','diplomacy','trade','market','harbor','quest','explore','battle','war','gwent','status','yard','crew','tech','scholar','codex'];
 for(const tab of [...canonical,'map','board','recruit','encyclopedia']) assert.ok(names.includes('m_'+tab),tab);
 for(const tab of canonical) {assert.ok(names.includes('link_'+tab),tab);assert.ok(menu.some(s=>s.type==='click_from_luau'&&s.label?.endsWith('_to_'+tab)),tab);}
 assert.ok(menu.some(s=>s.code?.includes('MENU_AUDIT_COUNT')));
 for(const file of ['mare-resident-life.json','mare-houses-check.json']) {
  const script=JSON.parse(rd(root+file));
  assert.ok(script.filter(s=>s.code?.includes('PS.build({')).every(s=>s.code.includes('PORT_CAPTURE_BUILD_FAILED')));
 }
 const map=JSON.parse(rd(root+'_map.json'));
 assert.ok(map.rules.find(r=>r.match.includes('**/Game.client.luau')).scripts.includes('mare-menus.json'));
 assert.ok(map.rules.find(r=>r.match.includes('**/PortScene.luau')).scripts.includes('mare-houses-check.json'));
 const auto=rd('.github/workflows/studio-autoqa.yml');
 for(const marker of ['candidate=HOUSES','candidate=RESIDENTS','HOUSES) script=','RESIDENTS) script=']) assert.ok(auto.includes(marker),marker);
});
