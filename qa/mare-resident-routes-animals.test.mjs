// [주민 동선·가축] 2026-11-29 오너: "주민 모션 직업별 동선 다양하게, 가축 장난감 같아, 고양이 이상해"
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const scene = fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau', 'utf8');
test('막힌 하루 동선은 두 곳 왕복으로 줄이고, 서 있어도 직업 동작', () => {
  assert.match(scene, /local shortPlans = \{ \{ morning, market \}, \{ home, morning \}, \{ market, evening \},/);
  assert.match(scene, /\{ morning, toRoad\(morning\) \}, \{ home, toRoad\(home\) \}, \{ market, toRoad\(market\) \} \}/);
  assert.match(scene, /SetAttribute\("NpcRouteShortened", shortened\)/);
  assert.match(scene, /walker\.mode, walker\.kind = "stay", \(roster and roster\[1\]\) or walker\.socialKind or "look"/);
});
test('고양이 임시 제외, <종>_v2 원본 자동 교체, 지시서', () => {
  assert.match(scene, /if sp ~= "cat" or AssetIds\["Animals\/cat_v2"\] then/);
  assert.match(scene, /if AssetIds\["Animals\/" \.\. species \.\. "_v2"\] then asset = species \.\. "_v2" end/);
  assert.ok(fs.readFileSync('roblox-games/mare-essentia/docs/discoveries/ANIMAL_RIG_MOTION.md', 'utf8').includes('cat_v2.glb'));
});

test('주민은 기존 도로의 안전한 모서리를 왕복 경유하고 모든 일과 연결을 검증한다',()=>{
  for(const pin of ['info.districtDetours = {}','table.insert(info.districtDetours','local function crossesCanal(a, b)','not crossesCanal(a, b)','local function routeBetween(a, b)','if not ok then clear = false; break end','table.insert(legs, { home, market })','table.insert(legs, { morning, evening })','walker.dailyDetours = plans','walker.dailyDetours = if plan then { plan } else {}','routeStart, routeEnd = stops[row.from], target','local reverse = routeStart == b and routeEnd == a','remaining -= len','if not detourActive then where = previous:Lerp(where, alpha) end','NpcRouteDetoured']) assert.ok(scene.includes(pin),pin);
  const a={x:0,z:0},b={x:0,z:20};
  const points=[a,{x:10,z:0},{x:10,z:20},b];
  const lengths=[10,20,10];
  const sample=(p,reverse)=>{
    let distance=(reverse?1-p:p)*40;
    for(let i=0;i<lengths.length;i++){
      if(distance<=lengths[i]||i===lengths.length-1){
        const t=Math.max(0,Math.min(1,distance/lengths[i]));
        return {x:points[i].x+(points[i+1].x-points[i].x)*t,z:points[i].z+(points[i+1].z-points[i].z)*t};
      }
      distance-=lengths[i];
    }
  };
  for(let i=0;i<=40;i++){
    const p=i/40,f=sample(p,false),r=sample(1-p,true);
    assert.ok(Math.abs(f.x-r.x)<1e-8&&Math.abs(f.z-r.z)<1e-8);
    assert.ok(f.x===10||f.z===0||f.z===20);
    assert.ok(!(f.x<3&&f.z>3&&f.z<17));
  }
  assert.deepEqual(sample(0,false),a);
  assert.deepEqual(sample(1,false),b);
  assert.deepEqual(sample(0,true),b);
  assert.deepEqual(sample(1,true),a);
});
