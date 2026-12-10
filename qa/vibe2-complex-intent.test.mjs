// 파일명: qa/vibe2-complex-intent.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import vm from 'node:vm';
import {planVibe2ComplexWork} from '../tools/vibe2-complex-work-planner.mjs';
import {applyExactEdits} from '../tools/autonomous-safe-edit.mjs';
import {compileVibe2ComplexIntent,compileComplexOwnerIntent,parseIntentExpression} from '../tools/vibe2-complex-intent.mjs';
const compile=goal=>compileComplexOwnerIntent({order:{gameId:'line-defense',ownerApproved:true,goal},baseRevisionSha:'a'.repeat(40)});
test('Korean and English owner clauses produce stable bounded requirements without inventing facts',()=>{
 for(const text of [
  '함수 hit에서 a.dead 또는 t.dead이면 중단해',
  'In function hit return when a.dead or t.dead',
  '함수 team의 f 반복에서 f.dead이면 중단해',
  '함수 collect에서 give 호출 뒤 render를 호출해',
  '함수 update에서 state.hp를 0에서 100까지 제한해',
  '함수 update에서 state.ready이면 state.active를 true로 설정해',
 ]){
  const first=compile(text),second=compile(text);
  assert.equal(first.unresolved.length,0,text);assert.equal(first.requirements.length,1);
  assert.equal(first.requestId,second.requestId);assert.equal(first.requirements[0].ownerText,text);
  assert.equal(first.sourceWrite,false);assert.equal(first.runtimeVerified,false);
 }
 const batch=compile('함수 hit에서 a.dead이면 중단해; 함수 award에서 t.dead이면 중단해');
 assert.equal(batch.requirements.length,2);
});
test('no owner scope, unknown goals, duplicate clauses and executable expressions cannot become approved plans',()=>{
 const no=compileComplexOwnerIntent({order:{goal:'함수 hit에서 a.dead이면 중단해'}});
 assert.equal(no.ownerDirectiveReference.verifiedFromOwnerOrder,false);
 assert.ok(no.unresolved.some(r=>r.code==='NO_OWNER_SPEC'));
 for(const text of ['몬스터 추가하고 알아서 좋은 그래픽으로 바꿔','함수 hit에서 process.exit()이면 중단해',
  '함수 hit에서 a.constructor이면 중단해','함수 hit에서 a.dead이면 중단해; 함수 hit에서 a.dead이면 중단해'])assert.ok(compile(text).unresolved.length,text);
 assert.throws(()=>parseIntentExpression('a.dead; process.exit()'));
 assert.throws(()=>parseIntentExpression('a["dead"]'));
 assert.throws(()=>parseIntentExpression('0/0'));
});

test('ordered natural-language call connectors retain exact owner text and grounded function sequence',()=>{
 const base={target:'web',sourceRoot:'web-games/line-defense',responsibleFiles:['index.html'],
  order:{selectedTask:{gameId:'line-defense',ownerDirective:true,goal:''}}};
 for(const goal of [
  '함수 event 실행 후 commitState 호출하고 render 호출해',
  '함수 event 실행 후 commitState 호출한 다음 render 호출해',
  '함수 event 실행 후 commitState 호출 후 render 호출해',
  'When function event runs, call commitState, then render',
  'When function event runs, call commitState, render'
 ]){
  const parsed=compileVibe2ComplexIntent({...base,order:{selectedTask:{...base.order.selectedTask,goal}}});
  assert.equal(parsed.ownerDirectiveReference.originalText,goal.trim());
  assert.deepEqual(parsed.requirements.map(r=>r.effect),['commitState','render']);
  assert.equal(parsed.requirements[1].dependsOn[0],parsed.requirements[0].id);
  assert.equal(parsed.ownerDirectiveReference.verifiedFromOwnerOrder,true);
 }
 for(const goal of [
  '함수 event 실행 후 commitState 호출하고 process.exit 호출해',
  '함수 event 실행 후 commitState 호출하고 render를 추측해서 호출해',
  'When function event runs, call commitState, render, unknown, extra, fifth, sixth, seventh, eighth, ninth'
 ]){
  assert.equal(compileVibe2ComplexIntent({...base,order:{selectedTask:{...base.order.selectedTask,goal}}}),null);
 }
});


test('complex owner request binds up to eight real function calls and six independent clauses without guessing',()=>{
  const base={target:'web',sourceRoot:'web-games/line-defense',responsibleFiles:['game.js'],
    order:{selectedTask:{gameId:'line-defense',ownerDirective:true,goal:''}}};
  const names=['prepare','validate','animate','render','audioCue','showHud','logOutcome','settle'];
  const goal='When function start runs, call '+names.join(', ');
  const parsed=compileVibe2ComplexIntent({...base,order:{
    selectedTask:{...base.order.selectedTask,goal}}});
  assert.deepEqual(parsed.requirements.map(row=>row.effect),names);
  assert.equal(parsed.requirements.length,8);
  for(let i=1;i<8;i++)assert.deepEqual(parsed.requirements[i].dependsOn,[parsed.requirements[i-1].id]);
  const clauses=Array.from({length:6},(_,i)=>
    'When function trigger'+i+' runs, call action'+i+'A, action'+i+'B, action'+i+'C, action'+i+'D').join('; ');
  const multiple=compileVibe2ComplexIntent({...base,order:{selectedTask:{
    ...base.order.selectedTask,goal:clauses}}});
  assert.equal(multiple.requirements.length,24);
  assert.deepEqual([...new Set(multiple.requirements.map(row=>row.group))],[0,1,2,3,4,5]);
  const rejected='When function start runs, call '+[...names,'tooMany'].join(', ');
  assert.equal(compileVibe2ComplexIntent({...base,order:{selectedTask:{
    ...base.order.selectedTask,goal:rejected}}}),null);
  assert.equal(compileVibe2ComplexIntent({...base,order:{selectedTask:{
    ...base.order.selectedTask,goal:clauses+'; When function extra runs, call one, two'}}}),null);
});

test('Vibe5.9 merges repeated owner event instructions into one source-grounded atomic edit',t=>{
 const temp=fs.mkdtempSync(path.join(os.tmpdir(),'vibe59-owner-chains-'));
 t.after(()=>fs.rmSync(temp,{recursive:true,force:true}));
 const root=path.join(temp,'game');fs.mkdirSync(root);
 const source=[
  'let output=[];',
  'function commitState(){output.push("state");}',
  'function render(){output.push("ui");}',
  'function audioCue(){output.push("sound");}',
  'function updateHud(){output.push("hud");}',
  'function event(){output.push("event");}'
 ].join('\n')+'\n';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const clauses=[
  'When function event runs, call commitState then render',
  'When function event runs, call audioCue then updateHud'
 ];
 const goal=clauses.join('; ');
 const options={target:'web',sourceRoot:root,responsibleFiles:['game.js'],
  order:{selectedTask:{gameId:'game',ownerDirective:true,goal}}};
 const intent=compileVibe2ComplexIntent(options);
 assert.equal(intent.requirements.length,4);
 assert.deepEqual(intent.requirements.map(row=>row.group),[0,0,0,0]);
 assert.deepEqual(intent.requirements.map(row=>row.ownerText),[clauses[0],clauses[0],clauses[1],clauses[1]]);
 assert.deepEqual(intent.requirements.map(row=>row.effect),['commitState','render','audioCue','updateHud']);
 for(let i=1;i<4;i++)assert.deepEqual(intent.requirements[i].dependsOn,[intent.requirements[i-1].id]);
 const plan=planVibe2ComplexWork({...options,baseCommit:'a'.repeat(40)});
 assert.equal(plan.edits.length,1);
 assert.equal(plan.steps.length,4);
 const docs=new Map([['game.js',source]]);
 applyExactEdits(root,plan.edits,{documents:docs});
 assert.deepEqual(Array.from(vm.runInNewContext(docs.get('game.js')+'\nevent();output;')),
  ['event','state','ui','sound','hud']);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
 for(const invalid of [
  clauses[0]+'; When function event runs, call commitState then updateHud',
  clauses[0]+'; When function render runs, call audioCue then event'
 ]){
  assert.throws(()=>compileVibe2ComplexIntent({...options,
   order:{selectedTask:{...options.order.selectedTask,goal:invalid}}}),
   /VIBE2_COMPLEX_FUNCTIONS_INVALID/);
 }
});

test('owner can request the existing state -> UI -> save function chain in Korean and English',()=>{
 for(const goal of [
  '함수 collect에서 mutate 호출 뒤 render 호출하고 save를 호출해',
  'In function collect, after mutate call render then save'
 ]){
  const intent=compile(goal);
  assert.equal(intent.unresolved.length,0,goal);
  assert.equal(intent.requirements.length,1);
  assert.equal(intent.requirements[0].operation,'existing-call');
  assert.equal(intent.requirements[0].after,'mutate');
  assert.deepEqual(intent.requirements[0].callees,['render','save']);
  assert.equal(intent.sourceWrite,false);
 }
 for(const goal of [
  '함수 collect에서 mutate 호출 뒤 render 호출하고 알수없는 저장을 호출해',
  'In function collect, after mutate call a then b then c then d then e then f then g then h then i',
  '함수 collect에서 mutate 호출 뒤 render 호출하고 process.exit 호출해'
 ])assert.ok(compile(goal).unresolved.length,goal);
 const unapproved=compileComplexOwnerIntent({order:{goal:'함수 collect에서 mutate 호출 뒤 render 호출하고 save를 호출해'}});
 assert.ok(unapproved.unresolved.some(row=>row.code==='NO_OWNER_SPEC'));
});

test('natural language without function names binds only explicit state UI save and all-server combat semantics',()=>{
 for(const [goal,operation] of [
  ['상태 변경 후 화면 갱신하고 저장해','semantic-existing-chain'],
  ['상태가 바뀌면 화면을 갱신하고 저장해','semantic-existing-chain'],
  ['After changing state, refresh the UI and save','semantic-existing-chain'],
  ['서버의 모든 전투 함수에서 죽은 대상 공격 금지','semantic-multi-guard'],
  ['Prevent attacking dead targets in all server combat functions','semantic-multi-guard']
 ]){
  const result=compile(goal);
  assert.equal(result.unresolved.length,0,goal);
  assert.equal(result.requirements[0].operation,operation);
  assert.equal(result.requirements[0].functionName,undefined);
  assert.equal(result.sourceWrite,false);
 }
 for(const goal of ['내 게임을 알아서 모두 고쳐','서버 전투를 마음대로 개선해',
  '함수 이름을 추측해서 저장해'])assert.ok(compile(goal).unresolved.length,goal);
});


test('source-grounded existing Roblox RemoteEvent may connect health to original client UI without function names',()=>{
 for(const goal of [
  '로블록스 서버 체력 이벤트를 기존 클라이언트 화면에 연결해',
  '기존 서버 체력 변경을 클라이언트 화면에 반영해',
  'Connect existing Roblox server health event to client UI'
 ]){
  const parsed=compileComplexOwnerIntent({order:{gameId:'line-defense',ownerApproved:true,goal},target:'roblox',baseRevisionSha:'a'.repeat(40)});
  assert.equal(parsed.unresolved.length,0,goal);
  assert.equal(parsed.requirements[0].operation,'semantic-remote-ui');
  assert.equal(parsed.requirements[0].functionName,undefined);
  assert.equal(parsed.sourceWrite,false);
 }
});

test('owner source instruction survives large exact build-up context without dropping extra owner requirements',async()=>{
 const {directivePrompt}=await import('../tools/company-build-up-directive.mjs');
 const directive={gameIdentityAndNonNegotiables:{identity:'rpg'},gameplayImplementationDirectives:[],progressionContentWorldDirectives:[],uxInputDirectives:[],preserveConstraints:[],acceptanceEvidence:[],nextEscalationCandidates:[],directiveId:'directive-one',gameId:'rpg',platform:'WEB',primaryGoalReason:'context '.repeat(18000)};
 const prefix='함수 hit에서 a.dead이면 false를 반환해',context=directivePrompt(directive);
 assert.ok(context.length>100000);
 const goal=prefix+'\n\n'+context;
 const order={selectedTask:{gameId:'rpg',ownerDirective:true,goal,buildUpDirective:directive}};
 const parsed=compileComplexOwnerIntent({order,target:'web'});
 assert.equal(parsed.requirements.length,1);assert.equal(parsed.unresolved.length,0);
 assert.equal(parsed.ownerDirectiveReference.originalText,goal.trim());
 assert.equal(parsed.ownerDirectiveReference.interpretedText,prefix);
 for(const changed of [goal+'\n새 보스도 만들어',goal.replace('context context','altered context')]){
  const rejected=compileComplexOwnerIntent({order:{selectedTask:{...order.selectedTask,goal:changed}},target:'web'});
  assert.ok(rejected.unresolved.length,'unaligned context and extra requirements must not be discarded');
 }
 const wrong=compileComplexOwnerIntent({order:{selectedTask:{...order.selectedTask,buildUpDirective:{...directive,gameId:'other'}}},target:'web'});
 assert.ok(wrong.unresolved.length);
 const unapproved=compileComplexOwnerIntent({order:{selectedTask:{...order.selectedTask,ownerDirective:false}},target:'web'});
 assert.ok(unapproved.unresolved.some(row=>row.code==='NO_OWNER_SPEC'));
 const chain='When function event runs, call commitState, render';
 const legacy=compileVibe2ComplexIntent({order:{selectedTask:{...order.selectedTask,goal:chain+'\n\n'+context}},
  target:'web',sourceRoot:'web-games/rpg',responsibleFiles:['game.js']});
 assert.deepEqual(legacy.requirements.map(row=>row.effect),['commitState','render']);
 assert.equal(legacy.ownerDirectiveReference.originalText,(chain+'\n\n'+context).trim());
});

test('bounded complex after-call intent supports three to eight ordered effects in Korean and English',()=>{
 const names=['prepare','validate','animate','render','audioCue','showHud','logOutcome','settle'];
 for(const count of [3,8]){
  const chosen=names.slice(0,count);
  for(const goal of [
   'In function collect, after mutate call '+chosen.join(' then '),
   '함수 collect에서 mutate 호출 뒤 '+chosen.join(' 호출하고 ')+'를 호출해'
  ]){
   const intent=compile(goal);
   assert.equal(intent.unresolved.length,0,goal);
   assert.equal(intent.requirements.length,1);
   assert.deepEqual(intent.requirements[0].callees,chosen);
   assert.equal(intent.requirements[0].callee,chosen[0]);
   assert.equal(intent.runtimeVerified,false);
  }
 }
 assert.ok(compile('함수 collect에서 mutate 호출 뒤 '+[...names,'extra'].join(' 호출하고 ')+'를 호출해').unresolved.length);
 assert.ok(compile('In function collect, after mutate call prepare then process.exit then render').unresolved.length);
});
