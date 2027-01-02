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

// [비공개 시험] 실제 발급 번호와 해시를 검증하고 정식 등록표를 건드리지 않는다.
test('resident private trial capture uses exact ledger identity and isolated Pose mount', () => {
  const root = new URL('../roblox-games/mare-essentia/', import.meta.url);
  const ledger = JSON.parse(readFileSync(new URL('assets-refined-pending.json',root),'utf8')).assets;
  const registry = JSON.parse(readFileSync(new URL('assets-registered.json',root),'utf8')).assets;
  const steps = JSON.parse(readFileSync(new URL('tools/devloop/studio-scripts/mare-resident-life.json',root),'utf8'));
  const server = steps.find(s=>s.ctx==='Server'&&s.code?.includes('RESIDENT_TRIAL_LOAD_OBSERVED'));
  const client = steps.find(s=>s.ctx==='Client'&&s.code?.includes('RESIDENT_TRIAL_MOUNT_OBSERVED'));
  assert.ok(server&&client);
  for (const gender of ['female','male']) {
    const name='outfit_italy_vest_'+gender,key='People/'+name,row=ledger[key];
    assert.ok(row&&row.usePermissionGranted===true&&row.activeBinding===false&&!registry[key]);
    for(const step of [server,client]) assert.ok(step.code.includes(String(row.assetId))&&step.code.includes(row.sourceSha256)&&step.code.includes('IsStudio()'));
    for(const angle of ['front','side','back']) assert.equal(steps.filter(s=>s.type==='capture'&&s.name==='resident_trial_'+name+'_'+angle).length,1);
  }
  assert.ok(server.code.includes('insert:LoadAsset(row.id)'));
  for(const guard of ['isolatedIds~=liveIds','liveIds[key]==nil','pose.createR15','d.Part0==torso','welded>=visible','visual_review=REQUIRED','mobile_qa=UNVERIFIED']) assert.ok(client.code.includes(guard),guard);
  assert.ok(steps.some(s=>s.code?.includes('RESIDENT_TRIAL_CLIENT_CLEANUP'))&&steps.some(s=>s.code?.includes('RESIDENT_TRIAL_SERVER_CLEANUP')));
});
