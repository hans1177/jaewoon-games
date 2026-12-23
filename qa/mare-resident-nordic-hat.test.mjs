import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const pose = readFileSync(process.env.MARE_POSE_TEST_SOURCE ?? new URL('../roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau', import.meta.url), 'utf8');

test('the seasonal Nordic fur hat uses live port weather and retires only its old slot', () => {
  const scene = readFileSync(process.env.MARE_PORT_SCENE_TEST_SOURCE ?? new URL('../roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau', import.meta.url), 'utf8');
  const season = scene.slice(scene.indexOf('local function setDay(day)'), scene.indexOf('setDay(info.day)'));
  assert.ok(season.indexOf('SetAttribute("CitySeasonIndex", index)') < season.indexOf('Pose.applyRegisteredMobOutfit(subject)'));
  assert.match(season, /SetAttribute\("CitySeasonIndex", index\)[\s\S]+Pose\.applyRegisteredMobOutfit\(subject\)/);
  const select = pose.slice(pose.indexOf('local clearNordicFurHat = false'), pose.indexOf('regionalHeadwearExpected = regionalHeadwear'));
  assert.match(select, /culture == "nordic"[\s\S]+CitySeasonIndex[\s\S]+PortVisualWeather[\s\S]+clearNordicFurHat = citizenResident and not nordicFurHat/);
  const retract = pose.slice(pose.indexOf('if clearNordicFurHat then'), pose.indexOf('local featherHat ='));
  assert.deepEqual([...retract.matchAll(/FindFirstChild\("([^"]+)"\)/g)].map((found) => found[1]), ['R15Asset_acc_nordic_furhat_Head']);
  assert.match(retract, /oldFurHat:Destroy\(\)/);
});
