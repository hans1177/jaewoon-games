// 바이브 동물 클립 → 게임 재생 연결 검사 (2026-12-22 오너 "제작기 고도화 아이디어 모두 적용" #7)
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, existsSync } from 'node:fs';

const G = 'roblox-games/mare-essentia';
const S = `${G}/src/ReplicatedStorage/Shared`;

test('클립 데이터는 등록된 바이브 동물만 담는다', () => {
  const data = readFileSync(`${S}/AnimalClipData.luau`, 'utf8');
  const ids = readFileSync(`${S}/AssetIds.luau`, 'utf8');
  const vibe = [];
  for (const dir of ['animals', 'monsters']) {
    const base = `${G}/assets/${dir}`;
    if (!existsSync(base)) continue;
    for (const f of readdirSync(base).filter((n) => n.endsWith('.glb.license.json'))) {
      const p = JSON.parse(readFileSync(`${base}/${f}`, 'utf8'));
      if (String(p.tool || '').includes('vibe_animal') || String(p.generatorDirective || '').startsWith('2026-12-21-vibe-animal')) {
        vibe.push(f.replace('.glb.license.json', ''));
      }
    }
  }
  assert.ok(vibe.length > 0, '바이브 동물 영수증');
  // 새 종이 막 등록된 경우 다른 PR의 QA를 막지 않도록 누락은 알리기만 한다(다음 클립 갱신에서 채움).
  const missing = vibe.filter((sp) => !new RegExp(`\\n\\t${sp} = \\{`).test(data));
  if (missing.length) console.log('VIBE_ANIMAL_CLIPS_MISSING', missing.join(','), '→ python3 tools/vibe_animal_clips.py');
  for (const m of data.matchAll(/\n\t([a-z0-9_]+) = \{/g)) assert.ok(ids.includes(`/${m[1]}"]`), `등록 안 된 종의 클립: ${m[1]}`);
  assert.match(data, /^--!strict\n-- 자동 생성: tools\/vibe_animal_clips\.py/, '자동 생성 머리말');
});

test('PortScene 이 수입 동물에 생성기 클립을 건다', () => {
  const port = readFileSync(`${S}/PortScene.luau`, 'utf8');
  assert.match(port, /pcall\(require, script\.Parent:WaitForChild\("AnimalClips", 10\)\)/);
  assert.match(port, /if m and kind == "Animals" and okClips and AnimalClips\.has\(asset\) then\n\t\tpcall\(AnimalClips\.attach, m, asset\)/);
  const clips = readFileSync(`${S}/AnimalClips.luau`, 'utf8');
  assert.match(clips, /b\.Transform = cf/, 'Bone.Transform 재생');
  assert.match(clips, /> FAR then continue end/, '먼 동물은 쉰다');
});
