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
  assert.match(ps, /ResidentLife\.walkPace\(lifeNeeds, w\.life\)/);
  assert.match(ps, /ResidentLife\.urge\(lifeNeeds, routine/);
  assert.match(ps, /bb\.Name = "ResidentBubble"/);
  assert.match(ps, /click\.Name = "ResidentClick"/);
  assert.match(ps, /ResidentBubblesAll/);
  // 새 길을 만들지 않고 검사된 4곳만 쓴다
  assert.match(ps, /local stops = \{ home = home, work = w\.morning, market = w\.market, evening = w\.evening \}/);
});
test('세부 일과(방대한 스케줄): 취미·가족·문화 습관·그날 사건·다음 일정', () => {
  for (const f of ['L.HOBBIES', 'L.FAMILY', 'L.JOB_PHASES', 'L.JOB_TRADE', 'CULTURE_HABITS', 'function L.detail', 'function L.dayEvent', 'function L.agenda', 'function L.nextOf', 'function L.agendaText']) assert.ok(life.includes(f), f);
  assert.match(ps, /w\.lifeRows, w\.lifeEvent = ResidentLife\.agenda\(w\.life, w\.lifeTimes, weekday, dayIndex\)/);
  assert.match(ps, /ResidentLife\.kindsFor\(routine, w, w\.lifeRow\)/);
  assert.match(ps, /SetAttribute\("ResidentAgenda"/);
  assert.match(ps, /다음: %s/);
});
test('세부 일과 동작은 모두 실제 Pose 동작', () => {
  const kinds = new Set();
  for (const blk of [life.split('L.HOBBIES = {')[1].split('\n}')[0], life.split('L.JOB_PHASES = {')[1].split('\n}')[0], life.split('L.JOB_TRADE = {')[1].split('\n}')[0], life.split('local POOLS = {')[1].split('\n}')[0], life.split('local CULTURE_HABITS = {')[1].split('\n}')[0], life.split('L.SUBJOBS = {')[1].split('\n}\n')[0]]) {
    for (const m of blk.matchAll(/kinds = \{([^}]*)\}|\{ "[^"]+", \{([^}]*)\} \}/g)) for (const k of (m[1] || m[2]).matchAll(/"([a-z_]+)"/g)) kinds.add(k[1]);
  }
  assert.ok(kinds.size > 40, String(kinds.size));
  for (const k of kinds) assert.ok(pose.includes(`kind == "${k}"`), `Pose 에 ${k} 없음`);
});
test('세부 직업: 마을 발전도에 따라(항구 단계·경제 단계)', () => {
  assert.match(life, /function L\.subjob\(job: string, lvl: number, seed: number\)/);
  assert.match(ps, /math\.clamp\(math\.floor\(tonumber\(nextSim and nextSim\.stage\) or lvl\), 1, 5\)/);
  assert.match(ps, /SetAttribute\("ResidentJob", life\.subName or duty\.job\)/);
  for (const j of ['"빵 굽는 사람"', '"대장장이"', '"은행가"', '"인쇄공"', '"지도 제작자"', '"의원"', '"훈장"']) assert.ok(life.includes(j), j);
});
test('활동 소품: 동작마다 등록 소품을 손·몸 관절에 붙이고 바꿀 땐 투명도만', () => {
  const assets = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/AssetIds.luau`, 'utf8');
  const block = ps.split('local ACTIVITY_PROP = {')[1].split('\n}')[0];
  const used = [...block.matchAll(/\{ "(Relics|Cargo|Naval)", "([a-z0-9-]+)", "(RightHand|LeftHand|UpperTorso)"/g)];
  assert.ok(used.length >= 30, String(used.length));
  for (const m of used) assert.ok(assets.includes(`["${m[1]}/${m[2]}"]`), `미등록 소품 ${m[1]}/${m[2]}`);
  for (const m of used) assert.ok(pose.includes(`kind == "`) , 'pose');
  assert.match(ps, /joint\.Part0, joint\.Part1 = mount, mesh/);
  assert.match(ps, /if w\.life then\n\t+setActivityProp\(w, kind\)/);
  assert.match(ps, /and not w\.propShown/);
  assert.match(ps, /local PROP_RACK_MAX = if UserInputService\.TouchEnabled then 2 else 4/);
});
test('주민 말풍선 대화: 이야기 동작일 때만, 3.5초 말하고 쉬기, 정보 말풍선과 겹치지 않음', () => {
  assert.match(life, /function L\.speechLine\(p, routine: string, kind: string\?, event: string\?, slot: number\): string\?/);
  assert.match(ps, /sb\.Name = "ResidentSpeech"/);
  assert.match(ps, /not \(w\.bubble and w\.bubble\.Enabled\)/);
  assert.match(ps, /local turn = slot % 3 == math\.floor\(w\.phase or 0\) % 3/);
  assert.match(ps, /if w\.speech and w\.speech\.Enabled then w\.speech\.Enabled = false end/);
});

test('모바일 착용 실제 3/4/99 단계의 거리 완충 및 기존 무료 장신구 지연 로드', () => {
  assert.match(pose, /elseif distance > \(if previous == 3 then 70 else 85\)\s+or \(mobileDetailFps < 38 and distance > \(if previous == 3 then 38 else 48\)\) then/);
  assert.match(pose, /elseif mobileDetailFps >= \(if previous == 99 then 48 else 52\)\s+and distance <= \(if previous == 99 then 36 else 26\) then/);
  const detail = (previous, fps, distance) => distance > (previous === 3 ? 70 : 85)
    || (fps < 38 && distance > (previous === 3 ? 38 : 48)) ? 3
    : fps >= (previous === 99 ? 48 : 52) && distance <= (previous === 99 ? 36 : 26) ? 99 : 4;
  assert.deepEqual([detail(4,60,80), detail(3,60,80), detail(3,60,69)], [4,3,4]);
  assert.deepEqual([detail(4,30,45), detail(3,30,45), detail(3,30,37)], [4,3,4]);
  assert.deepEqual([detail(4,60,30), detail(99,60,30), detail(99,60,37)], [4,99,4]);
  assert.deepEqual([detail(4,50,20), detail(99,50,20), detail(99,47,20)], [4,99,4]);
  assert.match(pose, /if model\.Parent:IsA\("WorldModel"\) then\s+detailLimit = 99/);
  assert.match(pose, /\(math\.floor\(tonumber\(model:GetAttribute\("NpcHairVariant"\)\) or 1\) % 8\) \* 0\.07/);
  const load = ps.slice(ps.indexOf('local outfitConn = people.ChildAdded:Connect'), ps.indexOf('local gearConns = {}'));
  assert.match(load, /AssetIds\["People\/" \.\. asset\.Name\]/);
  assert.match(load, /string\.sub\(asset\.Name, 1, 4\) == "cc0_"/);
  assert.match(load, /refreshOutfits\(wearable\)/);
});


test('기존 주민 촬영에서 동일 주민 거리 왕복 및 실제 가시 슬롯 증거 수집', () => {
  const steps=JSON.parse(fs.readFileSync('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-resident-life.json','utf8'));
  const records=steps.filter(s=>s.type==='luau' && s.code.includes("return 'NPC_LOD_OBSERVATION '"));
  assert.equal(records.length,4);
  for(const [i,stage,distance] of [[0,'near',20],[1,'mid',55],[2,'far',100],[3,'return',20]]) {
    assert.ok(records[i].code.includes("stage='"+stage+"',targetDistance="+distance));
    for(const marker of ['StudioResidentLodSample','observedDistance','TouchEnabled','LocalTransparencyModifier','visibleSlots','RenderStepped:Wait()','triangleCountVerified=false']) assert.ok(records[i].code.includes(marker),marker);
    assert.ok(steps.some(s=>s.type==='capture' && s.name==='life_london_lod_'+stage));
    assert.ok(steps[steps.indexOf(records[i])-1].ms>=4000);
  }
  assert.ok(steps.some(s=>s.code?.includes("return 'NPC_LOD_SAMPLE_CLEANUP'")));
  assert.ok(steps.some(s=>s.name==='life_london_close1') && steps.some(s=>s.name==='life_nagasaki_close3'));
});


test('주민 전신 촬영은 기존 머리 거리 관문 안에서 실측 전신 크기에 맞춘다',()=>{
  const steps=JSON.parse(fs.readFileSync(`${root}/tools/devloop/studio-scripts/mare-villagers.json`,'utf8'));
  assert.equal(steps.length,133);
  assert.equal(steps.filter(s=>s.type==='capture').length,30);
  const camera=steps[1].code;
  for(const token of ['(distance*19.5)^2-headDelta:Dot(headDelta)','math.min(wanted,maxOffset)','wanted/bodyDistance','workspace:Raycast(focus,offset,shotRay)']) assert.ok(camera.includes(token),token);
  const checks=steps.filter(s=>s.code?.includes('VILLAGER_CAPTURE_WRONG_TARGET'));
  assert.equal(checks.length,30);
  for(const {code} of checks) for(const token of ['headSize*20 else headSize*7','on and point.Z>0 and measured<=maxDistance','VILLAGER_CAPTURE_HEAD_CLIPPED','VILLAGER_CAPTURE_BODY_CLIPPED','distance=%.3f limit=%.3f']) assert.ok(code.includes(token),token);
  for(const [head,height] of [[1,5],[.25,5],[.5,7],[.4,6]]) {
    const dy=(height-head)/2, maxOffset=Math.sqrt(Math.max(0,(head*19.5)**2-dy**2));
    const wanted=Math.max(head*5,height*1.45), distance=Math.min(wanted,maxOffset);
    assert.ok(distance>head*.85);
    assert.ok(Math.hypot(distance,dy)<head*20);
    assert.ok(distance<=wanted);
  }
});
