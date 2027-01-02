import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const root = '../roblox-games/mare-essentia/';
const source = (name) => readFileSync(process.env['MARE_' + name.toUpperCase()] ?? new URL(root + 'src/ReplicatedStorage/Shared/' + name + '.luau', import.meta.url), 'utf8');
const pose = source('Pose');
const port = source('PortScene');
const ids = source('AssetIds');
const registry = JSON.parse(readFileSync(process.env.MARE_REGISTRY ?? new URL(root + 'assets-registered.json', import.meta.url), 'utf8')).assets;
const spawn = port.slice(port.indexOf('local function villager('), port.indexOf('-- 캐릭터(약'));

test('live port residents pass a port-specific identity and the final outfit to R15', () => {
  assert.match(spawn, /outfit\.portId = scenePortId/);
  assert.match(spawn, /format\(currentKey, outfit\.portId or "", outfit\.profession or role/);
  assert.match(spawn, /outfit\.skirt == nil then\s+outfit\.skirt = coat\s+end\s+local figure = Pose\.createR15\([\s\S]*?, outfit\)/);
  assert.match(pose, /model:SetAttribute\("NpcAssetProfile", look \.\. "_" \.\. outfit\.gender\)\s+Pose\.applyRegisteredMobOutfit\(model\)/);
});

test('an explicit no-hat resident skips actual headwear while other slots survive', () => {
  assert.match(spawn, /extra\.noHat == true then\s+outfit\.hat = nil\s+outfit\.suppressHeadwear = true/);
  assert.match(pose, /outfit\.suppressHeadwear == true then model:SetAttribute\("NpcSuppressHeadwear", true\)/);
  assert.match(pose, /if suppressHeadwear and boneName == "Head" and \(string\.sub\(assetName, 1, 4\) == "acc_"\s+or string\.sub\(assetName, 1, 4\) == "cc0_"\) then\s+continue/);
});

test('three adult port roles use two genuinely registered belt assets without replacing local styles', () => {
  const slots = pose.match(/local RESIDENT_PORT_BELT = \{([\s\S]+?)\n\}/)?.[1];
  assert.ok(slots);
  const rows = [...slots.matchAll(/(\w+) = \{ "(cc0_\w+)", "LowerTorso"/g)].map(m => m.slice(1, 3));
  assert.deepEqual(rows, [['merchant', 'cc0_pouch'], ['docker', 'cc0_satchel'], ['boatswain', 'cc0_pouch']]);
  for (const [, name] of rows) {
    const key = 'People/' + name;
    const asset = registry[key];
    assert.equal(asset.usePermissionGranted, true);
    assert.match(asset.sourceSha256, /^[a-f0-9]{64}$/);
    assert.ok(ids.includes('["' + key + '"] = ' + asset.assetId + ','));
  }
  assert.match(pose, /not accessoryAllowed and not accessory and detailLimit > 3[\s\S]{0,260}GetAttribute\("Age"\) ~= "child"/);
  assert.match(pose, /portBelt and AssetIds\["People\/" \.\. portBelt\[1\]\] and residentWearableReady\(loaded\)/);
});

// [지역 원본 대기] 실제 승인된 자산만 장착하고 서양 전투 복식이 주민 기본복으로 노출되지 않게 한다.
test('east Asian resident fallback preserves cloth and excludes western armor and court hairstyles', () => {
  assert.match(pose, /local eastCitizen = citizenCloth and not outfit\.companion/);
  assert.match(pose, /local gloved = not eastCitizen and/);
  assert.match(pose, /if eastCitizen then\s+descendant\.Color = jacket\s+descendant\.Material = Enum\.Material\.Fabric/);
  const regional = pose.slice(pose.indexOf('-- [지역 복장 대기]'), pose.indexOf('local coatReady ='));
  assert.match(regional, /male_ranger_acc_pauldron[\s\S]+table\.remove\(specs, i\)/);
  assert.match(regional, /AssetIds\["People\/" \.\. plain\] and residentWearableReady/);
  const selection = pose.slice(pose.indexOf('-- 지역 원본을 기다리는 동안'), pose.indexOf('-- [실물 등록/로드 전수]'));
  assert.ok(selection.includes('hair_low_bun') && selection.includes('hair_simpleparted'));
  assert.doesNotMatch(selection, /hair_court_curls|hair_braided_crown/);
});
test('east Asian regional hair, top and required headwear remain pending until visibly mounted', () => {
  const block = pose.slice(pose.indexOf('-- 머리·모자만 일치해도'), pose.indexOf('local activeRequired ='));
  assert.match(block, /not cultureHair or not residentWearableReady/);
  assert.match(block, /regional_hair_/);
  assert.match(block, /regionalHeadwearExpected and not residentWearableReady/);
  assert.match(block, /regional_upper_/);
  assert.match(pose, /local fullyMounted = attached == activeRequired and #missing == 0/);
});
