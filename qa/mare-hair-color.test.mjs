// [주민 머리색] 기존 색상 팔레트 및 헤어·수염 공통 적용/장식 보호 회귀
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const pose = fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau', 'utf8');
const spec = fs.readFileSync('roblox-games/mare-essentia/docs/residents/OUTFIT_SPEC.md', 'utf8');
test('문화권과 노년 팔레트 및 기존 공통 색상값을 보존한다', () => {
  assert.match(pose, /local palette = if EUROPEAN_DETAIL_CULTURES\[outfit\.culture\] then hairPalette else darkPalette/);
  assert.match(pose, /outfit\.age == "elder" then Color3\.fromRGB\(179, 174, 163\)/);
  assert.match(pose, /model:SetAttribute\("NpcHairTint", outfit\.hairColor\)/);
});
test('수염을 포함한 hair_ 자산은 동일한 색상값과 배율을 공유한다', () => {
  assert.match(pose, /local hairAsset = string\.sub\(assetName, 1, 5\) == "hair_"/);
  assert.equal((pose.match(/hairTint:Lerp\(Color3\.new\(1, 1, 1\), 0\.12\)/g) || []).length, 3);
  assert.equal((pose.match(/local hairTint = model:GetAttribute\("NpcHairTint"\)/g) || []).length, 3);
  assert.match(pose, /part\.MaterialVariant == "" and string\.sub\(assetName, 1, 5\) == "hair_" then\s+local hairTint = model:GetAttribute\("NpcHairTint"\)\s+if typeof\(hairTint\) == "Color3" and not protectedHairPart then/);
  assert.match(pose, /if hairAsset and not protectedHairPart then/);
  assert.equal((pose.match(/if explicitHairFiber or pale then/g) || []).length, 2);
  assert.match(pose, /if npcOutfit and explicitHairFiber and hair then/);
});
test('장식과 미분리 문화권 모델은 자동 색상 및 무텍스처 보정에서 제외한다', () => {
  assert.match(pose, /hairPartName:find\("hair_fiber_", 1, true\)/);
  assert.match(pose, /hairPartName:find\("hair_trim_", 1, true\)/);
  assert.match(pose, /or \(assetName == cultureHair and not explicitHairFiber\)/);
  assert.match(pose, /elseif protectedHairPart then[^\n]*\n[^\n]*\n\s*elseif not textured and not jobProp/);
  assert.match(spec, /hair_fiber_<역할>/);
  assert.match(spec, /hair_trim_<역할>/);
  assert.match(spec, /색상별 중복 모델은 만들지 않는다/);
});

test('문화권별 기본 헤어 8슬롯은 기존 원본을 공유하고 자체 등록 헤어가 우선이다', () => {
  const block = pose.slice(pose.indexOf('local NPC_SHARED_CULTURE_HAIR = {'), pose.indexOf('local NPC_REGISTERED_HAIR = {'));
  const expected = {
    creole: ['hair_swahili_male', 'short', 'hair_swahili_female', 'bun'],
    pacific: ['hair_hanse_male', 'long', 'hair_hanse_male', 'long'],
    stone: ['hair_hanse_male', 'long', 'hair_colonial_female', 'long'],
    tropic: ['hair_seasia_male', 'short', 'hair_med_female', 'bun'],
  };
  const rows = [...block.matchAll(/(\w+) = \{ male = \{ "([^"]+)", "([^"]+)" \}, female = \{ "([^"]+)", "([^"]+)" \} \}/g)];
  assert.deepEqual(Object.fromEntries(rows.map(row => [row[1], row.slice(2)])), expected);
  assert.equal(new Set(rows.flatMap(row => [row[2], row[4]])).size, 6);
  const select = pose.slice(pose.indexOf('local cultureSlots = {}'), pose.indexOf('local mobileEssentials = nil', pose.indexOf('local cultureSlots = {}')));
  assert.match(select, /year >= 1500 and year < 1800/);
  assert.match(select, /name ~= "hair_beard"/);
  assert.ok(select.indexOf('local variant = alt .. suffix') < select.indexOf('local ownHair ='));
  assert.match(select, /if not \(AssetIds\["People\/" .. alt\] and ownHair and ownHair:IsA\("Model"\)\) then/);
  assert.match(select, /if choice and AssetIds\["People\/" .. choice\[1\]\] and sharedModel and sharedModel:IsA\("Model"\) then\s+alt = choice\[1\]\s+sharedCultureHairStyle = choice\[2\]/);
  assert.match(select, /if alt and AssetIds\["People\/" .. alt\] and loaded and loaded:IsA\("Model"\) then/);
  assert.match(select, /if slot then cultureSlots\[alt\] = name else cultureHair = alt end/);
  assert.equal((pose.match(/if assetName == cultureHair and sharedCultureHairStyle then hairStyle = sharedCultureHairStyle end/g) || []).length, 2);
  assert.match(pose, /height = \(height or 5\.8\) \* 0\.62/);
  assert.match(spec, /총 418개 논리 착용 슬롯/);
  assert.match(spec, /동일한 원본 파일·등록 키를 공유/);
});

test('수염 6종은 등록 및 실제 로드 확인 후 별도 얼굴 슬롯으로 선택한다', () => {
  const fit = pose.slice(pose.indexOf('local NPC_BEARD_FIT = {'), pose.indexOf('local NPC_CULTURE_BEARD = {'));
  for (const name of ['hair_mustache','hair_goatee','hair_beard_long','hair_beard_curly','hair_beard_split','hair_beard_coiled']) assert.ok(fit.includes(name+' = {'));
  const selection = pose.slice(pose.indexOf('local beardPersona ='), pose.indexOf('-- [주민 기본복 유지]'));
  assert.match(selection, /model:GetAttribute\("Age"\) ~= "child"/);
  assert.match(selection, /AssetIds\["People\/" \.\. choice\] and loaded and loaded:IsA\("Model"\)/);
  assert.match(selection, /if not selected and detailAllowed and AssetIds\["People\/hair_beard"\]/);
  assert.match(pose, /local beardFit = NPC_BEARD_FIT\[assetName\]/);
  assert.match(pose, /not beardFit and assetName ~= cultureHair/);
  assert.match(pose, /elseif npcOutfit and beardFit then/);
  assert.match(pose, /NpcVisibleBeardMesh/);
  assert.match(pose, /not NPC_BEARD_FIT\[string.match\(worn.Name/);
});

test('기존 장신구는 가시 헤어·허리 복장 경계와 제한된 이동량만 사용한다', () => {
  const layer = pose.slice(pose.indexOf('-- [기존 장신구 층 간격]'), pose.indexOf('for _, part in parts do', pose.indexOf('-- [기존 장신구 층 간격]')));
  assert.ok(layer.includes('target.CFrame:ToObjectSpace(skinCf)') && layer.includes('target.CFrame:ToObjectSpace(layerCf)'));
  assert.ok(layer.includes('not layer.Name:find("hair_beard", 1, true)'));
  assert.ok(layer.includes('mesh.LocalTransparencyModifier < 0.95'));
  assert.match(layer, /math\.abs\(delta\.X\) < skinExtent\.X \+ extent\.X and math\.abs\(delta\.Y\) < skinExtent\.Y \+ extent\.Y\s+and math\.abs\(delta\.Z\) < skinExtent\.Z \+ extent\.Z/);
  assert.ok(layer.includes('penetration + 0.02') && layer.includes('axisSize * (if boneName == "Head" then 0.08 else 0.18)'));
  assert.ok(!layer.includes(':Destroy()') && !layer.includes('Instance.new'));
  for (const width of [0.6, 1, 1.5]) for (const limit of [0.08, 0.18]) {
    for (const penetration of [0.005, 0.08, 0.5]) {
      const shift = Math.min(penetration + 0.02, width * limit);
      assert.ok(shift > 0 && shift <= width * limit);
    }
  }
});
test('왕관은 실제 가시 모델일 때만 기본 모자를 숨기고 사라지면 복구한다', () => {
  assert.match(pose, /for _, name in \{ "R15Asset_cc0_crown_Head", "R15Asset_cc0_crown_ornate_Head" \} do/);
  assert.match(pose, /if crownVisible then\s+piece\.Transparency = 1\s+elseif featherVisible then\s+piece\.Transparency = if piece:GetAttribute\("NpcHatCrown"\) == true then 0 else 1\s+else\s+piece\.Transparency = 0/);
});
