// 파일명: assets/native-authoring/build-shared-creature.mjs
// 임포트: 기존 GRAPHICS_PRODUCTION의 엔진 중립 공용 크리처 원본 제작.
// 메인: 실제 다관절 스킨 3D 모델과 종족별 이동·공격·스킬 키프레임 제작.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {runPython} from '../../tools/vibe-python.mjs';
import {loadVerifiedMotionHistory,validateMotionEvolutionEvidence} from '../../tools/vibe2-motion-evolution.mjs';

export const SHARED_CREATURE_SPECIES=Object.freeze({
  wolf:{bodyPlan:'QUADRUPED_CANINE',pairs:2,height:.90,signature:'WOLF_PACK_HOWL',palette:[.34,.34,.33]},
  spider:{bodyPlan:'ARACHNID',pairs:4,height:.73,signature:'SPIDER_WEB_THREAT',palette:[.19,.14,.20]},
  beetle:{bodyPlan:'HEXAPOD_INSECT',pairs:3,height:.61,signature:'BEETLE_HORN_CHARGE',palette:[.14,.31,.24]},
  golem:{bodyPlan:'HEAVY_GOLEM_OR_BOSS',pairs:1,height:1.70,signature:'GOLEM_CORE_PULSE',palette:[.42,.42,.41]},
  serpent:{bodyPlan:'REPTILE_OR_SERPENT',pairs:0,height:.44,signature:'SERPENT_COIL_STRIKE',palette:[.17,.35,.24]},
  eagle:{bodyPlan:'FLYER_RAPTOR',pairs:1,height:.64,signature:'Fly_Flap',palette:[.24,.17,.11]},
  fish:{bodyPlan:'SWIM_FISH',pairs:0,height:.52,signature:'Swim_Slow',palette:[.21,.38,.44]},
  whale:{bodyPlan:'SWIM_CETACEAN',pairs:0,height:.66,signature:'Swim_Slow',palette:[.23,.31,.39]},
  tortoise:{bodyPlan:'QUAD_CHELONIAN',pairs:2,height:.46,signature:'Withdraw',palette:[.30,.30,.16]},
  crocodile:{bodyPlan:'QUAD_CROCODILIAN',pairs:2,height:.34,signature:'Attack',palette:[.23,.29,.13]}
});
// 공용 종별 모션 확장팩. 플랫폼 독립 스킨·관절 키프레임이며 기존 원본 보존.
export const SHARED_CREATURE_ACTION_LIBRARY=Object.freeze({
 wolf:['WOLF_STALK_CROUCH','WOLF_FLANK_LUNGE','WOLF_POUNCE_PIN','WOLF_PACK_HOWL_LOOP','WOLF_GUARD_BACKSTEP','WOLF_HEAVY_HIT','WOLF_GET_UP','WOLF_BOSS_PHASE_TELL'],
 spider:['SPIDER_SILK_DESCENT','SPIDER_WALL_PIVOT','SPIDER_TWO_LEG_STAB','SPIDER_FANG_BURST','SPIDER_WEB_AIM','SPIDER_SHELL_BRACE','SPIDER_KNOCKBACK','SPIDER_BOSS_PHASE_TELL'],
 beetle:['BEETLE_HORN_UPSWEEP','BEETLE_TURN_RAM','BEETLE_SHELL_BLOCK','BEETLE_HORN_FEINT','BEETLE_MANDIBLE_CLAMP','BEETLE_LEG_STOMP','BEETLE_REEL_BACK','BEETLE_BOSS_PHASE_TELL'],
 golem:['GOLEM_CORE_CHANNEL','GOLEM_DOUBLE_FIST_SLAM','GOLEM_GROUND_STOMP','GOLEM_GUARD_BRACE','GOLEM_SLOW_TURN','GOLEM_HEAD_RECOIL','GOLEM_FALL_RECOVER','GOLEM_BOSS_PHASE_TELL'],
 serpent:['SERPENT_COIL_CHARGE','SERPENT_SIDE_FANG','SERPENT_TAIL_WHIP','SERPENT_SPIRAL_EVADE','SERPENT_VENOM_AIM','SERPENT_HIT_COIL','SERPENT_UNCOIL_RECOVER','SERPENT_BOSS_PHASE_TELL'],
 eagle:['Fly_Bank_L','Fly_Bank_R','Fly_Dive','Fly_Climb','Groom','Call','Curious','Flee_Start'],
 fish:['Swim_Turn_L','Swim_Turn_R','Swim_Ascend','Swim_Descend','Feed','School','Swim_Drift'],
 whale:['Swim_Turn_L','Swim_Turn_R','Swim_Ascend','Swim_Descend','Feed','Call','Breach','Surface_Breathe'],
 tortoise:['Withdraw','Extend','Graze','Drink','Sleep','Curious'],
 crocodile:['Swim_Slow','Swim_Fast','Dive','Surface','TailWhip','Bask','Drink','Turn_L','Turn_R']
});
const add=(a,b)=>a.map((v,i)=>v+b[i]);
const diff=(a,b)=>a.map((v,i)=>v-b[i]);
const mul=(a,s)=>a.map(v=>v*s);
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const norm=v=>{const n=Math.hypot(...v)||1;return v.map(a=>a/n)};
const pulse=(t,p,w)=>Math.exp(-2*Math.pow((t-p)/w,2));
const quaternion=(x,y,z)=>{
 const a=Math.cos(x/2),b=Math.sin(x/2),c=Math.cos(y/2),d=Math.sin(y/2),e=Math.cos(z/2),f=Math.sin(z/2);
 return [b*c*e-a*d*f,a*d*e+b*c*f,a*c*f-b*d*e,a*c*e+b*d*f];
};
export function buildSharedCreature(species='wolf',{extended=false,textured=false,textureSize,detail='near',learningGameId=''}={}){
 if(!['near','mid','far'].includes(detail))throw Error('CREATURE_DETAIL_UNSUPPORTED');
 const detailScale=detail==='near'?1:detail==='mid'?.78:.60;
 textureSize=textureSize??(detail==='near'?512:256);
 const radial=n=>detail==='near'?n:Math.min(n,Math.max(6,Math.round(n*detailScale/2)*2));
 const id=String(species).toLowerCase(),cfg=SHARED_CREATURE_SPECIES[id];
 if(!cfg)throw Error('UNKNOWN_SHARED_CREATURE:'+id);
 // 기존 검증 장부에서 동일 게임·종·체형·제작 책임의 실제 모션 증거만 회수한다.
 // 범용 CREATURE 점수나 다른 종의 관절 수치는 이 제작기에 적용하지 않는다.
 const historyBodyPlan=({wolf:'QUADRUPED',tortoise:'QUADRUPED',crocodile:'QUADRUPED',
   spider:'CRAWLER',beetle:'CRAWLER',eagle:'FLYER',serpent:'SERPENT'})[id];
 const learnedMotion={},learningEvidence=[];
 if(learningGameId==='mare-essentia'&&historyBodyPlan){
   const history=loadVerifiedMotionHistory(fileURLToPath(new URL('../../',import.meta.url)));
   const rows=history.filter(row=>validateMotionEvolutionEvidence(row).pass
     &&row.gameId===learningGameId&&row.platform==='ROBLOX'&&row.actorClass==='CREATURE'
     &&row.bodyPlan===historyBodyPlan&&row.creatureSpecies===id
     &&row.sourceOwnerFile==='assets/native-authoring/build-shared-creature.mjs');
   for(const [knob,feature] of [['limbArc','BODY_PLAN_LOCOMOTION'],['headLead','BODY_PLAN_LOCOMOTION'],['tailFollow','CREATURE_SPECIES_ACTING']]){
     const best=rows.filter(row=>row.featureId===feature&&typeof row.profile?.[knob]==='number')
       .sort((a,b)=>b.afterScore-a.afterScore||a.evidenceId.localeCompare(b.evidenceId))[0];
     if(!best)continue;
     // 적용 한도는 기존 검증 범위보다 좁게 유지하고 본래 관절 제한/IK를 거친다.
     const applied=Math.max(.9,Math.min(1.1,best.profile[knob]));
     if(applied===1)continue;
     learnedMotion[knob]=applied;
     learningEvidence.push({knob,applied,evidenceId:best.evidenceId,sourceRevision:best.candidateRevision});
   }
 }
 const joints=[],world=[],addJoint=(name,parent,position)=>{
   const k=joints.length;joints.push({name,parent,position});
   world.push(parent<0?position:add(world[parent],position));return k;
 };
 const root=addJoint('Root',-1,[0,0,0]),bird=id==='eagle',aquatic=id==='fish'||id==='whale',cetacean=id==='whale',tortoise=id==='tortoise',crocodile=id==='crocodile',reptile=tortoise||crocodile;
 const hips=addJoint(bird||reptile?'Hips':aquatic?'Body1':'Torso',root,[0,cfg.height,0]);
 const spine=bird||reptile?addJoint('Spine1',hips,bird?[0,.04,-.08]:[0,0,tortoise?-.09:-.18]):hips;
 const torso=bird||reptile?addJoint('Spine2',spine,bird?[0,.04,-.10]:[0,0,tortoise?-.11:-.22]):hips;
 const neck1=bird||reptile?addJoint('Neck1',torso,bird?[0,.10,-.19]:[0,tortoise?.025:0,tortoise?-.29:-.25]):torso;
 // 거북의 접히는 경추는 기존 목 길이의 중간 지점을 추가한다.
 const neckFold=tortoise?addJoint('Neck_Fold',neck1,[0,.0225,-.07]):neck1;
 const neck2=bird||reptile?addJoint('Neck2',neckFold,bird?[0,.06,-.10]:[0,tortoise?.0225:0,tortoise?-.07:-.15]):torso;
 // 흉곽·허리·목은 기존 몸통 형상 중심과 길이를 따라 나눈다.
 const wolf=id==='wolf',wolfChest=wolf?addJoint('Spine_Chest',torso,[0,.015,-.29]):torso,
   wolfLoin=wolf?addJoint('Spine_Loin',torso,[0,.005,.34]):torso,
   wolfNeck=wolf?addJoint('Neck_Base',wolfChest,[0,.055,-.05]):neck2,
   wolfNeckTip=wolf?addJoint('Neck_Tip',wolfNeck,[0,.005,-.09]):neck2;
 const head=addJoint('Head',wolfNeckTip,wolf?[0,.005,-.06]:bird?[0,.025,-.085]:aquatic?[0,0,cetacean?-.72:-.43]:reptile?[0,0,tortoise?-.14:-.18]:[0,.08,id==='golem'?0:-.49]);
 const jaw=addJoint(bird?'Beak':id==='beetle'?'Horn':id==='spider'?'Fangs':id==='golem'?'Core':'Jaw',head,bird?[0,-.04,-.125]:aquatic?[0,cetacean?-.12:-.055,cetacean?-.19:-.10]:reptile?[0,tortoise?-.04:-.065,tortoise?-.05:-.12]:[0,-.10,-.14]);
 const swimBody=[],swimTail=[],swimAxis=[],fins=[],tailLobes=[];
 if(aquatic){
   // 기존 몸체 단면 간격에서 중간 척추를 자동 배치한다. 기존 이름과 끝점은 유지한다.
   const length=cetacean?.50:.26;
   let parent=hips;
   for(let i=0;i<3;i++){
     const mid=addJoint('Body_Inter'+(i+1),parent,[0,0,length*.5]);
     parent=addJoint('Body'+(i+2),mid,[0,0,length*.5]);
     swimBody.push(parent);swimAxis.push(mid,parent);
   }
 }
 const tail=addJoint(bird?'TailFan':aquatic||reptile?'Tail1':'Tail',aquatic?swimBody[2]:bird||reptile?hips:wolf?wolfLoin:torso,wolf?[0,.055,.19]:bird?[0,-.015,.33]:aquatic?[0,0,cetacean?.39:.19]:reptile?[0,-.035,tortoise?.46:.56]:[0,.06,.53]);
 let tailFin=null,dorsal=null,dorsalTip=null;
 if(aquatic){
   swimTail.push(tail);swimAxis.push(tail);
   for(let i=0;i<2;i++){
     const half=(cetacean?.34:.13)*.5,mid=addJoint('Tail_Inter'+(i+1),swimTail[i],[0,0,half]);
     const b=addJoint('Tail'+(i+2),mid,[0,0,half]);swimTail.push(b);swimAxis.push(mid,b);
   }
   tailFin=addJoint('TailFin',swimTail[2],[0,0,cetacean?.25:.10]);swimAxis.push(tailFin);
   // 가슴·등·꼬리지느러미의 기존 단면 중심에서 끝부분 변형 관절을 계산한다.
   for(const side of [-1,1]){
     const suffix=side<0?'L':'R',L=cetacean?.86:.27,b=addJoint('Fin_Pectoral_'+suffix,hips,[side*(cetacean?.32:.19),cetacean?-.16:-.10,-.02]);
     const tip=addJoint('Fin_Pectoral_Tip_'+suffix,b,[side*L*.45,-L*.18,L*.28]);fins.push({side,b,tip});
     const d=cetacean?[side,0,0]:[0,side,0],span=cetacean?.69:.29;
     const lobe=addJoint('Fin_Tail_Lobe_'+(cetacean?suffix:side<0?'Lower':'Upper'),tailFin,add(mul(d,span*.48),[0,0,.10]));
     tailLobes.push({side,b:lobe});
   }
   dorsal=addJoint('Fin_Dorsal',swimBody[0],[0,cetacean?.32:.25,0]);
   dorsalTip=addJoint('Fin_Dorsal_Tip',dorsal,[0,cetacean?.17:.19,.10]);
 }
 const legs=[],extras=[],wings=[],reptileTail=[],serpentAxis=[],tailFeathers=[],arthropod=id==='spider'||id==='beetle';
 if(reptile){
   reptileTail.push(tail);
   // 악어의 꼬리는 몸쪽 분절이 길고 말단으로 갈수록 짧다. 전체 길이 보존.
   for(let i=1;i<(tortoise?3:8);i++){
     const length=tortoise?.085:.23*(1.30-.10*(i-1));
     reptileTail.push(addJoint('Tail'+(i+1),reptileTail[i-1],[0,tortoise?-.012:-.016*length/.23,length]));
   }
 }
 for(let p=0;p<cfg.pairs;p++)for(const side of [-1,1]){
   const prefix='Leg'+p+(side<0?'L':'R'),depth=cfg.pairs===1?0:p/(cfg.pairs-1)-.5,suffix=side<0?'L':'R';
   const legName=(p===0?'FrontLeg_':'BackLeg_')+suffix;
   // 기존 몸통 타원체의 단면과 다리 수에 따라 절지동물의 골격 부착점을 계산한다.
   // 거미는 앞몸에 모인 8개 다리와 높은 무릎, 딱정벌레는 낮은 6개 다리와 짧은 벌림.
   let anatomy=null;
   if(arthropod){
     const spider=id==='spider',row=2*depth,bodyZ=spider?-.08+row*.24:row*.29,bodyY=spider?-.12:-.15;
     const bodyX=.35*Math.sqrt(Math.max(0,1-(bodyZ/.54)**2-(bodyY/.28)**2))*.96;
     const ankleX=(spider?.81:.59)*(1-.13*Math.abs(row)),ankleZ=bodyZ+row*(spider?.37:.22);
     const kneeX=bodyX+(ankleX-bodyX)*(spider?.57:.64),kneeY=bodyY+(spider?.085:-.085),kneeZ=bodyZ+(ankleZ-bodyZ)*.47;
     anatomy={hip:[side*bodyX,bodyY,bodyZ],knee:[side*(kneeX-bodyX),kneeY-bodyY,kneeZ-bodyZ],
       foot:[side*(ankleX-kneeX),.04-cfg.height-kneeY,ankleZ-kneeZ]};
   }
   const parent=wolf?(p===0?wolfChest:wolfLoin):bird||reptile?hips:torso;
   const hip=addJoint(bird?'Leg_Upper_'+suffix:reptile?legName+'_Upper':prefix,parent,wolf?diff(add(world[torso],[side*.19,-.14,depth*.88]),world[parent]):anatomy?anatomy.hip:bird?[side*.12,-.12,.05]:reptile?[side*(tortoise?.28:.25),-.07,depth*(tortoise?.72:1.02)]:id==='wolf'?[side*.19,-.14,depth*.88]:[side*(id==='golem'?.34:.30),id==='golem'?-0.54:-.22,depth*.96]);
   const knee=addJoint(bird?'Leg_Lower_'+suffix:reptile?legName+'_Lower':prefix+'Knee',hip,anatomy?anatomy.knee:bird?[side*.015,-.23,.07]:reptile?[side*(tortoise?.09:.19),tortoise?-.16:-.10,p===0?-.035:.07]:wolf?[side*.02,p===0?-.30:-.25,p===0?.045:-.15]:[side*(id==='golem'?.03:.30),id==='golem'?-.57:-.27,.03]);
   // 앞다리 손목·뒷다리 비절을 분리하고 기존 발끝 기준 높이를 유지한다.
   const ankle=wolf?addJoint(prefix+(p===0?'Wrist':'Hock'),knee,[side*.01,p===0?-.26:-.28,p===0?-.03:.25]):knee;
   const foot=addJoint(bird?'Leg_Foot_'+suffix:reptile?legName+'_Foot':prefix+'Foot',ankle,wolf?[0,p===0?-.12:-.15,p===0?-.015:-.10]:anatomy?anatomy.foot:bird?[0,-.23,-.09]:reptile?[side*.018,tortoise?-.18:-.12,-.045]:id==='wolf'?[side*.01,-.34,p===0?-.035:.13]:[side*.06,id==='golem'?-.42:-.30,-.10]);
   const toe=reptile?addJoint(legName+'_Toe',foot,[0,-.005,-.075]):foot;
   const digits=[];
   if(bird){
     for(let i=-1;i<=1;i++)digits.push(addJoint('Digit'+(i+2)+'_'+suffix,foot,[i*.033,-.013,-.015]));
     digits.push(addJoint('Hallux_'+suffix,foot,[0,0,0]));
   }else if(reptile){
     for(let i=0;i<4;i++)digits.push(addJoint(legName+'_Digit'+(i+1),toe,[(i-1.5)*.033,-.007,.005]));
   }
   legs.push({hip,knee,ankle,foot,toe,p,side,digits});
 }
 if(id==='golem'){
   for(const side of [-1,1]){
     const arm=addJoint('Arm'+side,torso,[side*.60,.30,0]);
     const fist=addJoint('Fist'+side,arm,[side*.17,-.53,0]);
     extras.push(arm,fist);
   }
 }
 if(bird)for(const side of [-1,1]){
   const name=side<0?'L':'R',a=addJoint('Wing1_'+name,torso,[side*.18,.025,.015]);
   const b=addJoint('Wing2_'+name,a,[side*.43,.01,.045]),c=addJoint('Wing3_'+name,b,[side*.40,0,.065]);
   // 실제 깃대 시작점에 관절을 배치하고 깃털마다 손목 또는 팔꿈치 움직임을 상속한다.
   const primary=[],secondary=[];
   for(let i=0;i<6;i++){const t=i/5;primary.push(addJoint('Primary'+(i+1)+'_'+name,c,[side*(.03+t*.22),0,.025+t*.06]));}
   for(let i=0;i<3;i++){
     const t=[1.25,3.75,5.75][i]/7,owner=t<.5?a:b;
     const base=add(add(world[a],mul(diff(world[c],world[a]),t)),[0,0,.075]);
     secondary.push(addJoint('Secondary'+(i+1)+'_'+name,owner,diff(base,world[owner])));
   }
   wings.push({side,a,b,c,primary,secondary});
 }
 if(bird)for(let i=-1;i<=1;i++)tailFeathers.push(addJoint('Tail_Feather_'+(i+2),tail,[i*.058*.7,0,.02]));
 if(id==='serpent'){
   let parent=tail;
   for(let i=0;i<12;i++){
     // 피부의 기존 중심선을 따라 골격도 완만하게 낮아지도록 배치한다.
     const mid=addJoint('Spine_Inter'+i,parent,[0,-.16/24,.125]);
     parent=addJoint('Spine'+i,mid,[0,-.16/24,.125]);extras.push(parent);serpentAxis.push(mid,parent);
   }
 }
 const base=cfg.palette,colors=[
   [base[0],base[1],base[2],1],
   [Math.min(1,base[0]*1.38),Math.min(1,base[1]*1.25),Math.min(1,base[2]*1.17),1],
   [.75,.69,.41,1],[.10,.12,.14,1],[.38,.62,.70,1]
 ];
 const groups=colors.map(()=>({p:[],n:[],uv:[],bones:[],weights:[],indices:[]}));
 function vertex(mat,bone,pos,normal,u,v,nextBone=bone,blend=0){
   const g=groups[mat],index=g.p.length/3;
   g.p.push(...pos);g.n.push(...norm(normal));g.uv.push(u,v);
   if(nextBone===bone||blend<=0){g.bones.push(bone,0,0,0);g.weights.push(1,0,0,0);}
   else {g.bones.push(bone,nextBone,0,0);g.weights.push(1-blend,blend,0,0);}
   return index;
 }
 function ball(mat,bone,center,radii,sides=14,rings=9){
   sides=radial(sides);rings=detail==='near'?rings:Math.max(4,Math.round(rings*detailScale));
   const g=groups[mat],rows=[];
   for(let i=0;i<=rings;i++){
     const a=i/rings*Math.PI,row=[];
     for(let k=0;k<=sides;k++){
       const b=k/sides*2*Math.PI,n=[Math.sin(a)*Math.cos(b),Math.cos(a),Math.sin(a)*Math.sin(b)];
       row.push(vertex(mat,bone,add(center,n.map((v,j)=>v*radii[j])),n.map((v,j)=>v/radii[j]),k/sides,i/rings));
     }rows.push(row);
   }
   for(let i=0;i<rings;i++)for(let k=0;k<sides;k++){
     const a=rows[i][k],b=rows[i+1][k];g.indices.push(a,b,a+1,a+1,b,b+1);
   }
 }
 function pipe(mat,bone,from,to,r0,r1,sides=10,endBone=bone){
   sides=radial(sides);
   const g=groups[mat],dir=norm(diff(to,from)),reference=Math.abs(dir[1])>.9?[0,0,1]:[0,1,0];
   const axis=norm(cross(dir,reference)),other=norm(cross(dir,axis)),rings=[];
   for(let j=0;j<3;j++){
     const t=j/2,r=r0*(1-t)+r1*t,center=add(from,mul(diff(to,from),t)),row=[];
     for(let k=0;k<=sides;k++){
       const v=k/sides*2*Math.PI,n=add(mul(axis,Math.cos(v)),mul(other,Math.sin(v)));
       row.push(vertex(mat,bone,add(center,mul(n,r)),n,k/sides,t,endBone,t*t*(3-2*t)*.5));
     }rings.push(row);
   }
   for(let j=0;j<2;j++)for(let k=0;k<sides;k++){
     const a=rings[j][k],b=rings[j+1][k];g.indices.push(a,b,a+1,a+1,b,b+1);
   }
 }
   function loft(mat,sections,axis,sides=10,camber=0){
     sides=radial(sides);
     const g=groups[mat],rows=[],u=norm(axis),dot=(a,b)=>a.reduce((sum,x,i)=>sum+x*b[i],0);
     const frames=[],arc=[0];
     for(let i=1;i<sections.length;i++){
       const [c,rx,ry]=sections[i],[prev,px,py]=sections[i-1];
       arc.push(arc[i-1]+Math.hypot(...diff(c,prev),rx-px,ry-py));
     }
     const totalArc=arc[arc.length-1];
     if(!Number.isFinite(totalArc)||totalArc<=1e-10)throw Error('CREATURE_LOFT_DEGENERATE_AXIS');
     // [연속 곡면] 목·꼬리·지느러미처럼 축이 크게 휘는 구간의
     // 단면 방향이 0벡터가 되거나 갑자기 뒤집히지 않게 한다.
     for(let i=0;i<sections.length;i++){
       const [c,rx,ry]=sections[i];
       let left=i-1,right=i+1;
       while(left>=0&&Math.hypot(...diff(c,sections[left][0]))<1e-10)left--;
       while(right<sections.length&&Math.hypot(...diff(sections[right][0],c))<1e-10)right++;
       const incoming=left>=0?diff(c,sections[left][0]):[0,0,0],outgoing=right<sections.length?diff(sections[right][0],c):[0,0,0];
       let direction=add(incoming,outgoing);
       if(Math.hypot(...direction)<1e-10)direction=Math.hypot(...outgoing)>1e-10?outgoing:incoming;
       if(Math.hypot(...direction)<1e-10)throw Error('CREATURE_LOFT_DEGENERATE_SECTION');
       const dir=norm(direction),project=a=>diff(a,mul(dir,dot(a,dir)));
       const prior=frames[i-1],transported=prior?project(prior.basis):null;
       let basis=project(u);
       if(Math.hypot(...basis)<1e-7){
         if(transported&&Math.hypot(...transported)>=1e-7)basis=transported;
         else{
           const fallback=[0,1,2].sort((a,b)=>Math.abs(dir[a])-Math.abs(dir[b]))[0],reference=[0,0,0];
           reference[fallback]=1;basis=project(reference);
         }
       }
       basis=norm(basis);
       if(transported&&Math.hypot(...transported)>=1e-7){
         const stable=norm(transported);
         if(dot(basis,stable)<0)basis=mul(basis,-1);
         // Keep the intended section axis for anatomy, with continuity only
         // near the axis singularity instead of arbitrary twisting.
         const mix=Math.max(0,Math.min(1,(.25-Math.hypot(...project(u)))/.25));
         if(mix>0)basis=norm(add(mul(basis,1-mix),mul(stable,mix)));
       }
       const v=norm(cross(dir,basis));
       frames.push({c,rx,ry,v,basis,dir});
     }
     // 곡률은 기존 단면 두께 안에서 깃대의 볼록한 중앙과 낮은 가장자리를 만든다.
     const point=(i,theta)=>{
       const {c,rx,ry,v,basis}=frames[i],cs=Math.cos(theta),sn=Math.sin(theta);
       return add(c,add(mul(basis,rx*cs),mul(v,ry*sn+camber*rx*sn*sn)));
     };
     for(let i=0;i<sections.length;i++){
       const [,, ,a,b=a,w=0]=sections[i],{rx,ry,v,basis}=frames[i],row=[];
       for(let k=0;k<=sides;k++){
         const theta=k===sides?0:k*2*Math.PI/sides,cs=Math.cos(theta),sn=Math.sin(theta);
         const tangent=diff(point(i,theta+.001),point(i,theta-.001));
         const longitudinal=diff(point(Math.min(i+1,sections.length-1),theta),point(Math.max(i-1,0),theta));
         const radialNormal=add(mul(basis,cs/rx),mul(v,sn/ry)),normal=cross(tangent,longitudinal);
         const length=Math.hypot(...normal),alignment=normal.reduce((sum,x,j)=>sum+x*radialNormal[j],0);
         const surfaceNormal=length>1e-12&&Math.abs(alignment)>1e-12?mul(normal,alignment<0?-1:1):radialNormal;
         // Use physical section travel and radius change so dense sections
         // do not stretch the same UV interval as long body segments.
         row.push(vertex(mat,a,point(i,theta),surfaceNormal,k/sides,arc[i]/totalArc,b,w));
       }
       rows.push(row);
     }
     function face(a,b,c){const p=[a,b,c].map(i=>g.p.slice(i*3,i*3+3)),n=cross(diff(p[1],p[0]),diff(p[2],p[0])),ref=[0,1,2].map(k=>g.n[a*3+k]+g.n[b*3+k]+g.n[c*3+k]);if(n.reduce((v,x,k)=>v+x*ref[k],0)<0)g.indices.push(a,c,b);else g.indices.push(a,b,c);}
     for(let i=0;i<rows.length-1;i++)for(let k=0;k<sides;k++){const a=rows[i][k],b=rows[i+1][k];face(a,a+1,b);face(a+1,b+1,b);}
     for(const last of [false,true]){
       const i=last?sections.length-1:0,[c,,,a,b=a,w=0]=sections[i],d=frames[i].dir,center=vertex(mat,a,c,mul(d,last?1:-1),.5,last?1:0,b,w);
       for(let k=0;k<sides;k++)face(center,rows[i][k],rows[i][k+1]);
     }
   }
 // 조류: 두께가 있는 단면 곡면과 깃털, 기존 스킨 내보내기 유지.
 if(bird){
   colors[1]=[.36,.25,.15,1];colors[2]=[.66,.43,.12,1];colors[3]=[.055,.035,.021,1];colors[4]=[.55,.43,.28,1];
   const H=world[head],T=world[tail],P=world[hips],B=world[torso];
   loft(0,[[add(H,[0,-.005,-.14]),.043,.052,head],[H,.13,.13,head],[world[neck2],.125,.14,head,neck2,.7],[world[neck1],.15,.17,neck1,torso,.3],[add(B,[0,-.025,-.04]),.215,.235,torso],[world[spine],.225,.23,spine,hips,.3],[P,.19,.18,hips],[T,.09,.09,hips,tail,.85],[add(T,[0,0,.10]),.04,.035,tail]],[1,0,0],16);
   loft(2,[[add(H,[0,-.015,-.09]),.073,.058,head,jaw,.25],[world[jaw],.065,.062,jaw],[add(H,[0,-.055,-.235]),.038,.042,jaw],[add(H,[0,-.11,-.27]),.009,.014,jaw]],[1,0,0],10);
   for(const side of [-1,1]){
     const c=add(H,[side*.105,.035,-.058]);
     loft(3,[[add(c,[side*-.012,0,0]),.022,.019,head],[c,.026,.024,head],[add(c,[side*.013,0,0]),.015,.015,head]],[0,1,0],8);
   }
   // 깃대 방향의 4단면과 6각 단면으로 두께 보존·모바일 경량화.
   function feather(mat,b,c,start,end,width){
     const d=diff(end,start);
     loft(mat,[[start,width*.20,.012,b,c,.1],[add(start,mul(d,.35)),width,.019,b,c,.35],[add(start,mul(d,.78)),width*.72,.012,c],[end,width*.05,.003,c]],[0,1,0],6,.06);
   }
   for(const wing of wings){
     const {side,a,b,c,primary,secondary}=wing,A=world[a],E=world[b],W=world[c];
     loft(0,[[add(A,[side*-.07,0,0]),.065,.12,torso,a,.45],[A,.085,.18,a],[E,.065,.215,a,b,.75],[W,.042,.155,b,c,.8],[add(W,[side*.27,-.02,.13]),.019,.057,c]],[0,1,0],12);
     for(let i=0;i<7;i++){const t=(i+.25)/7,base=add(A,mul(diff(W,A),t)),group=i<3?0:i<5?1:2,bone=joints[secondary[group]].parent;feather(i%3===0?4:1,bone,secondary[group],add(base,[0,0,.075]),add(base,[side*(.12+t*.18),-.015,.37+t*.09]),.073);}
     for(let i=0;i<6;i++){const t=i/5,base=add(W,[side*(.03+t*.22),0,.025+t*.06]),bone=primary[i];feather(3,c,bone,base,add(base,[side*(.38-.11*t),-.03,.16+.32*t]),.065);}
   }
   for(let i=0;i<7;i++){const x=(i-3)*.058;feather(i%2?1:4,tail,tailFeathers[i<2?0:i<5?1:2],add(T,[x*.35,0,.02]),add(T,[x,-.045,.42-Math.abs(x)*.45]),.062);}
   for(const l of legs){
     const A=world[l.hip],K=world[l.knee],F=world[l.foot];
     loft(0,[[A,.095,.10,hips,l.hip,.6],[add(A,mul(diff(K,A),.55)),.068,.075,l.hip,l.knee,.3],[K,.042,.043,l.knee]],[1,0,0],10);
     loft(2,[[K,.039,.041,l.knee],[add(K,mul(diff(F,K),.5)),.027,.031,l.knee,l.foot,.5],[F,.046,.043,l.foot]],[1,0,0],8);
     for(let i=-1;i<=1;i++){const b=l.digits[i+1],p=world[b],q=add(F,[i*.052,-.02,-.14]);loft(2,[[p,.022,.022,l.foot,b,.3],[q,.015,.017,b],[add(q,[0,-.022,-.038]),.004,.006,b]],[1,0,0],6);}
     loft(2,[[F,.023,.024,l.foot,l.digits[3],.3],[add(F,[l.side*.025,-.012,.10]),.012,.014,l.digits[3]],[add(F,[l.side*.025,-.035,.135]),.004,.005,l.digits[3]]],[1,0,0],6);
   }
 }else if(aquatic){
   // 물고기와 고래의 유선형 단면 및 두께 있는 지느러미를 같은 곡면 함수로 생성.
   const H=world[head],J=world[jaw],P=world[hips],T=world[tailFin],chain=[head,hips,...swimAxis];
   colors[1]=cetacean?[.36,.43,.49,1]:[.44,.57,.56,1];colors[2]=cetacean?[.47,.51,.55,1]:[.66,.67,.54,1];colors[3]=[.025,.035,.04,1];colors[4]=cetacean?[.19,.26,.32,1]:[.21,.33,.35,1];
   const profile=cetacean?
     [[H[2]-.46,.10,.09],[H[2]-.32,.23,.22],[H[2],.37,.34],[-.33,.43,.38],[0,.46,.39],[.50,.41,.36],[1,.33,.29],[1.5,.22,.20],[1.89,.15,.13],[2.23,.105,.085],[2.57,.075,.055],[T[2],.085,.038],[T[2]+.10,.025,.018]]:
     [[H[2]-.19,.035,.05],[H[2]-.10,.10,.13],[H[2],.16,.19],[-.2,.22,.27],[0,.23,.29],[.26,.21,.27],[.52,.16,.21],[.78,.11,.15],[.97,.065,.085],[1.10,.042,.047],[1.23,.035,.035],[T[2],.042,.04],[T[2]+.045,.014,.016]];
   const sections=[];
   function weight(z){let j=0;while(j<chain.length-2&&z>world[chain[j+1]][2])j++;const a=chain[j],b=chain[j+1],t=Math.max(0,Math.min(1,(z-world[a][2])/(world[b][2]-world[a][2])));return [a,b,t*t*(3-2*t)];}
   for(let i=0;i<profile.length-1;i++)for(let k=0;k<2;k++){
     const t=k/2,A=profile[i],B=profile[i+1],z=A[0]+(B[0]-A[0])*t,w=weight(z);
     sections.push([[0,P[1],z],A[1]+(B[1]-A[1])*t,A[2]+(B[2]-A[2])*t,...w]);
   }
   const last=profile.at(-1);sections.push([[0,P[1],last[0]],last[1],last[2],...weight(last[0])]);
   loft(0,sections,[1,0,0],24);
   // 입 주변 턱은 별도 변형 가능한 닫힌 표면, 눈은 작은 곡면.
   loft(2,[[add(J,[0,0,cetacean?-.22:-.07]),cetacean?.14:.035,cetacean?.035:.018,jaw],[J,cetacean?.25:.085,cetacean?.075:.032,jaw],[add(J,[0,-.015,cetacean?.24:.11]),cetacean?.21:.08,.035,head,jaw,.3]],[1,0,0],12);
   for(const side of [-1,1]){
     const eye=add(H,[side*(cetacean?.345:.145),cetacean?.045:.055,-.07]);
     loft(3,[[add(eye,[side*-.018,0,0]),.026,.021,head],[eye,.032,.028,head],[add(eye,[side*.018,0,0]),.018,.016,head]],[0,1,0],10);
   }
   for(const f of fins){
     const c=world[f.b],side=f.side,L=cetacean?.86:.27;
     loft(1,[[add(c,[side*-.04,.025,0]),.09,.12,hips,f.b,.55],[c,.072,cetacean?.23:.12,f.b],[world[f.tip],.048,cetacean?.19:.10,f.b,f.tip,.65],[add(c,[side*L,-L*.36,L*.77]),.011,.025,f.tip]],[0,1,0],12);
   }
   const D=world[dorsal];
   loft(4,[[add(D,[0,-.065,-.04]),.045,cetacean?.21:.15,swimBody[0],dorsal,.5],[D,.041,cetacean?.18:.14,dorsal],[world[dorsalTip],.022,.09,dorsal,dorsalTip,.65],[add(D,[0,cetacean?.22:.27,.23]),.007,.018,dorsalTip]],[1,0,0],12);
   // 어류는 수직 꼬리지느러미, 고래는 수평 꼬리엽.
   for(const {side:sign,b} of tailLobes){
     const d=cetacean?[sign,0,0]:[0,sign,0],axis=cetacean?[0,1,0]:[1,0,0],L=cetacean?.69:.29;
     loft(4,[[add(T,mul(d,-.025)),.038,.12,swimTail[2],tailFin,.6],[T,.041,cetacean?.23:.13,tailFin],[world[b],.027,cetacean?.19:.10,tailFin,b,.65],[add(add(T,mul(d,L)),[0,0,cetacean?.28:.16]),.006,.014,b]],axis,14);
   }
 }else if(reptile){
   const H=world[head],J=world[jaw],P=world[hips],N=world[neck1],Q=world[neck2];
   colors[1]=tortoise?[.36,.23,.10,1]:[.34,.39,.17,1];
   colors[2]=tortoise?[.49,.39,.22,1]:[.50,.49,.28,1];
   colors[3]=[.035,.025,.015,1];colors[4]=tortoise?[.20,.14,.075,1]:[.15,.19,.085,1];
   // 고정 등갑/배갑과 가동 목, 악어는 척추와 꼬리의 연속 단면을 생성한다.
   if(tortoise){
     loft(1,[[add(P,[0,.07,-.49]),.06,.06,hips],[add(P,[0,.13,-.36]),.31,.22,hips],[add(P,[0,.18,-.16]),.42,.33,hips],[add(P,[0,.19,.07]),.46,.35,hips],[add(P,[0,.15,.29]),.37,.28,hips],[add(P,[0,.08,.46]),.17,.12,hips],[add(P,[0,.035,.50]),.035,.035,hips]],[1,0,0],24);
     loft(2,[[add(P,[0,-.07,-.45]),.07,.032,hips],[add(P,[0,-.09,-.25]),.34,.06,hips],[add(P,[0,-.09,.05]),.40,.07,hips],[add(P,[0,-.09,.30]),.30,.06,hips],[add(P,[0,-.065,.43]),.06,.03,hips]],[1,0,0],18);
     // 등갑 상부의 독립 두께를 가진 판 형태. 등갑과 같은 뼈에 고정한다.
     for(let i=0;i<5;i++){
       const z=-.31+i*.145,y=.41+.12*Math.sin((i+.5)*Math.PI/5),w=.12+.035*Math.sin((i+.5)*Math.PI/5);
       loft(4,[[add(P,[0,y,z-.058]),.05,.018,hips],[add(P,[0,y+.018,z]),w,.028,hips],[add(P,[0,y,z+.058]),.05,.018,hips]],[1,0,0],8);
     }
     loft(0,[[add(P,[0,0,-.34]),.12,.11,hips],[N,.105,.09,neck1],[world[neckFold],.091,.0805,neck1,neckFold,.75],[Q,.077,.071,neckFold,neck2,.7],[H,.088,.083,neck2,head,.8],[add(H,[0,-.005,-.125]),.07,.048,head],[add(H,[0,-.02,-.16]),.026,.02,head]],[1,0,0],14);
   }else{
     const c=world[torso],start=add(H,[0,-.01,-.43]);
     const sections=[[start,.07,.045,head],[add(H,[0,0,-.30]),.15,.07,head],[add(H,[0,.03,-.10]),.19,.11,head],[H,.23,.15,head],[Q,.22,.14,head,neck2,.7],[N,.235,.16,neck1,torso,.3],[c,.30,.205,torso],[world[spine],.34,.23,spine,hips,.5],[P,.35,.23,hips],[add(P,[0,0,.30]),.29,.19,hips,tail,.3]];
     for(let i=0;i<reptileTail.length;i++){const b=reptileTail[i],t=i/(reptileTail.length-1);sections.push([world[b],.24*(1-t)**.8+.018,.19*(1-t)**.9+.015,i?reptileTail[i-1]:hips,b,.9]);}
     const end=reptileTail.at(-1);sections.push([add(world[end],[0,0,.17]),.006,.005,end]);
     loft(0,sections,[1,0,0],22);
     // 길게 이어지는 등판 돌기와 꼬리 볏은 몸체/꼬리 관절을 공유한다.
     for(let i=0;i<10;i++){const z=-.48+i*.19,b=[torso,spine,hips,...reptileTail].reduce((a,b)=>Math.abs(world[b][2]-z)<Math.abs(world[a][2]-z)?b:a),h=i<6?.21:.14-(i-6)*.017;
       for(const side of [-1,1])loft(4,[[add(P,[side*.10,h,z-.055]),.045,.025,b],[add(P,[side*.10,h+.035,z]),.052,.038,b],[add(P,[side*.10,h,z+.055]),.021,.012,b]],[1,0,0],6);
     }
   }
   if(tortoise){
     loft(2,[[add(J,[0,0,-.065]),.056,.026,jaw],[J,.072,.035,jaw],[add(J,[0,.005,.068]),.04,.025,head,jaw,.25]],[1,0,0],10);
     const ts=reptileTail.map((b,i)=>[world[b],.054-i*.015,.042-i*.011,b]);const tip=reptileTail.at(-1);ts.push([add(world[tip],[0,0,.055]),.008,.006,tip]);loft(0,ts,[1,0,0],10);
   }else{
     loft(2,[[add(J,[0,-.01,-.34]),.072,.024,jaw],[add(J,[0,-.01,-.21]),.142,.033,jaw],[J,.195,.05,jaw],[add(J,[0,.018,.15]),.17,.07,head,jaw,.45]],[1,0,0],16);
     for(const side of [-1,1])for(let i=0;i<7;i++){
       const p=add(J,[side*(.08+i*.015),.029,-.29+i*.052]);
       loft(2,[[p,.014,.014,jaw],[add(p,[0,.039+(i%2)*.012,0]),.003,.003,jaw]],[1,0,0],6);
     }
   }
   for(const side of [-1,1]){
     const eye=add(H,[side*(tortoise?.077:.19),tortoise?.035:.097,-.035]);
     loft(3,[[add(eye,[side*-.012,0,0]),.017,.017,head],[eye,.021,.021,head],[add(eye,[side*.012,0,0]),.014,.014,head]],[0,1,0],8);
   }
   for(const l of legs){const A=world[l.hip],K=world[l.knee],F=world[l.foot],U=world[l.toe],w=tortoise?.105:.085;
     loft(0,[[add(A,[-l.side*.045,.025,0]),w,w,hips,l.hip,.5],[A,w,w,l.hip],[K,w*.82,w*.78,l.hip,l.knee,.8],[F,w*.68,w*.57,l.knee,l.foot,.8],[U,w*.57,w*.38,l.foot,l.toe,.7]],[0,0,1],12);
     for(let i=0;i<4;i++){const x=(i-1.5)*.033,b=l.digits[i],base=world[b],tip=add(U,[x*1.25,-.026,-(tortoise?.055:.087)+Math.abs(x)*.3]);loft(4,[[base,.014,.014,l.toe,b,.35],[tip,.004,.004,b]],[1,0,0],6);}
   }
 }else if(id==='serpent'){
   const chain=[head,torso,tail,...serpentAxis];
   const sections=[
     [world[head][2]-.29,world[head][1]-.045,.055,.045],
     [world[head][2]-.18,world[head][1]-.018,.135,.09],
     [world[head][2],world[head][1],.215,.135],
     [world[head][2]+.24,world[head][1]-.025,.175,.13],
     [world[torso][2],world[torso][1],.255,.235],
     [world[tail][2],world[tail][1],.27,.25],
     ...extras.map((k,i)=>{
       const t=(i+1)/extras.length;
       return [world[k][2],world[k][1],.27*(1-t)**.85+.027,.25*(1-t)**.85+.023];
     }),
     [world[extras.at(-1)][2]+.21,world[extras.at(-1)][1]-.02,.009,.008]
   ];
   const lo=sections[0][0],hi=sections.at(-1)[0],sides=radial(20),rings=detail==='near'?56:Math.round(56*detailScale);
   // 형태 제어점 사이 매끄러운 보간. 폐곡면의 단면 너비는 항상 양수.
   function section(z){
     let j=0;while(j<sections.length-2&&z>sections[j+1][0])j++;
     const a=sections[j],b=sections[j+1],t=Math.max(0,Math.min(1,(z-a[0])/(b[0]-a[0]))),w=t*t*(3-2*t);
     return [a[1]+(b[1]-a[1])*w,a[2]+(b[2]-a[2])*w,a[3]+(b[3]-a[3])*w];
   }
   function point(z,theta){
     const [cy,rx,ry]=section(z);
     return [rx*Math.cos(theta),cy+ry*Math.sin(theta),z];
   }
   function binding(z){
     let j=0;while(j<chain.length-2&&z>world[chain[j+1]][2])j++;
     const a=chain[j],b=chain[j+1];
     const t=Math.max(0,Math.min(1,(z-world[a][2])/(world[b][2]-world[a][2])));
     return [a,b,t*t*(3-2*t)];
   }
   const rows=[],g=groups[0];
   for(let i=0;i<=rings;i++){
     const z=lo+(hi-lo)*i/rings,row=[],[a,b,w]=binding(z);
     for(let k=0;k<=sides;k++){
       const theta=k===sides?0:k/sides*2*Math.PI;
       const tangent=diff(point(z,theta+.001),point(z,theta-.001));
       const longitudinal=diff(point(Math.min(hi,z+.001),theta),point(Math.max(lo,z-.001),theta));
       // 앞쪽 아래턱에만 턱 가중치를 섞어 기존 턱 모션을 유지한다.
       const jawWeight=z<world[head][2]&&Math.sin(theta)<0?Math.min(.8,-Math.sin(theta)*.8*(world[head][2]-z)/.29):0;
       row.push(jawWeight>0?vertex(0,head,point(z,theta),cross(tangent,longitudinal),k/sides,i/rings,jaw,jawWeight):
         vertex(0,a,point(z,theta),cross(tangent,longitudinal),k/sides,i/rings,b,w));
     }
     rows.push(row);
   }
   for(let i=0;i<rings;i++)for(let k=0;k<sides;k++){
     const a=rows[i][k],b=rows[i+1][k];
     g.indices.push(a,a+1,b,a+1,b+1,b);
   }
   // 양 끝은 별도 중심점과 올바른 면 방향으로 닫는다.
   for(const rear of [false,true]){
     const z=rear?hi:lo,cy=section(z)[0],row=rows[rear?rings:0],bone=rear?chain.at(-1):head;
     const center=vertex(0,bone,[0,cy,z],[0,0,rear?1:-1],.5,rear?1:0);
     for(let k=0;k<sides;k++)if(rear)g.indices.push(center,row[k],row[k+1]);else g.indices.push(center,row[k+1],row[k]);
   }
 }else if(id==='wolf'){
   // 늑대: 몸통·목·주둥이·귀·다리·꼬리의 해부학 단면을 단일 표피로 합성.
   const parts=[];
   function ell(b,c,rad){parts.push({b,dist(p){const q=diff(p,c),k0=Math.hypot(...q.map((x,i)=>x/rad[i])),k1=Math.hypot(...q.map((x,i)=>x/(rad[i]*rad[i])));return k1>1e-10?k0*(k0-1)/k1:-Math.min(...rad);}});}
   function limb(b,a,z,r0,r1,bulge=0){const v=diff(z,a),l=v.reduce((n,x)=>n+x*x,0);parts.push({b,dist(p){const q=diff(p,a),t=Math.max(0,Math.min(1,q.reduce((n,x,i)=>n+x*v[i],0)/l));const envelope=Math.sin(Math.PI*t)**2*(1-.45*t);return Math.hypot(...diff(q,mul(v,t)))-(r0+(r1-r0)*t+bulge*envelope);}});}
   const center=world[torso],h=world[head];
   ell(wolfChest,add(center,[0,.015,-.29]),[.30,.32,.36]);
   ell(torso,add(center,[0,-.025,.05]),[.24,.23,.38]);
   ell(wolfLoin,add(center,[0,.005,.34]),[.27,.27,.30]);
   limb(wolfNeck,world[wolfNeck],world[wolfNeckTip],.24,.21);
   limb(wolfNeckTip,world[wolfNeckTip],h,.21,.19);
   ell(head,add(h,[0,.045,-.06]),[.20,.20,.23]);
   ell(head,add(h,[0,-.025,-.26]),[.14,.11,.20]);
   ell(jaw,add(h,[0,-.115,-.22]),[.12,.08,.16]);
   for(const sign of [-1,1])limb(head,add(h,[sign*.11,.12,.015]),add(h,[sign*.15,.32,.035]),.12,.042);
   for(const l of legs){
     const hip=world[l.hip],knee=world[l.knee],foot=world[l.foot];
     limb(l.hip,add(hip,[0,.15,0]),knee,l.p===0?.145:.16,.105,l.p===0?.020:.030);
     limb(l.knee,knee,world[l.ankle],.105,.082,.009);
     limb(l.ankle,world[l.ankle],foot,.082,.075);
     ell(l.foot,add(foot,[0,-.01,-.043]),[.10,.075,.13]);
   }
   const tb=world[tail],tm=add(tb,[0,-.13,.23]),tt=add(tb,[0,-.28,.48]);
   limb(tail,tb,tm,.15,.115);limb(tail,tm,tt,.115,.055);
   const smoothMin=(a,b,k)=>{const h=Math.max(k-Math.abs(a-b),0)/k;return Math.min(a,b)-h*h*k*.25;};
   const field=p=>{let d=Infinity;for(const q of parts)d=smoothMin(d,q.dist(p),.10);return d;};
   // 격자 공유 교차점으로 닫힌 등위면을 추출한다. 원래 관절 이름·클립은 유지한다.
   const lo=[-.48,-.09,-1.04],hi=[.48,1.49,1.20],g=groups[0],grid=detail==='near'?[8,12,18]:detail==='mid'?[7,10,16]:[6,9,13],step=grid.map((v,i)=>(hi[i]-lo[i])/v);
   const nx=grid[0]+1,ny=grid[1]+1,at=(x,y,z)=>x+nx*(y+ny*z),points=[],values=[];
   for(let z=0;z<=grid[2];z++)for(let y=0;y<=grid[1];y++)for(let x=0;x<=grid[0];x++){
     const p=[lo[0]+x*step[0],lo[1]+y*step[1],lo[2]+z*step[2]];points.push(p);values.push(field(p));
   }
   const cache=new Map();
   function edge(a,b){
     const key=a<b?a+':'+b:b+':'+a;if(cache.has(key))return cache.get(key);
     // 선형 교차점의 오차를 기존 등위면에서 줄인다. 정점 수·공유 교차점·격자 예산은 유지.
     let left=0,right=1,lv=values[a],rv=values[b];
     const delta=diff(points[b],points[a]),sample=t=>field(add(points[a],mul(delta,t)));
     let t=lv/(lv-rv),error=Math.abs(sample(t));
     for(let i=0;i<8;i++){
       const mid=(left+right)/2,value=sample(mid);
       if(Math.abs(value)<error){t=mid;error=Math.abs(value);}
       if((value<0)===(lv<0)){left=mid;lv=value;}else{right=mid;rv=value;}
     }
     const secant=left+(right-left)*lv/(lv-rv);
     if(Number.isFinite(secant)&&Math.abs(sample(secant))<error)t=secant;
     const p=add(points[a],mul(delta,t)),eps=.002;
     const n=[0,1,2].map(axis=>{const d=[0,0,0];d[axis]=eps;return field(add(p,d))-field(diff(p,d));});
     const byBone=new Map();for(const q of parts){const d=q.dist(p);byBone.set(q.b,Math.min(byBone.get(q.b)??Infinity,d));}
     // 5번째 관절의 점수를 경계값으로 빼면 상위 네 관절의 교체 시 영향이 0에서 연속적으로 바뀐다.
     // 실제 몸통 크기에 비례한 감쇠 폭을 사용하고 모바일의 4관절 한도는 유지한다.
     const ranked=[...byBone].sort((a,b)=>a[1]-b[1]||a[0]-b[0]),best=ranked.slice(0,4),
       falloff=.25*cfg.height/.90,cutoff=Math.exp(-(ranked[4][1]-ranked[0][1])/falloff),
       score=best.map(([,d])=>Math.max(0,Math.exp(-(d-best[0][1])/falloff)-cutoff));
     let total=score.reduce((a,b)=>a+b,0);
     if(total<1e-12){score.fill(0);score[0]=1;total=1;}
     const v=vertex(0,best[0][0],p,n,(p[2]-lo[2])/(hi[2]-lo[2]),(p[1]-lo[1])/(hi[1]-lo[1]));
      for(let i=0;i<4;i++){g.bones[v*4+i]=best[i][0];g.weights[v*4+i]=score[i]/total;}
     cache.set(key,v);return v;
   }
   function face(a,b,c){
     const p=[a,b,c].map(i=>g.p.slice(i*3,i*3+3)),n=cross(diff(p[1],p[0]),diff(p[2],p[0])),ref=[0,1,2].map(k=>g.n[a*3+k]+g.n[b*3+k]+g.n[c*3+k]);
     if(n.reduce((v,x,k)=>v+x*ref[k],0)<0)g.indices.push(a,c,b);else g.indices.push(a,b,c);
   }
   const tetra=[[0,5,1,6],[0,1,2,6],[0,2,3,6],[0,3,7,6],[0,7,4,6],[0,4,5,6]];
   for(let z=0;z<grid[2];z++)for(let y=0;y<grid[1];y++)for(let x=0;x<grid[0];x++){
     const c=[at(x,y,z),at(x+1,y,z),at(x+1,y+1,z),at(x,y+1,z),at(x,y,z+1),at(x+1,y,z+1),at(x+1,y+1,z+1),at(x,y+1,z+1)];
     for(const t of tetra){const ins=t.map(i=>c[i]).filter(i=>values[i]<0),out=t.map(i=>c[i]).filter(i=>values[i]>=0);
       if(ins.length===1)face(...out.map(v=>edge(ins[0],v)));
       else if(ins.length===3)face(...ins.map(v=>edge(out[0],v)));
       else if(ins.length===2){const a=edge(ins[0],out[0]),b=edge(ins[0],out[1]),c=edge(ins[1],out[0]),d=edge(ins[1],out[1]);face(a,b,c);face(b,d,c);}
     }
   }
   if(!g.indices.length)throw Error('EMPTY_QUADRUPED_SURFACE');
 }else{
  ball(0,torso,world[torso],id==='golem'?[.55,.64,.37]:id==='serpent'?[.31,.25,.54]:[.35,.28,.54],18,10);
  ball(1,head,world[head],id==='golem'?[.33,.33,.30]:[.26,.22,.29]);
  ball(id==='golem'?4:2,jaw,world[jaw],[.13,.08,.15],10,7);
  if(id==='spider'||id==='beetle')ball(1,tail,world[tail],[.37,.32,.42],17,10);
  if(id==='wolf')pipe(1,tail,world[tail],add(world[tail],[0,.18,.40]),.14,.05);
  if(id==='golem')ball(4,jaw,add(world[torso],[0,.10,-.33]),[.15,.18,.07]);
  for(const leg of legs){
    pipe(0,leg.hip,world[leg.hip],world[leg.knee],id==='golem'?.24:.115,.07,10,id==='golem'?leg.hip:leg.knee);
    pipe(1,leg.knee,world[leg.knee],world[leg.foot],id==='golem'?.18:.08,.035,10,id==='golem'?leg.knee:leg.foot);
    ball(2,leg.foot,world[leg.foot],id==='golem'?[.23,.10,.27]:[.075,.04,.11],10,6);
  }
  for(let i=0;i<extras.length;i++){
    const k=extras[i],center=world[k],parent=joints[k].parent;
    if(id==='golem'){
      if(joints[k].name.startsWith('Arm'))pipe(0,k,world[parent],center,.20,.14);
      else ball(1,k,center,[.23,.25,.24]);
    }else pipe(i%2?1:0,k,center,add(center,[0,0,.31]),Math.max(.04,.29-i*.017),Math.max(.03,.27-i*.018),12);
  }
 }
 const extraClips=extended?SHARED_CREATURE_ACTION_LIBRARY[id]:[];
 // [휴식 모션] 기존 확장팩에만 추가한다. 낮춤-유지-기립을 동일한 자세 곡선으로 합성.
 const restClips=extended?(wolf?['SIT_DOWN','SEATED_REST','STAND_UP']:reptile?['Lower_To_Rest','Ground_Rest','Rise']:bird?['Crouch_Down','Crouch_Rest','Rise']:[]):[];
 let restDepth=restClips.length?Math.min(wolf?.21:bird?.13:tortoise?.065:.075,...legs.map(l=>{
   const a=world[l.hip],b=world[l.knee],c=world[wolf?l.ankle:l.foot],
    L1=Math.hypot(...diff(b,a)),L2=Math.hypot(...diff(c,b));
   return Math.max(0,Math.min((a[1]-c[1])*.40,(Math.hypot(...diff(c,a))-Math.abs(L1-L2))*.35));
 })):0;
 // [가동 범위 자동 산출] 기준 관절의 실제 굽힘에서 허용되는 추가 굽힘을 계산한다.
 // 휴식 전체 구간의 몸통 하강·기울기를 함께 제한해 발을 억지로 당기거나 관절을 뒤집지 않는다.
 // 이 값은 제작용 안전 한도이며 실제 동물의 임상적 가동 범위는 아니다.
 let restScale=1;
 if(restClips.length){
   const clampCos=v=>Math.max(-1,Math.min(1,v));
   const ranges=legs.map(l=>{
     const a=world[l.hip],b=world[l.knee],c=world[wolf?l.ankle:l.foot],L1=Math.hypot(...diff(b,a)),L2=Math.hypot(...diff(c,b));
     const flex=d=>Math.acos(clampCos((d*d-L1*L1-L2*L2)/(2*L1*L2)));
     const bindFlex=flex(Math.hypot(...diff(c,a)));
     return {local:diff(a,world[hips]),target:c,L1,L2,flex,min:Math.max(0,bindFlex-.18),max:Math.min(Math.PI-.12,bindFlex+.65)};
   });
   for(let attempt=0;attempt<=20;attempt++){
     const scale=1-attempt/20;
     let valid=true;
     for(let i=0;i<=24&&valid;i++){
       const u=i/24,k=u*scale,angle=wolf?.12*k:0,cs=Math.cos(angle),sn=Math.sin(angle);
       for(const leg of ranges){
         const [x,y,z]=leg.local,A=add(world[hips],[x,cs*y-sn*z-restDepth*k,sn*y+cs*z]),d=Math.hypot(...diff(leg.target,A)),bend=leg.flex(d);
         if(d<Math.abs(leg.L1-leg.L2)+1e-6||d>leg.L1+leg.L2-1e-6||bend<leg.min-1e-8||bend>leg.max+1e-8){valid=false;break;}
       }
     }
     if(valid||attempt===20){restScale=scale;break;}
   }
   restDepth*=restScale;
 }
 const clips=reptile?['Idle','Idle_Look','Walk','Run','Alert','Threat','Attack','Hit','Death','Flee_Start',...extraClips]:aquatic?['Idle','Idle_Look','Swim_Slow','Swim_Fast','Surface','Dive','Alert','Threat','Attack','Hit','Death','Flee_Start',...extraClips]:bird?['Idle','Idle_Look','Peck','Walk','Run','Alert','Threat','Attack','Hit','Death','Fly_Flap','Fly_Glide','TakeOff','Land','Hover','Wing_Fold','Wing_Spread',...extraClips]:['IDLE_BREATH','WALK','RUN','TURN','ATTACK_A','ATTACK_B','SKILL_PREPARE','SKILL_RELEASE','HIT_FRONT','DEATH',cfg.signature,...extraClips];
 clips.push(...restClips);
 function pose(clip,t){
   if(reptile){
     const phase=t*Math.PI*2,cycle=Math.sin(phase),sweep=Math.sin(Math.PI*t),event=pulse(t,.62,.16);
     const walk=['Walk','Run','Flee_Start'].includes(clip),swim=crocodile&&['Swim_Slow','Swim_Fast','Dive','Surface'].includes(clip);
     const speed=clip==='Run'||clip==='Swim_Fast'||clip==='Flee_Start'?.52:.28,turn=clip==='Turn_L'?-sweep*.40:clip==='Turn_R'?sweep*.40:0;
     const transition=t*t*(3-2*t),withdraw=tortoise?(clip==='Withdraw'?transition:clip==='Extend'?1-transition:0):0;
     const a={[hips]:[clip==='Dive'?.22*sweep:clip==='Surface'?-.22*sweep:0,turn,clip==='Death'?.75*t:0],[spine]:[0,tortoise?0:.025*cycle,0],[torso]:[0,tortoise?0:.045*cycle,0],[neck1]:[withdraw*.26+(clip==='Graze'?.20*event:0),0,0],[neck2]:[-withdraw*.35,0,0],[head]:[clip==='Alert'?-.13*event:clip==='Drink'?.30*event:0,clip==='Idle_Look'?.24*cycle:0,0],[jaw]:[clip==='Attack'?-(crocodile?.82:.27)*pulse(t,.38,.24):clip==='Threat'?-(crocodile?.48:.10)*sweep:0,0,0]};
     if(clip==='Hit')a[head]=[-.18*event,0,.15*event];
     if(clip==='Curious')a[head]=[-.08*sweep,.22*cycle,.10*sweep];
     if(tortoise){a[neckFold]=[-withdraw*.14,0,0];a[neck2][0]=-withdraw*.21;}
     const tailLength=world[reptileTail.at(-1)][2]-world[tail][2];
     for(const [i,b] of reptileTail.entries()){
       const f=(world[b][2]-world[tail][2])/tailLength,scale=crocodile&&i?joints[b].position[2]/.23:1;
       a[b]=[0,scale*((swim?speed*(.40+.55*f):walk?.08:.025)*Math.sin(phase-f*3.64)+(clip==='TailWhip'?.7*event*(.35+.49*f):0)),0];
     }
     for(const l of legs){const step=Math.sin(phase+Math.PI*(l.p+(l.side<0?0:1)));
       a[l.hip]=[walk?speed*step:swim?-.22:withdraw*.24,0,l.side*(walk?.09*step:swim?-.22:withdraw*.32)];
       a[l.knee]=[walk?Math.max(0,-step)*speed*.65:swim?.36:withdraw*.26,0,0];
       a[l.foot]=[walk?-.18*Math.max(0,-step):swim?-.18:0,0,0];a[l.toe]=[walk?.12*Math.max(0,-step):0,0,0];
       for(const b of l.digits)a[b]=[swim?-.12:withdraw*.26,0,0];
     }
     return a;
   }
   if(aquatic){
     const phase=2*Math.PI*t,cycle=Math.sin(phase),sweep=Math.sin(Math.PI*t),event=pulse(t,.52,.22);
     const fast=['Swim_Fast','Flee_Start'].includes(clip),moving=fast||clip.startsWith('Swim_')||['Surface','Dive','Breach','School'].includes(clip);
     const amp=moving?(fast?.48:.22):.045,turn=clip==='Swim_Turn_L'?-sweep*.47:clip==='Swim_Turn_R'?sweep*.47:0;
     const pitch=['Surface','Swim_Ascend','Breach'].includes(clip)?-.38*sweep:['Dive','Swim_Descend'].includes(clip)?.38*sweep:0;
     const a={[hips]:[pitch,turn*.45,0],[head]:[clip==='Feed'?.16*event:0,-turn*.25+(clip==='Idle_Look'?.18*cycle:0),0],[jaw]:[clip==='Feed'||clip==='Attack'?-.30*event:clip==='Call'?-.09*event:0,0,0],[dorsal]:[0,0,.035*cycle]};
     // 척추 길이로 위상을 계산하고 짧은 분절에는 비례한 회전을 분배한다.
     // 어류는 좌우 굴곡, 고래는 상하 굴곡을 기본 추진축으로 사용한다.
     const axisLength=world[tailFin][2],nominal=axisLength/7;
     for(const b of swimAxis){
       const z=world[b][2],fraction=z/axisLength,segment=joints[b].position[2]/nominal;
       const envelope=cetacean?.08+1.02*fraction**2:.24+.86*fraction**1.45;
       const wave=amp*envelope*segment*Math.sin(phase-fraction*3.85);
       a[b]=cetacean?[wave,turn*.13*segment,0]:[0,wave+turn*.13*segment,0];
     }
     const brake=['Feed','Surface','Dive','Swim_Descend','Swim_Ascend'].includes(clip)?event:0;
     for(const {side,b,tip} of fins){
       a[b]=[.09*cycle+(clip==='Dive'?.21*sweep:0),side*(.10*cycle+.14*brake),side*(.12*cycle+turn*.25)];
       a[tip]=[.035*Math.sin(phase-.42),side*.06*brake,side*(.055*Math.sin(phase-.5)+turn*.12)];
     }
     a[dorsalTip]=[0,0,(cetacean?.018:.045)*Math.sin(phase-.6)];
     for(const {side,b} of tailLobes){
       const flex=amp*.23*Math.sin(phase-4.25);
       a[b]=cetacean?[flex,side*turn*.06,0]:[0,flex,side*.045*brake];
     }
     if(clip==='Surface_Breathe'){a[hips]=[-.10*sweep,0,0];a[head]=[-.08*sweep,0,0];}
     if(clip==='Death')a[hips]=[.12*t,0,.92*t];
     if(clip==='Hit')a[hips]=[0,.18*event,.15*event];
     if(clip==='Threat')a[head]=[0,.16*cycle,0];
     return a;
   }
   if(bird){
     const phase=t*Math.PI*2,cycle=Math.sin(phase),sweep=Math.sin(Math.PI*t),wave=pulse(t,.55,.22);
     const fly=clip.startsWith('Fly_')||['TakeOff','Land','Hover'].includes(clip),flap=['Fly_Flap','Hover','TakeOff','Land','Fly_Climb','Flee_Start'].includes(clip);
     const transition=t*t*(3-2*t),spread=clip==='TakeOff'?transition:clip==='Land'?1-transition:fly?1:clip==='Wing_Spread'?transition:clip==='Wing_Fold'?1-transition:clip==='Threat'?sweep:clip==='Flee_Start'?transition:0;
     const bank=clip==='Fly_Bank_L'?-sweep*.52:clip==='Fly_Bank_R'?sweep*.52:0;
     const flapAngle=flap?Math.sin(phase*(clip==='Hover'?2:1))*(clip==='Fly_Climb'?.68:.92)*spread:0;
     const pitch=clip==='Fly_Dive'?sweep*.62:clip==='Fly_Climb'?-sweep*.34:clip==='TakeOff'?-.32*sweep:clip==='Land'?.25*sweep:0;
     const a={[hips]:[pitch,0,bank],[spine]:[.012*cycle,0,0],[torso]:[.018*cycle,0,0],[neck1]:[clip==='Peck'?.38*wave:0,0,0],[neck2]:[clip==='Peck'?.28*wave:0,0,0],[head]:[clip==='Peck'?.65*wave:clip==='Alert'?-.22*wave:0,clip==='Idle_Look'?.48*cycle:0,0],[jaw]:[clip==='Call'?-.24*wave:clip==='Attack'?-.3*wave:0,0,0],[tail]:[fly?-.15+.1*cycle:0,bank*.4,0]};
     if(clip==='Death')a[hips]=[.38*t,0,1.15*t];
     if(clip==='Hit')a[torso]=[-.18*wave,0,.13*wave];
     if(clip==='Attack')a[head]=[.35*wave,0,0];
     if(clip==='Groom')a[head]=[.48*wave,.8*wave,0];
     if(clip==='Curious')a[head]=[.14*wave,.25*cycle,.16*wave];
     for(const {side,a:u,b:v,c:w,primary,secondary} of wings){
       // 어깨는 뒤쪽으로, 팔꿈치는 반대 방향으로 접고 손목에서 깃을 몸쪽으로 모은다.
       const fold=1-spread;
       a[u]=[0,-side*fold*1.18,side*(flapAngle-fold*.18)];
       a[v]=[0,side*fold*1.82,side*(flap?Math.sin(phase-.48)*.43*spread:0)];
       a[w]=[0,-side*fold*1.95,side*(flap?Math.sin(phase-.85)*.25*spread:0)];
       for(let i=0;i<primary.length;i++)a[primary[i]]=[0,-side*fold*(.12+i*.035),side*(flap?Math.sin(phase-1-i*.12)*.13*spread:0)];
       for(let i=0;i<secondary.length;i++)a[secondary[i]]=[0,side*fold*(.06+i*.03),side*(flap?Math.sin(phase-.5-i*.15)*.085*spread:0)];
     }
     for(let i=0;i<tailFeathers.length;i++)a[tailFeathers[i]]=[.06*cycle*spread,(i-1)*(-.14*spread+.09*(1-spread)),bank*.16];
     for(const l of legs){
       const walking=['Walk','Run'].includes(clip),s=Math.sin(phase+(l.side<0?0:Math.PI)),tuck=fly?spread:0;
       a[l.hip]=[walking?s*(clip==='Run'?.55:.32):-.52*tuck,0,0];
       a[l.knee]=[walking?Math.max(0,-s)*.42:.82*tuck,0,0];
       a[l.foot]=[walking?-.2*Math.max(0,-s):-.35*tuck,0,0];
       const grip=walking?Math.max(0,-s)*.32:fly?.62*tuck:clip==='Attack'?.65*wave:0;
       for(let i=0;i<l.digits.length;i++)a[l.digits[i]]=[(i===3?1:-1)*grip,0,0];
     }
     return a;
   }
   const a=t*Math.PI*2,locomotion=clip==='WALK'||clip==='RUN',fast=clip==='RUN';
   const wind=pulse(t,.26,.18),contact=pulse(t,.57,.17),rebound=pulse(t,.78,.15);
   const charge=pulse(t,.44,.32),impact=pulse(t,.69,.15),idle=Math.sin(a);
   const angles={
     [torso]:[.028*idle,clip==='TURN'?.33*idle:0,.03*Math.cos(a)],
     [head]:[.036*idle,.025*Math.cos(a),0],
     [tail]:[.09*Math.sin(a+.5),.19*Math.sin(a+.7),0],
     [jaw]:[.023*idle,0,0]
   };
   // 종족별 공격: 이빨/뿔의 전방 찌르기와 측면 쓸기 동작이 분리된다.
   if(clip==='ATTACK_A'){
     angles[torso]=[-.28*wind+.34*contact,-.09*wind,.06*rebound];
     angles[head]=[-.36*wind+.57*contact,0,-.05*contact];
     angles[jaw]=[.30*wind-.64*contact,0,0];
   }else if(clip==='ATTACK_B'){
     angles[torso]=[.08*wind-.20*contact,-.37*wind+.53*contact,.18*wind-.21*contact];
     angles[head]=[.18*wind-.32*contact,.29*wind-.44*contact,.13*wind];
     angles[tail]=[-.14*wind+.29*contact,.54*wind-.71*contact,0];
     angles[jaw]=[-.19*wind+.30*contact,0,.13*wind];
   }else if(clip==='SKILL_PREPARE'){
     angles[torso]=[-.34*charge,.12*charge,.10*charge];
     angles[head]=[-.42*charge,.17*charge,0];
     angles[jaw]=[-.30*charge,0,0];
     angles[tail]=[.21*charge,-.22*charge,.07*charge];
   }else if(clip==='SKILL_RELEASE'){
     angles[torso]=[-.27*wind+.46*impact,.21*impact,.13*rebound];
     angles[head]=[-.39*wind+.68*impact,-.24*impact,0];
     angles[jaw]=[-.34*wind+.78*impact,0,0];
     angles[tail]=[.17*wind-.43*impact,-.20*wind+.52*impact,0];
   }else if(clip===cfg.signature){
     angles[torso]=[-.38*wind+.49*contact,.17*wind-.19*contact,.12*contact];
     angles[head]=[-.65*wind+.74*contact,.22*contact,.11*wind];
     angles[jaw]=[-.50*wind+.83*contact,0,0];
     angles[tail]=[.40*wind-.38*contact,.44*wind+.25*contact,0];
   }
   // 실제 다리·팔·척추 관절은 몸통과 서로 다른 시간차를 가진다.
   for(const l of legs){
     const phase=a+Math.PI*(l.p+(l.side<0?0:1));
     const step=Math.sin(phase),k=locomotion?(fast?.67:.36):.032;
     angles[l.hip]=[k*step,.09*step,l.side*.20*k*step];
     angles[l.knee]=[Math.max(0,-step)*k*.73,0,0];
     angles[l.foot]=[-Math.max(0,-step)*k*.38,.04*step,0];
     if(clip==='ATTACK_A'){
       const front=l.p===0?1:.35;
       angles[l.hip][0]+=-.35*wind*front+.43*contact*front;
       angles[l.knee][0]+=.31*contact*front;
     }else if(clip==='ATTACK_B'){
       angles[l.hip][1]+=l.side*(.29*wind-.44*contact);
       angles[l.foot][2]+=l.side*.19*contact;
     }else if(clip==='SKILL_PREPARE'){
       angles[l.hip][0]+=.26*charge;
       angles[l.knee][0]+=.29*charge;
     }else if(clip==='SKILL_RELEASE'){
       angles[l.hip][0]+=-.31*wind+.39*impact;
       angles[l.knee][0]+=.37*impact;
     }else if(clip===cfg.signature){
       angles[l.hip][0]+=l.p%2===0?-.31*wind+.39*contact:.21*wind-.27*contact;
       angles[l.knee][0]+=.33*contact;
     }
   }
   for(let i=0;i<extras.length;i++){
     const k=extras[i],phase=a-i*.39,delay=pulse(t,.58+i*.016,.19);
     angles[k]=[.12*Math.sin(phase),.18*Math.sin(phase*.78),.05*Math.cos(phase)];
     if(clip==='ATTACK_A')angles[k][0]+=-.34*wind+.44*contact;
     else if(clip==='ATTACK_B')angles[k][1]+=.40*wind-.49*contact;
     else if(clip==='SKILL_PREPARE')angles[k][0]+=-.31*charge;
     else if(clip==='SKILL_RELEASE')angles[k][0]+=.52*delay;
     else if(clip===cfg.signature){angles[k][0]+=.51*delay;angles[k][1]+=.35*contact}
   }
   // 종별 특징은 같은 일반 공격 프레임을 색상만 바꿔 공유하지 않는다.
   if(id==='wolf'){
     if(clip==='ATTACK_A'||clip===cfg.signature)angles[head][0]+=-.20*wind+.24*contact;
     if(clip===cfg.signature)angles[head][0]-=.40*wind;
   }else if(id==='spider'){
     if(clip==='ATTACK_B')angles[tail][0]+=.39*contact;
     if(clip==='SKILL_RELEASE'||clip===cfg.signature)angles[head][1]+=.35*impact;
   }else if(id==='beetle'){
     if(clip==='ATTACK_A'||clip===cfg.signature)angles[jaw][0]+=-.40*wind+.34*contact;
     if(clip==='SKILL_PREPARE')angles[tail][0]+=.34*charge;
   }else if(id==='golem'){
     if(clip==='ATTACK_B')angles[torso][0]+=.42*contact;
     if(clip===cfg.signature)angles[jaw][0]+=.52*contact;
   }else if(id==='serpent'){
     if(clip==='ATTACK_B')angles[tail][1]+=.70*contact;
     if(clip==='SKILL_PREPARE')angles[torso][1]+=.29*charge;
   }
   if(clip==='HIT_FRONT'){
     angles[torso]=[-.35*pulse(t,.32,.23),0,.15*pulse(t,.37,.19)];
     angles[head]=[.36*pulse(t,.31,.21),0,0];
   }else if(clip==='DEATH'){
     angles[torso]=[.74*t,.10*t,.17*t];
     angles[head]=[-.34*t,0,0];
     for(const l of legs)angles[l.hip]=[.47*t,0,l.side*.25*t];
     for(let i=0;i<extras.length;i++)angles[extras[i]]=[.37*t,.19*t,0];
   }
   // 종족 신체·관절 위상에 맞게 모션을 제작하며 피해·히트박스·AI·이동 권한은 포함하지 않는다.
   const mode=extraClips.indexOf(clip);
   if(mode>=0){
     const brace=pulse(t,.25,.16),act=pulse(t,.56,.17),rest=pulse(t,.82,.17),wave=Math.sin(Math.PI*t);
     const side=mode%2===0?1:-1,shape=[
       [-.18,.10,-.25,.15,.13],[-.36,.52,-.43,.65,.24],[-.45,.36,-.28,.78,.32],
       [-.33,.10,-.70,.35,.47],[.28,-.09,.36,-.16,-.23],[.52,-.21,.48,-.14,-.42],
       [.34,-.16,-.27,.22,-.31],[-.49,.24,-.53,.52,.45]
     ][mode];
     angles[torso]=[shape[0]*brace+shape[1]*act,.18*side*(act-brace),.17*side*(brace-rest)];
     angles[head]=[shape[2]*brace+shape[3]*act,.14*side*Math.sin(a),.09*side*act];
     angles[jaw]=[shape[4]*brace-.42*act,0,0];
     angles[tail]=[.28*wave-.19*act,.31*side*(wave-act),.07*Math.sin(a)];
     if(mode===0||mode===3||mode===7){angles[torso][0]-=.21*wave;angles[head][0]-=.27*wave;}
     for(const leg of legs){
       const phase=Math.sin(a+leg.p*.72+(leg.side<0?0:Math.PI)),lead=leg.p===0?1:.55;
       angles[leg.hip]=[-.25*brace*lead+.41*act*lead,.17*side*leg.side*act,.15*leg.side*brace];
       angles[leg.knee]=[.18*wave+.23*act*lead,0,.06*phase];
       angles[leg.foot]=[-.17*act,.07*phase,.08*leg.side*act];
       if(mode===4){angles[leg.hip][0]*=-1;angles[leg.hip][1]*=1.5;}
       if(mode===6)angles[leg.knee][0]+=.34*(1-t)*wave;
       if(id==='spider')angles[leg.hip][0]+=(leg.p%2?1:-1)*.20*pulse(t,.51+leg.p*.021,.2);
     }
     for(let index=0;index<extras.length;index++){
       const limb=extras[index],phase=pulse(t,.53+index*.025,.18),sign=index%2?1:-1;
       angles[limb]=[-.27*brace+.53*phase*sign,.26*side*wave-.18*act,.12*Math.sin(a-index*.42)];
       if(id==='serpent')angles[limb]=[.12*Math.sin(a*1.4-index*.4),.26*Math.sin(a-index*.48)+.16*side*act,.11*Math.sin(a-index*.25)];
       if(id==='golem')angles[limb]=[-.35*brace+.55*act,.18*sign*brace-.18*sign*act,.11*sign*wave];
     }
     if(id==='wolf')angles[head][0]+=-.21*brace+.23*act;
     if(id==='beetle')angles[jaw][0]+=-.30*brace+.39*act;
     if(id==='serpent')angles[tail][1]+=.47*side*act;
     if(id==='spider')angles[head][1]+=.23*side*act;
   }
   if(id==='serpent'){
     // 이동은 길이 기반의 연속 좌우 파동, 공격과 특수 모션은 원래 회전을 두 분절에 나눈다.
     if(locomotion){
       angles[torso]=[0,.025*Math.sin(a),0];angles[head]=[0,-.03*Math.sin(a),0];angles[tail]=[0,.05*Math.sin(a-.5),0];
       const length=world[serpentAxis.at(-1)][2]-world[tail][2];
       for(const b of serpentAxis){const f=(world[b][2]-world[tail][2])/length;angles[b]=[0,(fast?.15:.095)*(.55+.45*f)*Math.sin(a-f*5.6),0];}
     }else{
       for(let i=0;i<extras.length;i++){const v=angles[extras[i]];angles[serpentAxis[i*2]]=mul(v,.5);angles[extras[i]]=mul(v,.5);}
     }
   }
   if(wolf){
     const body=angles[torso],look=angles[head];
     angles[wolfChest]=[.12*body[0],.18*body[1],.12*body[2]];
     angles[wolfLoin]=[-.10*body[0],-.14*body[1],-.10*body[2]];
     angles[wolfNeck]=mul(look,.24);angles[wolfNeckTip]=mul(look,.16);angles[head]=mul(look,.60);
     for(const l of legs)angles[l.ankle]=[-.30*angles[l.knee][0],0,0];
   }
   return angles;
 }
 // 제작용 가동 범위: 실제 동물의 임상 수치가 아니라 현재 모델의 기준 자세에 대한 안전 범위.
 // 접지 역산 관절은 아래의 길이 제약으로 따로 처리해 발 목표점을 훼손하지 않는다.
 const limits=joints.map((j,b)=>{
   const n=j.name;
   if(b===0)return [0,0,0];
   if(b===hips)return [1.25,.90,1.35];
   if(b===jaw)return [crocodile?1.05:tortoise?.35:bird?.40:aquatic?.40:1.05,.20,.18];
   if(b===head)return [bird?.95:.85,.90,.45];
   if(/^Wing1_/.test(n))return [.35,1.30,1.05];
   if(/^Wing2_/.test(n))return [.30,1.95,.55];
   if(/^Wing3_/.test(n))return [.30,2.10,.45];
   if(/^(Primary|Secondary|Tail_Feather)/.test(n))return [.30,.40,.30];
   if(/Digit|Hallux|_Toe/.test(n))return [.75,.20,.20];
   if(/^Fin_/.test(n))return [.45,.45,.45];
   if(aquatic&&swimAxis.includes(b))return [cetacean?.65:.06,cetacean?.20:.65,.06];
   if(serpentAxis.includes(b))return [.30,.40,.25];
   if(reptileTail.includes(b))return [.30,crocodile?.80:.30,.25];
   if(/^Neck/.test(n))return [.65,.55,.35];
   if(/^Spine/.test(n))return tortoise?[0,0,0]:[.55,.55,.35];
   const leg=legs.find(l=>[l.hip,l.knee,l.foot,l.ankle].includes(b));
   if(leg){
     if(b===leg.hip)return [1.00,arthropod?.65:.50,arthropod?.65:.55];
     if(b===leg.knee)return [1.10,.25,.25];
     return [.75,.35,.35];
   }
   return [1.15,.90,.75];
 });
 // 관절 중심의 여유 거리: 피부 전체 충돌 판정 대신 원본 자세에서 떨어진 말단끼리만 비교.
 const clearancePairs=[],guardBones=new Set();
 function pair(a,b,cap){
   if(a===b)return;
   const d=Math.hypot(...diff(world[a],world[b]));
   if(d>1e-5)clearancePairs.push([a,b,Math.min(cap,d*.45)]);
 }
 for(let i=0;i<legs.length;i++)for(let j=i+1;j<legs.length;j++){
   pair(legs[i].foot,legs[j].foot,id==='golem'?.32:.13);
   pair(legs[i].knee,legs[j].knee,id==='golem'?.28:.10);
 }
 for(const l of legs)for(const b of [l.hip,l.knee,l.ankle,l.foot])guardBones.add(b);
 if(id==='golem'){
   const fists=extras.filter(b=>joints[b].name.startsWith('Fist'));
   if(fists.length===2)pair(fists[0],fists[1],.38);
   for(const b of extras)guardBones.add(b);
 }
 if(bird&&wings.length===2){
   pair(wings[0].c,wings[1].c,.16);
   pair(wings[0].primary.at(-1),wings[1].primary.at(-1),.12);
   for(const w of wings)for(const b of [w.a,w.b,w.c,...w.primary,...w.secondary])guardBones.add(b);
 }
 if(aquatic&&fins.length===2){
   pair(fins[0].tip,fins[1].tip,.13);pair(tailLobes[0].b,tailLobes[1].b,.10);
   for(const f of fins)for(const b of [f.b,f.tip])guardBones.add(b);
   for(const f of tailLobes)guardBones.add(f.b);
 }
 if(id==='serpent'){
   const chain=[torso,tail,...serpentAxis];
   for(let i=0;i<chain.length;i++)for(let j=i+1;j<chain.length;j++)if(Math.hypot(...diff(world[chain[i]],world[chain[j]]))>.65)pair(chain[i],chain[j],.28);
   for(const b of [tail,...serpentAxis])guardBones.add(b);
 }
 const doc={asset:{version:'2.0',generator:'Jaewoon shared GRAPHICS_PRODUCTION creature'},
   scene:0,scenes:[{nodes:[0,joints.length]}],
   nodes:joints.map(j=>({name:j.name,translation:j.position,children:[]})),
   meshes:[],skins:[],accessors:[],bufferViews:[],materials:[],animations:[],buffers:[]};
 for(let i=0;i<joints.length;i++)if(joints[i].parent>=0)doc.nodes[joints[i].parent].children.push(i);
 for(let i=0;i<joints.length;i++)if(!doc.nodes[i].children.length)delete doc.nodes[i].children;
 doc.nodes.push({name:'SkinnedCreature',mesh:0,skin:0});
 const pieces=[];let length=0;
 const animationAccessors=new Map();
 function view(data,target){
   const bytes=new Uint8Array(data.buffer,data.byteOffset,data.byteLength),padding=(4-bytes.length%4)%4,
    o={buffer:0,byteOffset:length,byteLength:bytes.length};
   if(target)o.target=target;
   pieces.push(bytes);if(padding)pieces.push(new Uint8Array(padding));
   length+=bytes.length+padding;return doc.bufferViews.push(o)-1;
 }
 function accessor(data,type,componentType,target=undefined,min=undefined,max=undefined){
   // 동일한 애니메이션/역바인드 배열은 바이트 단위로 공유한다. 정점·인덱스는 기존대로 분리.
   const key=target===undefined?JSON.stringify([type,componentType,min,max,Array.from(new Uint8Array(data.buffer,data.byteOffset,data.byteLength))]):null;
   if(key!==null&&animationAccessors.has(key))return animationAccessors.get(key);
   const n={bufferView:view(data,target),type,componentType,count:data.length/({SCALAR:1,VEC2:2,VEC3:3,VEC4:4,MAT4:16}[type])};
   if(min)n.min=min;if(max)n.max=max;const index=doc.accessors.push(n)-1;
   if(key!==null)animationAccessors.set(key,index);return index;
 }
 doc.materials=colors.map((v,i)=>({name:'Material'+i,doubleSided:true,pbrMetallicRoughness:{baseColorFactor:v,metallicFactor:i===2?.12:.02,roughnessFactor:.84}}));
 if(textured){
   // 동일한 기존 surface_maps 함수를 호출한다. 별도 재질 엔진, 외부 생성 API, 승인 변경 없음.
   if(![256,512,1024].includes(textureSize))throw Error('CREATURE_TEXTURE_SIZE_UNSUPPORTED');
   const roles=bird?['feather','feather','bone','feather','feather']:
     aquatic?(cetacean?['skin','skin','skin','skin','skin']:['scale','scale','skin','skin','scale']):
     reptile?(tortoise?['skin','bone','bone','skin','bone']:['scale','scale','bone','skin','scale']):
     id==='wolf'?['fur','fur','bone','skin','skin']:
     id==='serpent'?['scale','scale','bone','skin','scale']:
     id==='golem'?['stone','stone','stone','stone','ceramic']:['scale','scale','bone','skin','scale'];
   const slots=groups.flatMap((g,i)=>g.indices.length?[{i,role:roles[i],color:colors[i].slice(0,3)}]:[]);
   const pythonSource=[
     'import sys,json,io,base64',
     'import numpy as np',
     'from PIL import Image',
     'sys.path.insert(0,sys.argv[1])',
     'from glb_tool import surface_maps',
     'spec=json.loads(sys.argv[2]); size=spec["size"]; results=[]',
     'cache={}',
     'for slot in spec["slots"]:',
     '    role=slot["role"]; i=slot["i"]',
     '    if role not in cache: cache[role]=surface_maps(role,size,.85,spec["seed"]+len(cache)*97)[0]',
     '    maps=cache[role]',
     '    # 원본 선형 재질색을 지도에 합성하고 sRGB로 인코딩한다.',
     '    shade=np.asarray(Image.open(io.BytesIO(maps[0])).convert("RGB"),dtype=np.float32)/255',
     '    linear=np.where(shade<=.04045,shade/12.92,((shade+.055)/1.055)**2.4)*np.asarray(slot["color"],dtype=np.float32)',
     '    srgb=np.where(linear<=.0031308,linear*12.92,1.055*np.maximum(linear,0)**(1/2.4)-.055)',
     '    out=io.BytesIO(); Image.fromarray(np.rint(np.clip(srgb,0,1)*255).astype(np.uint8),"RGB").save(out,"PNG",optimize=True)',
     '    results.append({"i":i,"role":role,"color":base64.b64encode(out.getvalue()).decode("ascii")})',
     'print(json.dumps({"slots":results,"roles":{role:[base64.b64encode(m).decode("ascii") for m in maps[1:]] for role,maps in cache.items()}}))'
   ].join('\n');
   const seed=[...id].reduce((v,c)=>(Math.imul(v,31)+c.charCodeAt(0))>>>0,17);
   const py=runPython(['-c',pythonSource,fileURLToPath(new URL('../../tools/devloop/',import.meta.url)),JSON.stringify({size:textureSize,seed,slots})],{encoding:'utf8',maxBuffer:96*1024*1024,timeout:120000});
   if(py.error||py.status!==0)throw Error('CREATURE_SURFACE_MAPS_FAILED:'+String(py.error||py.stderr||py.status).slice(0,400));
   const maps=JSON.parse(py.stdout),used=new Set();
   doc.images=[];doc.textures=[];
   doc.samplers=[{magFilter:9729,minFilter:9987,wrapS:10497,wrapT:10497}];
   function imageTexture(encoded,name){
     if(typeof encoded!=='string'||!encoded)throw Error('CREATURE_TEXTURE_BYTES_MISSING');
     const bytes=Buffer.from(encoded,'base64');
     if(bytes.length<33||bytes.readUInt32BE(0)!==0x89504e47||bytes.readUInt32BE(4)!==0x0d0a1a0a||bytes.readUInt32BE(16)!==textureSize||bytes.readUInt32BE(20)!==textureSize||bytes[24]!==8||bytes[25]!==2)throw Error('CREATURE_TEXTURE_FORMAT_INVALID');
     const image=doc.images.push({name,mimeType:'image/png',bufferView:view(bytes)})-1;
     return doc.textures.push({source:image,sampler:0})-1;
   }
   const shared=new Map();
   for(const slot of slots){
     const result=maps.slots.find(v=>v.i===slot.i&&v.role===slot.role);
     if(!result||used.has(slot.i))throw Error('CREATURE_MATERIAL_SLOT_MISSING');
     used.add(slot.i);
     if(!shared.has(slot.role)){
       const data=maps.roles[slot.role];
       if(!Array.isArray(data)||data.length!==2)throw Error('CREATURE_PBR_MAPS_MISSING');
       shared.set(slot.role,[imageTexture(data[0],slot.role+'_normal'),imageTexture(data[1],slot.role+'_roughmetal')]);
     }
     const [normal,roughmetal]=shared.get(slot.role),mat=doc.materials[slot.i],pbr=mat.pbrMetallicRoughness;
     pbr.baseColorTexture={index:imageTexture(result.color,slot.role+'_'+slot.i+'_color')};
     pbr.baseColorFactor=[1,1,1,colors[slot.i][3]];pbr.metallicFactor=1;pbr.roughnessFactor=1;
     pbr.metallicRoughnessTexture={index:roughmetal};mat.normalTexture={index:normal,scale:.65};
   }
 }
 doc.meshes=[{name:'CreatureMesh',primitives:groups.filter(g=>g.indices.length).map(g=>{
   if(g.p.length/3>=65535)throw Error('MOBILE_CREATURE_VERTEX_BUDGET_EXCEEDED');
   const positionMin=[0,1,2].map(axis=>Math.min(...g.p.filter((_,i)=>i%3===axis)));
   const positionMax=[0,1,2].map(axis=>Math.max(...g.p.filter((_,i)=>i%3===axis)));
   return {mode:4,material:groups.indexOf(g),attributes:{
     POSITION:accessor(new Float32Array(g.p),'VEC3',5126,34962,positionMin,positionMax),
     NORMAL:accessor(new Float32Array(g.n),'VEC3',5126,34962),
     TEXCOORD_0:accessor(new Float32Array(g.uv),'VEC2',5126,34962),
     JOINTS_0:accessor(new Uint16Array(g.bones),'VEC4',5123,34962),
     WEIGHTS_0:accessor(new Float32Array(g.weights),'VEC4',5126,34962)
   },indices:accessor(new Uint16Array(g.indices),'SCALAR',5123,34963)};
 })}];
 const inverse=[];for(const w of world)inverse.push(1,0,0,0,0,1,0,0,0,0,1,0,-w[0],-w[1],-w[2],1);
 doc.skins=[{name:'CreatureRig',joints:joints.map((_,i)=>i),skeleton:0,
    inverseBindMatrices:accessor(new Float32Array(inverse),'MAT4',5126)}];
 for(const clip of clips){
   const frames=25,duration=reptile?({Idle:4,Walk:1.35,Run:.8,Withdraw:2,Extend:2,Attack:1.2,Swim_Slow:2.4,Swim_Fast:1.2,Death:1.8}[clip]||1.5):aquatic?({Idle:4,Swim_Slow:2.4,Swim_Fast:1.2,Surface:3,Dive:3,Breach:3,Surface_Breathe:4,Death:1.8}[clip]||1.7):bird?({Idle:4,Idle_Look:2.4,Peck:3,Walk:1.2,Run:.7,Death:1.6,Fly_Flap:1.1,Fly_Glide:2,TakeOff:1.7,Land:1.7,Hover:1.2,Wing_Fold:1.3,Wing_Spread:1.3}[clip]||1.2):clip==='IDLE_BREATH'?2:clip==='DEATH'?1.4:clip===cfg.signature?1.3:.9,
    restIndex=restClips.indexOf(clip),clipDuration=restIndex===1?4:restIndex>=0?(wolf?1.8:bird?1.3:2.1):duration,
    time=accessor(Float32Array.from({length:frames},(_,i)=>i/(frames-1)*clipDuration),'SCALAR',5126,undefined,[0],[clipDuration]);
   const animation={name:clip,samplers:[],channels:[]};
   // 네발 지상 이동: 기존 포즈를 실제 두 뼈 길이와 발 목표점으로 풀어낸다.
   // 가상 보폭만 기록하며 게임의 루트 이동/속도 권한은 포함하지 않는다.
   const restIK=restIndex>=0;
   const groundIK=restIK||((id==='wolf'||reptile||arthropod)&&['WALK','RUN','Walk','Run'].includes(clip));
   const fast=clip.toLowerCase()==='run',duty=arthropod?(fast?.58:.72):(fast?.55:.66);
   const stride=arthropod?(id==='spider'?(fast?.25:.16):(fast?.19:.12)):id==='wolf'?(fast?.36:.24):tortoise?(fast?.15:.10):(fast?.23:.15);
   const lift=(arthropod?(id==='spider'?(fast?.09:.065):(fast?.065:.045)):id==='wolf'?(fast?.115:.075):tortoise?(fast?.060:.040):(fast?.085:.055))*(learnedMotion.limbArc??1);
   const drop=arthropod?(id==='spider'?.055:.045):id==='wolf'?.105:tortoise?.055:.060;
   const dot=(a,b)=>a.reduce((n,x,i)=>n+x*b[i],0);
   const qmul=(a,b)=>[a[3]*b[0]+a[0]*b[3]+a[1]*b[2]-a[2]*b[1],a[3]*b[1]-a[0]*b[2]+a[1]*b[3]+a[2]*b[0],a[3]*b[2]+a[0]*b[1]-a[1]*b[0]+a[2]*b[3],a[3]*b[3]-a[0]*b[0]-a[1]*b[1]-a[2]*b[2]];
   const inv=q=>[-q[0],-q[1],-q[2],q[3]];
   const rotate=(q,v)=>{const u=q.slice(0,3),c=cross(u,v);return add(v,add(mul(c,2*q[3]),mul(cross(u,c),2)));};
   function aim(a,b){
     const u=norm(a),v=norm(b),d=Math.max(-1,Math.min(1,dot(u,v)));
     if(d<-.999999){const axis=norm(cross(u,Math.abs(u[0])<.8?[1,0,0]:[0,1,0]));return [...axis,0];}
     return norm([...cross(u,v),1+d]);
   }
   const samples=[],hipSamples=[];
   for(let i=0;i<frames;i++){
     const t=i/(frames-1),restU=restIndex===0?t:restIndex===1?1:restIndex===2?1-t:0,
      restWeight=restU*restU*(3-2*restU),angles=restIK?(bird?pose('Idle',0):{}):pose(clip,t);
      if(restIK){
        angles[hips]=[wolf?.12*restWeight*restScale:0,0,0];
        angles[head]=[.04*restWeight+(restIndex===1?.018*Math.sin(Math.PI*t)**2:0),0,0];
        if(wolf)angles[tail]=[.12*restWeight,0,0];
      }
      // 비전투 일반 자세의 머리·꼬리만 검증 수치를 재사용한다. 접지·공격·피격은 기존 책임 유지.
      if(!groundIK&&/^(?:idle(?:_breath|_look)?|walk|run|fly_flap|fly_glide)$/i.test(clip)){
        if(angles[head]&&learnedMotion.headLead!==undefined)angles[head]=mul(angles[head],learnedMotion.headLead);
        if(angles[tail]&&learnedMotion.tailFollow!==undefined)angles[tail]=mul(angles[tail],learnedMotion.tailFollow);
      }
      const bounded=joints.map((_,b)=>(angles[b]||[0,0,0]).map((v,k)=>Math.max(-limits[b][k],Math.min(limits[b][k],v))));
      const rot=bounded.map(a=>quaternion(...a));
      // 비접지 자세에서 충돌 위험이 있으면 해당 말단 회전만 축소한다.
      // 기존 역산 보행은 목표점을 유지하며 별도로 처리한다.
      if(!groundIK&&clearancePairs.length){
        for(let attempt=0;attempt<=8;attempt++){
          if(attempt){const scale=attempt===8?0:Math.pow(.72,attempt);
            for(const b of guardBones)rot[b]=quaternion(...mul(bounded[b],scale));}
          const pos=[],ori=[];
          for(let b=0;b<joints.length;b++){
            const p=joints[b].parent,loc=joints[b].position;
            pos[b]=p<0?loc:add(pos[p],rotate(ori[p],loc));
            ori[b]=p<0?rot[b]:qmul(ori[p],rot[b]);
          }
          if(clearancePairs.every(([a,b,d])=>Math.hypot(...diff(pos[a],pos[b]))>=d-1e-8))break;
        }
      }
     if(groundIK){
       const hipLocal=add(joints[hips].position,[0,restIK?-restDepth*restWeight:-drop,0]);hipSamples.push(...hipLocal);
       const positions=[],orient=[];
       for(let b=0;b<joints.length;b++){
         const p=joints[b].parent,loc=b===hips?hipLocal:joints[b].position;
         positions[b]=p<0?loc:add(positions[p],rotate(orient[p],loc));
         orient[b]=p<0?rot[b]:qmul(orient[p],rot[b]);
       }
       for(const l of legs){
         const phase=(t+(arthropod?(l.p%2)*.5:l.p===0?0:.5)+(l.side<0?0:.5))%1;
         const stance=phase<duty,u=stance?phase/duty:(phase-duty)/(1-duty);
         const swing=u*u*(3-2*u),z=stance?stride*(u-.5):stride*(.5-swing),y=stance?0:lift*Math.sin(Math.PI*u)**2;
         const paw=restIK?world[l.foot]:add(world[l.foot],[0,y,z]),target=wolf?diff(paw,joints[l.foot].position):paw,A=positions[l.hip],delta=diff(target,A),dist=Math.hypot(...delta);
         const upper=joints[l.knee].position,lower=joints[wolf?l.ankle:l.foot].position,L1=Math.hypot(...upper),L2=Math.hypot(...lower);
         const d=Math.max(Math.abs(L1-L2)+1e-6,Math.min(L1+L2-1e-6,dist)),dir=norm(delta);
         // 기준 자세의 무릎 방향을 보존해 좌우 다리가 안쪽으로 뒤집히지 않도록 한다.
         // 늑대의 앞·뒷다리 굽힘 방향을 고정해 반복 보행 중 역산 특이점을 피한다.
          const rest=restIK?diff(world[l.knee],world[l.hip]):wolf?[l.side*.35,0,l.p===0?1:-1]:crocodile?[l.side,0,l.p===0?-.40:.40]:diff(world[l.knee],world[l.hip]);
         let pole=diff(rest,mul(dir,dot(rest,dir)));
         if(Math.hypot(...pole)<1e-5){const fallback=[l.side*.25,0,l.p===0?.5:-.5];pole=diff(fallback,mul(dir,dot(fallback,dir)));}
         const along=(L1*L1-L2*L2+d*d)/(2*d),bend=Math.sqrt(Math.max(0,L1*L1-along*along));
         const knee=add(A,add(mul(dir,along),mul(norm(pole),bend))),foot=add(A,mul(dir,d));
         const parent=orient[joints[l.hip].parent];
         rot[l.hip]=aim(upper,rotate(inv(parent),diff(knee,A)));
         const upperWorld=qmul(parent,rot[l.hip]);
         rot[l.knee]=aim(lower,rotate(inv(upperWorld),diff(foot,knee)));
         const lowerWorld=qmul(upperWorld,rot[l.knee]);
         if(wolf){rot[l.ankle]=inv(lowerWorld);rot[l.foot]=[0,0,0,1];}
         else rot[l.foot]=inv(lowerWorld);
         if(l.toe!==l.foot)rot[l.toe]=[0,0,0,1];
       }
     }
     // 인접 키의 부호를 통일해 회전 보간의 불필요한 장회전을 방지한다.
     if(i)for(let b=1;b<rot.length;b++)if(dot(rot[b],samples[i-1][b])<0)rot[b]=mul(rot[b],-1);
     samples.push(rot);
   }
   if(groundIK){
     animation.extras=restIK?{restPose:true,restDepth,restScale,transition:restIndex===0?'lower':restIndex===1?'hold':'rise',rootMotion:false,footIK:true}
       :{nominalStride:stride/duty,nominalSpeed:stride/duty/duration,stanceFraction:duty,rootMotion:false,footIK:true};
     const out=accessor(new Float32Array(hipSamples),'VEC3',5126);
     animation.channels.push({sampler:animation.samplers.push({input:time,output:out,interpolation:'LINEAR'})-1,target:{node:hips,path:'translation'}});
   }
   for(let bone=1;bone<joints.length;bone++){
     const values=samples.flatMap(frame=>frame[bone]);
     const out=accessor(new Float32Array(values),'VEC4',5126);
     animation.channels.push({sampler:animation.samplers.push({input:time,output:out,interpolation:'LINEAR'})-1,target:{node:bone,path:'rotation'}});
   }
   if(tortoise&&['Withdraw','Extend'].includes(clip)){
     for(const [b,dist,dy] of [[neck1,.16,-.035],[neckFold,.04,-.0175],[neck2,.04,-.0175]]){
       const values=[];for(let i=0;i<frames;i++){const t=i/(frames-1),u=clip==='Withdraw'?t:1-t,w=u*u*(3-2*u);values.push(...add(joints[b].position,[0,dy*w,dist*w]));}
       const out=accessor(new Float32Array(values),'VEC3',5126);animation.channels.push({sampler:animation.samplers.push({input:time,output:out,interpolation:'LINEAR'})-1,target:{node:b,path:'translation'}});
     }
   }
   doc.animations.push(animation);
 }
 if(learningEvidence.length)doc.extras={...(doc.extras||{}),verifiedMotionRecipeReuse:{gameId:learningGameId,species:id,evidence:learningEvidence,candidateRuntimeVerified:false}};
 const binary=new Uint8Array(length);let offset=0;for(const part of pieces){binary.set(part,offset);offset+=part.length}
 doc.buffers=[{byteLength:length}];
 const json=JSON.stringify(doc),encoded=Uint8Array.from(json,x=>x.charCodeAt(0));
 if([...json].some(x=>x.charCodeAt(0)>127))throw Error('CREATURE_GLTF_JSON_REQUIRES_ASCII');
 const jsonSize=(encoded.length+3)&~3,binarySize=(binary.length+3)&~3,total=12+8+jsonSize+8+binarySize,
   output=new Uint8Array(total),dv=new DataView(output.buffer);
 if(textured&&total>20_000_000)throw Error('CREATURE_TEXTURED_FILE_BUDGET_EXCEEDED');
 dv.setUint32(0,0x46546c67,true);dv.setUint32(4,2,true);dv.setUint32(8,total,true);
 dv.setUint32(12,jsonSize,true);dv.setUint32(16,0x4e4f534a,true);
 output.fill(32,20,20+jsonSize);output.set(encoded,20);
 const binAt=20+jsonSize;
 dv.setUint32(binAt,binarySize,true);dv.setUint32(binAt+4,0x004e4942,true);
 output.set(binary,binAt+8);
 return {bytes:output,bodyPlan:cfg.bodyPlan,vertices:groups.reduce((n,g)=>n+g.p.length/3,0),
   triangles:groups.reduce((n,g)=>n+g.indices.length/3,0),jointCount:joints.length,clipNames:clips,
   detail,textureCount:doc.images?.length||0,textureSize:textured?textureSize:0,
   ...(learningEvidence.length?{learningEvidence}:{}),sourceVerified:false,nativeRuntimeVerified:false,productionVerified:false,gameplayAuthority:false};
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  const arg=process.argv.find(x=>x.startsWith('--species='));
  const wanted=arg?arg.slice(10).split(',').map(x=>x.trim()).filter(Boolean):Object.keys(SHARED_CREATURE_SPECIES);
  // [연습 전용] 요청 출력 경로를 게임/공유 자산 저장에 사용하지 않는다.
  const targetDir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-practice-'));
  try {
  const extended=process.argv.includes('--extended-actions'),textured=process.argv.includes('--textured');
  const sizeArg=process.argv.find(x=>x.startsWith('--texture-size=')),textureSize=sizeArg?Number(sizeArg.split('=')[1]):undefined;
  const detailArg=process.argv.find(x=>x.startsWith('--detail=')),detail=detailArg?detailArg.split('=')[1]:'near';
  const gameArg=process.argv.find(x=>x.startsWith('--game-id=')),learningGameId=gameArg?gameArg.slice('--game-id='.length):'';
  if(!wanted.length)throw Error('NO_CREATURE_SPECIES_REQUESTED');
  fs.mkdirSync(targetDir,{recursive:true});
  for(const id of new Set(wanted)){
    const actor=buildSharedCreature(id,{extended,textured,textureSize,detail,learningGameId}),file=path.join(targetDir,'creature-'+id+(detail==='near'?'':'-'+detail)+(extended?'-actions':'')+(textured?'-pbr':'')+'.glb');
    fs.writeFileSync(file,actor.bytes);
    console.log(JSON.stringify({file,bodyPlan:actor.bodyPlan,detail:actor.detail,triangles:actor.triangles,skinnedJoints:actor.jointCount,clips:actor.clipNames,textureCount:actor.textureCount,textureSize:actor.textureSize,...(actor.learningEvidence?{learningEvidence:actor.learningEvidence}:{}),nativeRuntimeVerified:false}));
  }
  } finally { fs.rmSync(targetDir,{recursive:true,force:true}); }
}
