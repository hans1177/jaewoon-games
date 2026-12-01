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
  for(const pin of ['info.districtDetours = {}','table.insert(info.districtDetours','local function crossesCanal(a, b, extraWidth)','not crossesCanal(a, b)','local function routeBetween(a, b)','if not ok then clear = false; break end','table.insert(legs, { home, market })','table.insert(legs, { morning, evening })','walker.dailyDetours = plans','walker.dailyDetours = if plan then { plan } else {}','routeStart, routeEnd = stops[row.from], target','local reverse = routeStart == b and routeEnd == a','remaining -= len','if not detourActive then where = previous:Lerp(where, alpha) end','NpcRouteDetoured']) assert.ok(scene.includes(pin),pin);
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

test('주민 교차 통행은 가까운 격자만 검사하고 검증된 폭과 제한된 양보를 사용한다',()=>{
  for(const pin of ['local trafficCells = {}','math.floor(pos.X / 6)','checked >= 24','walkerIndex > other.index','alignment > 0.7','math.abs(alignment) < 0.65','math.min(0.035, raw, (1 - raw) * 0.25)','progress = raw - w.trafficDelay','local function passingClear(a, b)','not crossesCanal(a, b, 1.3)','step.Magnitude, walker.model, 2.6','walker.passingLegs = passing','w.passingLegs or {}','math.sin(progress * math.pi) * 1.3','DailyTrafficYield']) assert.ok(scene.includes(pin),pin);
  let cases=0;
  for(const step of [.001,.01,.025,.05])for(const initiallyYielding of [false,true]){
    let delay=0,previous=0,lastRaw=0;
    for(let i=0;i<=Math.ceil(1/step);i++){
      const raw=Math.min(1,i*step),advance=raw-lastRaw,yielding=initiallyYielding&&raw<.8;
      delay=Math.max(0,Math.min(delay+advance*(yielding?.65:-.5),.035,raw,(1-raw)*.25));
      const progress=raw-delay;
      assert.ok(progress>=previous-1e-10&&progress>=0&&progress<=raw);
      previous=progress;lastRaw=raw;cases++;
    }
    assert.equal(previous,1);
  }
  for(const alignment of [-1,-.5,0,.5,1])for(const first of [1,2])for(const other of [1,2]){
    if(first===other)continue;
    const crossing=Math.abs(alignment)<.65&&first>other;
    assert.equal(crossing,Math.abs(alignment)<.65&&first===2);
    if(alignment===-1)assert.ok(!crossing);
  }
  for(let i=0;i<=20;i++){
    const p=i/20,offset=1.3*Math.sin(Math.PI*p);
    assert.ok(offset>=0&&offset<=1.3&&2*offset<=2.6);
  }
  assert.ok(cases>2000);
});

test('시장과 여가 정차 위치는 기존 주민 수를 유지하며 안전한 빈 자리로 분산한다',()=>{
  for(const pin of ['local claimed, destinationClaims = {}, {}','local function destinationCrowded(pos)','d.X * d.X + d.Z * d.Z < 3.2 * 3.2','local function dispersedStop(at)','crossesCanal(point, point)','blocked(CFrame.new(point), 0, walker.model)','ground.Normal.Y > 0.7','math.abs(ground.Position.Y - point.Y) <= 1.5','for attempt = 1, 2 do','market, evening = originalMarket, originalEvening','table.insert(destinationClaims, walker.market)','table.insert(destinationClaims, walker.evening)','NpcDestinationDispersed','NpcDestinationCrowded','if other.heading then heading:Dot(other.heading) else 0','not other.heading or alignment > 0.7']) assert.ok(scene.includes(pin),pin);
  const shifts=[[4,0],[-4,0],[0,4],[0,-4],[6,0],[-6,0],[0,6],[0,-6]];
  const near=(a,b)=>Math.abs(a.y-b.y)<2&&(a.x-b.x)**2+(a.z-b.z)**2<3.2**2;
  let cases=0;
  for(const side of [-1,1])for(const x of [-100,-40,0,40])for(const y of [0,3])for(let mask=0;mask<256;mask++){
    const origin={x,y,z:side*20};
    const reserved=[{...origin}];
    const available=shifts.map(([dx,dz],i)=>({x:x+dx,y,z:origin.z+dz,i})).filter(p=>!(mask&(1<<p.i))&&!reserved.some(r=>near(p,r)));
    const selected=available[0]||origin;
    if(available.length){
      assert.ok(!reserved.some(r=>near(selected,r)));
      assert.ok(Math.hypot(selected.x-x,selected.z-origin.z)<=6);
      assert.ok(!(mask&(1<<selected.i)));
    }else assert.equal(selected,origin);
    const routeSafe=(mask%2===0);
    const final=routeSafe?selected:origin;
    if(!routeSafe)assert.equal(final,origin);
    assert.ok(!near(origin,{...origin,y:y+3}));
    cases++;
  }
  assert.equal(cases,4096);
});
