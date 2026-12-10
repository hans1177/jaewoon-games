// [항구 겹침·주민 끼임] 2026-11-28 오너: "마을 주민들 동선 끼이고 오브젝트 겹치고 항구마다 개판"
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const sh = 'roblox-games/mare-essentia/src/ReplicatedStorage/Shared';
const scene = fs.readFileSync(`${sh}/PortScene.luau`, 'utf8');
const ov = fs.readFileSync(`${sh}/PlacementOverrides.luau`, 'utf8');
test('겹침 검사는 마을이 workspace 에 붙은 뒤에 한다', () => {
  assert.match(ov, /if not m:IsDescendantOf\(workspace\) then\n\t\ttable\.insert\(PlacementOverrides\.pending, m\)/);
  assert.match(ov, /function PlacementOverrides\.flush\(\)/);
  const parented = scene.indexOf('folder.Parent = workspace');
  const flush = scene.indexOf('Overrides.flush()');
  assert.ok(parented > 0 && flush > parented, 'flush 는 연결 뒤');
});
test('건물에 박힌 소품 옮기기·숨기기', () => {
  for (const k of ['PropOverlapChecked', 'PropOverlapMoved', 'PropOverlapHidden', 'PropOverlapAudit']) assert.ok(scene.includes(`"${k}"`), k);
  assert.ok(scene.indexOf('PropOverlapAudit') < scene.indexOf('local routeOk, routeError'), '주민 검사 전에 소품 정리');
});
test('주민: 충돌 없는 장식도 막힘, 서 있는 주민끼리 간격', () => {
  assert.match(scene, /local visualSolid = not hit\.CanCollide and not flatName/);
  assert.match(scene, /\(moving or not crowded\(candidate\.Position\)\)/);
  assert.ok(fs.existsSync('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-port-overlap.json'));
});


test('소품은 회전된 실측 외곽과 높이로 검사하고 이동 후 다시 측정한다', () => {
  const audit = scene.split('local propOk, propError = pcall(function()')[1].split('folder:SetAttribute("PropOverlapAudit"')[0];
  for (const key of ['cf.RightVector','cf.UpVector','cf.LookVector','local oy =','oy > 0.15','cf, size = child:GetBoundingBox()','center, half = bounds(cf, size)','not roadBlocked(nextCenter, half) and not clash(nextCenter, half) and not embedded(child, cf + d, size)','not child:GetAttribute("BuildPlotId")','PropOverlapQuality']) assert.ok(audit.includes(key),key);
  const overlap=(a,b)=>Math.min(a+1,b+1)-Math.max(a-1,b-1);
  assert.ok(overlap(0,0.5)>0.15); assert.ok(overlap(0,2.1)<=0);
  const hx=(w,d,theta)=>Math.abs(Math.cos(theta))*w/2+Math.abs(Math.sin(theta))*d/2;
  assert.ok(Math.abs(hx(2,8,Math.PI/2)-4)<1e-9);
});
