// [교역소 지역 인사] 11개 언어 현지어 음성·아침/낮/저녁·호칭·항구별 목소리 (2026-11-29 오너 지시)
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const sfx = fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Sfx.luau', 'utf8');
test('언어마다 아침·낮·저녁 인사와 남/여 목소리', () => {
  for (const lang of ['en', 'fr', 'de', 'it', 'es', 'pt', 'ar', 'hi', 'zh', 'ja', 'ko']) {
    const block = sfx.split(`\t${lang} = { voices = {`)[1];
    assert.ok(block, lang);
    const body = block.split('\n\t' )[0] + block.split('\n')[1];
    for (const k of ['morning', 'day', 'evening', 'extra']) assert.ok(body.includes(`${k} = {`), `${lang}.${k}`);
  }
  assert.match(sfx, /ko = \{ voices = \{ "901", "902" \}/);
});
test('항구 시계로 인사 고르기·음량', () => {
  assert.match(sfx, /function Sfx\.merchantLine\(port, hour: number\?, roll: number\?\)/);
  assert.match(sfx, /Sfx\.merchantLine\(port, game:GetService\("Lighting"\)\.ClockTime, math\.random\(\)\)/);
  assert.match(sfx, /gujarat = "hi", bengal = "hi", coromandel = "hi"/);
});
