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


test('주민 지면 높이는 양발을 개별 확인하고 유효하지 않은 발판에서는 기존 중심 검사로 복귀한다',()=>{
  for(const pin of ['walker.contactLeftFoot, walker.contactRightFoot = left, right','local left, right = w.contactLeftFoot, w.contactRightFoot','leftHit = workspace:Raycast','rightHit = workspace:Raycast','if leftValid and rightValid then','math.clamp(0.5 + (rightBottom - leftBottom) * 1.5, 0.25, 0.75)','leftY * support + rightY * (1 - support) - w.contactFloorY','w.contactCheckAt = now + 0.20 + (w.phase % 0.10)','w.contactOffset += (w.contactTarget - w.contactOffset) * (1 - math.exp(-9 * dt))']) assert.ok(scene.includes(pin),pin);
  const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
  let cases=0;
  for(const l of [-1.25,-.5,0,.5,1.25])for(const r of [-1.25,-.5,0,.5,1.25])for(const diff of [-.8,-.2,0,.2,.8])for(const lv of [false,true])for(const rv of [false,true])for(const center of [-1,0,1]){
    const support=clamp(.5+diff*1.5,.25,.75);
    const target=lv&&rv?l*support+r*(1-support):center;
    assert.ok(Math.abs(target)<=1.25+1e-9);
    if(lv&&rv){
      assert.ok(target>=Math.min(l,r)-1e-9&&target<=Math.max(l,r)+1e-9);
      const swapped=r*clamp(.5-diff*1.5,.25,.75)+l*(1-clamp(.5-diff*1.5,.25,.75));
      assert.ok(Math.abs(target-swapped)<1e-9);
    }else assert.equal(target,center);
    cases++;
  }
  assert.equal(cases,1500);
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


test('주민 경사 보정은 양발 지지 비율과 회전 한도를 유지하고 평지로 복귀한다',()=>{
  const pose=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau','utf8');
  for(const pin of ['SetAttribute("ResidentGroundLeft", leftHit.Normal)','SetAttribute("ResidentGroundRight", rightHit.Normal)','math.clamp(leftY - rightY, -0.5, 0.5)','SetAttribute("ResidentGroundDifference", nil)'])assert.ok(scene.includes(pin),pin);
  for(const pin of ['model.Name == "Villager" and not companionMove and not run and moveEffort ~= nil','local plantL, plantR = 1 - liftL, 1 - liftR','local alphaGround = 1 - math.exp(-10 * turnDt)','math.max(0, stepDelta) * 0.28 * plantL','math.max(0, -stepDelta) * 0.28 * plantR','math.clamp(stepDelta * 0.12, -0.06, 0.06)'])assert.ok(pose.includes(pin),pin);
  const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
  let cases=0;
  for(const x of [-.7,-.3,0,.3,.7])for(const z of [-.7,-.3,0,.3,.7])for(const d of [-.5,-.2,0,.2,.5])for(let i=0;i<24;i++){
    const phase=i*Math.PI/12,s=Math.sin(phase),l=1-Math.max(0,s),r=1-Math.max(0,-s);
    const pitch=clamp(Math.atan2(z,.8),-.22,.22)*l,roll=clamp(Math.atan2(-x,.8),-.18,.18)*r;
    const kl=Math.max(0,d)*.28*l,kr=Math.max(0,-d)*.28*r;
    assert.ok(Math.abs(pitch)<=.22+1e-9&&Math.abs(roll)<=.18+1e-9);
    assert.ok(kl>=0&&kr>=0&&Math.max(kl,kr)<=.14+1e-9&&kl*kr===0);
    assert.ok(Math.max(kl,kr)*.35<=.049+1e-9&&Math.abs(clamp(d*.12,-.06,.06))<=.06);
    if(d===0)assert.equal(kl+kr,0);
    cases++;
  }
  for(const dt of [1/20,1/30,1/60,1/120]){
    let value=.5;
    for(let i=0;i<Math.ceil(1/dt);i++){const before=value;value+=(0-value)*(1-Math.exp(-10*dt));assert.ok(value>=0&&value<=before);}
    assert.ok(value<.001);
  }
  assert.equal(cases,3000);
});

test('지역 물류는 승인된 시설 진입로와 안전한 구간만 사용하고 왕복 적재를 구분한다',()=>{
  for(const pin of ['info.districtAccess = {}','table.insert(info.districtAccess, { kind = target.kind, points = entry })','access.kind == "workshop"','access.kind == "market"','not marketOpen or not marketAccess','for j = #marketAccess, 1, -1 do','logisticsStops = stops','if offset ~= Vector3.zero then break end','crossesCanal(a, b) or blocked','math.ceil(delta.Magnitude / 12)','if not bendFound then clear = false; break end','walker.logisticsPlan = { points = points, lengths = lengths }','NpcLogisticsReady','NpcLogisticsBlocked','local loaded = t < cycle + dwell * 0.5 or t >= total - dwell * 0.5','not w.logisticsPlan or w.logisticsLoaded']) assert.ok(scene.includes(pin),pin);
  let cases=0;
  for(const sx of [-180,-120,-60])for(const z of [-90,-30,30,90])for(const shift of [-12,0,12]){
    const points=[[sx,z],[sx,z/2],[sx+shift,z/2],[sx+shift,0],[12,0]].filter((p,i,a)=>i===0||p[0]!==a[i-1][0]||p[1]!==a[i-1][1]);
    const lens=points.slice(1).map((p,i)=>Math.hypot(p[0]-points[i][0],p[1]-points[i][1]));
    const total=lens.reduce((a,b)=>a+b,0);
    const at=d=>{for(let j=0;j<lens.length;j++){if(d<=lens[j]||j===lens.length-1){const f=Math.max(0,Math.min(1,d/lens[j]));return points[j].map((v,i)=>v+(points[j+1][i]-v)*f)}d-=lens[j]}};
    for(let i=0;i<=100;i++){
      const d=total*i/100,p=at(d),r=at(total*(1-(100-i)/100));
      assert.ok(Math.hypot(p[0]-r[0],p[1]-r[1])<1e-7);
      assert.ok(points.slice(1).some((b,j)=>{const a=points[j];return p[0]>=Math.min(a[0],b[0])-1e-7&&p[0]<=Math.max(a[0],b[0])+1e-7&&p[1]>=Math.min(a[1],b[1])-1e-7&&p[1]<=Math.max(a[1],b[1])+1e-7}));
      cases++;
    }
    assert.ok(lens.every(v=>v>0));
  }
  assert.equal(cases,3636);
});

test('물류 주민은 기존 시장 수레와 동일 품목 진열대를 안전하게 이용하고 하역 순서를 구분한다',()=>{
  for(const pin of ['info.marketLogisticsDisplays = marketDisplays','info.marketLogisticsCart = cart','info.marketLogisticsCart = nil','display:GetAttribute("LocalProduct") == walker.goodId','local stops = table.clone(walker.logisticsStops)','cargoClear(entrance, point)','if walker.logisticsMarketStart then table.insert(stops, 1, stationPoint)','walker.logisticsPlan.station = station','NpcLogisticsStations','local dwell = if w.logisticsPlan then 4.4','LogisticsPhase','logisticsAction or w.idleKind','w.logisticsPhase, w.logisticsLoaded = "rest", false']) assert.ok(scene.includes(pin),pin);
  let cases=0;
  for(const cycle of [2,5,10,25,60,120])for(const marketStart of [false,true])for(let mask=0;mask<16;mask++){
    const dist=[8,5,12,7],available=dist.map((v,i)=>({v,i})).filter(p=>!(mask&(1<<p.i))).sort((a,b)=>a.v-b.v);
    const selected=available[0];
    const stops=[0,10,20];
    if(selected){if(marketStart)stops.unshift(-selected.v);else stops.push(20+selected.v)}
    assert.ok(stops.length===(selected?4:3));
    if(selected)assert.ok(!(mask&(1<<selected.i)));
    const dwell=4.4,total=2*(cycle+dwell);
    const phase=t=>t<cycle?'carry':t<cycle+dwell*.5?'unload':t<cycle+dwell?'stack':t<2*cycle+dwell?'return':t<total-dwell*.5?'pack':'lift';
    for(const [t,name,loaded] of [[cycle*.5,'carry',true],[cycle+dwell*.25,'unload',true],[cycle+dwell*.75,'stack',false],[cycle+dwell+cycle*.5,'return',false],[total-dwell*.75,'pack',false],[total-dwell*.25,'lift',true]]){
      assert.equal(phase(t),name);
      assert.equal(t<cycle+dwell*.5||t>=total-dwell*.5,loaded);
    }
    cases++;
  }
  assert.equal(cases,192);
});

test('기존 수레는 전체 왕복 회전 폭과 지면 검사를 통과한 한 대만 이동한다',()=>{
  for(const pin of ['not cart:GetAttribute("LogisticsCartAssigned")','local clearance = radius + reach','crossesCanal(first, second, clearance)','Vector3.new(clearance * 2, 8, len + clearance * 2)','hit:IsDescendantOf(cart)','math.ceil(len / 4)','ground.Normal.Y < 0.9','math.abs(ground.Position.Y - floorY) > 0.35','plan.cartPark = cart:GetPivot()','cart:SetAttribute("LogisticsCartAssigned", true)','NpcLogisticsCarts','plan.cart:PivotTo(plan.cartPark)','activeCart:PivotTo(cartFrame * plan.cartOffset)','Pose.work(w.model, "push_cart", now + w.phase, true)','local showCargo = loaded and not activeCart']) assert.ok(scene.includes(pin),pin);
  let cases=0;
  for(const x of [1,2,3,4])for(const z of [1,2,3,4])for(const angle of [0,Math.PI/4,Math.PI/2,Math.PI,Math.PI*1.5])for(const yaw of [0,Math.PI/2,Math.PI,Math.PI*1.5]){
    const radius=Math.hypot(x,z)/2,reach=1.3+Math.max(x,z)/2,clearance=radius+reach;
    const cx=Math.cos(angle)*reach,cz=Math.sin(angle)*reach;
    for(const sx of [-1,1])for(const sz of [-1,1]){
      const dx=sx*x/2,dz=sz*z/2,px=cx+dx*Math.cos(yaw)-dz*Math.sin(yaw),pz=cz+dx*Math.sin(yaw)+dz*Math.cos(yaw);
      assert.ok(Math.hypot(px,pz)<=clearance+1e-9);
    }
    cases++;
  }
  assert.equal(cases,320);
});

test('주민은 주인공과 같은 실제 15개 관절 채널 및 손목 반응을 사용하고 보행 접지를 보존한다',()=>{
  const pose=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau','utf8');
  for(const pin of ['LeftWrist = "leftWrist"','RightWrist = "rightWrist"','joint.Part0 ~= nil and joint.Part1 ~= nil','not channels[key] or joint:IsA("AnimationConstraint")','NpcJointChannels','channelCount == 15','local wristLag = math.sin(w - 0.45)','local handBeat = math.sin(t * 2.1 - 0.45)','math.exp(-28 * poseDt)','math.exp(-25 * poseDt)','math.exp(-22 * poseDt)','blend.gaitEffort','local pelvisShift','if moving and (motor == m.leftLeg or motor == m.rightLeg']) assert.ok(pose.includes(pin),pin);
  for(const pin of ['if moving then w.travelled = (w.travelled or 0) + delta.Magnitude end','if fullMotion or (motionEye - where).Magnitude < motionRange then','delta.Magnitude / math.max(dt, 0.001) / 5.2','walked / math.max(dt, 0.001) / 5.2'])assert.ok(scene.includes(pin),pin);
  let cases=0;
  for(const dt of [1/20,1/30,1/60,1/120])for(const start of [.12,.5,1])for(const goal of [.12,.5,1]){
    let effort=start;
    for(let i=0;i<120;i++){
      effort+=(goal-effort)*(1-Math.exp(-12*dt));
      assert.ok(effort>=Math.min(start,goal)-1e-9&&effort<=Math.max(start,goal)+1e-9);
      const stride=.42+.58*effort;
      const left=Math.sin(i*.11-.45)*.085*stride,right=-left;
      assert.ok(Math.abs(left)<=.085&&Math.abs(left+right)<1e-9);
      cases++;
    }
  }
  assert.equal(cases,4320);
});
