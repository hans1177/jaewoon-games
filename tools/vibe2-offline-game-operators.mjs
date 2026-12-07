// 파일명: tools/vibe2-offline-game-operators.mjs
// 임포트
import vm from 'node:vm';
import {expressionReferences} from './vibe2-complex-intent.mjs';
import {VIBE59_LUAU_CODING_SKILLS_109} from './vibe59-luau-skills109.mjs';

// 메인: 새 외형·저장 키·경제 값을 만들지 않는 기존 소스 연산 카탈로그.
export const OFFLINE_GAME_SYSTEMS=Object.freeze([
 'input','combat','ai','bestiary','building','inventory','crafting','world','ui','saving','quest','loop',
].map(system=>Object.freeze({system,operations:['guard-return','existing-call','clamp-assignment','conditional-assignment','adjust-existing-counter','counter-after-existing-call','unlock-after-existing-call','quest-reward-after-existing-call'],
 existingRobloxRecipes:VIBE59_LUAU_CODING_SKILLS_109.filter(s=>s.system===(system==='quest'?'quests':system)).map(s=>s.id),
 newStateOrAssetCreation:false,runtimeVerified:false})));
const forbidden=new Set(['constructor','prototype','__proto__','process','require','globalThis','eval','Function']);
export function renderIntentExpression(node,target='web',depth=0){
 if(!node||depth>12)throw Error('VIBE2_OPERATOR_AST_DEPTH');
 const emit=n=>renderIntentExpression(n,target,depth+1);
 if(node.kind==='ref'){
  if(!/^[A-Za-z_$][\w$]*(?:\.[A-Za-z_$][\w$]*)*$/.test(node.name)||node.name.split('.').some(x=>forbidden.has(x)))throw Error('VIBE2_OPERATOR_REFERENCE');
  return node.name;
 }
 if(node.kind==='number'){if(!Number.isFinite(node.value)||Math.abs(node.value)>1e6)throw Error('VIBE2_OPERATOR_NUMBER');return String(node.value)}
 if(node.kind==='boolean'){if(typeof node.value!=='boolean')throw Error('VIBE2_OPERATOR_BOOLEAN');return String(node.value)}
 if(node.kind==='not')return (target==='web'?'!':'not ')+'('+emit(node.value)+')';
 if(node.kind==='and'||node.kind==='or'){
  if(!Array.isArray(node.items)||node.items.length!==2)throw Error('VIBE2_OPERATOR_BOOLEAN');
  return '('+node.items.map(emit).join(node.kind==='and'?(target==='web'?' && ':' and '):(target==='web'?' || ':' or '))+')';
 }
 if(node.kind==='compare'){
  const map=target==='web'?{'==':'===','===':'===','!=':'!==','!==':'!==','>':'>','>=':'>=','<':'<','<=':'<='}:
   {'==':'==','===':'==','!=':'~=','!==':'~=','>':'>','>=':'>=','<':'<','<=':'<='};
  if(!map[node.op])throw Error('VIBE2_OPERATOR_COMPARISON');
  return '('+emit(node.left)+' '+map[node.op]+' '+emit(node.right)+')';
 }
 throw Error('VIBE2_OPERATOR_AST_KIND');
}
function valueOf(node,state){
 if(node.kind==='ref')return node.name.split('.').reduce((x,k)=>x?.[k],state);
 if(node.kind==='number'||node.kind==='boolean')return node.value;
 if(node.kind==='not')return !valueOf(node.value,state);
 if(node.kind==='and')return valueOf(node.items[0],state)&&valueOf(node.items[1],state);
 if(node.kind==='or')return valueOf(node.items[0],state)||valueOf(node.items[1],state);
 const a=valueOf(node.left,state),b=valueOf(node.right,state);
 return ({'==':()=>a===b,'===':()=>a===b,'!=':()=>a!==b,'!==':()=>a!==b,'>':()=>a>b,'>=':()=>a>=b,'<':()=>a<b,'<=':()=>a<=b}[node.op])();
}

// 검증: IR 해석과 별도로 생성한 JS 식을 격리 실행해 국소 의미만 비교한다.
export function verifyIntentCondition(condition){
 const refs=expressionReferences(condition);if(refs.length>6)throw Error('VIBE2_OPERATOR_REFERENCE_BUDGET');
 // [조건 검증] 각 참조의 실제 비교값을 따로 수집한다. 여섯 개 조건에서도
 // 참·거짓 조합이 숫자 경계(미만·같음·초과)를 밀어내지 못하도록 먼저 배정한다.
 const domains=new Map(refs.map(ref=>[ref,{numeric:false,boolean:false,thresholds:new Set()}]));
 const walk=(n,booleanContext=true)=>{
  if(n.kind==='ref'){if(booleanContext)domains.get(n.name).boolean=true;return}
  if(n.kind==='compare'){
   for(const [ref,other] of [[n.left,n.right],[n.right,n.left]]){
    if(ref.kind!=='ref'){walk(ref,false);continue}
    const domain=domains.get(ref.name);
    if(other.kind==='number'||['>','>=','<','<='].includes(n.op)){
     domain.numeric=true;if(other.kind==='number')domain.thresholds.add(other.value);
    }else if(other.kind==='boolean')domain.boolean=true;
    else{domain.numeric=true;domain.boolean=true}
   }
   return;
  }
  for(const child of [n.value,...(n.items||[])])if(child&&typeof child==='object')walk(child);
 };
 walk(condition);
 const values=refs.map(ref=>{
  const d=domains.get(ref);
  return [...new Set([...(d.boolean||!d.numeric?[false,true]:[]),
   ...(d.numeric?[-1,0,1,...[...d.thresholds].flatMap(n=>[n-1,n,n+1])]:[])])];
 });
 const rows=[],seen=new Set(),cases=[];
 const add=row=>{const key=JSON.stringify(row);if(rows.length<64&&!seen.has(key)){seen.add(key);rows.push(row)}};
 const width=Math.max(1,...values.map(v=>v.length));
 if(width>64)throw Error('VIBE2_OPERATOR_BOUNDARY_BUDGET');
 // 같은 순번의 경계값을 묶어 모든 참조의 경계를 최소 비용으로 검사한다.
 for(let i=0;i<width;i++)add(values.map(v=>v[i%v.length]));
 // 전체 최소·최대와 나머지 경계 조합을 기존 64개 예산 안에서 검사한다.
 const bounds=values.map(v=>v.every(x=>typeof x==='number')?[Math.min(...v),Math.max(...v)]:[v[0],v.at(-1)]);
 add(bounds.map(v=>v[0]));add(bounds.map(v=>v[1]));
 for(let i=0;i<2**refs.length;i++)add(bounds.map((v,j)=>v[(i>>j)&1]));
 const inputs=rows.map(row=>{
  const state=Object.create(null);
  refs.forEach((ref,j)=>{const keys=ref.split('.');let at=state;
   keys.slice(0,-1).forEach(k=>{at[k]??=Object.create(null);at=at[k]});
   at[keys.at(-1)]=row[j];
  });return state;
 });
 const code=new vm.Script('Boolean('+renderIntentExpression(condition)+')');
 for(const [i,state] of inputs.entries()){
  const expected=Boolean(valueOf(condition,state));
  const actual=code.runInNewContext(state,{timeout:50,contextCodeGeneration:{strings:false,wasm:false}});
  if(actual!==expected)throw Error('VIBE2_OPERATOR_ORACLE_MISMATCH');
  cases.push({name:'condition-'+i,input:JSON.parse(JSON.stringify(state)),expected});
 }
 return {pass:true,cases,authority:'LOCAL_INTENT_EXPRESSION_ORACLE',independentGameQa:false,actualGamePlaytest:false};
}

export function synthesizeGameChangeAtom({requirement,owner,file,target,guardStrategy='combined'}){
 const r=requirement,source=file.source,body=file.code.slice(owner.bodyStart,owner.bodyEnd);
 if(owner.ambiguous||owner.unsupported.length)throw Error('VIBE2_OPERATOR_UNSUPPORTED_OWNER');
 // Roblox 클라이언트 코드는 서버 원본의 RemoteEvent 송신까지 증명된 UI-only 연결일 때만 허용한다.
 if(target==='roblox'&&!/(?:^|\/)(?:server|ServerScriptService)\/|\.server\.lua[u]?$/i.test(file.path)&&
  !(r.operation==='existing-call'&&r.derivation==='EXISTING_REMOTE_SERVER_TO_CLIENT_UI'&&
    /(?:^|\/)client\/|\.client\.lua[u]?$/i.test(file.path)&&
    r.boundSymbols?.some(symbol=>/(?:^|\/)(?:server|ServerScriptService)\/|\.server\.lua[u]?$/i.test(symbol.path))))
  throw Error('VIBE2_OPERATOR_SERVER_ONLY');
 const prefix=source.slice(owner.start,owner.insertionOffset??owner.bodyStart),indent='  ';
 let edit,proof,effects=[];
 if(r.operation==='guard-return'){
  const condition=renderIntentExpression(r.condition,target);
  // [메인] 명시된 반환값만 합성해 호출자의 boolean/수치 계약을 보존한다.
  if(r.returnValue&&!['boolean','number'].includes(r.returnValue.kind))throw Error('VIBE2_OPERATOR_RETURN_LITERAL');
  const value=r.returnValue?' '+renderIntentExpression(r.returnValue,target):'';
  const emitGuard=test=>target==='web'?'if ('+test+') return'+value+';':'if '+test+' then return'+value+' end';
  const combined=emitGuard(condition);
  if(!['combined','split-or'].includes(guardStrategy))throw Error('VIBE2_OPERATOR_GUARD_STRATEGY');
  // [대안 합성] OR의 평가 순서와 단락 평가를 유지하는 연속 조기 반환만 허용한다.
  // AND 분리, 반환값 변경, 조건 순서 변경, 임의 함수 호출은 허용하지 않는다.
  if(guardStrategy==='split-or'&&(target!=='web'||r.condition.kind!=='or'||r.condition.items.length!==2))
   throw Error('VIBE2_OPERATOR_GUARD_STRATEGY');
  const statements=guardStrategy==='split-or'?r.condition.items.map(item=>emitGuard(renderIntentExpression(item,target))):[combined];
  if(body.includes(combined)||statements.some(statement=>body.includes(statement)))throw Error('VIBE2_OPERATOR_NO_SOURCE_DELTA');
  edit={path:file.path,find:prefix,replace:prefix+'\n'+indent+statements.join('\n'+indent)};
  proof=verifyIntentCondition(r.condition);
  if(target==='web'){
   // 생성된 구문 자체를 독립 조건 오라클의 같은 입력으로 실행한다. 게임 전체 실행 검증은 별도다.
   const script=new vm.Script('(function(){'+statements.join('\n')+'\nreturn "__VIBE2_GUARD_CONTINUE__";})()');
   for(const row of proof.cases){
    const expected=row.expected?r.returnValue?.value:'__VIBE2_GUARD_CONTINUE__';
    const actual=script.runInNewContext(JSON.parse(JSON.stringify(row.input)),{timeout:50,
     contextCodeGeneration:{strings:false,wasm:false}});
    if(!Object.is(actual,expected))throw Error('VIBE2_OPERATOR_GUARD_REPLAY_MISMATCH');
   }
   proof={...proof,generatedGuardReplay:true};
  }
  proof={...proof,cases:proof.cases.map(row=>({...row,returnsEarly:row.expected,
   ...(row.expected?{expectedReturn:r.returnValue?.value}:{})}))};
  effects=['CONTROL_FLOW_EARLY_RETURN'];
 }else if(r.operation==='existing-call'||r.operation==='counter-after-existing-call'||r.operation==='unlock-after-existing-call'||r.operation==='quest-reward-after-existing-call'){
  // 실제 소스 인덱스가 증명한 호출 위치와 단순 인자만 사용한다. 표현식이나 문자열 인자는 추측하지 않는다.
  const at=r.afterCallStart,anchorArgs=r.afterCallArguments;
  if(!Number.isSafeInteger(at)||at<owner.bodyStart||at>=owner.bodyEnd||!Array.isArray(anchorArgs))
   throw Error('VIBE2_OPERATOR_CALL_ANCHOR');
  const literal=value=>value.replace(/[.$]/g,part=>'\\'+part);
  const re=new RegExp('^'+literal(r.after)+'\\s*\\(\\s*'+anchorArgs.map(literal).join('\\s*,\\s*')+
   '\\s*\\)'+(target==='web'?'\\s*;':''));
  const match=re.exec(source.slice(at,owner.bodyEnd));
  if(!match)throw Error('VIBE2_OPERATOR_CALL_ANCHOR');
  // [메인] 기존 호출 뒤 같은 책임 범위의 여러 실제 함수를 하나의 원자적 수정안으로 연결한다.
  const find=source.slice(owner.start,at+match[0].length);
  if(r.operation==='quest-reward-after-existing-call'){
   // [빌드업] 기존 퀘스트 완료 상태를 원자적 보상 지급의 중복 방지 키로 사용한다.
   if(r.value?.kind!=='boolean'||r.value.value!==true
      ||!Number.isSafeInteger(r.amount)||r.amount<1||r.amount>1000)
    throw Error('VIBE2_OPERATOR_QUEST_REWARD_CONTRACT');
   const comparison=renderIntentExpression(r.condition,target),predicate=target==='web'
    ?'!('+r.output+') && ('+comparison+')':'not ('+r.output+') and ('+comparison+')';
   const statement=target==='web'
    ?indent+'if ('+predicate+') { '+r.rewardField+' += '+r.amount+'; '+r.output+' = true; }'
    :indent+'if '+predicate+' then '+r.rewardField+' += '+r.amount+'; '+r.output+' = true end';
   if(source.slice(at+match[0].length,owner.bodyEnd).trimStart().startsWith(statement.trim()))
    throw Error('VIBE2_OPERATOR_NO_SOURCE_DELTA');
   edit={path:file.path,find,replace:find+'\n'+statement};
   const checked=verifyIntentCondition(r.condition);
   proof={...checked,authority:'EXISTING_ACTION_QUEST_ONCE_REWARD_ORACLE',
    cases:checked.cases.map(row=>({...row,action:r.after,firstCompletionReward:row.expected?r.amount:0,
      repeatedCompletionReward:0})),independentGameQa:false,actualGamePlaytest:false};
   effects=['WRITE_EXISTING_FIELD:'+r.rewardField,'WRITE_EXISTING_FIELD:'+r.output];
  }else if(r.operation==='unlock-after-existing-call'){
   // [빌드업] 기존 행동 뒤에 숫자 문턱과 최초 해금 조건을 연결한다. 재호출은 멱등 처리한다.
   if(r.value?.kind!=='boolean'||r.value.value!==true)throw Error('VIBE2_OPERATOR_UNLOCK_VALUE');
   const comparison=renderIntentExpression(r.condition,target),predicate=target==='web'
    ?'!('+r.output+') && ('+comparison+')':'not ('+r.output+') and ('+comparison+')';
   const statement=target==='web'
    ?indent+'if ('+predicate+') { '+r.output+' = true; }'
    :indent+'if '+predicate+' then '+r.output+' = true end';
   if(source.slice(at+match[0].length,owner.bodyEnd).trimStart().startsWith(statement.trim()))
    throw Error('VIBE2_OPERATOR_NO_SOURCE_DELTA');
   edit={path:file.path,find,replace:find+'\n'+statement};
   const checked=verifyIntentCondition(r.condition);
   proof={...checked,authority:'EXISTING_ACTION_THRESHOLD_UNLOCK_ORACLE',
    cases:checked.cases.map(row=>({...row,action:r.after,unlockOnce:row.expected})),
    independentGameQa:false,actualGamePlaytest:false};
   effects=['WRITE_EXISTING_FIELD:'+r.output];
  }else if(r.operation==='counter-after-existing-call'){
   // [빌드업] 기존 행동 다음에 이미 정의된 정수 진행도 필드를 직접 갱신한다.
   if(!Number.isSafeInteger(r.amount)||!r.amount||Math.abs(r.amount)>1000)
    throw Error('VIBE2_OPERATOR_COUNTER_AMOUNT');
   const statement=indent+r.output+(r.amount<0?' -= ':' += ')+Math.abs(r.amount)+(target==='web'?';':'');
   if(source.slice(at+match[0].length,owner.bodyEnd).trimStart().startsWith(statement.trim()))
    throw Error('VIBE2_OPERATOR_NO_SOURCE_DELTA');
   edit={path:file.path,find,replace:find+'\n'+statement};
   proof={pass:true,cases:[-1,0,1,10,100].map(initial=>({event:'AFTER_EXISTING_CALL',
    existingCall:r.after,initial,expected:initial+r.amount})),
    authority:'SOURCE_BOUND_GAMEPLAY_PROGRESS_ORACLE',
    independentGameQa:false,actualGamePlaytest:false};
   effects=['WRITE_EXISTING_FIELD:'+r.output];
  }else{
  const orderedCalls=r.orderedCalls||[{callee:r.callee,forwardedArguments:r.forwardedArguments||[]}];
  if(!orderedCalls.length||orderedCalls.some(call=>!Array.isArray(call.forwardedArguments)))
   throw Error('VIBE2_OPERATOR_CALL_BINDING');
  const lines=orderedCalls.map(call=>indent+call.callee+'('+call.forwardedArguments.join(', ')+')'+(target==='web'?';':''));
  edit={path:file.path,find,replace:find+'\n'+lines.join('\n')};
  proof={pass:true,cases:[
   ...orderedCalls.map((call,i)=>({name:i?'ordered-existing-call-'+(i+1):'ordered-existing-call',
    after:i?orderedCalls[i-1].callee:r.after,callee:call.callee,forwardedArguments:call.forwardedArguments})),
   {name:'unchanged-owner',symbol:owner.id}
  ],authority:'SOURCE_CALL_ORDER_ONLY',independentGameQa:false,actualGamePlaytest:false};
  effects=orderedCalls.map(call=>'CALL_EXISTING_FUNCTION:'+call.callee);
  }
 }else if(r.operation==='clamp-assignment'){
  const escaped=r.output.replaceAll('.','\\.'),re=new RegExp('(?<![\\w$.])'+escaped+'[ \\t]*=[ \\t]*([A-Za-z_$][\\w$]*(?:\\.[A-Za-z_$][\\w$]*)*|-?\\d+(?:\\.\\d+)?)[ \\t]*'+(target==='web'?';':'(?=\\r?\\n|$)'),'g');
  const matches=[...body.matchAll(re)];if(matches.length!==1)throw Error('VIBE2_OPERATOR_ASSIGNMENT_ANCHOR');
  const match=matches[0],at=owner.bodyStart+match.index,find=source.slice(at,at+match[0].length);
  if(/\b(?:Math|math)\b(?!\s*\.)/.test(file.code))throw Error('VIBE2_OPERATOR_SHADOWED_BUILTIN');
  const rhs=target==='web'?'Math.min('+r.maximum+', Math.max('+r.minimum+', '+match[1]+'))':'math.clamp('+match[1]+', '+r.minimum+', '+r.maximum+')';
  edit={path:file.path,find,replace:r.output+' = '+rhs+(target==='web'?';':'')};
  proof={pass:true,cases:[r.minimum-1,r.minimum,(r.minimum+r.maximum)/2,r.maximum,r.maximum+1].map(input=>({input,expected:Math.min(r.maximum,Math.max(r.minimum,input))})),authority:'LOCAL_BOUNDARY_ORACLE',independentGameQa:false,actualGamePlaytest:false};effects=['WRITE_EXISTING_FIELD:'+r.output];
 }else if(r.operation==='adjust-existing-counter'){
  // [빌드업] 이미 존재하는 정수 누적식 하나를 직접 수정한다. 추가 쓰기나 별도 경로를 만들지 않는다.
  if(!Number.isSafeInteger(r.amount)||!r.amount||Math.abs(r.amount)>1000)
   throw Error('VIBE2_OPERATOR_COUNTER_AMOUNT');
  const escaped=r.output.replaceAll('.','\\.').replaceAll('$','\\$');
  const re=new RegExp('(?<![\\w$.])'+escaped+'[ \\t]*([+-])=[ \\t]*(\\d+)[ \\t]*'+
   (target==='web'?';':'(?=\\r?\\n|$)'),'g');
  const matches=[...body.matchAll(re)];
  if(matches.length!==1)throw Error('VIBE2_OPERATOR_COUNTER_ANCHOR');
  const match=matches[0],original=Number(match[2]);
  if(!Number.isSafeInteger(original)||original>1e6)throw Error('VIBE2_OPERATOR_COUNTER_ORIGINAL');
  const originalDelta=match[1]==='+'?original:-original;
  const delta=originalDelta+r.amount;
  if(!Number.isSafeInteger(delta)||Math.abs(delta)>1e6)
   throw Error('VIBE2_OPERATOR_COUNTER_RESULT');
  const at=owner.bodyStart+match.index,find=source.slice(at,at+match[0].length);
  const replacement=r.output+' '+(delta<0?'-=':'+=')+' '+Math.abs(delta)+(target==='web'?';':'');
  if(find===replacement)throw Error('VIBE2_OPERATOR_NO_SOURCE_DELTA');
  edit={path:file.path,find,replace:replacement};
  proof={pass:true,cases:[-10,-1,0,1,10].map(initial=>({initial,
   original:initial+originalDelta,expected:initial+originalDelta+r.amount})),
   authority:'EXISTING_INTEGER_COUNTER_ORACLE',independentGameQa:false,actualGamePlaytest:false};
  effects=['WRITE_EXISTING_FIELD:'+r.output];
 }else if(r.operation==='conditional-assignment'){
  const statement=r.output+' = '+renderIntentExpression(r.value,target)+(target==='web'?';':'');
  const condition=renderIntentExpression(r.condition,target);
  edit={path:file.path,find:prefix,replace:prefix+'\n'+indent+(target==='web'?'if ('+condition+') { '+statement+' }':'if '+condition+' then '+statement+' end')};
  proof=verifyIntentCondition(r.condition);effects=['WRITE_EXISTING_FIELD:'+r.output];
 }else throw Error('VIBE2_OPERATOR_CAPABILITY_GAP');
 if(source.split(edit.find).length!==2)throw Error('VIBE2_OPERATOR_NONUNIQUE_ANCHOR');
 return {id:r.id,operation:r.operation,file:file.path,beforeSha256:file.sourceSha256,
  ownerSymbol:owner.id,sourceSpan:{start:source.indexOf(edit.find),end:source.indexOf(edit.find)+edit.find.length},
  requirementIds:r.requirementIds||[r.id],ownerTexts:r.ownerTexts||[r.ownerText],derivation:r.derivation||'EXPLICIT_SOURCE_SYMBOL',
  ...(r.operation==='guard-return'?{guardStrategy}:{}),
  inputSymbols:r.boundSymbols,outputSymbols:r.output?[r.output,...(r.rewardField?[r.rewardField]:[])]:[],dependencies:r.dependsOn,
  effects,invariants:r.invariants,scenarioProofs:proof,sourcePatch:edit,
  authoritativeOwnerScope:r.ownerScope,typedAst:{condition:r.condition,returnValue:r.returnValue,output:r.output,value:r.value,amount:r.amount,rewardField:r.rewardField},runtimeVerified:false};
}
