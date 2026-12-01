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
  assert.match(pose, /local hairTint = if npcOutfit and hairAsset and not protectedHairPart then model:GetAttribute\("NpcHairTint"\) else nil/);
  assert.equal((pose.match(/hairTint:Lerp\(Color3\.new\(1, 1, 1\), 0\.12\)/g) || []).length, 1);
  assert.match(pose, /if explicitHairFiber or pale then part\.Color = hairDye end/);
  assert.match(pose, /if hairDye and \(explicitHairFiber or paleOutfitSurface\) then surface\.Color = hairDye end/);
  assert.match(pose, /if hair and explicitHairFiber and hairDye then\s+part\.Color = hairDye/);
});
test('장식과 미분리 문화권 모델은 색상 적용 및 무텍스처 보정에서 제외한다', () => {
  assert.match(pose, /hairPartName:find\("hair_fiber_", 1, true\)/);
  assert.match(pose, /hairPartName:find\("hair_trim_", 1, true\)/);
  assert.match(pose, /or \(assetName == cultureHair and not explicitHairFiber\)/);
  assert.match(pose, /elseif not textured and not jobProp and not protectedHairPart/);
  assert.match(spec, /hair_fiber_<역할>/);
  assert.match(spec, /hair_trim_<역할>/);
  assert.match(spec, /색상별 중복 모델은 만들지 않는다/);
});
