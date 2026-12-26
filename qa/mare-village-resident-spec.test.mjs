// [마을·주민 상세 규격] 2026-11-28 오너: "마을 구획·구도·건물 배치·주민 복장·헤어 — 구현? 프롬프트? 더 디테일하게"
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia';
const pose = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/Pose.luau`, 'utf8');
const scene = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/PortScene.luau`, 'utf8');
const readFirst = fs.readFileSync(`${root}/docs/READ_FIRST.md`, 'utf8');
test('문화권 전용 옷·머리 이름이면 자동으로 입힌다', () => {
  assert.match(pose, /alt = "outfit_" \.\. culture \.\. "_" \.\. slot/);
  assert.match(pose, /alt = "hair_" \.\. culture \.\. "_" \.\. gender/);
  assert.match(pose, /cultureSlots\[assetName\] ~= nil/);
  assert.match(pose, /assetName ~= cultureHair/);
  assert.match(pose, /if cultureVisible then model:SetAttribute\("NpcCultureOutfit", culture\)/);
});
test('규격 문서: 코드 실측 좌표·판정 기준·파일 이름', () => {
  const lay = fs.readFileSync(`${root}/docs/VILLAGE_LAYOUT_SPEC.md`, 'utf8');
  assert.match(scene, /local CENTRAL_PLAZA_RADIUS = 26/);
  assert.ok(lay.includes('(−6, 0, 0)') && lay.includes('반지름 26'));
  assert.ok(lay.includes('PropOverlapHidden') && lay.includes('NpcRouteBlocked'));
  const out = fs.readFileSync(`${root}/docs/residents/OUTFIT_SPEC.md`, 'utf8');
  for (const c of ['brick','britain','china','colonial','creole','desert','france','hanse','iberia','italy','japan','korea','malabar','med','nordic','ottoman','pacific','seasia','stone','swahili','tropic','wafrica']) assert.ok(out.includes(`| ${c}`) || out.includes(`| ${c}(`), c);
  assert.ok(readFirst.includes('VILLAGE_LAYOUT_SPEC.md') && readFirst.includes('OUTFIT_SPEC.md'));
});

test('기존 장신구 문화권 제한과 모바일 고밀도 모자 생략', () => {
  assert.match(pose, /local accessoryAllowed = npcOutfit and type\(year\) == "number" and year >= 1500 and year < 1800/);
  assert.match(pose, /and professionAccessory or \(accessoryAllowed and NPC_REGISTERED_ACCESSORY\[profile\]\)/);
  assert.match(pose, /local cc0Choices = accessoryAllowed and profession/);
  assert.match(pose, /npcOutfit and assetName == "acc_feather_hat" and UserInputService.TouchEnabled\s+and detailLimit == 3 and model:FindFirstChild\("Hat"\)/);
  const lod = pose.slice(pose.indexOf('-- [기존 고밀도 모자]'), pose.indexOf('-- [모바일 원거리] 소형 직업 도구'));
  assert.ok(lod.includes('part.LocalTransparencyModifier = 1') && lod.includes('lodHidden += 1') && !lod.includes(':Destroy()'));
});
test('기존 머리 장식과 배지의 경계 기반 장착 계산', () => {
  assert.match(pose, /hairOffsetY = math.max\(hairOffsetY, 0.30 \+ ext.Y \* 0.5 \/ target.Size.Y\)/);
  assert.match(pose, /hairOffsetY = math.max\(hairOffsetY, 0.20 \+ ext.Y \* 0.5 \/ target.Size.Y\)/);
  assert.match(pose, /hairOffsetZ = math.min\(hairOffsetZ, -0.5 - \(ext.Z \* 0.5 \+ 0.02\) \/ target.Size.Z\)/);
  for (const headY of [0.6, 1, 1.4]) for (const height of [0.1, 0.5, 1.2]) {
    for (const [offset, clearance] of [[0.14, 0.30], [0.37, 0.30], [0.32, 0.20]]) {
      const y = Math.max(offset, clearance + height * 0.5 / headY);
      assert.ok(y - height * 0.5 / headY >= clearance - 1e-9);
    }
  }
  for (const depth of [0.6, 1, 1.4]) for (const thickness of [0.1, 0.3, 0.5]) {
    const z = Math.min(-0.66, -0.5 - (thickness * 0.5 + 0.02) / depth);
    assert.ok(z * depth + thickness * 0.5 <= -depth * 0.5 - 0.02 + 1e-9);
  }
});


test('모바일 주민 실제 3/4/99 단계에 맞는 거리·프레임 전환 경계와 초상화 보호', () => {
  assert.match(pose, /if model\.Parent:IsA\("WorldModel"\) then\s+detailLimit = 99/);
  assert.ok(pose.includes('distance > (if previous == 3 then 70 else 85)'));
  assert.ok(pose.includes('mobileDetailFps < 38 and distance > (if previous == 3 then 38 else 48)'));
  assert.ok(pose.includes('mobileDetailFps >= (if previous == 99 then 48 else 52)'));
  assert.ok(pose.includes('distance <= (if previous == 99 then 36 else 26)'));
  assert.ok(!pose.includes('if previous > 2 then 85 else 70'));
  assert.ok(!pose.includes('if previous == 2 then 26 else 36'));
  // 소스 조건의 경계 사례: 실제 Luau 장착/프레임 측정과 별개인 정적 회귀.
  const tier = (prev,d,f,portrait=false) => portrait ? 99 : d>(prev===3?70:85) || (f<38 && d>(prev===3?38:48)) ? 3 : f>=(prev===99?48:52) && d<=(prev===99?36:26) ? 99 : 4;
  assert.equal(tier(4,80,60),4);
  assert.equal(tier(4,86,60),3);
  assert.equal(tier(3,80,60),3);
  assert.equal(tier(3,69,60),4);
  assert.equal(tier(4,45,35),4);
  assert.equal(tier(3,45,35),3);
  assert.equal(tier(4,30,60),4);
  assert.equal(tier(4,25,52),99);
  assert.equal(tier(99,35,49),99);
  assert.equal(tier(99,37,60),4);
  assert.equal(tier(99,25,47),4);
  assert.equal(tier(3,100,20,true),99);
});

test('동아시아 주택은 기단·기와 준비 후 배치하고 실패하면 서양식 집 대신 재시도한다', () => {
  const start = scene.indexOf('if style.kit == "eastasia" then');
  const kit = scene.slice(start, scene.indexOf('-- [대륙 실루엣]', start));
  assert.ok(kit.includes('FindFirstChild("eastasia-base")'));
  assert.ok(kit.includes('FindFirstChild("eastasia-roof")'));
  assert.ok(kit.includes('for _, component in kitParts do component:Destroy() end'));
  assert.ok(kit.includes('return nil -- 동아시아 원본 로드 실패'));
  assert.ok(!kit.includes('"Town", "house"'));
  assert.ok(scene.includes('entry.attempted = false; homeRefresh.pending = true'));
});

test('동아시아 등록 복장과 건축 부재는 기존 장착·로딩 경로에서 우선한다', () => {
  const loader = fs.readFileSync(`${root}/src/ServerScriptService/AssetLoader.server.luau`, 'utf8');
  assert.ok(loader.includes('["Town/eastasia-base"] = true, ["Town/eastasia-roof"] = true'));
  assert.ok(loader.includes('elseif item.culture and activeCultures[item.culture] then 1'));
  assert.ok(pose.includes('culture == "korea" or culture == "china" or culture == "japan"'));
  assert.ok(pose.includes('cultureSlots[alt] = "outfit_vest"'));
  assert.ok(pose.includes('mobileEssentials[cultureSlots[spec[1]]] = true'));
  assert.ok(pose.includes('table.insert(missing, "regional_upper_" .. culture .. ":pending")'));
});
