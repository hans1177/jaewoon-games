// [바이브 엔진 v7] 선박·몹 제작 돕기 (2026-11-29 오너: "선박 몹 제작 중 … 바이브 도움되는 기능 … 모두 적용")
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
const rd = (p) => fs.readFileSync(p, 'utf8');
const G = 'roblox-games/mare-essentia';
const chk = rd(`${G}/src/ReplicatedStorage/Shared/DevChecks.luau`);
const scripts = `${G}/tools/devloop/studio-scripts`;

test('모양·연결 검사: 배 조립 · 몹 관절/발 · 맞는 범위', () => {
  assert.match(chk, /function C\.ship\(m: Model, tag: string\?\)/);
  assert.match(chk, /"떨어진조각"/);
  assert.match(chk, /axis=%s/); // (v9) 긴 축은 기록만(게임이 X축으로 돌려 놓음), 다른 배와 다르면 odd
  assert.match(chk, /function C\.ships\(/);
  assert.match(chk, /function C\.mobs\(\)/);
  assert.match(chk, /판정작음x/);
  assert.match(chk, /"무기떨어짐"/);
  // 뼈대 표준(ANIMAL_RIG_MOTION 1·2절): 몸 구조 7종 필수 뼈 · 50개 이하 · Root 발밑 · -Z 정면 · 애니 이름
  assert.match(chk, /function C\.rig\(m: Model, tag: string\?\)/);
  assert.match(chk, /SERPENT = \{ "Root", "Body1", "Body6", "Body12"/);
  assert.match(chk, /local ANIM_NEED = \{ "Idle", "Walk", "Attack", "Hit", "Death" \}/);
  // 게임 코드는 건드리지 않는다: 기본 도형 시각물(Part) 만들지 않음
  const stage = chk.split('function C.stageShip')[1].split('\nend\n')[0];
  assert.doesNotMatch(stage, /Instance\.new\("Part"\)/);
  assert.match(stage, /m\.Parent = old[\s\S]*PreloadAsync\(meshes/);
  assert.match(stage, /groupName == "Animals" and originalMax > 64/);
  assert.match(stage, /m:ScaleTo\(originalScale \* 16 \/ originalMax\)/);
  assert.match(stage, /reviewMax > 0 and reviewMax <= 16\.1/);
  assert.match(stage, /REVIEW_ANIMAL_SCALE_FAILED/);
  assert.match(stage, /old:SetAttribute\("ReviewOriginalSize", originalSize\)/);
  assert.ok(stage.includes('CFrame.new(Vector3.new(0, 600, 4000) - center) * importedPivot'));
  assert.ok(stage.includes('if groupName == "Animals" then Vector3.new(0, 0, -1) else pivot.LookVector'));
  assert.ok(stage.includes('if groupName == "Animals" then Vector3.xAxis else pivot.RightVector'));
  assert.match(stage, /originalSize=/);
  assert.ok(stage.indexOf('m = src:Clone()') < stage.indexOf('m:ScaleTo('));
  assert.ok(stage.indexOf('m:ScaleTo(') < stage.indexOf('m.Parent = old'));
  for (const size of [[256.977,923.503,690.524],[226.910,155.485,161.328]]) {
    const scale = 16 / Math.max(...size);
    assert.ok(Math.abs(Math.max(...size.map(n => n * scale)) - 16) < 1e-8);
    assert.ok(Math.hypot(...size.map(n => n * scale)) * 0.6 / Math.sin(Math.PI * 25 / 180) < 40);
  }
  assert.match(stage, /local deadline = os\.clock\(\) \+ 8/);
  assert.match(stage, /while not ready and os\.clock\(\) < deadline/);
  assert.match(stage, /REVIEW_MESH_LOAD_FAILED/);
  assert.match(stage, /old:Destroy\(\)\s*error\("REVIEW_MESH_LOAD_FAILED/);
  assert.match(stage, /ShotCF", shot\)[\s\S]*task\.wait\(0\.45\)[\s\S]*RenderStepped:Wait\(\)/);
  assert.match(stage, /REVIEW_CAMERA_NOT_SETTLED/);
  assert.ok(stage.indexOf('REVIEW_CAMERA_NOT_SETTLED') < stage.indexOf('return "REVIEW_REGISTERED_ONLY'));
  assert.match(stage, /if old then old:Destroy\(\) end\s*if not \(src and src:IsA\("Model"\)\)/);
});

test('사진 자동 촬영: 배 사진첩 2판 · 몹 동작 사진', () => {
  for (const f of ['mare-ship-gallery-1.json', 'mare-ship-gallery-2.json', 'mare-mob-check.json']) {
    const s = JSON.parse(rd(`${scripts}/${f}`));
    assert.ok(s.some((x) => x.type === 'capture'), f);
    for (const x of s) if (x.code) assert.doesNotMatch(x.code, /--/, `${f}: 한 줄 코드 안 -- 는 뒤를 주석으로 만든다`);
  }
  const all = [...JSON.parse(rd(`${scripts}/mare-ship-gallery-1.json`)), ...JSON.parse(rd(`${scripts}/mare-ship-gallery-2.json`))];
  const ids = new Set([...rd(`${G}/src/ReplicatedStorage/Shared/AssetIds.luau`).matchAll(/"Naval\/([a-z_]+)-v5"/g)].map((m) => m[1]));
  const shot = new Set(all.filter((x) => x.type === 'capture').map((x) => x.name.replace(/^ship_/, '')));
  for (const id of ids) assert.ok(shot.has(id), `등록된 배 ${id} 사진 없음 → gen_ship_mob_scripts.py 다시 돌리기`);
});

test('전투 미리 돌리기 · 수치 튐 · 등록 빠짐', () => {
  const sim = rd(`${G}/tests/naval_sim.luau`);
  assert.match(sim, /너무 센 배/);
  assert.match(sim, /수치 튐/);
  assert.match(sim, /괴물 모델 없음/);
  const need = spawnSync('python3', ['tools/devloop/mob_assets.py']).stdout.toString();
  assert.match(need, /배·몹 만들 것 목록/);
  assert.match(rd(`${G}/tests/run.sh`), /naval_sim\.luau/);
});

test('렉 · 몹 행동 기록 · 자동 연결', () => {
  assert.match(chk, /function C\.crowd\(\)/);
  assert.match(chk, /function C\.mobTrace\(seconds: number\?\)/);
  assert.match(chk, /왔다갔다/);
  const map = JSON.parse(rd(`${scripts}/_map.json`));
  const has = (glob, script) => map.rules.some((r) => r.match.includes(glob) && r.scripts.includes(script));
  assert.ok(has('**/Ships.luau', 'mare-ship-gallery-1.json'));
  assert.ok(has('**/NavalBattle.luau', 'mare-ship-gallery-2.json'));
  assert.ok(has('**/FieldScene.luau', 'mare-mob-check.json'));
  const out = spawnSync('python3', ['tools/devloop/ship_mob_table.py']).stdout.toString();
  assert.match(out, /배·몹 점검표/);
});

test('실물 촬영 경계의 가능한 상한과 최소 수치 여유를 검증하고 실제 화면 기준을 유지한다', () => {
  const stage = chk.split('function C.stageShip')[1].split('\nend\n')[0];
  assert.match(stage, /local fitMargin = math\.max\(0\.0001, size\.Magnitude \* 0\.000001, distance \* 0\.000001\)/);
  assert.match(stage, /distance \+= fitMargin\s+local boundLeft, boundRight, boundBottom, boundTop = frameBounds\(distance\)/);
  assert.match(stage, /assert\(boundLeft <= boundRight and boundBottom <= boundTop,[^\n]+\)\s+for _ = 1, 24 do/);
  assert.match(stage, /end\s+distance \+= fitMargin\s+local left, right, bottom, top = frameBounds\(distance\)/);
  assert.match(stage, /assert\(left <= right and bottom <= top/);
  assert.match(stage, /assert\(on and v\.Z > 0, "REVIEW_OBJECT_CLIPPED:/);
  assert.match(stage, /coverage >= 0\.55 and coverage <= 0\.85/);
});

