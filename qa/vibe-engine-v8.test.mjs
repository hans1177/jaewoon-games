// [바이브 엔진 v8] 렌더링·리깅·메쉬 제작 돕기 (2026-11-29 오너: "렌더링이나 리깅 메쉬 등등 제작에 도움되는 엔진 코드 … 모두 적용")
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
const rd = (p) => fs.readFileSync(p, 'utf8');
const tool = rd('tools/devloop/glb_tool.py');
const hasNumpy = spawnSync('python3', ['-c', 'import numpy']).status === 0;

test('메쉬: 입고 검사·고장 찾기·자동 손질·휴대폰판·색 빠짐', () => {
  for (const k of ['def inspect(', 'def mesh_faults(', '"floatingBits"', '"flippedEdges"', 'def fix(', 'def mobile(', '색 없는 흰 재질', '하얗게 빠짐']) assert.ok(tool.includes(k), k);
  // 게임 코드 안 건드림, 원점 고침은 감싸는 뿌리 노드(메쉬 점은 그대로)
  assert.match(tool, /"name": "MareRoot"/);
});

test('리깅: 뼈 이름 변환·리그 검사·애니 검사·발 미끄럼·관절 꺾임', () => {
  for (const k of ['def rename_bones(', 'R15_MAP', 'ANIMAL_MAP', '"unbound"', '"over4"', 'windupShort', 'peak < 0.45', '"sliding"', '"reversed"']) assert.ok(tool.includes(k), k);
  assert.match(tool, /originalName/); // 원래 이름 기록
});

test('렌더링: 미리보기·움짤·60스터드·전후 비교 / 정리: 무게표·입고 보고', () => {
  const pv = rd('tools/devloop/glb_preview.py');
  for (const k of ['def sheet(', 'def gifs(', 'def far(', 'def compare(']) assert.ok(pv.includes(k), k);
  assert.match(rd('tools/devloop/glb_render.mjs'), /60 \* 0\.28/);
  assert.match(tool, /def budget\(/);
  const inbox = rd('tools/devloop/dropbox_inbox.py');
  assert.match(inbox, /glb_tool\.inspect\(t\.name, kind\)/);
  assert.match(inbox, /검사기 자체 오류로 오너 업로드를 막지 않는다/);
});

test('실제 모델로 검사(numpy 있을 때)', { skip: !hasNumpy }, () => {
  const r = spawnSync('python3', ['tools/devloop/glb_tool.py', 'inspect', 'roblox-games/mare-essentia/assets/animals/cat.glb', '--json']);
  const rep = JSON.parse(r.stdout.toString());
  assert.equal(rep.kind, 'Animals');
  assert.ok(rep.tris > 100);
  assert.ok(rep.anims.some((a) => a.name === 'walk'));
});
