import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const pose = readFileSync(process.env.MARE_POSE_TEST_SOURCE ?? new URL('../roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau', import.meta.url), 'utf8');

test('resident rear hair correction is exact-asset scoped and excludes beards and non-residents', () => {
  const orientation = pose.match(/local RESIDENT_BACK_HAIR_YAW = \{([^}]+)\}/)?.[1] ?? '';
  assert.deepEqual([...orientation.matchAll(/(\w+)\s*=\s*math\.pi/g)].map((m) => m[1]), ['hair_sailor_ponytail', 'hair_low_bun']);
  assert.match(pose, /local hairYaw = if npcOutfit and boneName == "Head" and not beardFit\s+then RESIDENT_BACK_HAIR_YAW\[assetName\] or 0 else 0/);
  assert.match(pose, /\* CFrame\.Angles\(0, hairYaw, 0\) \* CFrame\.Angles\(math\.rad\(spec\[9\] or 0\), 0, 0\)\) \* bounds:ToObjectSpace\(skin:GetPivot\(\)\)/);
});

test('visible registered hair is required before the candidate displaces the fallback', () => {
  const selection = pose.slice(pose.indexOf('local preferred = NPC_REGISTERED_HAIR[profile]'), pose.indexOf('local equipped = model:FindFirstChild(slotName)'));
  assert.match(selection, /AssetIds\["People\/" \.\. choice\] and residentWearableReady\(loaded\) then\s+candidate = choice/);
  for (const key of ['hair_long', 'hair_buns']) assert.ok(selection.includes('residentWearableReady(people and people:FindFirstChild("' + key + '"))'));
});

test('weather coat and its low-detail slot wait for a visible compatible source', () => {
  assert.match(pose, /local coatReady = AssetIds\["People\/outfit_coat"\] ~= nil\s+and residentWearableReady/);
  assert.match(pose, /GetAttribute\("NpcWeatherLayer"\) == "outer_coat"\s+and coatReady then/);
  assert.match(pose, /GetAttribute\("PortWinterCoat"\) == true\s+and coatReady/);
  assert.match(pose, /if mobileEssentials and coatReady and model:GetAttribute\("NpcWeatherLayer"\)/);
});

test('the worn hat, not the preview selection, prevents a duplicate fallback hat', () => {
  assert.match(pose, /skin:SetAttribute\("ResidentRegionalHeadwear", true\)/);
  assert.match(pose, /equipped:SetAttribute\("ResidentRegionalHeadwear", true\)/);
  assert.match(pose, /GetAttribute\("ResidentRegionalHeadwear"\) == true and residentWearableReady\(worn\)/);
  assert.match(pose, /if crownVisible or regionalVisible then\s+piece.Transparency = 1/);
});
