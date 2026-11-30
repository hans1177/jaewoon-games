// [보스·카드배틀 궨트급·지시서 지도] 2026-11-28 오너
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia';
const sh = `${root}/src/ReplicatedStorage/Shared`;
const field = fs.readFileSync(`${sh}/FieldScene.luau`, 'utf8');
const ac = fs.readFileSync(`${sh}/ActionCombat.luau`, 'utf8');
const bosses = fs.readFileSync(`${sh}/Bosses.luau`, 'utf8');
test('지상 두목: 체력 720, 단계 4, 스킬 4종 예고 후 발동, 4단계 단단해짐', () => {
  assert.match(ac, /name = "거인 두목", hp = 720/);
  for (const id of ['wave', 'charge', 'roar', 'frenzy']) assert.ok(field.includes(`id = "${id}"`), id);
  assert.match(field, /if e\.boss then bossSkillTick\(e, now, hrp, dist\) end/);
  assert.match(field, /e\.boss and os\.clock\(\) < \(e\.armorUntil or 0\) then 0\.6 else 1/);
  assert.match(field, /SetAttribute\("FieldBossSkill", sk\.id\)/);
});
test('해상 신화 괴물: 선체 ×1.5, 스킬 4종 이상', () => {
  assert.match(bosses, /hull = 428/);
  const skillLines = [...bosses.matchAll(/skills = \{([^}]*)\}/g)].slice(1);
  for (const m of skillLines) assert.ok(m[1].split(',').length >= 4, m[1]);
});
test('지시서: 궨트급·보스·지도, 읽기 입구 연결', () => {
  for (const f of ['card_battle/MOBILE_GRADE_BRIEF.md', 'BOSS_BRIEF.md', 'BRIEF_MAP.md']) assert.ok(fs.existsSync(`${root}/docs/${f}`), f);
  const g = fs.readFileSync(`${root}/docs/card_battle/MOBILE_GRADE_BRIEF.md`, 'utf8');
  assert.ok(g.includes('Do NOT imitate Gwent'));
  const rf = fs.readFileSync(`${root}/docs/READ_FIRST.md`, 'utf8');
  for (const f of ['BRIEF_MAP.md', 'BOSS_BRIEF.md', 'MOBILE_GRADE_BRIEF.md']) assert.ok(rf.includes(f), f);
  assert.ok(fs.readFileSync('START_HERE.md', 'utf8').includes('BRIEF_MAP.md'));
});

test('지상 두목 돌진은 예고 경로·지형·벽과 공격 높이를 검사한다', () => {
  const start = field.indexOf('local bossSkillTick =');
  const end = field.indexOf('local function boulderEvent()', start);
  assert.ok(start >= 0 && end > start);
  const boss = field.slice(start, end);
  for (const token of ['c.path = { e.root.Position }', 'half - 8', 'floor.Material == Enum.Material.Water', 'floor.Normal.Y <= 0.45', 'c.obstacle.RespectCanCollide = true', 'at - previous, c.obstacle', 'for i, at in c.path do', 'cast.path[index]:Lerp', 'pos - previous, cast.obstacle', 'e.ac.stagger <= 0', 'math.abs(h.Position.Y - e.root.Position.Y) < 6', 'hurtPlayerBy(dmg * 1.2)']) assert.ok(boss.includes(token), token);
  assert.ok(boss.indexOf('if not cast.path or #cast.path < 2') < boss.indexOf('cast.path[index]:Lerp'));
  assert.ok(boss.indexOf('floor.Material == Enum.Material.Water') < boss.indexOf('table.insert(c.path, at)'));
  assert.doesNotMatch(boss, /start\.Position \+ dir \* cast\.length \* k/);
});

test('플레이어 전용 동료 호출·필살기는 독립 버튼과 기존 숙련 및 지원 판정을 사용한다', () => {
  const start = field.indexOf('// [직업 지원 파티]') >= 0 ? field.indexOf('// [직업 지원 파티]') : field.indexOf('-- [직업 지원 파티]');
  const end = field.indexOf('-- 폰: 기본 터치 조이스틱', start);
  assert.ok(start >= 0 && end > start);
  const support = field.slice(start, end);
  for (const token of ['call.Name = "FieldCompanionCall"', 'ultimate.Name = "FieldUltimate"', 'bindPress(call, function()', 'bindPress(ultimate, function()', 'choose(member, ctx, false)', 'invoke(best, skill, ctx, false)', 'support.gauge >= 60', '(pl.masteryRank or 1) < 8', 'support.ultimate < 100', 'Menu/field_call', 'Menu/field_ultimate', 'if AssetIds[key] then', 'SupportNextMember', 'FieldSupportWasReady']) assert.ok(support.includes(token), token);
  assert.ok(!support.includes('btn(status, "호출"'));
  assert.ok(!support.includes('FieldAllyCall'));
  assert.ok(field.includes('if rank > 1 and comboNow - lastMasteryComboAt >= 7'));
  assert.ok(field.includes('local rank = practiceRank(practice.xp)'));
});

test('기존 지상 두목은 역할별 승인 복식·체형·걸음을 쓰고 키와 체력 정본을 보존한다', () => {
  const appearance = field.slice(field.indexOf('local bodyType = if isBoss then'), field.indexOf('if not created and not finished then', field.indexOf('local bodyType = if isBoss then')));
  assert.match(appearance,/bossRole == "hunter" or bossRole == "bandit" then "slim"/);
  assert.match(appearance,/bossRole == "hunter" or bossRole == "bandit" then "nimble"/);
  assert.match(appearance,/bossRole == "pirate" or bossRole == "warden" then "athletic"/);
  assert.match(appearance,/bossRole == "warden" or bossRole == "looter" then "knight"/);
  assert.match(appearance,/bossRole == "mine" or bossRole == "mountain" then "brute"/);
  assert.match(appearance,/local stature = if isBoss then 7\.6/);
  assert.match(appearance,/if not isBoss and styleN == 1 then def\[2\] else style\[2\], stature/);
  assert.match(field,/individualDef\.hp = if isBoss and type\(opts\.fieldEncounter\) == "table" then opts\.fieldEncounter\.bossMaxHp else AC\.fieldEnemyMaxHp\(ac\.kind\)/);
  const pose = fs.readFileSync(sh+'/Pose.luau','utf8');
  const assets = JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8')).assets;
  for (const profile of ['pirate','knight','rogue','brute','warlord']) {
    const block = pose.match(new RegExp('\\n\\t'+profile+' = \\{([\\s\\S]*?)\\n\\t\\},'));
    assert.ok(block, profile);
    for (const [,name] of block[1].matchAll(/\{ "([^"]+)", "(?:UpperTorso|Head|RightUpperArm)"/g)) {
      assert.equal(assets['People/'+name]?.usePermissionGranted,true,name);
    }
  }
});


test('두목 8종의 승인 실물 복식·머리·장식은 서로 다르고 모바일 부착 수를 제한한다', () => {
  const pose = fs.readFileSync(sh+'/Pose.luau','utf8');
  const assets = JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8')).assets;
  const signatures = new Set();
  for (const role of ["pirate","bandit","hunter","warden","looter","caravan","mine","mountain"]) {
    const block = pose.match(new RegExp('\\n\\tboss_'+role+' = \\{([\\s\\S]*?)\\n\\t\\},'));
    assert.ok(block, role);
    const names = [...block[1].matchAll(/\{ "([^"]+)", "/g)].map(m=>m[1]);
    assert.ok(names.length >= 4 && names.length <= 5, role);
    assert.equal(new Set(names).size, names.length, role);
    signatures.add(names.slice().sort().join('|'));
    for (const name of names) {
      assert.equal(assets['People/'+name]?.usePermissionGranted,true,name);
      assert.equal(assets['People/'+name]?.license,'CC0-1.0',name);
    }
  }
  assert.equal(signatures.size,8);
  assert.ok(pose.includes('MOB_OUTFIT_PARTS["boss_" .. bossRole]'));
  const roleAt = field.indexOf('if isBoss then model:SetAttribute("FieldBossRole", bossRole) end');
  assert.ok(roleAt >= 0 && roleAt < field.indexOf('Pose.applyRegisteredMobOutfit(model)', roleAt));
  assert.ok(field.includes('if not isBoss and (mobProfile == "pirate" or mobProfile == "pirate_female")'));
});
