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
