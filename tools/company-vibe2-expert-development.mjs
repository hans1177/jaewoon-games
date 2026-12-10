// 파일명: tools/company-vibe2-expert-development.mjs
// 역할: 기존 게임의 실행 코드·함수·책임 관계를 분석한다. 정적 분석은 런타임 증거가 아니다.
const clean=v=>String(v??'').replace(/\s+/g,' ').trim();
const uniq=values=>[...new Set((values||[]).map(clean).filter(Boolean))];
const upper=v=>clean(v).toUpperCase();

const SYSTEM_RULES=Object.freeze([
  ['SAVE',/save|load|restore|storage|localstorage|sessionstorage|persist|serialize|checkpoint/i],
  ['PLACEMENT',/place|placement|tower|build|deploy|slot|grid/i],
  ['WORLD',/world|map|area|zone|region|route|path|collision|raycast|nav/i],
  ['INTERACTION',/interact|npc|dialog|door|chest|switch|pickup|target/i],
  ['COMBAT',/combat|attack|damage|weapon|skill|enemy|boss|cooldown|hit/i],
  ['AI',/enemy|agent|intent|ai|pathfind|targeting/i],
  ['ECONOMY',/econom|currency|gold|coin|resource|price|cost|shop|buy|sell|craft|reward/i],
  ['PROGRESSION',/progress|objective|quest|unlock|level|xp|reward|stage/i],
  ['INPUT',/input|pointer|touch|click|keydown|keyup|control/i],
  ['GOAL_STATE',/victory|defeat|win|lose|gameover|goal|retry|runstate/i],
  ['PRESENTATION',/render|draw|paint|ui|hud|textcontent|innerhtml|style|classlist/i],
  ['CORE_STATE',/state|phase|clock|seed|reset|init|start|update/i],
]);

function systemsFor(text=''){
  const source=String(text||'');
  return SYSTEM_RULES.filter(([,re])=>re.test(source)).map(([name])=>name);
}
function scriptsFromHtml(source=''){
  const raw=String(source||''),matches=[...raw.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script\s*>/gi)];
  if(!matches.length)return raw;
  const chars=raw.split('').map(ch=>ch==='\n'?'\n':' ');
  for(const match of matches){const start=match.index+match[0].indexOf('>')+1;for(let i=0;i<match[1].length;i++)chars[start+i]=match[1][i];}
  return chars.join('');
}
export const CODING_ANALYSIS_VERSION=2;
function sourceLanguage(source='',language=''){
  if(/^(?:roblox|lua|luau)$/i.test(language))return'luau';
  if(/^(?:unity|csharp|cs)$/i.test(language))return'csharp';
  if(language)return'javascript';
  if(/\b(?:local\s+function|game:GetService|function\s+[\w.]+:[\w]+\s*\()/.test(source))return'luau';
  if(/\b(?:using\s+UnityEngine|MonoBehaviour|public\s+class)\b/.test(source))return'csharp';
  return'javascript';
}
// Preserve offsets while excluding comments and literals from static call/state evidence.
export function executableText(source='',language='javascript'){
  const raw=String(source),chars=raw.split('');
  const hide=(start,end)=>{for(let i=start;i<end;i++)if(chars[i]!=='\n'&&chars[i]!=='\r')chars[i]=' ';};
  for(let i=0;i<raw.length;){
    const start=i;
    if(language==='luau'&&(raw.startsWith('--',i)||raw[i]==='[')){
      const comment=raw.startsWith('--',i),at=i+(comment?2:0),long=raw.slice(at).match(/^\[(=*)\[/);
      if(long){const end=raw.indexOf(']'+long[1]+']',at+long[0].length);i=end<0?raw.length:end+long[1].length+2;hide(start,i);continue;}
      if(comment){i=raw.indexOf('\n',i);if(i<0)i=raw.length;hide(start,i);continue;}
    }
    if(language!=='luau'&&raw.startsWith('//',i)){i=raw.indexOf('\n',i);if(i<0)i=raw.length;hide(start,i);continue;}
    if(language!=='luau'&&raw.startsWith('/*',i)){const end=raw.indexOf('*/',i+2);i=end<0?raw.length:end+2;hide(start,i);continue;}
    const verbatim=language==='csharp'&&raw.startsWith('@"',i),quote=verbatim?'"':raw[i];
    if(quote==='"'||quote==="'"||quote==='`'){
      i+=verbatim?2:1;
      while(i<raw.length){if(verbatim&&raw[i]==='"'&&raw[i+1]==='"'){i+=2;continue;}if(!verbatim&&raw[i]==='\\'){i+=2;continue;}if(raw[i++]===quote)break;}
      hide(start,Math.min(i,raw.length));continue;
    }
    i++;
  }
  return chars.join('');
}
function matchingBrace(text,start){
  let depth=0,quote='',escape=false;
  for(let i=start;i<text.length;i++){
    const ch=text[i];
    if(quote){if(escape){escape=false;continue;}if(ch==='\\'){escape=true;continue;}if(ch===quote)quote='';continue;}
    if(ch==='"'||ch==="'"||ch==='`'){quote=ch;continue;}
    if(ch==='{')depth++;
    else if(ch==='}'&&--depth===0)return i;
  }
  return -1;
}
export function inspectSourceFunctions(source='',{language='',maxFunctions=160}={}){
  const limit=Math.max(1,Math.min(4096,Math.floor(Number(maxFunctions)||160)));
  const raw=scriptsFromHtml(source),kind=sourceLanguage(raw,language),code=executableText(raw,kind),rows=[],seen=new Set();
  const patterns=[
    /(?:async\s+)?function\s+([A-Za-z_$][\w$]*)\s*\([^)]*\)\s*\{/g,
    /(?:const|let|var)\s+([A-Za-z_$][\w$]*)\s*=\s*(?:async\s*)?(?:\([^)]*\)|[A-Za-z_$][\w$]*)\s*=>\s*\{/g,
  ];
  if(kind==='csharp')patterns.push(/\b(?:(?:public|private|protected|internal|static|virtual|override|async|sealed|new|partial)\s+)*(?:[A-Za-z_][\w.<>?,\[\]]*)\s+([A-Za-z_][\w]*)\s*\([^;{}]*\)\s*\{/g);
  if(kind==='luau'){
    // Both named and assigned Luau functions own real gameplay behavior.
    // The executableText mask prevents comment/string lookalikes from being parsed.
    for(const match of code.matchAll(/\b(?:local\s+)?function\s+([A-Za-z_][\w]*(?:[.:][A-Za-z_][\w]*)*)\s*\([^)]*\)|\b(?:local\s+)?([A-Za-z_][\w]*(?:[.:][A-Za-z_][\w]*)*)\s*=\s*function\s*\([^)]*\)/g)){
      const name=match[1]||match[2];
      const bodyStart=match.index+match[0].length,stack=['function'];let pendingDo=0,end=-1,bodyEnd=-1;
      for(const token of code.slice(bodyStart).matchAll(/\b(?:function|if|elseif|for|while|do|repeat|until|end)\b/g)){
        const word=token[0];
        if(word==='elseif')continue;
        if(word==='for'||word==='while'){stack.push(word);pendingDo++;}
        else if(word==='do'){if(pendingDo)pendingDo--;else stack.push(word);}
        else if(word==='function'||word==='if'||word==='repeat')stack.push(word);
        else if(word==='end'||word==='until'){
          stack.pop();if(!stack.length){bodyEnd=bodyStart+token.index;end=bodyEnd+word.length;break;}
        }
      }
      if(end>=0&&!seen.has(name)){seen.add(name);rows.push({name,body:raw.slice(bodyStart,bodyEnd),code:code.slice(bodyStart,bodyEnd),start:match.index,end,language:kind});}
    }
    return rows.sort((a,b)=>a.start-b.start).slice(0,limit);
  }
  for(const pattern of patterns){
    for(const match of code.matchAll(pattern)){
      const name=match[1];if(seen.has(name))continue;
      if(kind==='csharp'&&['if','for','foreach','while','switch','catch','using','lock','fixed'].includes(name))continue;
      const open=(match.index||0)+match[0].lastIndexOf('{'),close=matchingBrace(code,open);
      if(close<0)continue;
      seen.add(name);rows.push({name,body:raw.slice(open+1,close),code:code.slice(open+1,close),start:match.index||0,end:close+1,language:kind});
    }
  }
  return rows.sort((a,b)=>a.start-b.start).slice(0,limit);
}
function declaredStateNames(source='',language='javascript'){
  const raw=executableText(scriptsFromHtml(source),language),names=[];
  for(const match of raw.matchAll(/\b(?:let|var|const)\s+([A-Za-z_$][\w$]*)\s*(?:=|;)/g))names.push(match[1]);
  if(language==='luau')for(const match of raw.matchAll(/\blocal\s+([A-Za-z_][\w]*)\s*(?::[^=\n]+)?=/g))names.push(match[1]);
  if(language==='csharp')for(const match of raw.matchAll(/\b(?:(?:public|private|protected|internal|static|readonly|const)\s+)*(?:[A-Za-z_][\w.<>?,\[\]]*)\s+([A-Za-z_][\w]*)\s*(?:=(?!=)|;)/g))names.push(match[1]);
  return uniq(names).slice(0,240);
}
function stateAccess(body,stateNames){
  const writes=[],reads=[],source=String(body||'');
  for(const state of stateNames){
    const escaped=state.replace(/[.*+?^${}()|[\]\\]/g,'\\$&');
    const writeRe=new RegExp(`\\b${escaped}\\s*(?:\\+\\+|--|[+\\-*/%]?=(?!=|>))`);
    const propWriteRe=new RegExp(`\\b${escaped}(?:\\s*\\.[A-Za-z_$][\\w$]*|\\s*\\[[^\\]\\n]+\\])+\\s*(?:\\+\\+|--|[+\\-*/%]?=(?!=|>))`);
    const mutatingMethodRe=new RegExp(`\\b${escaped}\\s*[.:](?:push|pop|shift|unshift|splice|sort|reverse|set|add|delete|clear|Add|Remove|RemoveAt|Clear)\\s*\\(|\\btable\\.(?:insert|remove|sort|clear)\\s*\\(\\s*${escaped}\\b`);
    const readRe=new RegExp(`\\b${escaped}\\b`);
    if(writeRe.test(source)||propWriteRe.test(source)||mutatingMethodRe.test(source))writes.push(state);
    if(readRe.test(source))reads.push(state);
  }
  return{writes:uniq(writes),reads:uniq(reads)};
}
function storageUsage(body=''){
  const keys=[];
  for(const m of String(body||'').matchAll(/(?:localStorage|sessionStorage)\.(?:getItem|setItem|removeItem)\s*\(\s*['"]([^'"]+)['"]/g))keys.push(m[1]);
  return uniq(keys);
}
function eventUsage(body=''){
  const events=[];
  for(const m of String(body||'').matchAll(/addEventListener\s*\(\s*['"]([^'"]+)['"]/g))events.push(m[1]);
  return uniq(events);
}
function timerSignals(body=''){
  const source=String(body||'');
  return{
    animationFrame:/requestAnimationFrame\s*\(/.test(source),
    interval:/setInterval\s*\(/.test(source),
    timeout:/setTimeout\s*\(/.test(source),
  };
}
function exactEventRegistrations(source=''){
  const raw=scriptsFromHtml(source),rows=[];
  for(const m of raw.matchAll(/([A-Za-z_$][\w$]*(?:\.[A-Za-z_$][\w$]*)*)\.addEventListener\s*\(\s*['"]([^'"]+)['"]\s*,\s*([A-Za-z_$][\w$]*)\s*\)/g))rows.push(`${m[1]}::${m[2]}::${m[3]}`);
  return rows;
}

export function buildResponsibilityGraph({source='',sourceAnalysis={},language=''}={}){
  const raw=scriptsFromHtml(source),kind=sourceLanguage(raw,language),functions=inspectSourceFunctions(raw,{language:kind}),names=functions.map(row=>row.name),known=new Set(names),states=declaredStateNames(raw,kind),nodes=[];
  for(const fn of functions){
    const calls=[];
    for(const m of fn.code.matchAll(/\b([A-Za-z_$][\w$]*(?:[.:][A-Za-z_$][\w$]*)*)\s*\(/g)){
      const exact=m[1],name=known.has(exact)?exact:/^(?:this|self)\./.test(exact)?exact.replace(/^(?:this|self)\./,''):exact;
      if(name!==fn.name&&known.has(name))calls.push(name);
    }
    const access=stateAccess(fn.code,states),storageKeys=storageUsage(fn.body),events=eventUsage(fn.body),systems=uniq([...systemsFor(fn.name),...systemsFor(fn.code),...(storageKeys.length?['SAVE']:[]),...(events.length?['INPUT']:[])]);
    nodes.push({name:fn.name,language:kind,start:fn.start,end:fn.end,systems,calls:uniq(calls),calledBy:[],stateReads:access.reads,stateWrites:access.writes,storageKeys,events,timers:timerSignals(fn.code),bodyBytes:Buffer.byteLength(fn.body,'utf8')});
  }
  const byName=new Map(nodes.map(node=>[node.name,node]));
  for(const node of nodes)for(const target of node.calls){const called=byName.get(target);if(called)called.calledBy.push(node.name);}
  for(const node of nodes)node.calledBy=uniq(node.calledBy);
  const edges=[];for(const node of nodes)for(const target of node.calls)edges.push({from:node.name,to:target,type:'CALL'});
  const stateWriters=[];for(const state of states){const writers=nodes.filter(node=>node.stateWrites.includes(state)).map(node=>node.name);if(writers.length)stateWriters.push({state,writers});}
  const storageOwners=[];for(const key of uniq([...(sourceAnalysis.storageKeys||[]),...nodes.flatMap(node=>node.storageKeys)])){const owners=nodes.filter(node=>node.storageKeys.includes(key)).map(node=>node.name);storageOwners.push({key,owners});}
  const entrypoints=nodes.filter(node=>node.events.length||node.calledBy.length===0&&node.timers.animationFrame).map(node=>node.name);
  return{version:CODING_ANALYSIS_VERSION,language:kind,analysis:'BOUNDED_LEXICAL_SOURCE_EVIDENCE',runtimeVerified:false,nodeCount:nodes.length,nodes,edges,stateWriters,storageOwners,entrypoints:uniq(entrypoints),rule:'TRACE_FAILURE_TO_STATE_WRITER_THEN_CALLERS_AND_DEPENDENTS_BEFORE_PATCH'};
}


export function summarizeResponsibilityArchitecture(graph={}){
  const nodes=Array.isArray(graph?.nodes)?graph.nodes:[];
  const stateWriters=Array.isArray(graph?.stateWriters)?graph.stateWriters:[];
  const storageOwners=Array.isArray(graph?.storageOwners)?graph.storageOwners:[];
  const max=(values=[])=>values.length?Math.max(...values.map(value=>Math.max(0,Number(value)||0))):0;
  const timerFunctionCount=nodes.filter(node=>Boolean(node?.timers?.animationFrame||node?.timers?.interval||node?.timers?.timeout)).length;
  const eventBindingCount=nodes.reduce((sum,node)=>sum+(Array.isArray(node?.events)?node.events.length:0),0);
  const stateWriterLinkCount=stateWriters.reduce((sum,row)=>sum+(Array.isArray(row?.writers)?row.writers.length:0),0);
  const storageOwnerLinkCount=storageOwners.reduce((sum,row)=>sum+(Array.isArray(row?.owners)?row.owners.length:0),0);
  return{
    version:1,
    nodeCount:nodes.length,
    edgeCount:Array.isArray(graph?.edges)?graph.edges.length:0,
    maxFunctionBodyBytes:max(nodes.map(node=>node?.bodyBytes)),
    maxCallsPerFunction:max(nodes.map(node=>node?.calls?.length)),
    maxCalledByPerFunction:max(nodes.map(node=>node?.calledBy?.length)),
    maxStateWritesPerFunction:max(nodes.map(node=>node?.stateWrites?.length)),
    maxSystemsPerFunction:max(nodes.map(node=>node?.systems?.length)),
    multiWriterStateCount:stateWriters.filter(row=>(row?.writers||[]).length>1).length,
    stateWriterLinkCount,
    multiOwnerStorageKeyCount:storageOwners.filter(row=>(row?.owners||[]).length>1).length,
    storageOwnerLinkCount,
    timerFunctionCount,
    eventBindingCount,
    largeFunctionCount:nodes.filter(node=>Number(node?.bodyBytes||0)>=6000).length,
    broadSystemFunctionCount:nodes.filter(node=>(node?.systems||[]).length>=5).length
  };
}

export function compareResponsibilityArchitecture(beforeInput={},afterInput={}){
  const before=beforeInput&&typeof beforeInput==='object'?beforeInput:{};
  const after=afterInput&&typeof afterInput==='object'?afterInput:{};
  const delta={};
  for(const key of ['nodeCount','edgeCount','maxFunctionBodyBytes','maxCallsPerFunction','maxCalledByPerFunction','maxStateWritesPerFunction','maxSystemsPerFunction','multiWriterStateCount','stateWriterLinkCount','multiOwnerStorageKeyCount','storageOwnerLinkCount','timerFunctionCount','eventBindingCount','largeFunctionCount','broadSystemFunctionCount']){
    delta[key]=Number(after?.[key]||0)-Number(before?.[key]||0);
  }
  const signals=[];
  let score=0;
  const beforeBody=Math.max(1,Number(before.maxFunctionBodyBytes||0)),afterBody=Math.max(0,Number(after.maxFunctionBodyBytes||0));
  if(afterBody>=8000&&delta.maxFunctionBodyBytes>=2500&&afterBody/beforeBody>=1.6){signals.push('GOD_FUNCTION_GROWTH');score+=3;}
  if(delta.multiWriterStateCount>=2){signals.push('STATE_WRITER_FANOUT_GROWTH');score+=3;}
  if(Number(after.maxStateWritesPerFunction||0)>=7&&delta.maxStateWritesPerFunction>=3){signals.push('STATE_MUTATION_CONCENTRATION_GROWTH');score+=2;}
  if(delta.timerFunctionCount>=2){signals.push('TIMER_ACCUMULATION');score+=2;}
  if(delta.eventBindingCount>=4){signals.push('EVENT_BINDING_ACCUMULATION');score+=2;}
  if(Number(after.maxSystemsPerFunction||0)>=5&&delta.maxSystemsPerFunction>=2){signals.push('CROSS_SYSTEM_FUNCTION_GROWTH');score+=2;}
  if(delta.multiOwnerStorageKeyCount>=2){signals.push('SAVE_OWNERSHIP_DRIFT');score+=3;}
  if(delta.edgeCount>=12&&Number(after.edgeCount||0)>=Math.max(12,Number(before.edgeCount||0)*2)){signals.push('CALL_GRAPH_EXPANSION');score+=1;}
  const riskLevel=score>=5?'HIGH':score>=2?'MEDIUM':'LOW';
  return{
    version:1,
    mode:'OBSERVE_SCORE_LEARN',
    score,
    riskLevel,
    signals,
    before,
    after,
    delta,
    hardReject:false,
    focusedReviewRequired:riskLevel!=='LOW',
    writableScopeExpansionAllowed:false,
    authorityExpanded:false
  };
}

function failureSystems(failure=''){
  const value=upper(failure),systems=[];
  const add=(system,re)=>{if(re.test(value))systems.push(system);};
  add('SAVE',/SAVE|STORAGE|RESTORE|LOAD/);add('PLACEMENT',/PLACEMENT|TOWER|BUILD|GRID/);add('WORLD',/WORLD|MAP|AREA|ZONE|ROUTE|PATH|COLLISION|SPATIAL|3D/);add('INTERACTION',/INTERACTION|NPC|OBJECT|DOOR|QUEST/);add('COMBAT',/COMBAT|ATTACK|DAMAGE|ENEMY|BOSS|WEAPON/);add('AI',/AI|ENEMY_INTENT|PATHFIND/);add('ECONOMY',/ECONOM|CURRENCY|PRICE|COST|RESOURCE|REWARD/);add('PROGRESSION',/PROGRESS|OBJECTIVE|QUEST|UNLOCK|LEVEL/);add('INPUT',/INPUT|MOBILE|TOUCH|POINTER|CONTROL/);add('GOAL_STATE',/WIN|FAIL|SOFTLOCK|GOAL|RETRY|TERMINAL/);add('PRESENTATION',/UI|VIEW|RENDER|CLIP/);add('CORE_STATE',/STATE|PHASE|REPLAY|DETERMIN|SEED/);
  return uniq(systems.length?systems:['CORE_STATE']);
}
function tokenOverlap(left='',right=''){
  const a=new Set(clean(left).toLowerCase().split(/[^a-z0-9_$]+/).filter(x=>x.length>2)),b=new Set(clean(right).toLowerCase().split(/[^a-z0-9_$]+/).filter(x=>x.length>2));
  let hits=0;for(const token of a)if(b.has(token))hits++;return hits;
}

export function traceFailureResponsibility({failure='',responsibilityGraph={},responsibleFunction=''}={}){
  const systems=failureSystems(failure),nodes=Array.isArray(responsibilityGraph.nodes)?responsibilityGraph.nodes:[];
  // 실행 로그의 실제 스택 프레임을 일반 오류 본문과 구분한다.
  // 현재 책임 그래프에 존재하는 정확한 함수명만 후보 근거로 사용한다.
  const stackFrames=[];
  const knownNames=new Set(nodes.map(node=>node.name));
  for(const line of String(failure).split(/\r?\n/).slice(0,128)){
    const frame=line.match(/^\s*at\s+(?:async\s+)?([A-Za-z_$][\w$]*(?:[.:][A-Za-z_$][\w$]*)*)\s+\([^()\r\n]+:\d+:\d+\)\s*$/);
    if(frame&&knownNames.has(frame[1])&&!stackFrames.includes(frame[1]))stackFrames.push(frame[1]);
  }
  const stackRank=new Map(stackFrames.map((name,index)=>[name,index]));
  // 정확한 소스 책임 함수가 주어진 경우 오류 문자열의 추정 순위로 대체하지 않는다.
  const ranked=nodes.filter(node=>!responsibleFunction||node.name===responsibleFunction).map(node=>{
    let score=0;for(const system of systems)if((node.systems||[]).includes(system))score+=5;
    // Prefer the exact existing function named in an observed failure signature.
    // Quoted names and partial identifiers may not claim unrelated source code.
    const exactSymbol=String(node.name||'').trim();
    const escaped=[...exactSymbol].map(ch=>'\\^$.*+?()[]{}|'.includes(ch)?'\\'+ch:ch).join('');
    const functionMention=exactSymbol.length>=4
      &&new RegExp('(^|[^A-Za-z0-9_$])'+escaped+'(?=$|[^A-Za-z0-9_$])','i').test(String(failure));
    if(functionMention)score+=24;
    const observedStackFrameIndex=stackRank.get(node.name)??null;
    if(observedStackFrameIndex!==null)score+=1000-Math.min(127,observedStackFrameIndex)*5;
    if(responsibleFunction&&node.name===responsibleFunction)score+=1;
    score+=Math.min(4,tokenOverlap(failure,[node.name,...(node.stateWrites||[]),...(node.storageKeys||[])].join(' ')));
    if(systems.includes('SAVE')&&(node.storageKeys||[]).length)score+=3;
    if(systems.includes('INPUT')&&(node.events||[]).length)score+=2;
    if((node.stateWrites||[]).length)score+=1;
    return{function:node.name,score,observedStackFrameIndex,exactFailureSymbolMention:functionMention,systems:node.systems,stateWrites:node.stateWrites,stateReads:node.stateReads,callers:node.calledBy,callees:node.calls,storageKeys:node.storageKeys,events:node.events};
  }).filter(row=>row.score>0).sort((a,b)=>b.score-a.score||a.function.localeCompare(b.function)).slice(0,6);
  const primary=ranked[0]||null;
  // [데이터 흐름] 기존 책임 그래프에서 읽기 전용으로 다단계 호출 경로를 추적한다.
  // 정적 후보 관계이지 실제 실행 순서 또는 쓰기 권한 증거가 아니다.
  const byName=new Map(nodes.map(node=>[node.name,node]));
  const maxDepth=4,maxPaths=24,maxStateLinks=32;
  const tracePaths=direction=>{
    if(!primary||!byName.has(primary.function))return {paths:[],truncated:false};
    const seen=new Set([primary.function]),queue=[[primary.function]],paths=[];
    let truncated=false;
    for(let i=0;i<queue.length;i++){
      const route=queue[i],node=byName.get(route.at(-1));
      const next=uniq(node?.[direction]||[]).filter(name=>byName.has(name)&&!seen.has(name));
      if(route.length-1>=maxDepth){if(next.length)truncated=true;continue;}
      for(const name of next){
        if(seen.has(name))continue;
        if(paths.length>=maxPaths){truncated=true;break;}
        seen.add(name);
        const path=[...route,name];paths.push(path);queue.push(path);
      }
    }
    return {paths,truncated};
  };
  const downstream=tracePaths('calls'),upstream=tracePaths('calledBy');
  const related=new Set(primary?[primary.function,...downstream.paths.map(path=>path.at(-1)),
    ...upstream.paths.map(path=>path.at(-1))]:[]);
  const states=uniq([...related].flatMap(name=>[
    ...(byName.get(name)?.stateWrites||[]),...(byName.get(name)?.stateReads||[])]));
  const stateLinks=[];
  for(const state of states){
    if(stateLinks.length>=maxStateLinks)break;
    const writers=nodes.filter(node=>(node.stateWrites||[]).includes(state)).map(node=>node.name);
    const readers=nodes.filter(node=>(node.stateReads||[]).includes(state)).map(node=>node.name);
    if(writers.length&&readers.length)stateLinks.push({state,writers:writers.slice(0,maxPaths),
      readers:readers.slice(0,maxPaths),truncated:writers.length>maxPaths||readers.length>maxPaths});
  }
  const dependencyTrace={authority:'POTENTIAL_LEXICAL_DEPENDENCIES_ONLY',
    runtimeVerified:false,writableScopeExpansionAllowed:false,
    downstreamPaths:downstream.paths,upstreamPaths:upstream.paths,stateLinks,
    truncated:downstream.truncated||upstream.truncated||states.length>maxStateLinks||stateLinks.some(row=>row.truncated)};
  return{failure:clean(failure),failureSystems:systems,primaryTarget:primary?.function||null,candidates:ranked,dependencyTrace,causalChain:primary?['FAILURE_EVIDENCE',...(primary.events?.length?['INPUT_OR_EVENT_ENTRY']:[]),`RESPONSIBLE_FUNCTION:${primary.function}`,...(primary.stateWrites||[]).slice(0,4).map(x=>`STATE_WRITE:${x}`),...(primary.callees||[]).slice(0,4).map(x=>`DOWNSTREAM:${x}`)]:['FAILURE_EVIDENCE','RESPONSIBILITY_NOT_RESOLVED'],rule:'PATCH_PRIMARY_RESPONSIBILITY_THEN_REPLAY_ORIGINAL_FAILURE'};
}

export function buildCausalDebugPlan({failures=[],responsibilityGraph={}}={}){
  const traces=uniq(failures).map(failure=>traceFailureResponsibility({failure,responsibilityGraph}));
  return{version:1,mode:'CAUSAL_FAILURE_DEBUG',traces,responsibleTargets:uniq(traces.map(x=>x.primaryTarget)),loop:['REPRODUCE_FAILURE','CAPTURE_OBSERVED_BAD_STATE','TRACE_TO_STATE_WRITER','TRACE_CALLERS_AND_DEPENDENTS','PATCH_PRIMARY_RESPONSIBILITY','REPLAY_ORIGINAL_FAILURE','RUN_FOCUSED_REGRESSION'],stopCondition:'ORIGINAL_FAILURE_CLEARED_AND_DEPENDENT_REGRESSION_GREEN'};
}

export function reviewSeniorSourceQuality(source='',{responsibilityGraph=null}={}){
  const raw=scriptsFromHtml(source),graph=responsibilityGraph||buildResponsibilityGraph({source:raw}),issues=[];
  const push=(code,severity,detail)=>issues.push({code,severity,detail});
  const registrationCounts=new Map();for(const key of exactEventRegistrations(raw))registrationCounts.set(key,(registrationCounts.get(key)||0)+1);
  for(const [key,count] of registrationCounts)if(count>1)push('DUPLICATE_EVENT_HANDLER_REGISTRATION','HARD',`${key}:${count}`);
  for(const node of graph.nodes||[]){
    if(node.bodyBytes>9000&&(node.systems||[]).length>=5)push('GOD_FUNCTION_MULTI_SYSTEM_RESPONSIBILITY','WARN',`${node.name}:${node.bodyBytes}:${node.systems.join(',')}`);
    if((node.stateWrites||[]).length>=14&&(node.systems||[]).length>=4)push('BROAD_STATE_MUTATION_RESPONSIBILITY','WARN',`${node.name}:${node.stateWrites.length}`);
    if(node.timers?.animationFrame&&node.timers?.interval)push('REPEATED_LOOP_CREATES_INTERVAL','HARD',node.name);
    if((node.storageKeys||[]).length&& !/(save|load|restore|persist|storage|checkpoint|serialize)/i.test(node.name))push('STORAGE_ACCESS_OUTSIDE_EXPLICIT_SAVE_BOUNDARY','WARN',`${node.name}:${node.storageKeys.join(',')}`);
  }
  for(const row of graph.stateWriters||[])if(row.writers.length>=5)push('STATE_HAS_TOO_MANY_WRITERS','WARN',`${row.state}:${row.writers.join(',')}`);
  const hardBlockers=uniq(issues.filter(x=>x.severity==='HARD').map(x=>`SENIOR_REVIEW_${x.code}`)),warningCount=issues.filter(x=>x.severity==='WARN').length,score=Math.max(0,100-hardBlockers.length*35-warningCount*5);
  return{version:1,pass:hardBlockers.length===0&&score>=80,score,hardBlockers,issues,questions:['IS_THE_PATCH_AT_THE_TRUE_RESPONSIBILITY_BOUNDARY','CAN_ONE_INPUT_APPLY_EFFECT_TWICE','ARE_STATE_WRITERS_INTENTIONALLY_BOUNDED','DO_TIMERS_OR_EVENTS_ACCUMULATE_ACROSS_RETRY','ARE_SAVE_SEMANTICS_PRESERVED','DO_DEPENDENT_SYSTEMS_HAVE_FOCUSED_REGRESSION']};
}

export function buildBehaviorChainContracts({gameplaySketch={}}={}){
  const chains=[{id:'CORE_ACTION_CHAIN',required:true,steps:['REAL_INPUT','RESPONSIBLE_FUNCTION','OWNED_STATE_CHANGE','OBSERVABLE_GAME_RESULT']}];
  if(gameplaySketch?.placementModel?.required)chains.push({id:'PLACEMENT_CHAIN',required:true,steps:['POSITION_SELECTION','COST_OR_VALIDATION','ENTITY_MATERIALIZED_AT_POSITION','WORLD_OR_COMBAT_EFFECT']});
  if(gameplaySketch?.interactionGraph?.required)chains.push({id:'INTERACTION_CHAIN',required:true,steps:['TARGET_SELECTION_OR_APPROACH','REAL_INPUT','TARGET_STATE_CHANGE','QUEST_ITEM_WORLD_OR_COMBAT_RESULT']});
  if(gameplaySketch?.combatModel?.required)chains.push({id:'COMBAT_CHAIN',required:true,steps:['ATTACK_INTENT','HIT_OR_REJECT_RESULT','HP_OR_COMBAT_STATE_CHANGE','TERMINAL_OR_CONTINUED_COMBAT_RESULT']});
  if(gameplaySketch?.progressionModel?.required)chains.push({id:'PROGRESSION_CHAIN',required:true,steps:['OBJECTIVE_EVENT','PROGRESS_DELTA','REWARD_OR_UNLOCK','NEXT_GAMEPLAY_OPTION_CHANGED']});
  if(gameplaySketch?.combatModel?.strategicOutcomeDifferenceRequired)chains.push({id:'STRATEGY_DIVERGENCE_CHAIN',required:true,steps:['CHOICE_A_AND_CHOICE_B','SAME_OR_EQUIVALENT_START_STATE','DIFFERENT_STATE_TRANSITIONS','DIFFERENT_OBSERVED_OUTCOME']});
  return{version:1,mode:'END_TO_END_BEHAVIOR_RESULT_CONTRACTS',chains,completionRule:'NO_FEATURE_IS_COMPLETE_FROM_BUTTON_LABEL_OR_FUNCTION_EXISTENCE_ALONE'};
}

export function buildExpertDevelopmentAnalysis({source='',sourceAnalysis={},gameplaySketch={},failures=[],language=''}={}){
  const responsibilityGraph=buildResponsibilityGraph({source,sourceAnalysis,language}),causalDebug=buildCausalDebugPlan({failures,responsibilityGraph}),seniorCodeReview=reviewSeniorSourceQuality(source,{responsibilityGraph}),behaviorChains=buildBehaviorChainContracts({gameplaySketch});
  return{version:CODING_ANALYSIS_VERSION,responsibilityGraph,causalDebug,seniorCodeReview,behaviorChains,authority:'EXPERT_DEVELOPMENT_ANALYSIS_INSIDE_EXISTING_CANONICAL_PIPELINE'};
}

