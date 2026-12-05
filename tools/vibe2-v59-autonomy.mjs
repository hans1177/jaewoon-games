// Vibe5.9: bounded, source-grounded autonomous coding capabilities.
// No source writes, asset fabrication, runtime attestation, or release authority.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import vm from 'node:vm';
import {applyExactEdits} from './autonomous-safe-edit.mjs';
import {inspectSourceFunctions,executableText,buildResponsibilityGraph,traceFailureResponsibility} from './company-vibe2-expert-development.mjs';
export {inspectVibe59ExistingGameAssets,applyVibe59ApprovedGameAssetChanges,createVibe59ExistingGameVisualCandidate} from './vibe59-existing-game-assets.mjs';
import {createVibe59ExistingGameVisualCandidate} from './vibe59-existing-game-assets.mjs';
import {createVibe2ComplexCandidate,compileSourceBoundComplexRequest} from './vibe2-complex-work-planner.mjs';
import {createVibe59OneShotVolumeCandidate} from './vibe59-one-shot-volume.mjs';
import {synthesizeVibe59RobloxServerAction,inspectVibe59RobloxCoding,synthesizeVibe59RobloxDomainAction,verifyVibe59RobloxDomainScenarios} from './vibe59-roblox-coding.mjs';
import {buildVibe59CreativityPlan} from './vibe59-creative-engine.mjs';
import {retrieveVerifiedAlgorithmConcepts,preferVerifiedAlgorithmStrategy} from './vibe2-learning-motor.mjs';
import {selectVibe59FreeExperts} from './vibe2-gemini-free-rotation.mjs';
import {VIBE59_LUAU_CODING_SKILLS_109,synthesizeVibe59LuauSkill,verifyVibe59LuauSkillScenarios} from './vibe59-luau-skills109.mjs';
import {VIBE59_QUALITY_GAMEPLAY_ACTIONS,synthesizeVibe59QualityGameplay,verifyVibe59QualityScenarios} from './vibe59-quality-gameplay.mjs';
import {synthesizeVibe59Pathfinding,verifyVibe59PathfindingScenarios} from './vibe59-pathfinding.mjs';
import {synthesizeVibe59CraftingTransaction,verifyVibe59CraftingScenarios} from './vibe59-crafting-transaction.mjs';
import {buildVibeVerifiedMemoryIndex,retrieveVibeVerifiedPatterns,classifyVibeRepairFailure} from '../assets/vibe-v3-engine.js';
const sha=x=>crypto.createHash('sha256').update(String(x)).digest('hex');
const clean=x=>String(x??'').trim();
const identifier=/^[A-Za-z_$][\w$]*(?:\.[A-Za-z_$][\w$]*)*$/;
const validName=x=>typeof x==='string'&&identifier.test(x)
  &&!x.split('.').some(k=>['prototype','constructor','__proto__'].includes(k));
const operators={eq:'===',ne:'!==',gt:'>',gte:'>=',lt:'<',lte:'<='};
const systems={
  combat:/전투|공격|피격|combat|attack|damage/i,
  inventory:/인벤토리|가방|inventory|item/i,
  building:/건축|설치|building|placement|blueprint/i,
  bestiary:/도감|bestiary|encyclopedia/i,
  saving:/저장|세이브|save|load|persist/i,
  world:/맵|지역|월드|map|biome|world/i,
  ai:/몬스터|추격|enemy|npc|boss/i,
  ui:/화면|버튼|ui|hud|button/i
};
function finite(n,label){if(typeof n!=='number'||!Number.isFinite(n)||Math.abs(n)>1e9)
  throw Error('VIBE59_INVALID_NUMBER:'+label);return n}
function expression(node,target,depth=0){
  if(!node||typeof node!=='object'||depth>8)throw Error('VIBE59_INVALID_EXPRESSION');
  if(node.kind==='ref'){if(!validName(node.name))throw Error('VIBE59_INVALID_IDENTIFIER');return node.name}
  if(node.kind==='number')return String(finite(node.value,'value'));
  if(node.kind==='boolean'){if(typeof node.value!=='boolean')throw Error('VIBE59_INVALID_BOOLEAN');return String(node.value)}
  if(node.kind==='compare'){
    if(!Object.hasOwn(operators,node.op))throw Error('VIBE59_INVALID_OPERATOR');
    const op=target==='roblox'?({eq:'==',ne:'~='}[node.op]||operators[node.op]):operators[node.op];
    return '('+expression(node.left,target,depth+1)+' '+op+' '+expression(node.right,target,depth+1)+')';
  }
  if(node.kind==='and'||node.kind==='or'){
    if(!Array.isArray(node.items)||node.items.length<2||node.items.length>6)
      throw Error('VIBE59_BOOLEAN_ARGS');
    const sep=target==='roblox'?(node.kind==='and'?' and ':' or '):(node.kind==='and'?' && ':' || ');
    return '('+node.items.map(x=>expression(x,target,depth+1)).join(sep)+')';
  }
  if(node.kind==='not')return (target==='roblox'?'not ':'!')+'('+expression(node.value,target,depth+1)+')';
  throw Error('VIBE59_EXPRESSION_KIND');
}
function action(item,target){
  if(!item||!validName(item.output)||!['assign','add','subtract','multiply','clamp'].includes(item.action))
    throw Error('VIBE59_ACTION_INVALID');
  const value=expression(item.value,target),out=item.output;
  let rhs=value;
  if(item.action==='add')rhs=out+' + '+value;
  if(item.action==='subtract')rhs=out+' - '+value;
  if(item.action==='multiply')rhs=out+' * '+value;
  if(item.action==='clamp'){
    const min=finite(item.minimum,'minimum'),max=finite(item.maximum,'maximum');
    if(min>=max)throw Error('VIBE59_CLAMP_RANGE');
    rhs=target==='roblox'?'math.clamp('+value+', '+min+', '+max+')':
      'Math.min('+max+', Math.max('+min+', '+value+'))';
  }
  return out+' = '+rhs+(target==='roblox'?'':';');
}
export function compileVibe59Requirements({order={},target='web'}={}){
  const spec=order.vibe59Spec??order.selectedTask?.vibe59Spec??{};
  if(!spec||typeof spec!=='object'||Array.isArray(spec))throw Error('VIBE59_SPEC_REQUIRED');
  const raw=Array.isArray(spec.systems)?spec.systems:[];
  if(raw.length>20)throw Error('VIBE59_TOO_MANY_SYSTEMS');
  const explicit=raw.map(x=>typeof x==='string'?x:x?.id);
  if(explicit.some(x=>!Object.hasOwn(systems,x))||new Set(explicit).size!==explicit.length)
    throw Error('VIBE59_SYSTEM_NOT_APPROVED');
  const goal=clean(order.originalGoal||order.goal);
  const suggestions=Object.entries(systems).filter(([k,v])=>v.test(goal)&&!explicit.includes(k)).map(([k])=>k);
  return Object.freeze({version:'5.9',target,goal,explicitSystems:explicit,
    suggestedOnly:suggestions,ownerApproved:spec.ownerApproved===true,
    missingDetails:explicit.length?[]:['explicit-system-spec'],
    sourceWrite:false,authority:'requirements-plan-only'});
}
export function composeVibe59Systems({systems:chosen=[],bindings=[]}={}){
  if(!Array.isArray(chosen)||!Array.isArray(bindings)||chosen.length>20||bindings.length>60)
    throw Error('VIBE59_ASSEMBLY_BOUNDS');
  const nodes=new Set(chosen);
  if(nodes.size!==chosen.length||chosen.some(x=>!Object.hasOwn(systems,x)))
    throw Error('VIBE59_ASSEMBLY_SYSTEM_UNKNOWN');
  const links=[],graph=new Map(chosen.map(x=>[x,[]]));
  for(const b of bindings){
    if(!nodes.has(b.from)||!nodes.has(b.to)||b.from===b.to||!validName(b.event))
      throw Error('VIBE59_BINDING_UNAPPROVED');
    if(links.some(x=>x.from===b.from&&x.to===b.to&&x.event===b.event))
      throw Error('VIBE59_BINDING_DUPLICATE');
    links.push({from:b.from,to:b.to,event:b.event,runtimeVerified:false});
    graph.get(b.from).push(b.to);
  }
  const seen=new Set(),active=new Set(),cycles=[];
  const walk=x=>{if(active.has(x)){cycles.push(x);return}if(seen.has(x))return;
    active.add(x);for(const y of graph.get(x))walk(y);active.delete(x);seen.add(x)};
  for(const x of chosen)walk(x);
  return Object.freeze({systems:chosen,bindings:links,cycleWarnings:[...new Set(cycles)],
    runtimeVerified:false,authority:'assembly-plan-only'});
}

// [메인] 동일 Vibe5.9 수치 합성기의 AST 진화 탐색. 소스 실행 없이 제한된 AST만 평가한다.
// 기존 열거 탐색과 반례 루프를 공유한다. 외부 코드/논문 원문은 실행하거나 복제하지 않는다.
function evolveVibe59NumericAST({params,constants,rows,active,maxDepth,spec,operationBound,finiteRows=[]}){
  const valid=n=>typeof n==='number'&&Number.isFinite(n)&&Math.abs(n)<=1e9;
  const close=(a,b)=>valid(a)&&(b===0?Object.is(a,b):Math.abs(a-b)<=1e-7*Math.max(1,Math.abs(b)));
  const operators=['+','-','*','/','%','min','max','gt','lt'];
  const unary=['abs','floor','ceil','trunc','sign','round','neg'];
  const terms=[...params.map((_,i)=>['param',i]),...constants.map(n=>['const',n])];
  const signatureValue=value=>valid(value)?(Object.is(value,-0)?'-0':Number(value.toPrecision(8))):'invalid';
  const maxGenerations=Math.max(2,Math.min(48,Number.isInteger(spec.maxGenerations)?spec.maxGenerations:24));
  const maxNodes=Math.max(7,Math.min(39,Number.isInteger(spec.maxNodes)?spec.maxNodes:25));
  let seed=Number.parseInt(sha(JSON.stringify([params,constants,spec.seed||'VIBE59'])).slice(0,8),16)>>>0;
  const rand=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;};
  const pick=list=>list[Math.floor(rand()*list.length)];
  const depth=node=>node[0]==='param'||node[0]==='const'?0:1+Math.max(...node.slice(1).filter(Array.isArray).map(depth),0);
  const size=node=>1+node.slice(1).filter(Array.isArray).reduce((n,x)=>n+size(x),0);
  // Reject malformed/cyclic external knowledge before recursion, rendering or execution.
  function safe(node){
    const stack=[{node,depth:0,ancestors:[]}];
    let count=0;
    while(stack.length){
      const frame=stack.pop(),part=frame.node,op=part?.[0];
      if(!Array.isArray(part)||frame.ancestors.includes(part)||frame.depth>maxDepth||++count>maxNodes)
        return false;
      if(op==='param'||op==='const'){
        if(part.length!==2||!(op==='param'?Number.isInteger(part[1])&&part[1]>=0&&part[1]<params.length:
          typeof part[1]==='number'&&Number.isFinite(part[1])&&Math.abs(part[1])<=1000))return false;
        continue;
      }
      const arity=unary.includes(op)?2:operators.includes(op)?3:['select','clamp'].includes(op)?4:0;
      if(!arity||part.length!==arity)return false;
      // Limit clamp to explicit finite, ordered constants; no dynamic bound evaluation.
      if(op==='clamp'&&(!Array.isArray(part[2])||part[2][0]!=='const'||part[2].length!==2
        ||!Array.isArray(part[3])||part[3][0]!=='const'||part[3].length!==2
        ||typeof part[2][1]!=='number'||typeof part[3][1]!=='number'
        ||!Number.isFinite(part[2][1])||!Number.isFinite(part[3][1])
        ||part[2][1]>=part[3][1]))return false;
      for(let i=1;i<arity;i++)stack.push({node:part[i],depth:frame.depth+1,
        ancestors:[...frame.ancestors,part]});
    }
    return true;
  }
  function evaluate(node,args){
    const [op,a,b,c]=node;
    if(op==='param')return args[a];
    if(op==='const')return a;
    const x=evaluate(a,args);
    if(!valid(x))return NaN;
    if(op==='abs')return Math.abs(x);
    if(op==='floor')return Math.floor(x);
    if(op==='ceil')return Math.ceil(x);
    if(op==='trunc')return Math.trunc(x);
    if(op==='sign')return Math.sign(x);
    if(op==='round')return Math.round(x);
    if(op==='neg')return -x;
    // A conditional evaluates only the selected branch: an invalid unused
    // branch is not a failed candidate or a hidden holdout counterexample.
    if(op==='select')return evaluate(x>0?b:c,args);
    if(op==='clamp'){
      const lower=evaluate(b,args),upper=evaluate(c,args);
      return valid(lower)&&valid(upper)&&lower<upper?Math.min(Math.max(x,lower),upper):NaN;
    }
    const y=evaluate(b,args);
    if(!valid(y))return NaN;
    switch(op){
      case '+':return x+y;case '-':return x-y;case '*':return x*y;
      case '/':return Math.abs(y)<1e-9?NaN:x/y;
      case '%':return Math.abs(y)<1e-9?NaN:x%y;
      case 'min':return Math.min(x,y);case 'max':return Math.max(x,y);
      case 'gt':return x>y?1:0;case 'lt':return x<y?1:0;
      default:return NaN;
    }
  }
  function render(node,target='web'){
    const [op,a,b,c]=node;
    if(op==='param')return params[a];
    if(op==='const')return Object.is(a,-0)?'(-0)':a<0?'('+a+')':String(a);
    const x=render(a,target),math=target==='roblox'?'math.':'Math.';
    if(op==='neg')return '(-'+x+')';
    if(op==='trunc'&&target==='roblox')return '(math.modf('+x+'))';
    if(unary.includes(op))return math+op+'('+x+')';
    if(op==='clamp'){
      const lower=render(b,target),upper=render(c,target);
      return target==='roblox'?'math.clamp('+x+','+lower+','+upper+')':
        'Math.min(Math.max('+x+','+lower+'),'+upper+')';
    }
    const y=render(b,target);
    if(op==='min'||op==='max')return math+op+'('+x+','+y+')';
    if(op==='gt'||op==='lt')return target==='roblox'
      ?'(('+x+op.replace('gt','>').replace('lt','<')+y+') and 1 or 0)'
      :'('+x+(op==='gt'?'>':'<')+y+'?1:0)';
    if(op==='%')return target==='roblox'?'math.fmod('+x+','+y+')':'('+x+'%'+y+')';
    if(op==='select'){
      const z=render(c,target);
      return target==='roblox'?'(('+x+'>0) and ('+y+') or ('+z+'))'
        :'('+x+'>0?'+y+':'+z+')';
    }
    return '('+x+op+y+')';
  }
  // Verified knowledge is a *candidate seed*, never an authority. Re-evaluate every sample.
  const knowledge=Array.isArray(spec.verifiedConcepts)?spec.verifiedConcepts.slice(0,16):[];
  const seedRecords=new Map();
  for(const row of knowledge){
    if(row?.verified!==true||row?.proof?.independentQa!=='PASS'||row?.proof?.regression!=='PASS'
      ||row?.proof?.runtime!=='PASS'||row?.proof?.actualPlatformRuntime!==true
      ||row.proof.stale===true||row.proof.flaky===true||row.retrievalEligible===false||row.quarantineReason
      ||!safe(row.ast))continue;
    const key=JSON.stringify(row.ast);
    if(!seedRecords.has(key))seedRecords.set(key,{ast:row.ast,evidenceId:clean(row.evidenceId||row.proof.evidenceId)});
  }
  const verifiedSeeds=[...seedRecords.values()].map(row=>row.ast);
  const composedSeeds=new Map();
  let verifiedCombinationsConsidered=0,verifiedConditionalCombinationsConsidered=0;
  const seen=new Set(),population=[],all=[],semantic=new Set();
  let candidatesConsidered=0,found=null,generation=0;
  const activeRows=[...active];
  function add(ast,gen){
    if(!safe(ast))return;
    const key=JSON.stringify(ast);
    if(seen.has(key))return;seen.add(key);
    const values=rows.map(row=>{try{return evaluate(ast,row.args)}catch{return NaN}});
    const error=activeRows.reduce((sum,i)=>sum+
      (valid(values[i])?Math.min(1000,Math.abs(values[i]-rows[i].output)/Math.max(1,Math.abs(rows[i].output))):1000),0);
    const risk=(key.match(/"\/"|"%"|"select"/g)||[]).length;
    const signature=[...activeRows,...finiteRows].map(i=>signatureValue(values[i])).join('|');
    const novelty=semantic.has(signature)?0:1;
    semantic.add(signature);candidatesConsidered++;
    const row={ast,values,expr:render(ast),cost:size(ast),variables:key.includes('"param"')?1:0,
      depth:depth(ast),error,risk,novelty,generation:gen};
    all.push(row);
    if(row.variables&&activeRows.every(i=>close(values[i],rows[i].output))&&finiteRows.every(i=>valid(values[i]))){
      row.operationUpperBound=operationBound(ast);
      if(!found||row.operationUpperBound<found.operationUpperBound||
        (row.operationUpperBound===found.operationUpperBound&&
          (row.cost<found.cost||(row.cost===found.cost&&row.risk<found.risk))))
        found=row;
    }
  }
  for(const term of [...terms,...verifiedSeeds])add(term,0);
  // [탐색 비용] 변수 반환은 허용된 수치식의 최소 연산 비용이다.
  // 숨은 입력 검증은 외부 반례 루프에서 그대로 실행한다.
  if(found?.operationUpperBound===0)return {...found,candidatesConsidered,generations:0,
    novelty:found.novelty,regressionRisk:found.risk,verifiedCombinationsConsidered:0,
    selectedVerifiedCombination:null,ast:Object.freeze(found.ast)};
  // [기술 조합] 검증된 서로 다른 수치식을 먼저 직접 합성한다.
  // 최대 8개 씨앗·504개 조합. 기존 안전 AST, 학습 입력 및 반례 검증을 그대로 사용한다.
  const concepts=[...seedRecords.values()].filter(row=>row.evidenceId&&size(row.ast)>1).slice(0,8);
  for(const left of concepts)for(const right of concepts){
    if(left===right||left.evidenceId===right.evidenceId)continue;
    for(const op of operators){
      const ast=[op,left.ast,right.ast];
      if(!safe(ast))continue;
      const key=JSON.stringify(ast);
      if(seen.has(key))continue;
      composedSeeds.set(key,{operator:op,evidenceIds:[left.evidenceId,right.evidenceId]});
      add(ast,0);verifiedCombinationsConsidered++;
    }
  }
  // [반례 기반 기술 조합] 이미 활성화된 반례가 있을 때만 서로 보완하는
  // 검증 수치식을 조건식으로 결합한다. 숨은 정답이나 미검증 실패 기록은 읽지 않는다.
  // 최대 8개 씨앗, 128개 신규 후보. 기존 안전 AST와 합격 조건을 그대로 사용한다.
  if(activeRows.length>spec.examples.length||finiteRows.length){
    const evidenceRows=[...activeRows,...finiteRows];
    const coverage=concepts.map(row=>({row,values:new Map(evidenceRows.map(i=>[i,evaluate(row.ast,rows[i].args)]))}));
    const matches=(entry,i)=>active.has(i)?close(entry.values.get(i),rows[i].output):valid(entry.values.get(i));
    combination:for(const left of coverage)for(const right of coverage){
      if(left===right||left.row.evidenceId===right.row.evidenceId)continue;
      if(!evidenceRows.some(i=>matches(left,i)&&!matches(right,i))||
        !evidenceRows.some(i=>matches(right,i)&&!matches(left,i)))continue;
      for(let j=0;j<params.length;j++)for(const threshold of constants)for(const op of ['gt','lt']){
        let usedLeft=false,usedRight=false;
        const fits=evidenceRows.every(i=>{
          const x=rows[i].args[j],condition=op==='gt'?x>threshold:x<threshold;
          if(condition)usedLeft=true;else usedRight=true;
          return matches(condition?left:right,i);
        });
        if(!fits||!usedLeft||!usedRight)continue;
        const ast=['select',[op,['param',j],['const',threshold]],left.row.ast,right.row.ast];
        if(!safe(ast))continue;
        const key=JSON.stringify(ast);
        if(seen.has(key))continue;
        composedSeeds.set(key,{operator:'select',evidenceIds:[left.row.evidenceId,right.row.evidenceId]});
        add(ast,0);verifiedConditionalCombinationsConsidered++;
        if(verifiedConditionalCombinationsConsidered>=128)break combination;
      }
    }
  }
  for(let i=0;i<params.length;i++)for(const lower of constants)for(const upper of constants){
    if(lower<upper)add(['clamp',['param',i],['const',lower],['const',upper]],0);
  }
  const primitives=terms.slice(0,12);
  for(const a of primitives){
    for(const op of unary)add([op,a],0);
    for(const b of primitives)for(const op of operators)add([op,a,b],0);
  }
  function nextGeneration(gen){
    const best=[...all].sort((a,b)=>a.error-b.error||a.risk-b.risk||a.cost-b.cost||a.expr.localeCompare(b.expr));
    const chosen=new Map();
    for(const row of best){
      const signature=[...activeRows,...finiteRows].map(i=>signatureValue(row.values[i])).join(',');
      if(chosen.has(signature)&&chosen.size>=16)continue;
      chosen.set(signature,row);
      if(chosen.size>=56)break;
    }
    population.splice(0,population.length,...chosen.values());
    const elite=population.slice(0,32).map(row=>row.ast);
    if(!elite.length)return;
    const source=[...elite,...primitives,...verifiedSeeds].slice(0,72);
    function substitute(tree,part){
      if(tree.length<=2||rand()<0.3)return part;
      const children=tree.slice(1).map((node,i)=>Array.isArray(node)&&i===Math.floor(rand()*(tree.length-1))
        ?substitute(node,part):node);
      return [tree[0],...children];
    }
    for(let i=0;i<480;i++){
      const a=pick(source),b=pick(source),mode=i%6;
      let candidate;
      if(mode===0)candidate=[pick(unary),a];
      else if(mode===1)candidate=[pick(operators),a,b];
      else if(mode===2)candidate=substitute(a,b);
      else if(mode===3)candidate=[pick(operators),substitute(a,b),pick(primitives)];
      else if(mode===4)candidate=['select',[pick(['gt','lt']),pick(primitives),pick(primitives)],a,b];
      else candidate=[pick(operators),a,substitute(b,pick(primitives))];
      add(candidate,gen);
    }
  }
  for(let gen=1;gen<=maxGenerations;gen++){
    generation=gen;
    nextGeneration(gen);
    if(found&&gen>=2)break;
    if(seen.size>20000)break;
  }
  if(!found)return null;
  return {...found,candidatesConsidered,generations:generation,
    novelty:found.novelty,regressionRisk:found.risk,
    verifiedCombinationsConsidered,verifiedConditionalCombinationsConsidered,
    selectedVerifiedCombination:composedSeeds.get(JSON.stringify(found.ast))||null,
    ast:Object.freeze(found.ast)};
}

// [메인] Vibe5.9 범용 수치 함수 무모델 합성.
// 문법 기반 유한 후보 탐색 + 입출력 의미 서명 중복 제거 + 반례 유도 재탐색.
// 수치 예시로만 검증되는 순수 함수 후보이며 실제 게임 플레이 검증을 대체하지 않는다.
export function synthesizeVibe59NumericAlgorithm({spec={}}={}){
  const params=spec?.parameters,examples=spec?.examples,holdouts=spec?.holdouts;
  const legal=/^[A-Za-z_$][\w$]*$/,forbidden=new Set([
    '__proto__','constructor','prototype','arguments','eval','Function','process',
    'globalThis','window','document','this','NaN','Infinity','undefined'
  ]);
  if(!spec||!Array.isArray(params)||params.length<1||params.length>3
    ||params.some(p=>typeof p!=='string'||!legal.test(p)||forbidden.has(p))
    ||new Set(params).size!==params.length
    ||!Array.isArray(examples)||examples.length<3||examples.length>18
    ||!Array.isArray(holdouts)||holdouts.length<2||holdouts.length>12)
    throw Error('VIBE59_ALGORITHM_EXPLICIT_EXAMPLES_REQUIRED');
  const rows=[...examples,...holdouts],keys=new Set();
  for(const row of rows){
    if(!row||!Array.isArray(row.args)||row.args.length!==params.length
      ||row.args.some(x=>typeof x!=='number'||!Number.isFinite(x)||Math.abs(x)>1e6)
      ||typeof row.output!=='number'||!Number.isFinite(row.output)||Math.abs(row.output)>1e7)
      throw Error('VIBE59_ALGORITHM_INVALID_ORACLE');
    const key=JSON.stringify(row.args.map(x=>Object.is(x,-0)?'-0':x));
    if(keys.has(key))throw Error('VIBE59_ALGORITHM_DUPLICATE_INPUT');
    keys.add(key);
  }
  const constants=[0,1,-1,2,...(Array.isArray(spec.constants)?spec.constants:[])];
  if(constants.length>12||constants.some(x=>typeof x!=='number'||!Number.isFinite(x)||Math.abs(x)>1000))
    throw Error('VIBE59_ALGORITHM_CONSTANTS_INVALID');
  const fixed=[...new Set(constants)];
  const valid=n=>typeof n==='number'&&Number.isFinite(n)&&Math.abs(n)<=1e9;
  const close=(a,b)=>valid(a)&&(b===0?Object.is(a,b):Math.abs(a-b)<=1e-7*Math.max(1,Math.abs(b)));
  const knownCount=rows.length,original=new Set(rows.map((row,i)=>i)),finiteRows=new Set();
  let boundaryRepairRounds=0;
  const active=new Set(examples.map((_,i)=>i));
  const seenCounterexamples=[],maxDepth=Math.max(1,Math.min(4,Number.isInteger(spec.maxDepth)?spec.maxDepth:3));
  let searched=0,passes=0,selected=null;
  // [정적 계산 비용] 생성된 두 AST 표현에 동일한 연산 상한을 적용한다.
  // 잎은 0, 일반 연산은 1, clamp는 최대 2, 조건식은 조건과 긴 분기만 계산한다.
  // 실제 프레임 시간/CPU 측정이나 전체 입력의 동치 증명이 아니다.
  function operationBound(node){
    if(Array.isArray(node)){
      const [op,a,b,c]=node;
      if(op==='param'||op==='const')return 0;
      if(op==='select')return 1+operationBound(a)+Math.max(operationBound(b),operationBound(c));
      if(op==='clamp')return 2+operationBound(a)+operationBound(b)+operationBound(c);
      return 1+node.slice(1).reduce((sum,child)=>sum+operationBound(child),0);
    }
    if(node.kind==='reference'||node.kind==='constant')return 0;
    if(node.kind==='mutation')return 1+operationBound(node.operand);
    if(node.kind==='crossover')return 1+operationBound(node.left)+operationBound(node.right);
    if(node.kind==='clamp')return 2+operationBound(node.value)+operationBound(node.minimum)+operationBound(node.maximum);
    throw Error('VIBE59_ALGORITHM_COST_AST_REQUIRED');
  }
  function attempt(){
    const candidates=[],semantic=new Map();
    const normalized=value=>valid(value)?(Object.is(value,-0)?'-0':Number(value.toPrecision(10)).toString()):'invalid';
    const signature=values=>[...active,...finiteRows].map(i=>normalized(values[i])).join('|');
    const error=values=>[...active].reduce((sum,i)=>sum+Math.min(100000,
      valid(values[i])?(values[i]===0&&rows[i].output===0&&!Object.is(values[i],rows[i].output)?1:
        Math.abs(values[i]-rows[i].output)/Math.max(1,Math.abs(rows[i].output))):100000),0);
    function add(expr,values,cost,variables,depth,ast){
      // Hidden holdouts must not influence candidate admission or semantic
      // deduplication before a counterexample is explicitly activated.
      if(expr.length>170||[...active].some(i=>!valid(values[i])))return;
      const key=signature(values),prev=semantic.get(key);
      if(prev&&prev.cost<=cost)return;
      const row={expr,values,cost,variables,depth,ast,error:error(values)};
      semantic.set(key,row);
      candidates.push(row);searched++;
    }
    for(const [j,p] of params.entries())add(p,rows.map(row=>row.args[j]),1,1,0,{kind:'reference',name:p});
    for(const c of fixed)add(Object.is(c,-0)?'(-0)':c<0?'('+c+')':String(c),rows.map(()=>c),1,0,0,{kind:'constant',value:c});
    for(const [j,param] of params.entries())for(const lower of fixed)for(const upper of fixed){
      if(lower>=upper)continue;
      add('Math.min(Math.max('+param+','+lower+'),'+upper+')',
        rows.map(row=>Math.min(Math.max(row.args[j],lower),upper)),4,1,1,
        {kind:'clamp',value:{kind:'reference',name:param},
          minimum:{kind:'constant',value:lower},maximum:{kind:'constant',value:upper}});
    }
    const operators=[
      ['+', (a,b)=>a+b],['-',(a,b)=>a-b],['*',(a,b)=>a*b],
      ['/',(a,b)=>Math.abs(b)<1e-9?NaN:a/b],
      ['%',(a,b)=>Math.abs(b)<1e-9?NaN:a%b],['min',(a,b)=>Math.min(a,b)],
      ['max',(a,b)=>Math.max(a,b)]
    ];
    function best(){
      const eligible=[...semantic.values()].filter(x=>x.variables&&[...active].every(i=>close(x.values[i],rows[i].output))
        &&[...finiteRows].every(i=>valid(x.values[i])))
        .sort((a,b)=>operationBound(a.ast)-operationBound(b.ast)||a.cost-b.cost||a.expr.localeCompare(b.expr));
      return eligible[0]||null;
    }
    let winner=best();
    if(winner)return winner;
    for(let d=1;d<=maxDepth;d++){
      const prior=[...semantic.values()].filter(x=>x.depth<d)
        .sort((a,b)=>a.error-b.error||a.cost-b.cost||a.expr.localeCompare(b.expr));
      const pool=[...new Map([...prior.filter(x=>x.depth===0).slice(0,14),
        ...prior.slice(0,64)].map(x=>[x.expr,x])).values()].slice(0,76);
      const newer=pool.filter(x=>x.depth===d-1);
      for(const a of newer){
        for(const [label,operation] of [['abs',Math.abs],['floor',Math.floor],['ceil',Math.ceil],['trunc',Math.trunc],['sign',Math.sign],['round',Math.round],['neg',n=>-n]]){
          const vals=a.values.map(operation);
          add(label==='neg'?'(-'+a.expr+')':'Math.'+label+'('+a.expr+')',vals,a.cost+1,a.variables,d,
            {kind:'mutation',operator:label,operand:a.ast});
        }
      }
      for(const a of pool){
        for(const b of pool){
          if(Math.max(a.depth,b.depth)!==d-1||a.cost+b.cost>12)continue;
          for(const [op,fn] of operators){
            if(['+','*','min','max'].includes(op)&&a.expr>b.expr)continue;
            const values=a.values.map((v,i)=>fn(v,b.values[i]));
            const expr=['min','max'].includes(op)?'Math.'+op+'('+a.expr+','+b.expr+')':
              '('+a.expr+op+b.expr+')';
            add(expr,values,a.cost+b.cost+1,a.variables+b.variables,d,
              {kind:'crossover',operator:op,left:a.ast,right:b.ast});
          }
        }
      }
      winner=best();
      if(winner)return winner;
      if(searched>150000)break;
    }
    return null;
  }
  // [적대적 수치 검사] 관측된 입력 범위 안에서만 경계·제로·복합 입력을 생성한다.
  // 명시된 정답이 없는 입력은 수치 안전성 진단이며 정확도 학습이나 런타임 증명이 아니다.
  if(spec.requireFiniteBoundary!==undefined&&typeof spec.requireFiniteBoundary!=='boolean')
    throw Error('VIBE59_ALGORITHM_BOUNDARY_CONTRACT');
  const ranges=params.map((_,j)=>{
    const values=rows.map(row=>row.args[j]);
    return [Math.min(...values),Math.max(...values)];
  });
  const center=ranges.map(([lo,hi])=>lo+(hi-lo)/2),probes=[],probeKeys=new Set(keys);
  function addProbe(args){
    if(probes.length>=64||args.some((v,j)=>!Number.isFinite(v)||v<ranges[j][0]||v>ranges[j][1]))return;
    const key=JSON.stringify(args.map(v=>Object.is(v,-0)?'-0':v));
    if(probeKeys.has(key))return;
    probeKeys.add(key);probes.push(args);
  }
  addProbe(center);
  for(let mask=0;mask<2**params.length;mask++)
    addProbe(ranges.map(([lo,hi],j)=>mask&(1<<j)?hi:lo));
  addProbe(params.map(()=>0));addProbe(params.map(()=>-0));
  for(let j=0;j<params.length;j++){
    const [lo,hi]=ranges[j];
    const values=[lo,hi,0,-0,-1e-10,1e-10,-1e-9,1e-9,-1,1,-0.5,0.5];
    for(const value of values){
      const args=[...center];args[j]=value;addProbe(args);
    }
  }
  // [자가수정] 정답 반례와 유한성 반례를 분리한다. 후자는 목표값이 없으며
  // 명시적 유한성 요구가 있을 때만 후보 선택 제약에 추가한다. 최대 두 번 재탐색한다.
  let issues=[];
  for(let round=0;round<=holdouts.length+2;round++){
    const options={params,constants:fixed,rows,active,maxDepth,spec,operationBound,finiteRows:[...finiteRows]};
    const evolved=spec.strategy==='evolution'||spec.astEvolution===true
      ?evolveVibe59NumericAST(options):null;
    const candidate=evolved||attempt()||evolveVibe59NumericAST(options);
    if(evolved)searched+=evolved.candidatesConsidered;
    else if(Array.isArray(candidate?.ast)&&Number.isSafeInteger(candidate.candidatesConsidered))
      searched+=candidate.candidatesConsidered;
    if(!candidate)break;
    const mismatch=[...original].find(i=>!close(candidate.values[i],rows[i].output));
    if(mismatch!==undefined){
      if(active.has(mismatch))break;
      active.add(mismatch);seenCounterexamples.push(mismatch-examples.length);
      continue;
    }
    // 실제 생성식으로 원래 정답 및 자동 경계 입력을 매번 재검증한다.
    let emitted;
    try{
      emitted=vm.runInNewContext(
        'probeArgs.map(args => (('+params.join(',')+') => ('+candidate.expr+'))(...args))',
        {probeArgs:[...rows.slice(0,knownCount).map(row=>[...row.args]),...probes.map(args=>[...args])]},
        {timeout:1000,contextCodeGeneration:{strings:false,wasm:false}});
    }catch{
      throw Error('VIBE59_ALGORITHM_EMITTED_SOURCE_INVALID');
    }
    if(!Array.isArray(emitted)||emitted.length!==knownCount+probes.length
      ||rows.slice(0,knownCount).some((row,i)=>!close(emitted[i],row.output)))
      throw Error('VIBE59_ALGORITHM_EMITTED_SOURCE_MISMATCH');
    issues=[];
    const failing=[];
    for(let i=0;i<probes.length;i++){
      const value=emitted[knownCount+i];
      if(!valid(value)){
        failing.push(knownCount+i);
        issues.push(Object.freeze({args:Object.freeze([...probes[i]]),
          output:String(value),reason:!Number.isFinite(value)?'NON_FINITE_OUTPUT':'OUTPUT_LIMIT_EXCEEDED'}));
      }
    }
    if(spec.requireFiniteBoundary===true&&issues.length){
      if(boundaryRepairRounds>=2||failing.every(i=>finiteRows.has(i)))break;
      if(rows.length===knownCount)rows.push(...probes.map(args=>({args:[...args]})));
      for(const i of failing)finiteRows.add(i);
      boundaryRepairRounds++;
      continue;
    }
    selected=candidate;passes=knownCount;break;
  }
  if(!selected)throw Error(boundaryRepairRounds>0?'VIBE59_ALGORITHM_BOUNDARY_FAILURE':'VIBE59_ALGORITHM_NO_VERIFIED_CANDIDATE');
  const boundaryDiagnostics=Object.freeze({
    scope:'OBSERVED_INPUT_ENVELOPE',casesChecked:probes.length,
    ranges:Object.freeze(ranges.map(range=>Object.freeze(range))),
    issues:Object.freeze(issues),finiteWithinTestedBounds:issues.length===0,
    finiteOutputRequired:spec.requireFiniteBoundary===true,
    expectedOutputsVerified:false,runtimeVerified:false,emittedKnownCasesPassed:knownCount,
    repairRounds:boundaryRepairRounds,finiteCounterexampleCount:finiteRows.size
  });
  return Object.freeze({expression:selected.expr,boundaryDiagnostics,
    inventionOperators:Object.freeze(['MUTATION','CROSSOVER','SEMANTIC_DEDUPLICATION','COUNTEREXAMPLE_REFINEMENT']),
    parameters:Object.freeze([...params]),
    source:'return '+selected.expr+';',complexity:selected.cost,
    casesPassed:passes,trainingCases:examples.length,heldOutCases:holdouts.length,
    counterexamples:Object.freeze(seenCounterexamples),
    candidatesConsidered:searched,
    verifiedCombinationsConsidered:selected.verifiedCombinationsConsidered??0,
    verifiedConditionalCombinationsConsidered:selected.verifiedConditionalCombinationsConsidered??0,
    selectedVerifiedCombination:selected.selectedVerifiedCombination
      ?Object.freeze({...selected.selectedVerifiedCombination,
        evidenceIds:Object.freeze([...selected.selectedVerifiedCombination.evidenceIds])}):null,
    search:Array.isArray(selected.ast)?'BOUNDED_AST_EVOLUTION_CEGIS':'BOUNDED_ENUMERATIVE_CEGIS',
    ast:selected.ast||null,
    fitness:Object.freeze({accuracy:passes/knownCount,
      complexity:selected.cost,operationUpperBound:operationBound(selected.ast),
      performanceEvidence:'STATIC_OPERATOR_COUNT_ONLY',novelty:selected.novelty??0,
      regressionRisk:selected.regressionRisk??0,generations:selected.generations??0}),
    modelUsed:false,sourceWrite:false,runtimeVerified:false,
    exactGameQaRequired:true,authority:'owner-example-constrained-candidate-only'});
}


// [증명 대기 개념 추출] 기존 수치 AST의 부분식을 재사용 후보로 만든다.
// 오라클 검증만으로 실제 게임 QA, 지속 학습 승격 또는 소스 변경을 승인하지 않는다.
export function extractVibe59AlgorithmConceptCandidates({search={},maxConcepts=8}={}){
  const empty=reason=>Object.freeze({concepts:Object.freeze([]),reason,
    verification:'ORACLE_ONLY',verified:false,persisted:false,
    promotionAuthorized:false,sourceWrite:false,modelUsed:false});
  const params=search?.parameters;
  if(search?.modelUsed!==false||search?.sourceWrite!==false||search?.runtimeVerified!==false
    ||!Array.isArray(params)||params.length<1||params.length>3
    ||params.some(p=>typeof p!=='string'||!/^[A-Za-z_$][\w$]*$/.test(p))
    ||new Set(params).size!==params.length||!Number.isSafeInteger(search.trainingCases)
    ||search.trainingCases<3||!Number.isSafeInteger(search.heldOutCases)
    ||search.heldOutCases<2||search.casesPassed!==search.trainingCases+search.heldOutCases)
    return empty('INDEPENDENT_ORACLE_REQUIRED');
  const unary=new Set(['neg','abs','floor','ceil','trunc','sign','round']);
  const binary=new Set(['+','-','*','/','%','min','max','gt','lt']);
  const budget={nodes:0};
  function normalize(node,depth,ancestors){
    if(!node||typeof node!=='object'||ancestors.has(node)
      ||depth>4||++budget.nodes>39)throw Error('VIBE59_UNSAFE_CONCEPT_AST');
    const next=new Set(ancestors);next.add(node);
    if(Array.isArray(node)){
      const op=node[0];
      if(op==='param'&&node.length===2&&Number.isInteger(node[1])
        &&node[1]>=0&&node[1]<params.length)return ['param',node[1]];
      if(op==='const'&&node.length===2&&Number.isFinite(node[1])
        &&Math.abs(node[1])<=1000)return ['const',node[1]];
      if(unary.has(op)&&node.length===2)
        return [op,normalize(node[1],depth+1,next)];
      if(binary.has(op)&&node.length===3)
        return [op,normalize(node[1],depth+1,next),normalize(node[2],depth+1,next)];
      if(op==='select'&&node.length===4)
        return [op,normalize(node[1],depth+1,next),normalize(node[2],depth+1,next),
          normalize(node[3],depth+1,next)];
      if(op==='clamp'&&node.length===4){
        const value=normalize(node[1],depth+1,next);
        const lower=normalize(node[2],depth+1,next),upper=normalize(node[3],depth+1,next);
        if(lower[0]==='const'&&upper[0]==='const'&&lower[1]<upper[1])
          return [op,value,lower,upper];
      }
    }else if(Object.getPrototypeOf(node)===Object.prototype){
      if(node.kind==='reference'){
        const index=params.indexOf(node.name);
        if(index>=0)return ['param',index];
      }
      if(node.kind==='constant'&&Number.isFinite(node.value)
        &&Math.abs(node.value)<=1000)return ['const',node.value];
      if(node.kind==='mutation'&&unary.has(node.operator))
        return [node.operator,normalize(node.operand,depth+1,next)];
      if(node.kind==='crossover'&&binary.has(node.operator))
        return [node.operator,normalize(node.left,depth+1,next),
          normalize(node.right,depth+1,next)];
      if(node.kind==='clamp'&&Object.keys(node).length===4
        &&['kind','value','minimum','maximum'].every(k=>Object.hasOwn(node,k))){
        const value=normalize(node.value,depth+1,next);
        const lower=normalize(node.minimum,depth+1,next);
        const upper=normalize(node.maximum,depth+1,next);
        if(lower[0]==='const'&&upper[0]==='const'&&lower[1]<upper[1])
          return ['clamp',value,lower,upper];
      }
    }
    throw Error('VIBE59_UNSAFE_CONCEPT_AST');
  }
  let ast;
  try{ast=normalize(search.ast,0,new Set());}catch{return empty('AST_REJECTED');}
  const extracted=new Map();
  function visit(node){
    let size=1;
    for(const child of node.slice(1))if(Array.isArray(child))size+=visit(child);
    if(size>1){
      const serialized=JSON.stringify(node);
      if(serialized.includes('"param"')&&!extracted.has(serialized))
        extracted.set(serialized,{ast:node,size});
    }
    return size;
  }
  visit(ast);
  const bound=Math.max(1,Math.min(8,Number.isInteger(maxConcepts)?maxConcepts:8));
  const entries=[...extracted].sort((a,b)=>b[1].size-a[1].size
    ||a[0].localeCompare(b[0])).slice(0,bound);
  const freeze=node=>Object.freeze(node.map(v=>Array.isArray(v)?freeze(v):v));
  const concepts=entries.map(([serialized,row])=>Object.freeze({
    fingerprint:sha(serialized),ast:freeze(row.ast),complexity:row.size,
    parameters:Object.freeze([...params]),verified:false,verification:'ORACLE_ONLY',
    reusableAfterGameProofOnly:true,exactSourceRevisionRequired:true,
    freshCrossPlatformHoldoutsRequired:true,sourceWriteAuthorized:false
  }));
  return Object.freeze({concepts:Object.freeze(concepts),
    reason:concepts.length?'CANDIDATE_ONLY':'NO_PARAMETRIC_SUBEXPRESSION',
    verification:'ORACLE_ONLY',verified:false,persisted:false,
    promotionAuthorized:false,sourceWrite:false,modelUsed:false});
}

// [유틸] AST -> Luau. Roblox 런타임이나 서버 권한으로 간주하지 않는다.
// [공통 Luau 출력] 진화 배열 AST와 열거 객체 AST는 같은 검증된 문법으로 정규화한다.
// 원본 AST를 코드 문자열로 직렬화하지 않으며, 실제 Roblox 런타임 통과로 표시하지 않는다.
export function renderVibe59NumericLuaAST(node,params){
  const legal=/^[A-Za-z_$][\w$]*$/,forbidden=new Set([
    '__proto__','constructor','prototype','arguments','eval','Function','process',
    'globalThis','window','document','this','NaN','Infinity','undefined'
  ]);
  const luaIdentifier=/^[A-Za-z_][A-Za-z0-9_]*$/;
  const luaReserved=new Set(['and','break','do','else','elseif','end','false','for',
    'function','goto','if','in','local','nil','not','or','repeat','return','then',
    'true','until','while','continue','type','export']);
  if(!Array.isArray(params)||params.length<1||params.length>3
    ||new Set(params).size!==params.length
    ||params.some(name=>typeof name!=='string'||!legal.test(name)||forbidden.has(name)
      ||!luaIdentifier.test(name)||luaReserved.has(name)))
    throw Error('VIBE59_ALGORITHM_LUA_PARAMETERS_INVALID');
  const unary=new Set(['abs','floor','ceil','trunc','sign','round','neg']);
  const binary=new Set(['+','-','*','/','%','min','max','gt','lt']);
  const state={nodes:0};
  function normalize(part,depth,ancestors){
    if(!part||typeof part!=='object'||ancestors.has(part)||depth>4
      ||++state.nodes>39)throw Error('VIBE59_ALGORITHM_LUA_AST_REQUIRED');
    const next=new Set(ancestors);next.add(part);
    if(Array.isArray(part)){
      const op=part[0];
      if(op==='param'&&part.length===2&&Number.isInteger(part[1])
        &&part[1]>=0&&part[1]<params.length)return ['param',part[1]];
      if(op==='const'&&part.length===2&&typeof part[1]==='number'
        &&Number.isFinite(part[1])&&Math.abs(part[1])<=1000)return ['const',part[1]];
      if(unary.has(op)&&part.length===2)
        return [op,normalize(part[1],depth+1,next)];
      if(binary.has(op)&&part.length===3)
        return [op,normalize(part[1],depth+1,next),normalize(part[2],depth+1,next)];
      if(op==='select'&&part.length===4)
        return [op,normalize(part[1],depth+1,next),normalize(part[2],depth+1,next),
          normalize(part[3],depth+1,next)];
      if(op==='clamp'&&part.length===4){
        const value=normalize(part[1],depth+1,next);
        const lower=normalize(part[2],depth+1,next);
        const upper=normalize(part[3],depth+1,next);
        if(lower[0]==='const'&&upper[0]==='const'&&lower[1]<upper[1])
          return [op,value,lower,upper];
      }
    }else if(Object.getPrototypeOf(part)===Object.prototype){
      const fields={reference:['kind','name'],constant:['kind','value'],
        mutation:['kind','operator','operand'],crossover:['kind','operator','left','right'],
        clamp:['kind','value','minimum','maximum']};
      const required=Object.hasOwn(fields,part.kind)?fields[part.kind]:null;
      if(!required||Object.keys(part).length!==required.length
        ||required.some(key=>!Object.hasOwn(part,key)))
        throw Error('VIBE59_ALGORITHM_LUA_AST_REQUIRED');
      if(part.kind==='reference'&&typeof part.name==='string'){
        const i=params.indexOf(part.name);
        if(i>=0)return ['param',i];
      }
      if(part.kind==='constant'&&typeof part.value==='number'
        &&Number.isFinite(part.value)&&Math.abs(part.value)<=1000)
        return ['const',part.value];
      if(part.kind==='mutation'&&unary.has(part.operator))
        return [part.operator,normalize(part.operand,depth+1,next)];
      if(part.kind==='crossover'&&binary.has(part.operator))
        return [part.operator,normalize(part.left,depth+1,next),
          normalize(part.right,depth+1,next)];
      if(part.kind==='clamp'){
        const value=normalize(part.value,depth+1,next);
        const lower=normalize(part.minimum,depth+1,next);
        const upper=normalize(part.maximum,depth+1,next);
        if(lower[0]==='const'&&upper[0]==='const'&&lower[1]<upper[1])
          return ['clamp',value,lower,upper];
      }
    }
    throw Error('VIBE59_ALGORITHM_LUA_AST_REQUIRED');
  }
  const ast=normalize(node,0,new Set());
  function render(part){
    const [op,a,b,c]=part;
    if(op==='param')return params[a];
    if(op==='const')return Object.is(a,-0)?'(-0)':a<0?'('+a+')':String(a);
    const x=render(a);
    if(op==='neg')return '(-'+x+')';
    if(op==='trunc')return '(math.modf('+x+'))';
    if(['abs','floor','ceil','sign'].includes(op))return 'math.'+op+'('+x+')';
    if(op==='round')return 'math.floor(('+x+')+0.5)';
    if(op==='clamp')return 'math.clamp('+x+','+render(b)+','+render(c)+')';
    const y=render(b);
    if(op==='min'||op==='max')return 'math.'+op+'('+x+','+y+')';
    if(op==='gt'||op==='lt')return '(('+x+(op==='gt'?'>':'<')+y+') and 1 or 0)';
    if(op==='select')return '(('+x+'>0) and ('+y+') or ('+render(c)+'))';
    // Lua's % uses floor-division remainder; fmod preserves JavaScript's
    // truncation-toward-zero semantics for negative dividends and signed zero.
    if(op==='%')return 'math.fmod('+x+','+y+')';
    return '('+x+op+y+')';
  }
  return render(ast);
}

// [코드 실험실] 기존 수치 합성기를 반복 사용한다. 새 실행기나 별도 후보 쓰기는 없다.
// 실패 기록은 증거로 보존하지만 게임 QA·보안·런타임 PASS로 바꾸지 않는다.
export function runVibe59CodeLaboratory({spec={},verifiedHistory=[]}={}){
  if(!Array.isArray(verifiedHistory)||verifiedHistory.length>128)
    throw Error('VIBE59_LAB_HISTORY_BOUNDS');
  const maxDepth=Number.isInteger(spec?.maxDepth)?Math.max(1,Math.min(4,spec.maxDepth)):3;
  const maxExperiments=Number.isInteger(spec?.maxExperiments)
    ?Math.max(1,Math.min(3,spec.maxExperiments)):3;
  const profiles=[
    {id:'lean',depth:Math.min(2,maxDepth)},
    {id:'balanced',depth:Math.min(3,maxDepth)},
    {id:'deep',depth:maxDepth}
  ].filter((row,i,all)=>all.findIndex(other=>other.depth===row.depth)===i)
    .slice(0,maxExperiments);
  // A string-only PASS must never bias strategy learning. Reconcile game, source,
  // independent QA, security and actual runtime evidence before counting any history.
  const verifiedEvidence=new Set();
  const eligibleHistory=verifiedHistory.filter(row=>{
    const proof=row?.proof||{},revision=clean(row?.sourceRevision);
    const evidenceId=clean(row?.evidenceId),outcome=clean(row?.outcome).toUpperCase();
    if(!row||!evidenceId||verifiedEvidence.has(evidenceId)
      ||!profiles.some(p=>p.id===row.strategy)
      ||!['WEB','ROBLOX'].includes(clean(row.platform).toUpperCase())
      ||!clean(row.gameId)||row.modelUsed!==false
      ||row.sourceChanged!==true||row.gameSourceChanged!==true
      ||row.actualGamePlaytest!==true||row.saveAndBalancePreserved!==true
      ||row.independentQa!=='PASS'||row.regression!=='PASS'
      ||row.security!=='PASS'||row.runtime!=='PASS'
      ||!row.securityEvidenceId||!Number.isSafeInteger(row.playtestRunId)
      ||row.playtestRunId<=0||!Number.isInteger(row.heldOutCases)
      ||row.heldOutCases<2||!Number.isInteger(row.regressionCount)
      ||row.regressionCount<0||!['PASS','FAIL'].includes(outcome)
      ||!(/^[a-f0-9]{40}$/i.test(revision))
      ||clean(row.playtestSourceRevision)!==revision
      ||clean(proof.evidenceId)!==evidenceId
      ||clean(proof.sourceRevision)!==revision
      ||clean(proof.securityEvidenceId)!==clean(row.securityEvidenceId)
      ||proof.playtestRunId!==row.playtestRunId
      ||proof.actualGamePlaytest!==true||proof.gameSourceChanged!==true
      ||proof.independentQa!=='PASS'||proof.regression!=='PASS'
      ||proof.runtime!=='PASS'||proof.security!=='PASS'
      ||proof.actualPlatformRuntime!==true
      ||outcome==='PASS'&&row.regressionCount!==0
      ||outcome==='FAIL'&&(row.reproduced!==true
        ||!clean(row.counterexampleId)||!clean(row.failureSignature))
      ||spec?.platform&&clean(spec.platform).toUpperCase()!==clean(row.platform).toUpperCase()
      ||spec?.domain&&clean(spec.domain).toUpperCase()!==clean(row.domain).toUpperCase())
      return false;
    verifiedEvidence.add(evidenceId);
    return true;
  });
  // [실패 원인별 재탐색] 동일 승인 예시와 기존 실험 예산 안에서만 탐색 순서를 변경한다.
  // 명시된 전략 또는 로블록스의 진화 탐색 계약을 덮어쓰지 않는다.
  const strategyPinned=spec.strategy!=null||spec.astEvolution!=null||
    clean(spec.platform).toUpperCase()==='ROBLOX';
  const failureClasses={
    VIBE59_ALGORITHM_NO_VERIFIED_CANDIDATE:'SEARCH_DEPTH_OR_OPERATOR_COVERAGE',
    VIBE59_ALGORITHM_BOUNDARY_FAILURE:'BOUNDARY_COUNTEREXAMPLE_UNRESOLVED',
    VIBE59_ALGORITHM_EMITTED_SOURCE_INVALID:'EMITTED_SOURCE_EXECUTION_FAILURE',
    VIBE59_ALGORITHM_EMITTED_SOURCE_MISMATCH:'EMITTED_SOURCE_ORACLE_MISMATCH'
  };
  const experiments=[];
  let mode=spec.strategy==='evolution'||spec.astEvolution===true||
    clean(spec.platform).toUpperCase()==='ROBLOX'?'evolution':'enumerative';
  let nextAction='INITIAL_PROFILE';
  for(const profile of profiles){
    const action=nextAction,searchMode=mode==='evolution'?'EVOLUTION_FIRST':'ENUMERATIVE_FIRST';
    const profileSpec={...spec,maxDepth:profile.depth};
    if(!strategyPinned)profileSpec.strategy=mode;
    else if(spec.strategy==null&&spec.astEvolution==null&&clean(spec.platform).toUpperCase()==='ROBLOX')
      profileSpec.strategy='evolution';
    nextAction='COMPARE_EXISTING_PROFILE';
    const measured=eligibleHistory.filter(row=>row.strategy===profile.id);
    const successes=measured.filter(row=>row.outcome==='PASS').length;
    const failures=measured.filter(row=>row.outcome==='FAIL').length;
    try{
      const result=synthesizeVibe59NumericAlgorithm({spec:profileSpec});
      experiments.push({strategy:profile.id,searchDepth:profile.depth,searchMode,searchAction:action,
        status:'EXAMPLES_AND_HOLDOUTS_PASS',sourceChanged:false,
        candidatesConsidered:result.candidatesConsidered,
        counterexampleCount:result.counterexamples.length,
        complexity:result.complexity,operationUpperBound:result.fitness.operationUpperBound,
        performanceEvidence:result.fitness.performanceEvidence,verifiedHistoryWins:successes,
        verifiedHistoryFailures:failures,result});
    }catch(error){
      const signature=clean(error.message);
      if(!Object.hasOwn(failureClasses,signature))throw error;
      const failureClass=failureClasses[signature];
      const hasNext=experiments.length+1<profiles.length;
      if(hasNext){
        if(!strategyPinned){
          // 출력 오류는 다른 렌더링 계열을 먼저 사용한다. 탐색·경계 오류는
          // 조건식과 구조 조합을 다루는 진화 계열을 먼저 사용한다.
          const previous=mode;
          mode=failureClass.startsWith('EMITTED_SOURCE_')
            ?(mode==='evolution'?'enumerative':'evolution'):'evolution';
          nextAction=mode!==previous?'SWITCH_SEARCH_FAMILY':'EXPAND_APPROVED_DEPTH';
        }else nextAction='EXPAND_APPROVED_DEPTH';
      }else nextAction='BUDGET_EXHAUSTED';
      experiments.push({strategy:profile.id,searchDepth:profile.depth,searchMode,searchAction:action,
        status:'NO_VERIFIED_CANDIDATE',sourceChanged:false,
        failureSignature:signature,failureClass,nextSearchAction:nextAction,
        verifiedHistoryWins:successes,verifiedHistoryFailures:failures});
    }
  }
  const successful=experiments.filter(x=>x.result).sort((a,b)=>
    (a.operationUpperBound-b.operationUpperBound)||
    (a.complexity-b.complexity)||
    ((b.verifiedHistoryWins-b.verifiedHistoryFailures)-
      (a.verifiedHistoryWins-a.verifiedHistoryFailures))||
    (a.candidatesConsidered-b.candidatesConsidered)||
    a.strategy.localeCompare(b.strategy));
  const trail=experiments.map(({result,...row})=>Object.freeze(row));
  const observedFailureClasses=[...new Set(trail.filter(row=>row.failureClass).map(row=>row.failureClass))];
  const diagnosis=observedFailureClasses.length===0?'NONE_OBSERVED':
    observedFailureClasses.length===1?observedFailureClasses[0]:'MULTIPLE_OBSERVED_FAILURE_CLASSES';
  const searchDiagnostics=Object.freeze({failureClasses:Object.freeze(observedFailureClasses),
    experimentsUsed:experiments.length,experimentBudget:profiles.length,strategyPinned,
    familySwitches:trail.filter(row=>row.searchAction==='SWITCH_SEARCH_FAMILY').length,
    evidence:'OFFLINE_EXPERIMENT_ONLY',persistentLearningAuthorized:false,runtimeVerified:false});
  if(!successful.length){
    const failure=Error('VIBE59_ALGORITHM_NO_VERIFIED_CANDIDATE');
    failure.searchDiagnostics=searchDiagnostics;
    failure.experiments=Object.freeze(trail);
    failure.bottleneckDiagnosis=diagnosis;
    throw failure;
  }
  const chosen=successful[0];
  return Object.freeze({
    winner:chosen.result,selectedStrategy:chosen.strategy,
    experiments:Object.freeze(trail),
    bottleneckDiagnosis:diagnosis,searchDiagnostics,
    nextStrategy:chosen.strategy,
    strategyEvidenceCount:eligibleHistory.length,
    strategyLearning:'VERIFIED_HISTORY_RANKING_ONLY',
    independentQa:'NOT_RUN',security:'NOT_RUN',regression:'NOT_RUN',
    runtime:'NOT_RUN',sourceWrite:false,modelUsed:false,
    authority:'bounded-offline-candidate-experiment-only'
  });
}

// [메인] 생성된 수치 알고리즘은 기존 단일 책임 함수 본문을 정확히 교체한다.
// 임의 함수 실행/새 저장값/외부 모델 코드는 허용하지 않는다.
export function synthesizeVibe59NumericAlgorithmSource({spec={},source='',relative='',target=''}={}){
  const name=spec?.functionName,params=spec?.parameters;
  if(spec?.ownerApproved!==true||typeof name!=='string'
    ||!/^[A-Za-z_$][\w$]{0,59}$/.test(name)
    ||!Array.isArray(params)||!params.length
    ||typeof source!=='string'||source.length<18||source.length>260000
    ||typeof relative!=='string'||relative.startsWith('/')||relative.includes(String.fromCharCode(92))
    ||relative.split('/').some(part=>!part||part==='.'||part==='..')
    ||!/\.(?:js|mjs|cjs|lua|luau)$/i.test(relative))
    throw Error('VIBE59_ALGORITHM_SOURCE_SCOPE_REQUIRED');
  const roblox=/\.(?:lua|luau)$/i.test(relative);
  if(roblox&&(!/^[A-Za-z_][A-Za-z0-9_]*$/.test(name)
    ||new Set(['and','break','do','else','elseif','end','false','for','function',
      'goto','if','in','local','nil','not','or','repeat','return','then','true',
      'until','while','continue','type','export']).has(name)))
    throw Error('VIBE59_ALGORITHM_LUA_PARAMETERS_INVALID');
  if(target&&target!==(roblox?'roblox':'web'))throw Error('VIBE59_ALGORITHM_SOURCE_SCOPE_REQUIRED');
  const declaration=roblox
    ?new RegExp('\\b(?:local\\s+)?function\\s+'+name+'\\s*\\(([^)]*)\\)\\s*\\n?\\s*return\\s+([^\\n;]+)\\s*\\n\\s*end','g')
    :new RegExp('\\bfunction\\s+'+name+'\\s*\\(([^)]*)\\)\\s*\\{\\s*return\\s+([^;{}]+);\\s*\\}','g');
  const matches=[...source.matchAll(declaration)];
  if(matches.length!==1||matches[0][1].split(',').map(x=>x.trim()).join(',')!==params.join(',')
    ||/[^A-Za-z0-9_$+\-*\/%().,\s]/.test(matches[0][2])
    ||/\b(?:eval|Function|import|require|process|this|window|globalThis|localStorage|sessionStorage|game|workspace)\b/.test(matches[0][2]))
    throw Error('VIBE59_ALGORITHM_EXISTING_PURE_FUNCTION_REQUIRED');
  // Only exact-source, reproduced game counterexamples can amend the owner's oracle.
  const observed=Array.isArray(spec.verifiedCounterexamples)?spec.verifiedCounterexamples:[];
  if(observed.length>12)throw Error('VIBE59_ALGORITHM_COUNTEREXAMPLES_LIMIT');
  const merged=[...(spec.examples||[])],holdoutKeys=new Set((spec.holdouts||[]).map(row=>JSON.stringify(row.args)));
  const observedIds=new Set();
  for(const row of observed){
    const proof=row?.proof||{},args=row?.args;
    const evidenceId=String(proof.evidenceId||'');
    if(!row||row.sourceSha256!==sha(source)||row.reproduced!==true
      ||row.gameSourceChanged!==true||row.actualGamePlaytest!==true
      ||proof.independentQa!=='PASS'||proof.regression!=='PASS'||proof.runtime!=='PASS'
      ||proof.actualPlatformRuntime!==true||!evidenceId||observedIds.has(evidenceId)
      ||!Array.isArray(args)||args.length!==params.length||args.some(n=>!Number.isFinite(n)||Math.abs(n)>1e6)
      ||!Number.isFinite(row.output)||Math.abs(row.output)>1e7
      ||holdoutKeys.has(JSON.stringify(args)))
      throw Error('VIBE59_ALGORITHM_COUNTEREXAMPLE_UNVERIFIED');
    observedIds.add(evidenceId);
    const prior=merged.find(item=>JSON.stringify(item.args)===JSON.stringify(args));
    if(prior){
      if(prior.output!==row.output)throw Error('VIBE59_ALGORITHM_ORACLE_CONFLICT');
    }else merged.push({args,output:row.output});
  }
  if(merged.length>18)throw Error('VIBE59_ALGORITHM_COUNTEREXAMPLES_LIMIT');
  const boundedSpec={...spec,examples:merged,strategy:roblox?'evolution':spec.strategy};
  const laboratory=spec.codeLab===true
    ?runVibe59CodeLaboratory({spec:boundedSpec,verifiedHistory:spec.verifiedStrategyHistory||[]}):null;
  const result=laboratory?.winner||synthesizeVibe59NumericAlgorithm({spec:boundedSpec});
  if(roblox&&!result.ast)throw Error('VIBE59_ROBLOX_AST_PROOF_REQUIRED');
  const luaExpr=roblox?renderVibe59NumericLuaAST(result.ast,params):null;
  const oldText=matches[0][0];
  const newText=roblox
    ?oldText.replace(/return\s+[^\n;]+/,'return '+luaExpr)
    :oldText.replace(/return\s+[^;{}]+;/,'return '+result.expression+';');
  if(oldText===newText)throw Error('VIBE59_ALGORITHM_NO_SOURCE_DELTA');
  return Object.freeze({oldText,newText,search:result,
    conceptCandidates:extractVibe59AlgorithmConceptCandidates({search:result}),
    acceptedRuntimeCounterexamples:observed.length,
    laboratory:laboratory?{...laboratory,winner:undefined}:null,
    sourceWrite:false,modelUsed:false,runtimeVerified:false,
    authority:'existing-exact-function-replacement-only'});
}
export function synthesizeVibe59StateLogic({rule={},target='web'}={}){
  if(!['web','roblox'].includes(target))throw Error('VIBE59_TARGET_UNSUPPORTED');
  if(!rule.when||!Array.isArray(rule.then)||!rule.then.length||rule.then.length>8)
    throw Error('VIBE59_RULE_INCOMPLETE');
  const condition=expression(rule.when,target),yes=rule.then.map(x=>action(x,target));
  const no=rule.otherwise??[];
  if(!Array.isArray(no)||no.length>8)throw Error('VIBE59_OTHERWISE_INVALID');
  const negative=no.map(x=>action(x,target)),indent=a=>a.map(x=>'  '+x).join('\n');
  const source=target==='roblox'
    ?'if '+condition+' then\n'+indent(yes)+(negative.length?'\nelse\n'+indent(negative):'')+'\nend'
    :'if ('+condition+') {\n'+indent(yes)+'\n}'+(negative.length?' else {\n'+indent(negative)+'\n}':'');
  return Object.freeze({source,condition,actionCount:yes.length+negative.length,
    runtimeVerified:false,target,authority:'synthesized-candidate-only'});
}
export function generateVibe59Tests({rule={},target='web',scenarios=[]}={}){
  const compiled=synthesizeVibe59StateLogic({rule,target});
  if(!Array.isArray(scenarios)||scenarios.length>12)throw Error('VIBE59_TEST_BOUNDS');
  const cases=scenarios.map((row,i)=>{
    if(!row||!clean(row.name)||!row.initialState||!row.expectedState
      ||typeof row.initialState!=='object'||typeof row.expectedState!=='object')
      throw Error('VIBE59_EXPLICIT_EXPECTATION_REQUIRED:'+i);
    for(const value of Object.values({...row.initialState,...row.expectedState}))
      if(typeof value!=='boolean'&&!(typeof value==='number'&&Number.isFinite(value)))
        throw Error('VIBE59_TEST_INPUT_INVALID');
    return {name:clean(row.name).slice(0,80),initialState:row.initialState,
      expectedState:row.expectedState};
  });
  return Object.freeze({cases,sourceDigest:sha(compiled.source),
    coverage:cases.length?'provided-expectations':'no-expectations-yet',
    runnableAgainstRealGame:false,requiresExistingTestHarness:true,
    authority:'test-cases-only'});
}
export function planVibe59Repairs({failures=[],attempts=[],maxAttempts=3}={}){
  if(!Array.isArray(failures)||!Array.isArray(attempts))throw Error('VIBE59_REPAIR_INPUT');
  const limit=Math.max(1,Math.min(5,Math.floor(Number(maxAttempts)||3)));
  const observations=failures.slice(-16).map(x=>clean(typeof x==='string'?x:x?.message||x?.failure||x?.error||x?.reason)).filter(Boolean);
  // 보호 상태와 책임 경계가 깨졌다면 일반 문법·성능 개선보다 먼저 복원한다.
  // 같은 분류의 반복 로그는 전략 예산을 소모하지 않는다. 미분류는 증거 수집으로만 처리한다.
  const classOrder=['PROTECTED_STATE','RESPONSIBILITY','LUAU_REGISTER_LIMIT','SYNTAX',
    'TEST_OR_REGRESSION','RUNTIME','PERFORMANCE','UNKNOWN'];
  const classes=[...new Set(observations.map(classifyVibeRepairFailure))]
    .sort((a,b)=>(classOrder.indexOf(a)<0?classOrder.length:classOrder.indexOf(a))
      -(classOrder.indexOf(b)<0?classOrder.length:classOrder.indexOf(b)));
  const prior=new Set(attempts.map(x=>clean(x?.fingerprint)).filter(Boolean));
  const mapping={
    // [컴파일 자동 복구] 지역변수 레지스터 초과는 문법 오류와 구분한다.
    // 기존 게임 초기화/책임 함수의 활성 지역변수 범위만 줄이고 네이티브 재컴파일을 요구한다.
    LUAU_REGISTER_LIMIT:['reduce-active-locals-in-responsible-luau-source','recompile-exact-luau-source-without-balance-or-save-change'],
    SYNTAX:['fix-target-parser-error','regenerate-minimal-expression'],
    RUNTIME:['reproduce-observed-stack','trace-state-event-cause'],
    // [실패 분류 계약] 공용 분류기의 실제 반환값과 복구 전략을 일치시킨다.
    TEST_OR_REGRESSION:['isolate-failed-expectation','compare-before-after-state'],
    RESPONSIBILITY:['restore-authorized-file-scope','regenerate-scoped-patch'],
    PROTECTED_STATE:['restore-protected-state-before-regeneration','verify-save-progression-and-balance-invariants'],
    PERFORMANCE:['profile-observed-bottleneck','verify-behavior-preserving-optimization'],
    UNKNOWN:['collect-more-causal-evidence']
  };
  const strategies=classes.flatMap(c=>(mapping[c]||['collect-more-causal-evidence'])
    .map(strategy=>({failureClass:c,strategy,fingerprint:sha(c+'|'+strategy)}))
    .filter(x=>!prior.has(x.fingerprint)));
  const remaining=Math.max(0,limit-attempts.length);
  return Object.freeze({budget:limit,remaining,strategies:strategies.slice(0,remaining),
    failuresObserved:observations.length,automaticRetryPerformed:false});
}
export function recallVibe59VerifiedSolutions({samples=[],trajectories=[],failures=[],
  request='',project='',sourcePaths=[]}={}){
  const index=buildVibeVerifiedMemoryIndex({
    trainingSamples:samples.slice(0,64),trajectories:trajectories.slice(0,64),
    failures:failures.slice(0,64)});
  const result=retrieveVibeVerifiedPatterns({index,request,project,
    taskType:'coding',sourcePaths,topKSuccess:5,topKFailure:3});
  return Object.freeze({positiveCount:index.positive.length,
    verifiedIds:result.successes.map(x=>x.entry.id),
    avoidIds:result.failureWarnings.map(x=>x.entry.id),
    persistedByThisCall:false,authority:'existing-vibe3-verified-memory'});
}
export function evaluateVibe59Completion({requirements=[],evidence=[]}={}){
  if(!Array.isArray(requirements)||!Array.isArray(evidence))throw Error('VIBE59_COMPLETION_INPUTS');
  const covered=new Set(evidence.filter(x=>x?.syntaxPass===true&&x?.testsPass===true
    &&x?.runtimePass===true&&x?.exactRevision===true&&x?.sourcePass===true)
    .map(x=>clean(x.id)));
  const required=[...new Set(requirements.map(clean).filter(Boolean))];
  return Object.freeze({required:required.length,verified:required.filter(x=>covered.has(x)),
    missing:required.filter(x=>!covered.has(x)),
    complete:required.length>0&&required.every(x=>covered.has(x)),
    runtimeVerifiedByThisCall:false,authority:'evidence-only'});
}
export function planVibe59SafeRefactor({source='',target='web'}={}){
  if(target!=='web')return Object.freeze({available:false,edits:[]});
  const re=/if\s*\(\s*([A-Za-z_$][\w$]*(?:\.[A-Za-z_$][\w$]*)*)\s*\)\s*\{\s*([A-Za-z_$][\w$]*)\s*=\s*true\s*;\s*\}\s*else\s*\{\s*\2\s*=\s*false\s*;\s*\}/g;
  const matches=[...String(source).matchAll(re)];
  if(matches.length!==1||matches[0][1]===matches[0][2])
    return Object.freeze({available:false,edits:[]});
  return Object.freeze({available:true,
    edits:[{find:matches[0][0],replace:matches[0][2]+' = Boolean('+matches[0][1]+');'}],
    runtimeEquivalentVerified:false,requiresExistingValidation:true,authority:'refactor-candidate-only'});
}
// Strict, source-bound, model-free owner stat correction. Unclear goals return null.
export function createVibe59IntentStatCandidate({order={},sourceRoot='',responsibleFiles=[],target=''}={}){
 const task=order.selectedTask||{},goal=clean(task.goal||order.goal);
 if((task.ownerDirective!==true&&order.ownerApproved!==true)||!sourceRoot||
    !['web','roblox'].includes(target)||!Array.isArray(responsibleFiles)||
    goal.length>240||/[\r\n\x60{};]/.test(goal))return null;
 const en=/^(?:please\s+)?(?:clamp|limit)\s+(?:(?:the|stat|variable)\s+)*([A-Za-z_]\w{0,39})\s+(?:between|from)\s+(-?\d+(?:\.\d+)?)\s*(?:and|to|~)\s*(-?\d+(?:\.\d+)?)[.!]?$/i;
 const ko=/^변수\s+([A-Za-z_]\w{0,39})(?:을|를)?\s+(-?\d+(?:\.\d+)?)\s*(?:에서|부터|~)\s*(-?\d+(?:\.\d+)?)(?:까지)?\s*(?:로|사이로)?\s*제한(?:해|하라|해줘|해주세요)?[.]?$/;
 const m=en.exec(goal)||ko.exec(goal);if(!m)return null;
 const variable=m[1],min=Number(m[2]),max=Number(m[3]);
 if(!Number.isFinite(min)||!Number.isFinite(max)||min>=max||
    min< -1e6||max>1e6||/^(?:constructor|prototype|__proto__)$/.test(variable))return null;
 let root;try{root=fs.realpathSync(sourceRoot)}catch{return null}
 const gameId=clean(task.gameId||order.gameId);if(gameId&&path.basename(root)!==gameId)return null;
 const found=[];let assignments=0;
 for(const rel of new Set(responsibleFiles)){
  if(typeof rel!=='string'||path.isAbsolute(rel)||rel.includes('\\')||
     rel.split('/').some(x=>!x||x==='.'||x==='..')||
     !(target==='web'?/\.(?:js|mjs|cjs|html?)$/i:/\.lua[u]?$/i).test(rel))continue;
  const file=path.resolve(root,rel);if(!file.startsWith(root+path.sep))continue;
  let stat,real;try{stat=fs.lstatSync(file);real=fs.realpathSync(file)}catch{continue}
  if(!stat.isFile()||stat.isSymbolicLink()||stat.size>260000||!real.startsWith(root+path.sep))continue;
  const source=fs.readFileSync(file,'utf8');
  let script=source;
  if(/\.html?$/i.test(rel)){
   if(/<!--|<(?:template|textarea|noscript|plaintext|xmp)\b/i.test(source))continue;
   const blocks=[...source.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script\s*>/gi)];
   if(blocks.length!==1||blocks[0][1].trim())continue;
   // 속성값 안의 가짜 script 태그를 실제 실행 코드로 해석하지 않는다.
   const prefix=source.slice(0,blocks[0].index);
   if(prefix.replace(/<(?:[^<>"']|"[^"]*"|'[^']*')*>/g,'').includes('<'))continue;
   script=blocks[0][2];
  }
  // 소스 분석: 문자열·주석은 위치를 보존해 가리고, 해석하지 않는 문법은 거부한다.
  let masked='',offset=0;
  const blank=text=>text.replace(/[^\r\n]/g,' ');
  while(offset<script.length){
   const rest=script.slice(offset),c=rest[0];let length=0;
   if(c==='`')return null; // JS templates and Luau interpolation require a full parser.
   if(c==='"'||c==="'"){
    let end=offset+1,closed=false;
    while(end<script.length){
     const value=script[end++];
     if(value==='\\'){end++;continue}
     if(value===c){closed=true;break}
    }
    if(!closed)return null;
    length=end-offset;
   }else if(target==='web'&&rest.startsWith('/*')){
    const end=script.indexOf('*/',offset+2);if(end<0)return null;
    length=end+2-offset;
   }else if(target==='web'&&rest.startsWith('//')){
    const end=script.indexOf('\n',offset);length=(end<0?script.length:end)-offset;
   }else if(target==='web'&&c==='/'){
    return null; // Regex literals and division are outside this bounded lexical subset.
   }else if(target==='roblox'){
    const comment=rest.startsWith('--'),start=comment?2:0;
    const long=/^\[(=*)\[/.exec(rest.slice(start));
    if(long){
     const closing=']'+long[1]+']',end=script.indexOf(closing,offset+start+long[0].length);
     if(end<0)return null;
     length=end+closing.length-offset;
    }else if(comment){
     const end=script.indexOf('\n',offset);length=(end<0?script.length:end)-offset;
    }
   }
   if(length){masked+=blank(script.slice(offset,offset+length));offset+=length}
   else{masked+=c;offset++}
  }
  // 권한 범위: 지원하지 않는 재대입도 집계해 임의의 한 곳을 선택하지 않는다.
  const writes=new RegExp('(?<![\\w$.])'+variable+'\\s*(?:=(?!=|>)|[+*/%^-]=|\\+\\+|--)','g');
  assignments+=[...masked.matchAll(writes)].length;
  if(new RegExp('(?:\\+\\+|--)\\s*'+variable+'\\b|\\b'+variable+'\\s*[,\\]}]').test(masked))return null;
  const builtin=target==='web'?'Math':'math';
  if(new RegExp('\\b'+builtin+'\\b(?!\\s*\\.)').test(masked)||
     new RegExp('\\b'+builtin+'\\s*\\.[\\w$]+\\s*=(?!=)').test(masked))return null;
  const rhs='(?:[A-Za-z_$][\\w$]*(?:\\.[A-Za-z_$][\\w$]*){0,2}|-?\\d+(?:\\.\\d+)?)';
  const prefix=target==='web'?'(?:(?:let|const|var)\\s+)?':'(?:local\\s+)?';
  const re=new RegExp('^([ \\t]*'+prefix+variable+'[ \\t]*=[ \\t]*)('+rhs+')([ \\t]*;?[ \\t]*)$','gm');
  for(const item of masked.matchAll(re)){
   if(script.slice(item.index,item.index+item[0].length)!==item[0])continue;
   if(target==='roblox'&&/\$/.test(item[2]))continue;
   if(source.split(item[0]).length!==2)continue;
   const expression=target==='roblox'?'math.clamp('+item[2]+', '+min+', '+max+')':
      'Math.min('+max+', Math.max('+min+', '+item[2]+'))';
   found.push({rel,source,find:item[0],replace:item[1]+expression+item[3]});
  }
 }
 if(found.length!==1||assignments!==1)return null;
 const {rel,source,find,replace}=found[0];
 const cases=[min-1,min,(min+max)/2,max,max+1].map((input,i)=>({
   name:'boundary-'+i,input,expected:Math.min(max,Math.max(min,input))}));
 return Object.freeze({summary:'source-bound owner stat clamp',expectedEffect:'Bound one original stat assignment',
   edits:[{path:rel,find,replace}],newFiles:[],replaceFiles:[],tests:[],
   vibe59CodeKind:target==='web'?'WEB_SOURCE_BOUND_STAT':'ROBLOX_SOURCE_BOUND_STAT',
   vibe59TestPlan:{pass:true,cases},vibe59StrategiesChecked:[{variant:'bounded-stat',pass:true}],
   ruleDigest:sha(JSON.stringify({sourceRevision:sha(source),rel,variable,min,max})),
   sourceSha256:sha(source),modelUsed:false,sourceWrite:false,runtimeVerified:false});
}
// [무모델 범용 함수 탐색] 기존 책임 함수의 정확한 문법 범위만 재작성한다.
// 모호한 이름, 중첩 함수, 저장/권한/네트워크 경계는 원본 전체 교체 후보에서 제외한다.
export function locateVibe59ExistingFunction({source='',functionName='',target=''}={}){
 if(!['web','roblox'].includes(target)||typeof source!=='string'||source.length>260000
   ||!/^[A-Za-z_][A-Za-z0-9_]{0,59}$/.test(functionName))
   throw Error('VIBE59_FUNCTION_REWRITE_SCOPE');
 const language=target==='roblox'?'luau':'javascript';
 const names=inspectSourceFunctions(source,{language,maxFunctions:4096})
   .filter(row=>row.name===functionName);
 const symbol=new RegExp('\\bfunction\\s+'+functionName+'\\s*\\(','g');
 const hits=[...executableText(source,language).matchAll(symbol)];
 if(names.length!==1||hits.length!==1)throw Error('VIBE59_FUNCTION_OWNER_AMBIGUOUS');
 const fn=names[0],original=source.slice(fn.start,fn.end);
 if(original.length<20||original.length>24000||source.split(original).length!==2)
   throw Error('VIBE59_FUNCTION_REWRITE_SCOPE');
 const header=target==='roblox'
   ?new RegExp('^(?:local\\s+)?function\\s+'+functionName+'\\s*\\(([^)]*)\\)')
   :new RegExp('^function\\s+'+functionName+'\\s*\\(([^)]*)\\)\\s*\\{');
 const match=header.exec(original);
 if(!match||/\b(?:save|persist|load|reward|purchase|delete|remove|spend|grant)\b/i.test(functionName)
   ||/\b(?:DataStoreService|GetDataStore|SetAsync|UpdateAsync|RemoveAsync|localStorage|sessionStorage|fetch|XMLHttpRequest|require|eval|FireServer|FireClient|FireAllClients|OnServerEvent|OnClientEvent|http|https)\b/i.test(executableText(original,language))
   ||/\b(?:new\s+Function|Function\s*\()/.test(executableText(original,language))
   ||inspectSourceFunctions(original,{language,maxFunctions:64}).some(row=>row.name!==functionName))
   throw Error('VIBE59_FUNCTION_REWRITE_PROTECTED');
 return Object.freeze({name:functionName,original,header:match[0],parameters:match[1].split(',').map(x=>x.trim()).filter(Boolean),
   pathStart:fn.start,pathEnd:fn.end,sourceSha256:sha(source),sourceWrite:false,runtimeVerified:false});
}

export function createVibe59CodeCandidate({order={},sourceRoot='',responsibleFiles=[],target='',documents=null,verifiedCodePatterns=[]}={}){
  const creativeRequest=order.selectedTask?.vibe59CreativeRequest??order.vibe59CreativeRequest;
  const creativePlan=creativeRequest&&target==='roblox'?buildVibe59CreativityPlan({
    goal:creativeRequest.goal||order.goal||'',approvedOperations:creativeRequest.approvedOperations,
    existingMechanics:creativeRequest.existingMechanics,verifiedPatterns:creativeRequest.verifiedPatterns,
    feedback:creativeRequest.feedback,seed:creativeRequest.seed||order.gameId||'vibe59',
    maxIdeas:creativeRequest.maxIdeas??12,maxIterations:creativeRequest.maxIterations??2,
    ownerApproved:creativeRequest.ownerApproved===true}):null;
  const creativeChosen=creativePlan?.selectedApprovedSpec;
  const explicit=order.selectedTask?.vibe59CodeRequest??order.vibe59CodeRequest;
  const req=explicit??(creativeChosen?{...creativeRequest,robloxDomainAction:creativeChosen.spec,
    scenarios:creativeChosen.scenarios}:null);
  if(req==null)return createVibe59IntentStatCandidate({order,sourceRoot,responsibleFiles,target});
  const specialized=[req?.robloxDomainAction,req?.robloxSkill109,req?.robloxQualityAction,req?.robloxPathfindingAction,req?.robloxCraftingAction].filter(Boolean);
  if(!req||req.ownerApproved!==true||!req.path||(!req.find&&!req.algorithmSpec&&!req.rewriteExistingFunction)
    ||(specialized.length?(specialized.length!==1||Boolean(req.rule)||Boolean(req.machine)||target!=='roblox'):
       [Boolean(req.rule),Boolean(req.machine),Boolean(req.algorithmSpec)].filter(Boolean).length!==1))
    throw Error('VIBE59_OWNER_EXPLICIT_CODING_SPEC_REQUIRED');
  const relative=clean(req.path).replaceAll('\\','/');
  if(!relative||relative.startsWith('/')||relative.includes('//')
    ||relative.split('/').some(x=>!x||x==='.'||x==='..')
    ||!responsibleFiles.includes(relative))throw Error('VIBE59_UNAPPROVED_SOURCE');
  if(!(target==='web'?/\.(?:js|mjs|cjs)$/:target==='roblox'?/\.(?:lua|luau)$/:/^$/).test(relative))
    throw Error('VIBE59_SOURCE_TARGET_MISMATCH');
  const root=fs.realpathSync(path.resolve(sourceRoot)),full=path.resolve(root,relative);
  const real=fs.realpathSync(full);
  if(!real.startsWith(root+path.sep)||!fs.lstatSync(full).isFile()
    ||fs.lstatSync(full).isSymbolicLink())throw Error('VIBE59_SOURCE_SCOPE_ESCAPE');
  // [함수 자동 지정] 알고리즘 합성은 기존 함수 파서가 원본 본문을 찾는다.
  // 그 외 작업은 기존 앵커 필수 규칙을 유지한다.
  const content=documents instanceof Map&&documents.has(relative)
    ?documents.get(relative):fs.readFileSync(full,'utf8');
  let find=req.find;
  const autoFunctionRewrite=req.rewriteExistingFunction===true&&Boolean(req.rule||req.machine);
  const functionName=req.functionName||req.machine?.handlerName;
  const originalFunction=autoFunctionRewrite
    ?locateVibe59ExistingFunction({source:content,functionName,target}):null;
  if(originalFunction){
    if(find!=null&&find!==''&&find!==originalFunction.original)
      throw Error('VIBE59_FUNCTION_REWRITE_ANCHOR_MISMATCH');
    find=originalFunction.original;
  }
  if(Buffer.byteLength(content)>2*1024*1024)throw Error('VIBE59_ANCHOR_NOT_UNIQUE');
  if(req.sourceSha256!=null&&sha(content)!==req.sourceSha256)throw Error('VIBE59_STALE_SOURCE');
  if(req.algorithmSpec){
    if(find!=null&&typeof find!=='string')throw Error('VIBE59_ANCHOR_NOT_UNIQUE');
  }else if(typeof find!=='string'||!find||find.length>(autoFunctionRewrite?24000:1024)
    ||content.indexOf(find)<0||content.indexOf(find,content.indexOf(find)+find.length)>=0)
    throw Error('VIBE59_ANCHOR_NOT_UNIQUE');
  if(req.algorithmSpec){
    if(!['web','roblox'].includes(target))throw Error('VIBE59_ALGORITHM_TARGET_INVALID');
    // [자가학습] 기존 작업자에 전달된 정식 학습 상태만 읽고, 소스에는 기록하지 않는다.
    const learningPath=clean(process.env.VIBE2_VERIFIED_LEARNING_STATE_PATH);
    let memory=order.vibe59AlgorithmMemory||order.selectedTask?.vibe59AlgorithmMemory||{};
    let learningSource='EXPLICIT_ORDER_OR_EMPTY';
    if(learningPath){
      memory={};learningSource='CANONICAL_STATE_UNAVAILABLE';
      try{
        const stat=fs.lstatSync(learningPath);
        if(stat.isFile()&&!stat.isSymbolicLink()&&stat.size<=32*1024*1024){
          const state=JSON.parse(fs.readFileSync(learningPath,'utf8'));
          if(state&&typeof state==='object'&&!Array.isArray(state)&&state.algorithmEvolutionMemory){
            memory=state;learningSource='CANONICAL_STATE_READ_ONLY';
          }
        }
      }catch{/* 누락·손상 상태는 학습 없이 기존 검증 경로를 계속한다. */}
    }
    const domain=clean(req.algorithmSpec.domain).toUpperCase();
    const {concepts:inherited,blocked:blockedKnowledge}=retrieveVerifiedAlgorithmConcepts({stateInput:memory,
      platform:target,domain,gameId:clean(order.selectedTask?.gameId||order.gameId),includeEvidence:true,
      parameterCount:Array.isArray(req.algorithmSpec.parameters)?req.algorithmSpec.parameters.length:0,
      benchmarkKey:clean(req.algorithmSpec.benchmarkKey)});
    const meta=preferVerifiedAlgorithmStrategy({stateInput:memory,platform:target,domain,
      benchmarkKey:clean(req.algorithmSpec.benchmarkKey)});
    const explicitConcepts=req.algorithmSpec.verifiedConcepts??order.vibe59VerifiedAlgorithmConcepts;
    const selectedStrategy=req.algorithmSpec.strategy??(meta.strategy==='BOUNDED_AST_EVOLUTION_CEGIS'?'evolution':
      meta.strategy==='BOUNDED_ENUMERATIVE_CEGIS'?'enumerative':
      target==='web'&&meta.advisoryStrategy==='BOUNDED_AST_EVOLUTION_CEGIS'?'evolution':
      target==='web'&&meta.advisoryStrategy==='BOUNDED_ENUMERATIVE_CEGIS'?'enumerative':
      explicitConcepts==null&&inherited.length?'evolution':undefined);
    const generated=synthesizeVibe59NumericAlgorithmSource({spec:{...req.algorithmSpec,platform:target,
      verifiedConcepts:explicitConcepts??inherited,
      strategy:selectedStrategy,
      verifiedCounterexamples:req.algorithmSpec.verifiedCounterexamples??order.vibe59VerifiedAlgorithmFailures,
      codeLab:req.algorithmSpec.codeLab!==false,
      verifiedStrategyHistory:(Array.isArray(verifiedCodePatterns)?verifiedCodePatterns:[])
        .filter(row=>row?.verified===true&&row?.retrievalEligible!==false
          &&row?.rawCodeStored===false&&row?.independentQa==='PASS'
          &&row?.verifiedAlgorithmStrategy?.sourceRevision===row?.sourceRevision
          &&row?.verifiedAlgorithmStrategy?.modelUsed===false
          &&row?.engine===target)
        .slice(0,128).map(row=>row.verifiedAlgorithmStrategy),
      ownerApproved:req.ownerApproved===true},source:content,relative,target});
    // 원본 파서가 찾은 함수가 한 번만 존재하는지 최종 확인한다.
    if(find!=null&&find!==''&&find!==generated.oldText)throw Error('VIBE59_ALGORITHM_ANCHOR_MISMATCH');
    if(content.split(generated.oldText).length!==2)throw Error('VIBE59_ALGORITHM_FUNCTION_AMBIGUOUS');
    return Object.freeze({summary:'Vibe5.9 AST-evolved source-grounded whole numeric function rewrite',
      expectedEffect:'Verified examples and held-out cases locate and rewrite the unique existing pure function',
      edits:[{path:relative,find:generated.oldText,replace:generated.newText}],newFiles:[],replaceFiles:[],
      tests:[],vibe59CodeKind:target==='roblox'?'ROBLOX_SYNTHESIZED_NUMERIC_ALGORITHM':'WEB_SYNTHESIZED_NUMERIC_ALGORITHM',
      vibe59TestPlan:{pass:true,cases:[...req.algorithmSpec.examples,...req.algorithmSpec.holdouts,
        ...(Array.isArray(req.algorithmSpec.verifiedCounterexamples)?req.algorithmSpec.verifiedCounterexamples:[])
          .map(row=>({args:row.args,output:row.output}))],
        trainingCases:generated.search.trainingCases,heldOutCases:generated.search.heldOutCases},
      algorithmProof:generated.search,algorithmConceptCandidates:generated.conceptCandidates,
      codeLaboratory:generated.laboratory,sourceFunction:clean(req.algorithmSpec.functionName),
      vibe59AlgorithmLearning:{source:learningSource,domain,preferredStrategy:meta.strategy,
        requestedStrategy:selectedStrategy||null,
        retrievedKnowledgeIds:explicitConcepts==null?inherited.map(row=>row.evidenceId):[],
        blockedKnowledge,preferredStrategyEvidenceIds:meta.evidenceIds||[],
        strategySelectionReason:meta.selectionReason,advisoryStrategy:meta.advisoryStrategy,
        repeatedStrategyFailures:meta.repeatedFailures,
        freshQaRequired:true,runtimeVerified:false},
      sourceFunctionRewrite:true,sourceFunctionAutoLocated:!clean(find),
      sourceBeforeSha256:sha(content),
      ruleDigest:sha(JSON.stringify(req.algorithmSpec)),
      sourceWrite:false,modelUsed:false,runtimeVerified:false});
  }
  if(req.robloxCraftingAction){
    const generated=synthesizeVibe59CraftingTransaction({spec:req.robloxCraftingAction,
      source:content,sourcePath:relative,replaceAnchor:find});
    const proof=verifyVibe59CraftingScenarios({spec:req.robloxCraftingAction,
      scenarios:req.scenarios});
    if(!proof.pass)throw Error('VIBE59_CRAFTING_SCENARIO_COUNTEREXAMPLE:'+
      proof.cases.filter(x=>!x.pass).map(x=>x.name).join(','));
    return Object.freeze({summary:'Vibe5.9 server-approved transactional crafting',
      expectedEffect:'Batch crafting from existing recipe whitelist with replay and capacity guards',
      edits:[{path:relative,find,replace:generated.source}],newFiles:[],replaceFiles:[],
      tests:[],vibe59CodeKind:'ROBLOX_CRAFTING_TRANSACTION',
      vibe59GameplayMechanic:generated.operation,vibe59GameplaySafety:generated.safety,
      vibe59TestPlan:proof,ruleDigest:sha(JSON.stringify(req.robloxCraftingAction)),
      sourceWrite:false,modelUsed:false,runtimeVerified:false});
  }
  if(req.robloxPathfindingAction){
    const generated=synthesizeVibe59Pathfinding({spec:req.robloxPathfindingAction,
      source:content,sourcePath:relative,replaceAnchor:find});
    const proof=verifyVibe59PathfindingScenarios({spec:req.robloxPathfindingAction,
      scenarios:req.scenarios});
    if(!proof.pass)throw Error('VIBE59_PATHFINDING_SCENARIO_COUNTEREXAMPLE:'+
      proof.cases.filter(x=>!x.pass).map(x=>x.name).join(','));
    return Object.freeze({summary:'Vibe5.9 obstacle-aware Roblox AI pathfinding',
      expectedEffect:'Compute one PathfindingService waypoint per bounded AI tick',
      edits:[{path:relative,find,replace:generated.source}],newFiles:[],replaceFiles:[],
      tests:[],vibe59CodeKind:'ROBLOX_PATHFINDING',
      vibe59GameplayMechanic:generated.operation,vibe59GameplaySafety:generated.safety,
      vibe59TestPlan:proof,ruleDigest:sha(JSON.stringify(req.robloxPathfindingAction)),
      sourceWrite:false,modelUsed:false,runtimeVerified:false});
  }
  if(req.robloxQualityAction){
    const compiled=synthesizeVibe59QualityGameplay({spec:req.robloxQualityAction,
      source:content,replaceAnchor:find,sourcePath:relative});
    const proof=verifyVibe59QualityScenarios({spec:req.robloxQualityAction,
      scenarios:req.scenarios});
    if(!proof.pass)throw Error('VIBE59_QUALITY_SCENARIO_COUNTEREXAMPLE:'+
      proof.cases.filter(x=>!x.pass).map(x=>x.name).join(','));
    if(compiled.source===find)throw Error('VIBE59_NOOP');
    return Object.freeze({summary:'Vibe5.9 advanced Roblox gameplay implementation',
      expectedEffect:'Source-grounded server gameplay mechanic with independent bounded scenarios',
      edits:[{path:relative,find,replace:compiled.source}],newFiles:[],replaceFiles:[],
      tests:[],vibe59CodeKind:'ROBLOX_ADVANCED_GAMEPLAY',
      vibe59GameplayMechanic:compiled.operation,vibe59GameplaySafety:compiled.safety,
      vibe59TestPlan:proof,ruleDigest:sha(JSON.stringify(req.robloxQualityAction)),
      sourceWrite:false,modelUsed:false,runtimeVerified:false});
  }
  if(req.robloxSkill109){
    const compiled=synthesizeVibe59LuauSkill({spec:req.robloxSkill109,
      source:content,replaceAnchor:find,sourcePath:relative});
    const verified=verifyVibe59LuauSkillScenarios({spec:req.robloxSkill109,
      scenarios:req.scenarios});
    if(!verified.pass)throw Error('VIBE59_SKILL_SCENARIO_COUNTEREXAMPLE:'+
      verified.cases.filter(x=>!x.pass).map(x=>x.name).join(','));
    if(compiled.source===find)throw Error('VIBE59_NOOP');
    return Object.freeze({summary:'Vibe5.9 source-grounded Luau coding skill',
      expectedEffect:'One of 109 bounded approved server state changes',
      edits:[{path:relative,find,replace:compiled.source}],newFiles:[],replaceFiles:[],
      tests:[],vibe59CodeKind:'ROBLOX_SKILL_109',vibe59Skill:compiled.operation,
      vibe59SkillSystem:compiled.system,vibe59SkillSafety:compiled.safety,
      vibe59TestPlan:verified,ruleDigest:sha(JSON.stringify(req.robloxSkill109)),
      sourceWrite:false,modelUsed:false,runtimeVerified:false});
  }
  if(req.robloxDomainAction){
    const compiled=synthesizeVibe59RobloxDomainAction({spec:req.robloxDomainAction,
      source:content,replaceAnchor:find,sourcePath:relative});
    const cases=verifyVibe59RobloxDomainScenarios({spec:req.robloxDomainAction,
      scenarios:req.scenarios});
    if(!cases.pass)throw Error('VIBE59_DOMAIN_TEST_COUNTEREXAMPLE:'+
      cases.cases.filter(x=>!x.pass).map(x=>x.name).join(','));
    if(find===compiled.source)throw Error('VIBE59_NOOP');
    return Object.freeze({summary:'Vibe5.9 Roblox offline direct domain coding',
      expectedEffect:'Source-grounded existing server function behavior',
      edits:[{path:relative,find,replace:compiled.source}],newFiles:[],replaceFiles:[],
      tests:[],vibe59CodeKind:'ROBLOX_DOMAIN_OPERATION',vibe59DomainPattern:compiled.operation,
      vibe59DomainSafety:compiled.safety,vibe59DomainOracle:cases,
      vibe59TestPlan:cases,ruleDigest:sha(JSON.stringify(req.robloxDomainAction)),
      ...(creativePlan?{vibe59Creativity:{capabilityCount:creativePlan.capabilityCount,
        chosenOperation:creativePlan.chosenOperation,steps:creativePlan.steps,
        modelUsed:false,runtimeVerified:false}}:{}),
      sourceWrite:false,modelUsed:false,runtimeVerified:false});
  }
  const codeKind=req.robloxServerAction?'ROBLOX_SERVER_ACTION':req.machine?'STATE_MACHINE':'STATE_RULE';
  if(req.robloxServerAction&&(target!=='roblox'||!req.machine||!Array.isArray(req.scenarios)||!req.scenarios.length))
    throw Error('VIBE59_ROBLOX_AUTHORITY_AND_SCENARIOS_REQUIRED');
  // [복합 함수] 기존 단순 대입 한 줄만 교체하고 다른 원본 상태 효과를 검증한다.
  let preservedRuleBody=null;
  let semanticScenarios=req.scenarios||[];
  if(autoFunctionRewrite&&req.rule&&req.preserveExistingBody===true){
    const raw=originalFunction.original.slice(originalFunction.header.length,target==='roblox'?-3:-1);
    const output=req.rule.then?.[0]?.output;
    const literal='(?:true|false|-?\\d+(?:\\.\\d+)?)';
    if(!/^[A-Za-z_]\w*$/.test(output||'')||![req.rule.then,req.rule.otherwise].every(items=>
      Array.isArray(items)&&items.length===1&&items[0].output===output&&['assign','clamp'].includes(items[0].action)))
      throw Error('VIBE59_FUNCTION_REWRITE_EXISTING_BEHAVIOR');
    if(!new RegExp('^'+output+'\\s*=\\s*'+literal+'\\s*;?$').test(raw.trim())){
      const code=executableText(raw,target==='roblox'?'luau':'javascript');
      const anchors=[...raw.matchAll(new RegExp('^([ \\t]+)'+output+'[ \\t]*=[ \\t]*'+literal+
        '[ \\t]*'+(target==='web'?';':'')+'[ \\t]*(?=\\r?$)','gm'))];
      if(anchors.length!==1||code.slice(anchors[0].index,anchors[0].index+anchors[0][0].length)!==anchors[0][0])
        throw Error('VIBE59_FUNCTION_REWRITE_EXISTING_BEHAVIOR');
      const anchor=anchors[0],start=anchor.index,end=start+anchor[0].length;
      const rest=raw.slice(0,start)+raw.slice(end);
      const statements=rest.split(/\r?\n/).map(line=>line.trim()).filter(Boolean);
      // 임의 호출 및 제어 흐름은 제한적 생성기의 검증 범위가 아니다.
      const pattern=new RegExp('^([A-Za-z_]\\w*)\\s*=\\s*('+literal+')\\s*'+(target==='web'?';':'')+'$');
      const pairs=statements.map(line=>pattern.exec(line));
      if(!pairs.length||pairs.some(pair=>!pair)||new RegExp('\\b'+output+'\\b').test(rest))
        throw Error('VIBE59_FUNCTION_REWRITE_EXISTING_BEHAVIOR');
      const names=pairs.map(pair=>pair[1]);
      const compiled=synthesizeVibe59StateLogic({rule:req.rule,target});
      if(names.some(name=>!validName(name))||new Set(names).size!==names.length||
        names.some(name=>new RegExp('\\b'+name+'\\b').test(compiled.source)))
        throw Error('VIBE59_FUNCTION_REWRITE_EXISTING_BEHAVIOR');
      const effects=Object.fromEntries(pairs.map(pair=>[pair[1],
        pair[2]==='true'?true:pair[2]==='false'?false:Number(pair[2])]));
      if(!Array.isArray(semanticScenarios)||semanticScenarios.length<2||
        !semanticScenarios.every(row=>row?.initialState&&row?.expectedState&&Object.keys(effects).every(name=>
          Object.hasOwn(row.initialState,name)&&Object.hasOwn(row.expectedState,name)&&row.expectedState[name]===effects[name])))
        throw Error('VIBE59_FUNCTION_REWRITE_PRESERVATION_SCENARIOS_REQUIRED');
      // 독립 대입은 새 규칙의 읽기/쓰기와 겹치지 않으므로 순서와 무관하다.
      semanticScenarios=semanticScenarios.map(row=>({...row,initialState:{...row.initialState,...effects}}));
      preservedRuleBody={raw,start,end,indent:anchor[1]};
    }
  }
  // Owner supplied expectations are interpreted independently of emitted code.
  const tests=verifyVibe59GameScenarios({rule:req.rule,machine:req.machine,
    scenarios:semanticScenarios});
  if(!tests.pass)throw Error('VIBE59_SCENARIO_COUNTEREXAMPLE:'+
    tests.counterexamples.map(x=>x.name).join(','));
  if(!req.machine&&req.codegenVariant)
    throw Error('VIBE59_STRATEGY_REQUIRES_STATE_MACHINE');
  const ownerScenarios=req.scenarios||[];
  if(autoFunctionRewrite&&(!Array.isArray(ownerScenarios)||ownerScenarios.length<2))
    throw Error('VIBE59_FUNCTION_REWRITE_INDEPENDENT_SCENARIOS_REQUIRED');
  if(autoFunctionRewrite&&req.machine&&(
    req.machine.handlerName!==originalFunction.name||originalFunction.parameters.join(',')!=='eventName'))
    throw Error('VIBE59_FUNCTION_REWRITE_HANDLER_SIGNATURE');
  // 상태 규칙은 기존 무인자 함수만 재작성한다. 인자가 있으면 원래 호출 계약이
  // 누락될 수 있으므로 추정하지 않고 거부한다. 상태머신은 eventName 하나만 허용.
  if(autoFunctionRewrite&&!req.machine&&originalFunction.parameters.length)
    throw Error('VIBE59_FUNCTION_REWRITE_PARAMETER_CONTRACT');
  const generatedProbes=generateVibe59AutonomousProbes({rule:req.rule,machine:req.machine,
    maxCases:Math.max(0,Math.min(10,20-ownerScenarios.length))});
  const probeCases=generatedProbes.cases;
  const variants=req.machine&&target==='web'&&!req.codegenVariant
    ?['chain','switch']:[clean(req.codegenVariant)||'chain'];
  // [후보 비교] 실제 교체될 최종 함수의 동작과 변경 여부를 각 후보에서 검사한다.
  const measured=variants.map((variant,index)=>{
    const compiled=req.robloxServerAction
      ?synthesizeVibe59RobloxServerAction({machine:req.machine,binding:req.robloxServerAction,
          source:content,replaceAnchor:find,sourcePath:relative})
      :req.machine?synthesizeVibe59StateMachine({machine:req.machine,target,variant})
      :synthesizeVibe59StateLogic({rule:req.rule,target});
    let rewritten=compiled.source;
    if(autoFunctionRewrite){
      if(req.robloxServerAction)throw Error('VIBE59_FUNCTION_REWRITE_SERVER_AUTHORITY');
      const originalRawBody=originalFunction.original.slice(originalFunction.header.length,
        target==='roblox'?-3:-1).trim();
      // [원본 함수 계약] 이벤트 핸들러가 반환하던 값의 형식은 보존한다.
      // 불리언이 아닌 기존 반환 계약은 재작성하지 않고 거부한다.
      if(req.machine){
        const originalBody=executableText(originalFunction.original,
          target==='roblox'?'luau':'javascript').slice(originalFunction.header.length);
        const returns=[...originalBody.matchAll(/\breturn\b\s*([^;\n}\r]*)/g)];
        if(!returns.length||returns.some(row=>!['true','false'].includes(row[1].trim())))
          throw Error('VIBE59_FUNCTION_REWRITE_RETURN_CONTRACT');
        // 기존 이벤트 분기·호출·상태 변경을 통째로 지우지 않는다.
        // 기존 생성기의 동일 상태머신임을 원본 전체 문자열로 증명할 때만
        // 다른 생성 전략으로 교체할 수 있다. 임의의 기존 호출은 허용하지 않는다.
        const isEmptyHandler=/^return\s+false\s*;?$/.test(originalRawBody);
        const previousVariants=target==='web'?['chain','switch']:['chain'];
        const knownEquivalent=previousVariants.some(previousVariant=>{
          const previous=synthesizeVibe59StateMachine({machine:req.machine,target,variant:previousVariant}).source;
          const headerEnd=previous.indexOf('\n');
          return headerEnd>=0&&originalFunction.original===originalFunction.header+previous.slice(headerEnd);
        });
        if(!isEmptyHandler&&!knownEquivalent)
          throw Error('VIBE59_FUNCTION_REWRITE_EXISTING_BEHAVIOR');
        // 생성기의 헤더 표기(공백/local)가 달라도 원본 선언을 정확히 보존한다.
        const generatedHeader=target==='roblox'
          ?/^(?:local\s+)?function\s+[A-Za-z_]\w*\s*\(\s*eventName\s*\)/
          :/^function\s+[A-Za-z_]\w*\s*\(\s*eventName\s*\)\s*\{/;
        const declared=generatedHeader.exec(rewritten)?.[0];
        if(!declared)throw Error('VIBE59_FUNCTION_REWRITE_GENERATED_HEADER');
        rewritten=originalFunction.header+rewritten.slice(declared.length);
      }else{
        // 일반 규칙은 기존 반환 규약을 암묵적으로 지울 수 없다.
        if(/\breturn\b/.test(executableText(originalFunction.original,
          target==='roblox'?'luau':'javascript').slice(originalFunction.header.length)))
          throw Error('VIBE59_FUNCTION_REWRITE_RETURN_CONTRACT');
        // 기존 단순 상태 대입과 양쪽 분기의 대입 대상이 정확히 같을 때만 교체한다.
        // 복합 함수는 기존 책임 코드의 별도 정확한 편집 범위가 필요하다.
        const assignment=/^([A-Za-z_][\w]*)\s*=\s*(?:true|false|-?\d+(?:\.\d+)?)\s*;?$/.exec(originalRawBody);
        const branches=[req.rule.then,req.rule.otherwise];
        if(preservedRuleBody){
          const {raw,start,end,indent}=preservedRuleBody;
          const body=compiled.source.split('\n').map(line=>indent+line).join('\n');
          rewritten=originalFunction.header+raw.slice(0,start)+body+raw.slice(end)+(target==='roblox'?'end':'}');
        }else{
          if(!assignment||!branches.every(items=>Array.isArray(items)&&items.length===1
            &&items[0].output===assignment[1]&&['assign','clamp'].includes(items[0].action)))
            throw Error('VIBE59_FUNCTION_REWRITE_EXISTING_BEHAVIOR');
          const body=compiled.source.split('\n').map(line=>'  '+line).join('\n');
          rewritten=originalFunction.header+'\n'+body+'\n'+(target==='roblox'?'end':'}');
        }
      }
      if(!rewritten.startsWith(originalFunction.header)||rewritten.length>24000)
        throw Error('VIBE59_FUNCTION_REWRITE_SIGNATURE_DRIFT');
    }
    const replaySource=autoFunctionRewrite&&!req.machine?rewritten+'\n'+originalFunction.name+'();':rewritten;
    const replay=target==='web'?verifyVibe59GeneratedJavaScript({
      source:replaySource,rule:req.rule,machine:req.machine,scenarios:[...ownerScenarios,...probeCases]
    }):null;
    const changed=rewritten!==find;
    const rejection=!changed?'NO_SOURCE_DELTA':target==='web'&&replay?.pass!==true?'REPLAY_REJECTED':null;
    return {variant,index,compiled,rewritten,replay,changed,rejection,
      sourceBytes:Buffer.byteLength(rewritten),
      branchCount:(rewritten.match(/\b(?:if|switch|case|elseif)\b/g)||[]).length};
  });
  // 같은 검증을 통과하고 실제 변경이 있는 후보만 기존 정적 비용 기준으로 비교한다.
  // Roblox는 여기서 실제 실행을 하지 않으므로 기존 후속 컴파일/런타임 검증을 그대로 요구한다.
  const selected=measured.filter(row=>!row.rejection)
    .sort((a,b)=>a.branchCount-b.branchCount||a.sourceBytes-b.sourceBytes||a.index-b.index)[0];
  if(!selected){
    if(measured.every(row=>!row.changed))throw Error('VIBE59_NOOP');
    throw Error('VIBE59_ALL_GENERATED_STRATEGIES_REJECTED:'+
      measured.map(row=>row.variant+':'+row.rejection+':'+
        (row.replay?.reason||row.replay?.counterexamples?.map(x=>x.name).join(',')||'')).join('|'));
  }
  const rewritten=selected.rewritten,codeReplay=selected.replay;
  return Object.freeze({summary:'Vibe5.9 composed offline code',
    expectedEffect:'Source-grounded, explicitly approved state transition',
    edits:[{path:relative,find,replace:rewritten}],newFiles:[],replaceFiles:[],
    ...(originalFunction?{sourceFunctionRewrite:true,sourceFunction:originalFunction.name,
      sourceBeforeSha256:originalFunction.sourceSha256,
      sourceFunctionAutoLocated:!clean(req.find),sourceFunctionOriginalBytes:Buffer.byteLength(find),
      sourceFunctionRewrittenBytes:Buffer.byteLength(rewritten)}:{}),
    tests:[],vibe59TestPlan:tests,vibe59CodeKind:codeKind,
    vibe59AutoTestPlan:generatedProbes,
    vibe59JsReplay:codeReplay,vibe59Strategy:req.robloxServerAction?selected.compiled.strategy:selected.variant,
    ...(req.robloxServerAction?{vibe59RobloxSafety:selected.compiled.safety,
      vibe59RobloxInspection:inspectVibe59RobloxCoding({files:[{path:relative,source:content}],responsiblePaths:[relative]})}:{}),
    vibe59StrategiesChecked:measured.map(row=>({variant:row.variant,pass:row.replay?.pass??null,
      sourceChanged:row.changed,rejection:row.rejection,verifiedCaseCount:row.replay?.cases?.length??0,
      staticBranchCount:row.branchCount,sourceBytes:row.sourceBytes,selected:row.variant===selected.variant,
      runtimeVerified:false})),
    ruleDigest:sha(JSON.stringify(req.rule||req.machine)),
    sourceWrite:false,modelUsed:false,runtimeVerified:false});
}
// Structured complex designs: independent verified changes to multiple functions
// are compiled as one atomic candidate without any external model or main write.
// A dependency cycle, stale anchor, missing proof or overlapping edit fails closed.
// Structured complex designs use the existing exact-edit engine against a private
// in-memory source snapshot. Dependent steps may consume earlier generated code,
// but original files remain untouched until the canonical worker admits the batch.
// 승인된 실제 게임 소스의 원자적 변경: 후보 생성과 원본 쓰기는 별개 권한이다.
// 실제 원본을 먼저 읽어 후보를 검증하고, 같은 내용일 때만 기존 편집기로 기록한다.
export function applyVibe59ApprovedGameSourceChange({order={},sourceRoot='',responsibleFiles=[],target='',repositoryRoot=process.cwd(),approvedSourceWrite=false}={}){
  if(approvedSourceWrite!==true||order.ownerApproved!==true||order.selectedTask?.ownerDirective!==true)
    throw Error('VIBE59_REAL_GAME_SOURCE_WRITE_NOT_APPROVED');
  if(!['web','roblox'].includes(target))throw Error('VIBE59_REAL_GAME_TARGET_NOT_ALLOWED');
  const root=path.resolve(sourceRoot),repository=path.resolve(repositoryRoot);
  if(root===repository||!root.startsWith(repository+path.sep))
    throw Error('VIBE59_REAL_GAME_ROOT_OUTSIDE_REPOSITORY');
  const relativeRoot=path.relative(repository,root).replaceAll(path.sep,'/');
  if(!/^(web-games|roblox-games)\/[a-z0-9][a-z0-9-]*$/.test(relativeRoot)
    ||(target==='web'&&!relativeRoot.startsWith('web-games/'))
    ||(target==='roblox'&&!relativeRoot.startsWith('roblox-games/')))
    throw Error('VIBE59_REAL_GAME_ROOT_UNCLAIMED');
  const files=[...new Set(responsibleFiles)];
  if(!files.length||files.length>8||files.some(file=>typeof file!=='string'
    ||!file||path.isAbsolute(file)||file.split(/[\\/]/).includes('..')
    ||!fs.existsSync(path.join(root,file))||!fs.statSync(path.join(root,file)).isFile()))
    throw Error('VIBE59_REAL_GAME_FILES_UNCLAIMED');
  const originals=new Map(files.map(file=>[file,fs.readFileSync(path.join(root,file),'utf8')]));
  const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:files,target,repositoryRoot:repository});
  if(candidate?.modelUsed!==false||candidate?.sourceWrite!==false
    ||!Array.isArray(candidate.edits)||!candidate.edits.length
    ||candidate.newFiles?.length||candidate.replaceFiles?.length
    ||candidate.edits.some(edit=>!originals.has(edit.path)))
    throw Error('VIBE59_REAL_GAME_CANDIDATE_UNVERIFIED');
  const staged=new Map(originals);
  applyExactEdits(root,candidate.edits,{documents:staged});
  const changed=[...staged].filter(([file,content])=>content!==originals.get(file));
  if(!changed.length)throw Error('VIBE59_REAL_GAME_NO_EFFECT');
  for(const [file,original] of originals)
    if(fs.readFileSync(path.join(root,file),'utf8')!==original)
      throw Error('VIBE59_REAL_GAME_SOURCE_CHANGED_CONCURRENTLY');
  // 실제 소스 변경은 기존 편집기를 사용한다. 배포/운영 검증 권한은 별도이다.
  applyExactEdits(root,candidate.edits);
  for(const [file,content] of changed)
    if(fs.readFileSync(path.join(root,file),'utf8')!==content)
      throw Error('VIBE59_REAL_GAME_WRITE_VERIFICATION_FAILED');
  return Object.freeze({gameRoot:relativeRoot,changedFiles:changed.map(([file])=>file),
    sourceWrite:true,modelUsed:false,runtimeVerified:false,releaseVerified:false});
}

// [10능력 통합 증거] 새 실행기가 아닌 기존 Vibe5.9 후보의 함수·원인·성능·실패 증거.
// 정적 분석은 실제 게임 QA와 무관하며 학습 승격 또는 원본 쓰기를 승인하지 않는다.
export function evaluateVibe59OfflinePatchEvidence({candidate={},order={},sourceRoot='',responsibleFiles=[],target='',verifiedCodePatterns=[]}={}){
 // [종합 검증] 기존 복합 계획의 48개 원자 변경 예산을 유지한다.
 // 일반 후보의 24개 제한과 별도 시각 자산 경로는 변경하지 않는다.
 const complexOwner=candidate?.vibe59CodeKind==='COMPLEX_OWNER_INTENT';
 const complexLinked=['SOURCE_BOUND_MULTI_FILE_CHAIN','SOURCE_BOUND_COMPLEX_CHAIN'].includes(candidate?.vibe59CodeKind);
 const complex=complexOwner||complexLinked;
 if(!candidate||!Array.isArray(candidate.edits)||!candidate.edits.length||candidate.edits.length>(complex?48:24))
   throw Error('VIBE59_CANDIDATE_AUDIT_SCOPE');
 const expectedHashes=new Map();
 if(complexOwner){
  const atoms=candidate.complexPlan?.atoms;
  if(!Array.isArray(atoms)||!atoms.length||atoms.length>48)
   throw Error('VIBE59_CANDIDATE_AUDIT_SCOPE');
  for(const atom of atoms){
   const previous=expectedHashes.get(atom.file);
   if(typeof atom.file!=='string'||!/^[a-f0-9]{64}$/.test(atom.beforeSha256)||
      (previous&&previous!==atom.beforeSha256))
    throw Error('VIBE59_CANDIDATE_AUDIT_STALE_SOURCE');
   expectedHashes.set(atom.file,atom.beforeSha256);
  }
 }else if(complexLinked){
  for(const [file,digest] of Object.entries(candidate.sourceSha256ByPath||{})){
   if(!/^[a-f0-9]{64}$/.test(digest))throw Error('VIBE59_CANDIDATE_AUDIT_STALE_SOURCE');
   expectedHashes.set(file,digest);
  }
 }
 const root=fs.realpathSync(sourceRoot),allowed=new Set(responsibleFiles),files=new Map();
 const owners=new Set(),callEdges=new Set(),hotPaths=[],touches=[],originals=[];
 const ownerByFile=new Map();
 for(const edit of candidate.edits){
  if(!allowed.has(edit.path)||typeof edit.find!=='string'||!edit.find
    ||typeof edit.replace!=='string'||edit.find===edit.replace)
    throw Error('VIBE59_CANDIDATE_AUDIT_UNOWNED_EDIT');
  if(!files.has(edit.path)){
   const full=path.resolve(root,edit.path);
   if(!full.startsWith(root+path.sep)||fs.lstatSync(full).isSymbolicLink()
     ||!fs.statSync(full).isFile()||!fs.realpathSync(full).startsWith(root+path.sep))
     throw Error('VIBE59_CANDIDATE_AUDIT_SOURCE_ESCAPE');
   const source=fs.readFileSync(full,'utf8');
   if(Buffer.byteLength(source)>2*1024*1024)throw Error('VIBE59_CANDIDATE_AUDIT_SOURCE_LIMIT');
   const digest=sha(source);
   // 생성/복구 단계에서 확인한 원본이 검증 직전에 변경됐으면 후보를 재사용하지 않는다.
   if(complex&&expectedHashes.get(edit.path)!==digest)
    throw Error('VIBE59_CANDIDATE_AUDIT_STALE_SOURCE');
   const functions=inspectSourceFunctions(source,{language:target==='roblox'?'luau':'javascript',maxFunctions:4096});
   files.set(edit.path,{source,functions,hash:digest});
   originals.push({path:edit.path,sha256:digest});
  }
  const file=files.get(edit.path),start=file.source.indexOf(edit.find);
  const unique=start>=0&&file.source.indexOf(edit.find,start+edit.find.length)<0;
  if(!unique&&candidate.vibe59CodeKind!=='COMPOSED_OFFLINE_SOURCE')
    throw Error('VIBE59_CANDIDATE_AUDIT_STALE_ANCHOR');
  if(unique){
   const end=start+edit.find.length;
   const bound=file.functions.filter(fn=>start>=fn.start&&end<=fn.end)
     .sort((a,b)=>(a.end-a.start)-(b.end-b.start));
   if(bound.length){
    owners.add(edit.path+':'+bound[0].name);
    if(!ownerByFile.has(edit.path))ownerByFile.set(edit.path,new Set());
    ownerByFile.get(edit.path).add(bound[0].name);
    for(const found of file.functions){
     if(found!==bound[0]&&new RegExp('\\b'+found.name+'\\s*\\(').test(file.source.slice(start,end)))
       callEdges.add(bound[0].name+'->'+found.name);
    }
   }
  }
  if(/(?:RenderStepped|Heartbeat|while\s+true|requestAnimationFrame|setInterval)/.test(edit.replace)
     &&!/(?:RenderStepped|Heartbeat|while\s+true|requestAnimationFrame|setInterval)/.test(edit.find))
    hotPaths.push(edit.path);
  touches.push({path:edit.path,oldBytes:Buffer.byteLength(edit.find),newBytes:Buffer.byteLength(edit.replace),
    sourceBound:unique});
 }
 // 독립 원본 수정은 편집 나열 순서와 상관없이 같은 실패 지문이다.
 // 의존적 배치 수정은 적용 순서가 의미를 가지므로 기존 순서대로 해시한다.
 const legacyDigest=sha(JSON.stringify([originals,touches,candidate.edits.map(x=>[x.path,x.find,x.replace])]));
 const sortedOriginals=[...originals].sort((a,b)=>a.path.localeCompare(b.path));
 const patches=candidate.edits.map(x=>[x.path,x.find,x.replace]);
 if(candidate.vibe59CodeKind!=='COMPOSED_OFFLINE_SOURCE')
   patches.sort((a,b)=>JSON.stringify(a).localeCompare(JSON.stringify(b)));
 const digest=sha(JSON.stringify([sortedOriginals,patches]));
 const rejects=order.selectedTask?.vibe59RejectedCandidateFingerprints||order.vibe59RejectedCandidateFingerprints||[];
 if(Array.isArray(rejects)&&rejects.length<=128
   &&(rejects.includes(digest)||rejects.includes(legacyDigest)))
   throw Error('VIBE59_REPEATED_FAILED_CANDIDATE');
 const revision=clean(order.baseRevisionSha||order.baseCommit||order.sourceRevision);
 const gameId=clean(order.selectedTask?.gameId||order.gameId);
 const ids=(Array.isArray(verifiedCodePatterns)?verifiedCodePatterns:[])
  .filter(p=>p?.verified===true&&p?.retrievalEligible!==false&&!p?.quarantineReason
    &&p?.rawCodeStored===false&&p?.independentQa==='PASS'&&p?.engine===target
    &&clean(p?.sourceRevision)===revision&&revision&&gameId&&p?.gameId===gameId)
  .map(p=>clean(p.id)).filter(Boolean).slice(0,8);
 // [연계 회귀] 원본 책임 함수로부터 같은 파일의 호출·공유 상태 의존성을 추적한다.
 // 검사 후보이며 새 편집 권한이나 독립 실행 검증을 부여하지 않는다.
 const dependencyEvidence=[],regressionByPath=new Map();
 let dependencyTruncated=touches.some(row=>!row.sourceBound);
 for(const [relative,ownerNames] of [...ownerByFile].sort(([a],[b])=>a.localeCompare(b))){
  const file=files.get(relative);
  const graph=buildResponsibilityGraph({source:file.source,language:target==='roblox'?'luau':'javascript'});
  if(graph.nodeCount<file.functions.length)dependencyTruncated=true;
  const names=new Set(graph.nodes.map(node=>node.name));
  for(const name of [...ownerNames].sort()){
   if(dependencyEvidence.length>=24||!names.has(name)){dependencyTruncated=true;continue;}
   const trace=traceFailureResponsibility({responsibilityGraph:graph,responsibleFunction:name}).dependencyTrace;
   dependencyTruncated=dependencyTruncated||trace.truncated;
   dependencyEvidence.push({path:relative,owner:name,sourceSha256:file.hash,...trace});
   if(!regressionByPath.has(relative))regressionByPath.set(relative,new Set());
   const selected=regressionByPath.get(relative);
   for(const candidateName of [name,...trace.downstreamPaths.map(route=>route.at(-1)),
    ...trace.upstreamPaths.map(route=>route.at(-1)),
    ...trace.stateLinks.flatMap(row=>[...row.writers,...row.readers])]){
    if(selected.size>=64&&!selected.has(candidateName)){dependencyTruncated=true;continue;}
    selected.add(candidateName);
   }
  }
 }
 // 변경 후보를 기존 편집기로 메모리에서만 재현해 새로 생긴 의존성까지 검사 대상으로 합친다.
 const projectedDependencyEvidence=[];
 const projectedDocuments=new Map([...files].map(([relative,file])=>[relative,file.source]));
 applyExactEdits(root,candidate.edits,{documents:projectedDocuments});
 for(const [relative,ownerNames] of ownerByFile){
  const projected=projectedDocuments.get(relative);
  if(Buffer.byteLength(projected)>2*1024*1024){dependencyTruncated=true;continue;}
  const graph=buildResponsibilityGraph({source:projected,language:target==='roblox'?'luau':'javascript'});
  if(graph.nodeCount<inspectSourceFunctions(projected,{language:target==='roblox'?'luau':'javascript',maxFunctions:4096}).length)
   dependencyTruncated=true;
  const names=new Set(graph.nodes.map(node=>node.name));
  for(const name of ownerNames){
   if(projectedDependencyEvidence.length>=24||!names.has(name)){dependencyTruncated=true;continue;}
   const trace=traceFailureResponsibility({responsibilityGraph:graph,responsibleFunction:name}).dependencyTrace;
   dependencyTruncated=dependencyTruncated||trace.truncated;
   projectedDependencyEvidence.push({path:relative,owner:name,projectedSha256:sha(projected),...trace});
   if(!regressionByPath.has(relative))regressionByPath.set(relative,new Set());
   const selected=regressionByPath.get(relative);
   for(const candidateName of [name,...trace.downstreamPaths.map(route=>route.at(-1)),
    ...trace.upstreamPaths.map(route=>route.at(-1)),
    ...trace.stateLinks.flatMap(row=>[...row.writers,...row.readers])]){
    if(selected.size>=64&&!selected.has(candidateName)){dependencyTruncated=true;continue;}
    selected.add(candidateName);
   }
  }
 }
 if(dependencyEvidence.length<owners.size||!owners.size)dependencyTruncated=true;
 const dependentRegressionTargets=[...regressionByPath].map(([path,names])=>({
  path,functions:[...names].sort(),sourceSha256:files.get(path).hash}));
 const staticEstimate={functionCount:owners.size,sourceFunctionOwners:[...owners],
  dependencyEvidence,projectedDependencyEvidence,dependentRegressionTargets,dependencyTruncated,
  dependencyAuthority:'STATIC_REGRESSION_CANDIDATES_ONLY',
  writableScopeExpansionAllowed:false,
  existingCallEdges:[...callEdges],functionsAnalyzed:[...files.values()].reduce((n,f)=>n+f.functions.length,0),
  changedBytes:touches.reduce((n,e)=>n+e.newBytes,0),
  staticHotPathIntroductions:hotPaths,editCount:candidate.edits.length,
  sourceEvidence:originals,dependentEdits:touches.filter(e=>!e.sourceBound).length,
  verifiedPatternHints:ids,fingerprint:digest,
  counterexampleCount:candidate.vibe59TestPlan?.counterexamples?.length||0,
  generatedProbeCount:candidate.vibe59AutoTestPlan?.generatedCaseCount||0,
  status:'STATIC_ONLY_QA_RUNTIME_REQUIRED',modelUsed:false,runtimeVerified:false};
 return Object.freeze({...candidate,vibe59OfflineAudit:Object.freeze(staticEstimate)});
}

export function createVibe59CodeCandidates({order={},sourceRoot='',responsibleFiles=[],target='',verifiedCodePatterns=[],repositoryRoot=process.cwd()}={}){
  const audited=candidate=>candidate?.edits?.length
    ?evaluateVibe59OfflinePatchEvidence({candidate,order,sourceRoot,responsibleFiles,target,verifiedCodePatterns})
    :candidate;
  // Existing assets are first-class Vibe worker edit candidates, not presentation-only notes.
  const visualAssetCandidate=createVibe59ExistingGameVisualCandidate({order,sourceRoot,
    responsibleFiles,target,repositoryRoot});
  if(visualAssetCandidate)return visualAssetCandidate;
  // [실제 빌드업] 기존 Vibe 후보→동일 안전 편집기 경로에서 월드·시설·그래픽·입력·모션을 일괄 생성한다.
  const volumeCandidate=createVibe59OneShotVolumeCandidate({order,sourceRoot,responsibleFiles,target,repositoryRoot});
  if(volumeCandidate)return audited(volumeCandidate);
  const batch=order.selectedTask?.vibe59CodeRequests??order.vibe59CodeRequests;
  if(batch==null){
    // Source-grounded natural-language chaining augments, never bypasses, explicit V5.9 recipes.
    const explicit=order.selectedTask?.vibe59CodeRequest??order.vibe59CodeRequest;
    if(explicit==null){
      const linked=createVibe2ComplexCandidate({order,sourceRoot,responsibleFiles,target,
        baseCommit:order.baseCommit||order.sourceRevision||''});
      if(linked)return audited(linked);
      const complex=compileSourceBoundComplexRequest({order,sourceRoot,responsibleFiles,target,repositoryRoot});
      if(complex.status==='CANDIDATE')return audited(complex.candidate);
      if(complex.status==='BLOCKED'){
        const error=new Error('VIBE2_COMPLEX_CAPABILITY_GAP:'+complex.unresolved.map(row=>row.code).join('|'));
        error.vibe2GenerationFailureClass='COMPLEX_CAPABILITY_GAP';error.vibe2GenerationAttempts=0;
        throw error;
      }
    }
    return audited(createVibe59CodeCandidate({order,sourceRoot,responsibleFiles,target,verifiedCodePatterns}));
  }
  if(!Array.isArray(batch)||batch.length<2||batch.length>12)
    throw Error('VIBE59_COMPLEX_DESIGN_STEPS_REQUIRED');
  const indexed=batch.map((step,index)=>{
    if(!step||typeof step!=='object'||Array.isArray(step)||step.ownerApproved!==true)
      throw Error('VIBE59_COMPLEX_DESIGN_OWNER_APPROVAL_REQUIRED');
    const id=clean(step.id||'step-'+(index+1));
    if(!/^[A-Za-z][A-Za-z_0-9-]{0,63}$/.test(id))
      throw Error('VIBE59_COMPLEX_DESIGN_INVALID_STEP_ID');
    const deps=step.dependsOn||[];
    if(!Array.isArray(deps)||deps.length>12||deps.some(item=>typeof item!=='string'))
      throw Error('VIBE59_COMPLEX_DESIGN_DEPENDENCY_INVALID');
    return{id,step,deps};
  });
  const byId=new Map(indexed.map(row=>[row.id,row]));
  if(byId.size!==indexed.length)throw Error('VIBE59_COMPLEX_DESIGN_DUPLICATE_STEP');
  const sorted=[],visiting=new Set(),visited=new Set();
  function visit(id){
    if(visited.has(id))return;
    if(visiting.has(id))throw Error('VIBE59_COMPLEX_DESIGN_DEPENDENCY_CYCLE');
    const row=byId.get(id);
    if(!row)throw Error('VIBE59_COMPLEX_DESIGN_UNKNOWN_DEPENDENCY');
    visiting.add(id);
    for(const dependency of row.deps)visit(dependency);
    visiting.delete(id);visited.add(id);sorted.push(row);
  }
  for(const row of indexed)visit(row.id);
  const assembled=[],ranges=new Map(),originals=new Map(),documents=new Map();
  for(const row of sorted){
    // A prior replacement must not hide reuse of an already-consumed original anchor.
    const requestedPath=clean(row.step.path).replaceAll('\\','/');
    const originalText=originals.get(requestedPath);
    const requestedFind=row.step.find;
    if(originalText!==undefined&&typeof requestedFind==='string'&&requestedFind){
      const start=originalText.indexOf(requestedFind);
      if(start>=0&&(ranges.get(requestedPath)||[]).some(range=>
        start<range.end&&start+requestedFind.length>range.start))
        throw Error('VIBE59_COMPLEX_DESIGN_OVERLAPPING_EDITS:'+row.id);
    }
    const selectedTask={...(order.selectedTask||{}),vibe59CodeRequest:row.step};
    const single=createVibe59CodeCandidate({
      order:{...order,selectedTask,vibe59CodeRequest:row.step},
      sourceRoot,responsibleFiles,target,documents,verifiedCodePatterns
    });
    if(!single?.vibe59TestPlan?.pass||!Array.isArray(single.vibe59TestPlan.cases)
      ||single.vibe59TestPlan.cases.length<2||!Array.isArray(single.edits)||!single.edits.length
      ||single.newFiles?.length||single.replaceFiles?.length)
      throw Error('VIBE59_COMPLEX_DESIGN_UNVERIFIED_STEP:'+row.id);
    for(const edit of single.edits){
      let original=originals.get(edit.path);
      if(original===undefined){
        original=fs.readFileSync(path.resolve(sourceRoot,edit.path),'utf8');
        originals.set(edit.path,original);
      }
      const current=documents.get(edit.path)??original;
      if(current.split(edit.find).length!==2)
        throw Error('VIBE59_COMPLEX_DESIGN_ANCHOR_DRIFT:'+row.id);
      const start=original.indexOf(edit.find);
      if(start>=0){
        if(original.indexOf(edit.find,start+edit.find.length)>=0)
          throw Error('VIBE59_COMPLEX_DESIGN_ANCHOR_DRIFT:'+row.id);
        const end=start+edit.find.length;
        if((ranges.get(edit.path)||[]).some(pair=>start<pair.end&&end>pair.start))
          throw Error('VIBE59_COMPLEX_DESIGN_OVERLAPPING_EDITS:'+row.id);
        ranges.set(edit.path,[...(ranges.get(edit.path)||[]),{start,end}]);
      }else if(!assembled.some(previous=>row.deps.includes(previous.id)
        &&previous.candidate.edits.some(candidateEdit=>
          candidateEdit.path===edit.path&&candidateEdit.replace.includes(edit.find)))){
        throw Error('VIBE59_COMPLEX_DESIGN_ANCHOR_DRIFT:'+row.id);
      }
      if(!documents.has(edit.path))documents.set(edit.path,original);
    }
    // Canonical edit simulation is atomic and never mutates the repository source.
    applyExactEdits(sourceRoot,single.edits,{documents});
    assembled.push({id:row.id,dependsOn:[...row.deps],candidate:single});
  }
  const edits=assembled.flatMap(row=>row.candidate.edits),cases=assembled.flatMap(row=>
    row.candidate.vibe59TestPlan.cases.map(item=>({...item,name:row.id+':'+item.name})));
  // Replay from the untouched source with the same editor the source worker uses.
  const replay=new Map([...originals]);
  applyExactEdits(sourceRoot,edits,{documents:replay});
  for(const [relative,content] of documents)
    if(replay.get(relative)!==content)throw Error('VIBE59_COMPLEX_DESIGN_REPLAY_MISMATCH');
  return audited(Object.freeze({
    summary:'Vibe5.9 offline dependency-ordered complex design code synthesis',
    expectedEffect:'Atomically implement '+assembled.length+' owner-approved, source-grounded game-system steps',
    edits,newFiles:[],replaceFiles:[],tests:[],
    vibe59CodeKind:'COMPOSED_OFFLINE_SOURCE',vibe59TestPlan:{pass:true,cases},
    vibe59DesignSteps:assembled.map(row=>({id:row.id,dependsOn:row.dependsOn,
      operation:row.candidate.vibe59CodeKind,ruleDigest:row.candidate.ruleDigest})),
    ruleDigest:sha(JSON.stringify(assembled.map(row=>[row.id,row.dependsOn,row.candidate.ruleDigest]))),
    sourceWrite:false,modelUsed:false,runtimeVerified:false
  }));
}
export function buildVibe59AutonomyPlan({order={},target='web',codeFlow=null,sourceImpact=null}={}){
  const requirement=compileVibe59Requirements({order,target});
  const spec=order.vibe59Spec??order.selectedTask?.vibe59Spec??{};
  const assembly=composeVibe59Systems({systems:requirement.explicitSystems,
    bindings:Array.isArray(spec.bindings)?spec.bindings:[]});
  const repair=planVibe59Repairs({failures:order.workPackage?.sharedContext?.diagnosticEvidence||[]});
  const memory=recallVibe59VerifiedSolutions({samples:order.vibe59VerifiedSamples||[],
    failures:order.vibe59ObservedFailures||[],request:requirement.goal,
    project:order.gameId||'',sourcePaths:order.source?.responsibleFiles||[]});
  const completion=evaluateVibe59Completion({requirements:requirement.explicitSystems,
    evidence:order.vibe59VerifiedImplementationEvidence||[]});
  const creativeInput=order.selectedTask?.vibe59CreativeRequest??order.vibe59CreativeRequest??{};
  // Work orders may include long owner goals. Keep the full requirement for coding,
  // but bound this read-only creativity preview to its existing 800-char budget.
  const creativeGoal=clean(creativeInput.goal||requirement.goal);
  const boundedCreativeGoal=creativeGoal.length>800
    ?creativeGoal.slice(0,560)+' '+creativeGoal.slice(-239):creativeGoal;
  const creativity=target==='roblox'?buildVibe59CreativityPlan({
    goal:boundedCreativeGoal,approvedOperations:creativeInput.approvedOperations,
    existingMechanics:creativeInput.existingMechanics,verifiedPatterns:creativeInput.verifiedPatterns,
    feedback:creativeInput.feedback,seed:clean(order.gameId)||'vibe59',
    ownerApproved:false}):null;
  // [외부 무료 전문가] Vibe5.9 개발 계획은 기존 라우터의 실시간 배정 후보만 표시한다.
  // 실제 호출은 소스 작업자/부서 작업자의 기존 API 책임 함수가 수행한다.
  const sourceFiles=Array.isArray(order.source?.responsibleFiles)?order.source.responsibleFiles:
    Array.isArray(order.responsibilityFiles)?order.responsibilityFiles:[];
  const freeAiSpecialists=selectVibe59FreeExperts({
    department:'AUTO',taskText:clean(order.originalGoal||order.goal),
    responsibleFiles:sourceFiles,includeUnconfigured:true});
  return Object.freeze({version:'5.9',sourceWrite:false,runtimeVerified:false,
    requirement,assembly,repair,memory,completion,creativity,freeAiSpecialists,
    skillCatalog:{total:VIBE59_LUAU_CODING_SKILLS_109.length,
      systems:[...new Set(VIBE59_LUAU_CODING_SKILLS_109.map(x=>x.system))],
      codegen:'existing-owner-approved-server-state-only',runtimeVerified:false},
    advancedGameplay:{mechanics:[...VIBE59_QUALITY_GAMEPLAY_ACTIONS.map(x=>x.id),'ai-pathfinding-chase','crafting-verified-transaction'],
      count:VIBE59_QUALITY_GAMEPLAY_ACTIONS.length+2,verification:'offline-scenario-only',
      requiresExistingAuthorizedServerBindings:true,runtimeVerified:false},
    sourceFlowCount:codeFlow?.sources?.length||0,
    sourceImpactCount:sourceImpact?.impactedSources?.length||0,
    synthesisCandidateAvailable:Boolean(order.vibe59CodeRequest||order.selectedTask?.vibe59CodeRequest
      ||order.vibe59CodeRequests||order.selectedTask?.vibe59CodeRequests
      ||order.vibe59CreativeRequest||order.selectedTask?.vibe59CreativeRequest),
    testStrategy:'explicit-scenarios-needing-existing-harness',
    refactorStrategy:'bounded-candidates-needing-existing-validation',
    localModel:'Vibe4 loopback adapter available, inference unverified',
    authority:'read-only-development-plan'});
}


// Vibe5.9 extension: event-driven state machines and owner-scenario counterexamples.
// The interpreter checks only isolated state transitions, NOT game runtime.
function state59Name(v){
  if(typeof v!=='string'||!/^[A-Za-z][\w-]{0,47}$/.test(v))throw Error('VIBE59_STATE_NAME');
  return v;
}
function machine59Spec(machine){
  // Event handlers and state variables must map to a single directly tracked
  // binding. Dotted paths would otherwise diverge from the independent oracle.
  const plain=/^[A-Za-z_$][\w$]*$/;
  const reserved=new Set(['function','if','else','return','while','for','switch','case',
    'local','end','then','nil','true','false','eventName',
    'game','workspace','script','process','globalThis','window','document']);
  if(!machine||typeof machine!=='object'||Array.isArray(machine)
    ||!plain.test(machine.handlerName)||!plain.test(machine.stateVariable)
    ||!validName(machine.handlerName)||!validName(machine.stateVariable)
    ||reserved.has(machine.handlerName)||reserved.has(machine.stateVariable)
    ||machine.handlerName===machine.stateVariable)
    throw Error('VIBE59_MACHINE_IDENTIFIERS');
  const states=machine.states,events=machine.events,transitions=machine.transitions;
  if(!Array.isArray(states)||states.length<2||states.length>20
    ||!Array.isArray(events)||!events.length||events.length>24
    ||!Array.isArray(transitions)||!transitions.length||transitions.length>64)
    throw Error('VIBE59_MACHINE_BOUNDS');
  for(const group of [states,events]){
    group.forEach(state59Name);
    if(new Set(group).size!==group.length)throw Error('VIBE59_MACHINE_DUPLICATE');
  }
  const seen=new Set();
  for(const row of transitions){
    if(!row||!states.includes(row.from)||!states.includes(row.to)
      ||!events.includes(row.event))throw Error('VIBE59_MACHINE_UNKNOWN_TRANSITION');
    const key=row.from+'|'+row.event;
    if(seen.has(key))throw Error('VIBE59_MACHINE_AMBIGUOUS_TRANSITION');
    seen.add(key);
    if(row.when)expression(row.when,'web');
    if(row.when&&!['boolean','compare','and','or','not'].includes(row.when.kind))
      throw Error('VIBE59_MACHINE_GUARD_NOT_BOOLEAN');
    if(!Array.isArray(row.actions??[])||(row.actions||[]).length>8)
      throw Error('VIBE59_MACHINE_ACTION_LIMIT');
    for(const item of row.actions||[]){
      if(!item||item.output===machine.stateVariable||item.output==='eventName')
        throw Error('VIBE59_MACHINE_PROTECTED_STATE');
      action(item,'web');
    }
  }
  return machine;
}
export function synthesizeVibe59StateMachine({machine={},target='web',variant='chain'}={}){
  if(!['web','roblox'].includes(target)||!['chain','switch'].includes(variant)
    ||target==='roblox'&&variant==='switch')throw Error('VIBE59_MACHINE_TARGET_VARIANT');
  const m=machine59Spec(machine),lines=[];
  const assignment=row=>[m.stateVariable+' = '+JSON.stringify(row.to)+(target==='web'?';':''),
    ...(row.actions||[]).map(item=>action(item,target)),
    target==='web'?'return true;':'return true'];
  const predicate=(row,stateCheck=true)=>{
    const e=target==='web'?' === ':' == ',and=target==='web'?' && ':' and ';
    return (stateCheck?m.stateVariable+e+JSON.stringify(row.from)+and:'')
      +'eventName'+e+JSON.stringify(row.event)
      +(row.when?and+expression(row.when,target):'');
  };
  if(target==='roblox'){
    lines.push('local function '+m.handlerName+'(eventName)');
    for(const row of m.transitions){
      lines.push('  if '+predicate(row)+' then',
        ...assignment(row).map(x=>'    '+x),'  end');
    }
    lines.push('  return false','end');
  }else if(variant==='chain'){
    lines.push('function '+m.handlerName+'(eventName) {');
    for(const row of m.transitions){
      lines.push('  if ('+predicate(row)+') {',
        ...assignment(row).map(x=>'    '+x),'  }');
    }
    lines.push('  return false;','}');
  }else{
    lines.push('function '+m.handlerName+'(eventName) {','  switch ('+m.stateVariable+') {');
    for(const state of m.states){
      const rows=m.transitions.filter(x=>x.from===state);
      if(!rows.length)continue;
      lines.push('    case '+JSON.stringify(state)+':');
      for(const row of rows)lines.push('      if ('+predicate(row,false)+') {',
        ...assignment(row).map(x=>'        '+x),'      }');
      lines.push('      break;');
    }
    lines.push('  }','  return false;','}');
  }
  return Object.freeze({source:lines.join('\n'),target,variant,
    eventCount:m.transitions.length,runtimeVerified:false,sourceWrite:false,
    authority:'synthesized-event-handler-only'});
}
function eval59Expression(node,state,depth=0){
  if(!node||typeof node!=='object'||depth>8)throw Error('VIBE59_ORACLE_EXPRESSION');
  const recurse=n=>eval59Expression(n,state,depth+1);
  if(node.kind==='ref'){
    if(!validName(node.name))throw Error('VIBE59_ORACLE_REFERENCE');
    let value=state;
    for(const part of node.name.split('.')){
      if(!value||typeof value!=='object'||!Object.hasOwn(value,part))
        throw Error('VIBE59_ORACLE_MISSING_STATE:'+node.name);
      value=value[part];
    }
    return value;
  }
  if(node.kind==='number')return finite(node.value,'oracle');
  if(node.kind==='boolean')return Boolean(node.value);
  if(node.kind==='compare'){
    const x=recurse(node.left),y=recurse(node.right);
    if(node.op==='eq')return x===y;if(node.op==='ne')return x!==y;
    if(typeof x!=='number'||typeof y!=='number')throw Error('VIBE59_ORACLE_COMPARE_TYPES');
    if(node.op==='gt')return x>y;if(node.op==='gte')return x>=y;
    if(node.op==='lt')return x<y;if(node.op==='lte')return x<=y;
    throw Error('VIBE59_ORACLE_COMPARE_OP');
  }
  if(node.kind==='and'||node.kind==='or'){
    if(!Array.isArray(node.items)||node.items.length<2||node.items.length>6)
      throw Error('VIBE59_ORACLE_BOOLEAN_ARGS');
    return node.kind==='and'?node.items.every(x=>Boolean(recurse(x))):
      node.items.some(x=>Boolean(recurse(x)));
  }
  if(node.kind==='not')return !Boolean(recurse(node.value));
  throw Error('VIBE59_ORACLE_EXPRESSION_KIND');
}
function eval59Actions(items,state){
  for(const a of items){
    action(a,'web');
    const value=eval59Expression(a.value,state),old=state[a.output];
    let result=value;
    if(a.action!=='assign'&&a.action!=='clamp'){
      if(typeof old!=='number'||typeof value!=='number')throw Error('VIBE59_ORACLE_NUMERIC_STATE');
      result=a.action==='add'?old+value:a.action==='subtract'?old-value:old*value;
    }
    if(a.action==='clamp'){
      if(typeof value!=='number')throw Error('VIBE59_ORACLE_CLAMP_NUMBER');
      result=Math.min(a.maximum,Math.max(a.minimum,value));
    }
    if(typeof result==='number')finite(result,'oracle-result');
    state[a.output]=result;
  }
}
function oracle59State(initial){
  if(!initial||typeof initial!=='object'||Array.isArray(initial))throw Error('VIBE59_ORACLE_STATE');
  const state=Object.create(null);
  for(const [key,value] of Object.entries(initial)){
    if(!validName(key)||!(typeof value==='boolean'||typeof value==='string'&&value.length<=120
      ||typeof value==='number'&&Number.isFinite(value)))
      throw Error('VIBE59_ORACLE_STATE_VALUE');
    state[key]=value;
  }
  return state;
}
function oracle59Result(row,state,consumed){
  if(!row.expectedState||typeof row.expectedState!=='object'||Array.isArray(row.expectedState))
    throw Error('VIBE59_ORACLE_EXPLICIT_EXPECTATION');
  const diffs=Object.entries(row.expectedState).filter(([key,value])=>{
    if(!validName(key)||!['boolean','number','string'].includes(typeof value))
      throw Error('VIBE59_ORACLE_EXPECTED_VALUE');
    return !Object.hasOwn(state,key)||state[key]!==value;
  }).map(([key,value])=>({field:key,expected:value,actual:state[key]??null}));
  if(row.expectedConsumed!==undefined){
    if(!Array.isArray(row.expectedConsumed)||row.expectedConsumed.length!==consumed.length
      ||row.expectedConsumed.some(x=>typeof x!=='boolean'))
      throw Error('VIBE59_ORACLE_EXPECTED_EVENTS');
    if(row.expectedConsumed.some((x,i)=>x!==consumed[i]))
      diffs.push({field:'events',expected:row.expectedConsumed,actual:consumed});
  }
  return {name:clean(row.name)||'scenario',pass:diffs.length===0,
    differences:diffs,actualState:{...state},consumed};
}
export function verifyVibe59GameScenarios({rule=null,machine=null,scenarios=[]}={}){
  if(Boolean(rule)===Boolean(machine))throw Error('VIBE59_ORACLE_KIND_REQUIRED');
  if(!Array.isArray(scenarios)||scenarios.length>20)throw Error('VIBE59_ORACLE_CASE_LIMIT');
  const m=machine?machine59Spec(machine):null;
  if(rule)synthesizeVibe59StateLogic({rule,target:'web'});
  const cases=scenarios.map(row=>{
    if(!row||typeof row!=='object')throw Error('VIBE59_ORACLE_CASE');
    const state=oracle59State(row.initialState),consumed=[];
    if(m){
      if(!m.states.includes(state[m.stateVariable])||!Array.isArray(row.events)
        ||row.events.length>32||row.events.some(x=>typeof x!=='string'))
        throw Error('VIBE59_ORACLE_EVENT_CASE');
      for(const event of row.events){
        const t=m.transitions.find(t=>t.from===state[m.stateVariable]&&t.event===event
          &&(!t.when||Boolean(eval59Expression(t.when,state))));
        if(t){state[m.stateVariable]=t.to;eval59Actions(t.actions||[],state);consumed.push(true)}
        else consumed.push(false);
      }
    }else{
      const items=Boolean(eval59Expression(rule.when,state))?rule.then:(rule.otherwise||[]);
      eval59Actions(items,state);
    }
    return oracle59Result(row,state,consumed);
  });
  return Object.freeze({cases,counterexamples:cases.filter(x=>!x.pass),
    pass:cases.every(x=>x.pass),explicitCases:cases.length,
    sourceWrite:false,runtimeVerified:false,runnableAgainstRealGame:false,
    authority:'isolated-semantic-oracle-only'});
}

// Bounded JS syntax + replay checks for *generated* AST-backed code, not game runtime.
// Run only owner-supplied scenarios in an isolated context with no external APIs.
export function verifyVibe59GeneratedJavaScript({source='',rule=null,machine=null,scenarios=[]}={}){
  if(typeof source!=='string'||!source||source.length>131072
    ||Boolean(rule)===Boolean(machine)
    ||!Array.isArray(scenarios)||scenarios.length>20)
    throw Error('VIBE59_JS_REPLAY_INPUT');
  if(machine)machine59Spec(machine);
  else synthesizeVibe59StateLogic({rule,target:'web'});
  let script;
  try{script=new vm.Script(source,{filename:'vibe59-generated-source.js'});}
  catch(error){return Object.freeze({pass:false,cases:[],reason:'SYNTAX:'+clean(error.message).slice(0,160),
    syntaxPass:false,testsPass:false,runtimeVerified:false,sourceWrite:false,
    authority:'isolated-generated-js-only'});}
  const outcomes=[];
  for(const row of scenarios){
    if(!row||typeof row!=='object')throw Error('VIBE59_JS_REPLAY_SCENARIO');
    const input=oracle59State(row.initialState);
    // Code originates from a constrained AST, not arbitrary model-supplied source.
    const sandbox=vm.createContext(input,{codeGeneration:{strings:false,wasm:false}});
    const consumed=[];
    try{
      script.runInContext(sandbox,{timeout:250});
      if(machine){
        if(!Array.isArray(row.events)||row.events.length>32
          ||row.events.some(x=>typeof x!=='string'||x.length>100))
          throw Error('VIBE59_JS_REPLAY_EVENTS');
        for(const event of row.events){
          const invocation=new vm.Script(machine.handlerName+'('+JSON.stringify(event)+')');
          consumed.push(Boolean(invocation.runInContext(sandbox,{timeout:250})));
        }
      }
      const result=oracle59Result(row,sandbox,consumed);
      outcomes.push(result);
    }catch(error){
      outcomes.push({name:clean(row.name)||'scenario',pass:false,
        differences:[{field:'execution',reason:clean(error.message).slice(0,180)}]});
    }
  }
  const failed=outcomes.filter(row=>!row.pass);
  return Object.freeze({pass:failed.length===0,syntaxPass:true,testsPass:failed.length===0,
    cases:outcomes,counterexamples:failed,sourceWrite:false,runtimeVerified:false,
    authority:'isolated-generated-js-only'});
}


// Generate bounded boundary/transition probes automatically from explicit AST.
// Their expectations are structural, never substituted for owner acceptance.
export function generateVibe59AutonomousProbes({rule=null,machine=null,maxCases=10}={}){
  if(Boolean(rule)===Boolean(machine))throw Error('VIBE59_PROBES_REQUIRE_ONE_SCHEMA');
  const limit=Math.max(0,Math.min(12,Math.floor(Number(maxCases)||0))),probes=[];
  function refs(node,into){
    if(!node||typeof node!=='object'||Array.isArray(node))return;
    if(node.kind==='ref'&&validName(node.name)&&!node.name.includes('.'))into.add(node.name);
    for(const [key,value] of Object.entries(node)){
      if(key==='ref'||key==='name')continue;
      if(Array.isArray(value))value.forEach(x=>refs(x,into));
      else if(value&&typeof value==='object')refs(value,into);
    }
  }
  const referenceState=(guard,actions)=>{
    const used=new Set();
    refs(guard,used);
    for(const item of actions||[]){refs(item.value,used);if(validName(item.output))used.add(item.output)}
    return Object.fromEntries([...used].map(name=>[name,1]));
  };
  if(machine){
    const m=machine59Spec(machine);
    for(const [index,t] of m.transitions.entries()){
      if(probes.length>=limit)break;
      if(t.when)continue; // dynamic guards need owner-provided inputs
      const initialState={...referenceState(null,t.actions||[]),[m.stateVariable]:t.from};
      const result=oracle59State(initialState);
      result[m.stateVariable]=t.to;
      try{eval59Actions(t.actions||[],result)}catch{continue}
      probes.push({name:'automatic-transition-'+index,
        initialState,events:[t.event],expectedState:{...result},expectedConsumed:[true]});
    }
    if(probes.length<limit&&m.transitions.length){
      const first=m.transitions[0];
      const initialState={...referenceState(null,first.actions||[]),[m.stateVariable]:first.from};
      probes.push({name:'automatic-unknown-event',initialState,
        events:['__VIBE59_UNDECLARED_EVENT__'],expectedState:{...initialState},expectedConsumed:[false]});
    }
  }else{
    synthesizeVibe59StateLogic({rule,target:'web'});
    const condition=rule.when;
    if(condition.kind==='compare'){
      const ref=condition.left?.kind==='ref'&&condition.right?.kind==='number'
        ?condition.left.name:condition.right?.kind==='ref'&&condition.left?.kind==='number'
        ?condition.right.name:null;
      const threshold=condition.left?.kind==='number'?condition.left.value:condition.right?.value;
      if(ref&&validName(ref)&&!ref.includes('.')&&typeof threshold==='number'&&Number.isFinite(threshold)){
        const state=referenceState(rule.when,[...rule.then,...(rule.otherwise||[])]);
        for(const [index,v] of [threshold-1,threshold,threshold+1].entries()){
          if(probes.length>=limit||Math.abs(v)>1e9)break;
          const initialState={...state,[ref]:v},expected=oracle59State(initialState);
          try{
            const chosen=Boolean(eval59Expression(rule.when,expected))?rule.then:(rule.otherwise||[]);
            eval59Actions(chosen,expected);
          }catch{continue}
          probes.push({name:'automatic-boundary-'+index,
            initialState,expectedState:{...expected}});
        }
      }
    }
  }
  return Object.freeze({cases:probes,generatedCaseCount:probes.length,
    sourceWrite:false,runtimeVerified:false,ownerExpectationVerified:false,
    authority:'generated-structural-probes-only'});
}
