// Game-only test routing. Never treats missing QA as a passing QA result.
import fs from 'node:fs';
import path from 'node:path';
import {spawnSync,execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {buildGameDevelopmentMap} from './game-development-sync.mjs';
import {normalizeQaAssignmentReceipts} from './company-system-ai-queue.mjs';

const ROOT=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const clean=s=>String(s??'').trim().replaceAll('\\','/').replace(/^\.\//,'');
// Route a Roblox-only game edit away from tests that explicitly exercise only
// another platform's source. Mixed-platform, shared, missing and ambiguous
// tests stay in scope: no Roblox coverage is silently dropped.

// [공통 QA 동기화] 모든 지원 소스 변경을 분석하고 검사 영향 및 미확인 범위를 남긴다.
// 자동 편집은 동일 바이트로 증명된 원본 이동의 직접 readFileSync 경로에만 허용한다.
const sourceExt=/\.(?:[cm]?js|tsx?|jsx|lua[u]?|cs|gd|py|cpp|cc|cxx|h|hpp|html?|css|json|xml|uxml|verse|rs|go|java|kt)$/i;
export const isQaSourceFile=file=>/(?:^|\/)(?:qa|tests?|specs?|__tests__)(?:\/|$)/i.test(file)||/\.(?:test|spec)\.[^.]+$/i.test(file);
const nodeQaFile=file=>isQaSourceFile(file)&&/\.(?:test|spec)\.(?:mjs|js|cjs)$/i.test(file);
function qaGit(root,args){return execFileSync('git',args,{cwd:root,encoding:'utf8',maxBuffer:32*1024*1024});}
function qaRevision(root,ref){
  const sha=qaGit(root,['rev-parse','--verify','--end-of-options',String(ref)+'^{commit}']).trim();
  if(!/^[0-9a-f]{40}$/.test(sha))throw Error('QA_SYNC_INVALID_REVISION');
  return sha;
}
function qaLocalFile(root,relative){
  root=fs.realpathSync(root);const file=path.resolve(root,relative);
  if(!file.startsWith(root+path.sep)||!fs.existsSync(file)||!fs.lstatSync(file).isFile()||fs.lstatSync(file).isSymbolicLink())return null;
  return fs.realpathSync(file).startsWith(root+path.sep)?file:null;
}
export function discoverAffectedQaFiles({repoRoot=ROOT,sourceFiles=[],testFiles=null,strictReferences=false}={}){
  const sources=[...new Set(sourceFiles.map(clean).filter(f=>sourceExt.test(f)&&!isQaSourceFile(f)))];
  if(!sources.length)return [];
  const all=testFiles||qaGit(repoRoot,['ls-files','-z','--cached','--others','--exclude-standard']).split('\0');
  const rows=[];
  for(const testPath of [...new Set(all.map(clean))].sort()){
    if(!isQaSourceFile(testPath)||!sourceExt.test(testPath))continue;
    const file=qaLocalFile(repoRoot,testPath);if(!file||fs.statSync(file).size>8*1024*1024)continue;
    const body=fs.readFileSync(file,'utf8').replaceAll('\\','/');
    const matches=sources.filter(source=>{
      const rel=path.posix.relative(path.posix.dirname(testPath),source),name=path.posix.basename(source);
      const game=source.match(/^(?:web|roblox|unity|godot|unreal|uefn)-games\/([^/]+)\//)?.[1];
      const moduleName=name.replace(/\.(?:lua[u]?|cs|gd|[cm]?js)$/i,'');
      const explicitModule=moduleName.length>=4&&['\"'+moduleName+'\"',"'"+moduleName+"'",'/'+moduleName+'\"',"/"+moduleName+"'"].some(fragment=>body.includes(fragment));
      return body.includes(source)||body.includes(rel)||body.includes(name)||explicitModule
        ||(!strictReferences&&Boolean(game&&(testPath.includes('/'+game+'/')||path.posix.basename(testPath).startsWith(game+'-'))));
    });
    if(matches.length)rows.push({testPath,sourceFiles:matches});
  }
  return rows;
}
export function planQaSourceSynchronization({repoRoot=ROOT,baseRef,headRef='',testFiles=null}={}){
  const base=qaRevision(repoRoot,baseRef),head=headRef?qaRevision(repoRoot,headRef):'';
  const diff=qaGit(repoRoot,['diff','--name-status','-z','--find-renames=100%',base,...(head?[head]:[]),'--']).split('\0');
  const changes=[],renames=[];
  for(let i=0;i<diff.length&&diff[i];){
    const status=diff[i++],oldPath=clean(diff[i++]);
    if(/^[RC]\d+$/.test(status)){
      const newPath=clean(diff[i++]);changes.push({status,oldPath,path:newPath});
      if(status==='R100'&&sourceExt.test(oldPath)&&sourceExt.test(newPath)&&!isQaSourceFile(oldPath)&&!isQaSourceFile(newPath))
        renames.push({oldPath,newPath});
    }else changes.push({status,path:oldPath});
  }
  if(!head)for(const f of qaGit(repoRoot,['ls-files','-z','--others','--exclude-standard']).split('\0').filter(Boolean))
    if(!changes.some(c=>c.path===f))changes.push({status:'A',path:f});
  const sources=changes.flatMap(c=>[c.path,c.oldPath].filter(Boolean)).filter(f=>sourceExt.test(f)&&!isQaSourceFile(f));
  const affected=discoverAffectedQaFiles({repoRoot,sourceFiles:sources,testFiles});
  const patches=[];
  for(const row of affected){
    if(!nodeQaFile(row.testPath)||/(?:security|immune|save|migration|release|policy|auth|credential|permission|economy|combat|invariant)/i.test(row.testPath))continue;
    const file=qaLocalFile(repoRoot,row.testPath);if(!file)continue;
    const before=fs.readFileSync(file,'utf8');let after=before;const edits=[];
    for(const {oldPath,newPath} of renames){
      if(!row.sourceFiles.includes(oldPath)||!qaLocalFile(repoRoot,newPath)||qaLocalFile(repoRoot,oldPath))continue;
      // Only a standalone direct source read; never arbitrary strings, comments,
      // expected values, dynamic templates, commands, hashes or policy assertions.
      const read=/^([ \t]*(?:const|let)\s+[A-Za-z_$][\w$]*\s*=\s*(?:fs\.)?readFileSync\(\s*)(['"])([A-Za-z0-9_./-]+)\2(\s*,\s*['"]utf8['"]\s*\)[ \t]*;?[ \t]*\r?)$/gm;
      after=after.replace(read,(whole,prefix,quote,value,suffix)=>{
        if(value!==oldPath)return whole;
        edits.push({oldPath,newPath});
        return prefix+quote+newPath+quote+suffix;
      });
    }
    if(after!==before)patches.push({testPath:row.testPath,before,after,edits});
  }
  const referenced=new Set(affected.flatMap(row=>row.sourceFiles));
  return {base,head,changes,affected,patches,noDirectTestReference:[...new Set(sources)].filter(f=>!referenced.has(f)),
    semanticReviewRequired:changes.filter(c=>sourceExt.test(c.path)&&!isQaSourceFile(c.path)&&c.status!=='R100').map(c=>c.path)};
}
export function applyQaSourceSynchronization({repoRoot=ROOT,plan,allowedTestFiles=null,timeoutMs=120000}={}){
  if(process.env.CI==='true'||process.env.GITHUB_ACTIONS==='true')throw Error('QA_SYNC_CI_READ_ONLY');
  const branch=qaGit(repoRoot,['symbolic-ref','--short','HEAD']).trim();
  if(!branch||branch==='main'||branch==='master')throw Error('QA_SYNC_CANDIDATE_BRANCH_REQUIRED');
  if(!plan?.patches?.length)return {state:'NO_SAFE_PATCH',updated:[],verified:false};
  const fresh=planQaSourceSynchronization({repoRoot,baseRef:plan.base});
  const allowed=allowedTestFiles===null?null:new Set(allowedTestFiles.map(clean));
  const patches=fresh.patches.filter(p=>!allowed||allowed.has(p.testPath));
  const requested=plan.patches.filter(p=>!allowed||allowed.has(p.testPath));
  if(patches.length!==requested.length||patches.some(p=>!requested.some(q=>q.testPath===p.testPath&&q.before===p.before&&q.after===p.after)))throw Error('QA_SYNC_STALE_PLAN');
  if(!patches.length)return {state:'NO_AUTHORIZED_PATCH',updated:[],verified:false};
  const written=[];
  try{
    for(const p of patches){
      const file=qaLocalFile(repoRoot,p.testPath);
      if(!file||fs.readFileSync(file,'utf8')!==p.before)throw Error('QA_SYNC_STALE_TEST:'+p.testPath);
      fs.writeFileSync(file,p.after,'utf8');written.push(p);
    }
    const env={...process.env};delete env.NODE_TEST_CONTEXT;
    const result=spawnSync(process.execPath,['--test','--test-reporter=tap',...patches.map(p=>p.testPath)],{cwd:repoRoot,env,encoding:'utf8',timeout:timeoutMs,maxBuffer:8*1024*1024});
    if(result.error||result.status!==0||!/^# fail 0\r?$/m.test(result.stdout||'')||!/^# tests [1-9]\d*\r?$/m.test(result.stdout||''))throw Error('QA_SYNC_RECHECK_FAILED');
    return {state:'SYNC_VERIFIED',updated:patches.map(p=>p.testPath),verified:true,fullRegressionStillRequired:true};
  }catch(error){
    for(const p of written.reverse()){
      const file=qaLocalFile(repoRoot,p.testPath);
      if(file&&fs.readFileSync(file,'utf8')===p.after)fs.writeFileSync(file,p.before,'utf8');
    }
    throw error;
  }
}
// [공용 및 신규 검사] 기존 시스템 AI 큐에 정확한 승인 소스 변경을 배정한다.
const commonQaSource=/^(?:(?:web|roblox|unity|unreal|godot|uefn)-games\/[a-z0-9_-]+\/.+|tools\/.+|assets\/.+)\.(?:[cm]?js|tsx?|jsx|lua|luau|cs|gd|py|cpp|cc|cxx|h|hpp|html?|css|verse)$/i;
const commonQaPath=/^qa\/[a-zA-Z0-9_-]+\.test\.mjs$/;
const protectedQa=/(?:security|immune|save|migration|release|policy|auth|credential|permission|economy|combat|invariant|payment|secret)/i;
export function assignCommonQaTasks({repoRoot=ROOT,systemQueue={tasks:[]},baseRef,headRef,excludedGameIds=[],assignmentRun=null}={}){
  const base=qaRevision(repoRoot,baseRef),head=qaRevision(repoRoot,headRef);
  const previousReceipts=normalizeQaAssignmentReceipts(systemQueue.qaAssignmentReceipts);
  let receipt=null;
  if(assignmentRun){
    receipt=normalizeQaAssignmentReceipts([{runId:assignmentRun.runId,head,createdAt:assignmentRun.createdAt}])[0];
    if(!receipt)throw Error('QA_COMMON_ASSIGNMENT_RUN_INVALID');
    if(previousReceipts.some(row=>row.runId===receipt.runId&&row.head===head))
      return {queue:systemQueue,added:[],unresolved:[],base,head,receiptAdded:false};
  }
  const tracked=qaGit(repoRoot,['ls-files','-z','--cached']).split('\0').filter(Boolean);
  const trackedSet=new Set(tracked),excluded=new Set(excludedGameIds);
  const diff=qaGit(repoRoot,['diff','--name-only','-z',base,head,'--']).split('\0').filter(Boolean);
  const sources=diff.filter(f=>commonQaSource.test(f)&&!isQaSourceFile(f)&&!protectedQa.test(f)&&trackedSet.has(f)&&qaLocalFile(repoRoot,f));
  const central=tracked.filter(f=>commonQaPath.test(f)&&!protectedQa.test(f)&&qaLocalFile(repoRoot,f));
  const affected=discoverAffectedQaFiles({repoRoot,sourceFiles:sources,testFiles:central,strictReferences:true});
  const grouped=new Map(),unresolved=[];
  for(const source of sources){
    const gameId=source.match(/^(?:web|roblox|unity|unreal|godot|uefn)-games\/([^/]+)\//)?.[1]||null;
    if(gameId&&excluded.has(gameId)){unresolved.push({source,reason:'OWNER_EXCLUSIVE_SCOPE'});continue;}
    const currentBlob=qaGit(repoRoot,['hash-object','--',qaLocalFile(repoRoot,source)]).trim();
    let blob;
    try{blob=qaGit(repoRoot,['rev-parse',head+':'+source]).trim();}
    catch{unresolved.push({source,reason:'SOURCE_NOT_PRESENT_AT_REVISION'});continue;}
    if(currentBlob!==blob){unresolved.push({source,reason:'SOURCE_REVISION_CHANGED'});continue;}
    // Cross-root assignments require an exact reference, not a basename guess.
    const matches=affected.filter(row=>row.sourceFiles.includes(source)&&
      [source,path.posix.relative('qa',source)].some(ref=>fs.readFileSync(path.join(repoRoot,row.testPath),'utf8').includes(ref)))
      .sort((a,b)=>Number(Boolean(gameId&&path.posix.basename(b.testPath).startsWith(gameId+'-')))-Number(Boolean(gameId&&path.posix.basename(a.testPath).startsWith(gameId+'-')))||a.testPath.localeCompare(b.testPath));
    const testPath=matches[0]?.testPath||'qa/'+(gameId||'vibe-engine')+'-auto-regression.test.mjs';
    if(!commonQaPath.test(testPath)||protectedQa.test(testPath))continue;
    if(!grouped.has(testPath))grouped.set(testPath,{testPath,gameId,rows:[]});
    const group=grouped.get(testPath);
    // Never combine unrelated games into a single write assignment.
    if(group.gameId!==gameId){unresolved.push({source,reason:'SHARED_TEST_OTHER_OWNER'});continue;}
    group.rows.push({source,blob});
  }
  const tasks=[...(systemQueue.tasks||[])],added=[];
  for(const {testPath,gameId,rows:groupRows} of grouped.values()){
    // [바이브 5.9 배정 중복 제거] 동일 개정판·검사 파일·게임·소스 해시의
    // 진행 중 배정만 재사용한다. 다른 개정판이나 종료된 작업은 새로 판단한다.
    const covered=new Set();
    for(const task of tasks){
      if(!['queued','running'].includes(task.status)||task.department!=='qa'
        ||task.taskType!=='source-regression-expansion'||(task.gameId??null)!==gameId
        ||task.responsibleFiles?.length!==1||task.responsibleFiles[0]!==testPath
        ||!task.evidence?.includes('qa-auto-source-sync:v1')
        ||!task.evidence.includes('qa-auto-source-head:'+head))continue;
      for(const row of groupRows){
        if(task.contextFiles?.includes(row.source)
          &&task.evidence.includes('qa-auto-source-blob:'+row.blob+':'+row.source))
          covered.add(row.source);
      }
    }
    const rows=groupRows.filter(row=>!covered.has(row.source));
    if(!rows.length)continue;
    rows.sort((a,b)=>a.source.localeCompare(b.source));
    const id='sys-qa-source-sync-'+createHash('sha256').update(JSON.stringify({testPath,rows})).digest('hex').slice(0,24);
    if(tasks.some(t=>t.id===id))continue;
    tasks.push({id,status:'queued',priority:'normal',department:'qa',taskType:'source-regression-expansion',gameId,
      goal:'Add independent executable regression cases for the approved source change. Compare original intent and before/after behavior. Append tests to existing file or create only the assigned missing file. Preserve all original assertions, failure cases, thresholds and policies. If independent behavior cannot be established, report a blocker; never copy actual output as the expected result.',
      responsibleFiles:[testPath],contextFiles:rows.map(row=>row.source),
      verificationCommands:['node --test --test-reporter=tap '+testPath],
      acceptanceCriteria:['EXISTING_TESTS_UNCHANGED','NEW_INDEPENDENT_EXECUTABLE_REGRESSION','NO_SKIP_TODO_ONLY','CURRENT_SOURCE_REVISION_REQUIRED','PRIMARY_AI_SUPERVISION_REQUIRED'],
      evidence:['qa-auto-source-sync:v1','qa-auto-source-base:'+base,'qa-auto-source-head:'+head,...rows.map(row=>'qa-auto-source-blob:'+row.blob+':'+row.source)],
      sourceMutationRequired:true,supervisorReviewRequired:true,retryPolicy:'UNLIMITED_CAUSAL_REPAIR',repairRisk:2,
      blastRadius:gameId?'game-qa:'+gameId:'shared-qa:'+testPath});
    added.push(id);
  }
  // 회수 기록과 실제 배정을 같은 큐 변경으로 저장한다. 검사 통과 증거가 아니다.
  const qaAssignmentReceipts=receipt?normalizeQaAssignmentReceipts([...previousReceipts,receipt]):null;
  return {queue:{...systemQueue,tasks,...(receipt?{qaAssignmentReceipts}:{})},added,unresolved,base,head,receiptAdded:Boolean(receipt)};
}
function qaSyncReport(plan){
  return {base:plan.base,head:plan.head||null,changes:plan.changes,affected:plan.affected,
    proposedChanges:plan.patches.map(p=>({testPath:p.testPath,edits:p.edits})),
    noDirectTestReference:plan.noDirectTestReference,semanticReviewRequired:plan.semanticReviewRequired,
    independentBehaviorVerificationRequired:true};
}

export function testRelevantToRobloxChange({gameId='',testPath='',repoRoot=ROOT}={}){
  const id=clean(gameId),relative=clean(testPath);
  const absolute=path.resolve(repoRoot,relative);
  if(!absolute.startsWith(path.resolve(repoRoot)+path.sep)||!fs.existsSync(absolute))return true;
  const body=fs.readFileSync(absolute,'utf8');
  const native=body.includes('roblox-games/'+id+'/')
    ||body.includes('assets/roblox/')||body.includes('roblox-source-bootstrap.json');
  if(native)return true;
  const other=body.includes('web-games/'+id+'/')
    ||body.includes('unity-games/'+id+'/');
  // Tests with no explicit platform-specific source stay mandatory.
  return !other;
}
export function chooseGameQa({games=[],changedFiles=[],gameId='',all=false,repoRoot=ROOT}={}){
  const changes=new Set(changedFiles.map(clean).filter(Boolean));
  if(gameId&&!games.some(x=>x.gameId===gameId))throw new Error('GAME_NOT_FOUND:'+gameId);
  return games.filter(g=>{
    if(gameId)return g.gameId===gameId;
    if(all)return true;
    for(const p of changes){
      if(g.qa.includes(p))return true;
      if(Object.values(g.sources).some(src=>p.startsWith(src+'/')))return true;
      if(p.startsWith('assets/external/'+g.gameId+'/'))return true;
      if(p.startsWith('assets/roblox/actors/native/'+g.gameId+'/'))return true;
    }
    return false;
  }).map(g=>{
    const nativeRoot=clean(g.sources?.ROBLOX||'');
    // Edits to a Roblox source often include its own regression tests. Do not
    // allow those QA companions to accidentally re-enable unrelated Web/Unity
    // tests, but run every changed companion even if not discovered by prefix.
    // 전체/명시 게임/혼합 소스 범위는 원래 전체 검사다. 그 경우 동반 검사 파일을 읽을 필요가 없다.
    const nativeCandidate=!gameId&&!all&&nativeRoot&&changes.size>0
      &&[...changes].some(p=>p.startsWith(nativeRoot+'/'))
      &&[...changes].every(p=>p.startsWith(nativeRoot+'/')||(p.startsWith('qa/')&&p.endsWith('.test.mjs')));
    const changedNativeQa=nativeCandidate?[...changes].filter(p=>{
      if(!p.startsWith('qa/')||!p.endsWith('.test.mjs'))return false;
      const absolute=path.resolve(repoRoot,p);
      if(!absolute.startsWith(path.resolve(repoRoot,'qa')+path.sep)||!fs.existsSync(absolute))return false;
      return fs.readFileSync(absolute,'utf8').includes(nativeRoot+'/');
    }):[];
    const changedNativeQaSet=new Set(changedNativeQa);
    const nativeOnly=nativeCandidate
      &&[...changes].every(p=>p.startsWith(nativeRoot+'/')||changedNativeQaSet.has(p));
    // 동반 검사는 이미 해당 게임 참조를 확인했고 반드시 실행한다. 같은 파일을 다시 읽지 않는다.
    const tests=nativeOnly
      ?[...new Set([...g.qa.filter(testPath=>changedNativeQaSet.has(testPath)||testRelevantToRobloxChange({gameId:g.gameId,testPath,repoRoot})),...changedNativeQa])]
      :g.qa;
    return {
    gameId:g.gameId,
    tests:[...tests].sort(),
    excludedOtherPlatformTests:nativeOnly?g.qa.filter(testPath=>!tests.includes(testPath)).sort():[],
    nativeOnlyQaScope:Boolean(nativeOnly),
    selectionSource:gameId?'EXPLICIT_GAME':all?'ALL_GAMES':'CHANGED_GAME_FILES',
    previousValidationEvidenceReused:false
  };
  });
}
export function runGameQa({selected=[],repoRoot=ROOT,execute=false,timeoutMs=120000}={}){
  const results=[];
  for(const game of selected){
    if(game.tests.length===0){
      results.push({gameId:game.gameId,state:'NO_GAME_SCOPED_QA',testCount:0});continue;
    }
    if(!execute){
      results.push({gameId:game.gameId,state:'PENDING_EXECUTION',testCount:game.tests.length});continue;
    }
    // All tests come from repository discovery, never user-injected shell.
    // 내부 node:test 실행 환경이 중첩 실행으로 전파되면 자식 테스트를 건너뛰므로 분리한다.
    const env={...process.env,GAME_ID:game.gameId};
    delete env.NODE_TEST_CONTEXT;
    // [스튜디오 실행검증] 실제 서버/클라이언트 지연 시나리오가 120초를 넘을 수 있다.
    // 전용 테스트만 4분 제한으로 완주시키며 다른 게임의 기본 제한·전체 테스트 집합은 유지한다.
    const actualTimeoutMs=game.tests.includes('qa/company-development-roblox-studio-local-play.test.mjs')
      ?Math.max(timeoutMs,240000):timeoutMs;
    const check=spawnSync(process.execPath,['--test','--test-reporter=tap',...game.tests],{
      cwd:repoRoot,encoding:'utf8',timeout:actualTimeoutMs,maxBuffer:4*1024*1024,
      env
    });
    // 자동검증: 일부 실행 환경의 성공 종료 코드만 믿지 않고 TAP의 실제 실패 집계도 확인한다.
    const summaries=[...String(check.stdout||'').matchAll(/^# fail (\d+)\r?$/gm)];
    const reportedFailures=summaries.length?Number(summaries.at(-1)[1]):null;
    const passed=!check.error&&check.status===0&&reportedFailures===0;
    // Preserve the exact failing subtest names instead of retaining only the
    // LAST 3.5k of a 37+ case suite (which frequently contains only PASS lines).
    const failedSubtests=[...String(check.stdout||'').matchAll(/^not ok \d+ - (.+)$/gm)]
      .map(match=>match[1].trim()).slice(0,24);
    // [QA 오류 진단] 실패한 TAP 블록에서 첫 실제 오류만 수집해 다음 수정이 추측에 의존하지 않게 한다.
    // 성공/실패 기준과 실행 테스트 집합은 그대로 유지한다.
    const failedReasons=[...String(check.stdout||'').matchAll(/^not ok \d+ - ([^\r\n]+)\r?\n([\s\S]*?)(?=^(?:not ok |ok \d+ - |1\.\.)|$(?![\s\S]))/gm)]
      .slice(0,24).map((match)=>{
        const message=match[2].match(/^\s+error:\s*(?:\|-\s*\r?\n\s*)?([^\r\n]+)/m);
        return {name:match[1].trim(),reason:String(message?.[1]||'TAP_ASSERTION_DETAIL_NOT_CAPTURED').slice(0,220)};
      });
    results.push({
      gameId:game.gameId,testCount:game.tests.length,
      state:passed?'GAME_QA_PASSED':'GAME_QA_FAILED',
      exitCode:check.status,
      error:check.error?.message||null,
      failedSubtests,failedReasons,
      outputTail:(check.stdout||'').slice(-3500),
      errorTail:(check.stderr||'').slice(-1200)
    });
  }
  // 실패를 게임별로 반복 처리하지 않고 실행 원인별 한 묶음으로 집계한다.
  // 기존 pass는 영향 없는 게임 선택/미실행 보고와 호환되지만 병합 증거로 쓰지 않는다.
  const groups=new Map();
  for(const row of results){
    if(row.state==='GAME_QA_PASSED')continue;
    const signature=row.state==='GAME_QA_FAILED'
      ?row.error?'QA_EXECUTION_ERROR'
        :/^# fail [1-9]\d*\r?$/m.test(row.outputTail||'')?'QA_ASSERTION_FAILURE':'QA_EXIT_OR_INCOMPLETE_TAP'
      :row.state;
    if(!groups.has(signature))groups.set(signature,{signature,count:0,gameIds:[]});
    const group=groups.get(signature);
    group.count+=1;
    group.gameIds.push(row.gameId);
  }
  const failureGroups=[...groups.values()].sort((a,b)=>a.signature.localeCompare(b.signature));
  // 병합 가능은 모든 선택 게임의 테스트가 실제 실행되어 PASS인 경우에만 참이다.
  const mergeReady=results.length>0&&results.every(row=>row.state==='GAME_QA_PASSED');
  return{
    mergeReady,failureGroups,
    pass:results.every(x=>x.state!=='GAME_QA_FAILED'),
    gameQaPassedCount:results.filter(x=>x.state==='GAME_QA_PASSED').length,
    gameQaFailedCount:results.filter(x=>x.state==='GAME_QA_FAILED').length,
    gameQaMissingCount:results.filter(x=>x.state==='NO_GAME_SCOPED_QA').length,
    results
  };
}
function args(){
  const out={};
  for(const input of process.argv.slice(2)){
    if(!input.startsWith('--'))continue;
    const eq=input.indexOf('=');
    out[eq>=0?input.slice(2,eq):input.slice(2)]=eq>=0?input.slice(eq+1):true;
  }
  return out;
}
function main(){
  const options=args(),repoRoot=options.root||ROOT;
  if(options['assign-common-qa']===true){
    const queuePath=String(options['system-queue']||'');
    if(!queuePath||!options['sync-base']||!options['sync-head'])throw Error('QA_COMMON_ASSIGNMENT_INPUT_REQUIRED');
    const policy=JSON.parse(fs.readFileSync(path.join(repoRoot,'company-learning/platform-release-roadmap.json'),'utf8'));
    const assignmentRun=options['assignment-run']||options['assignment-created']
      ? {runId:options['assignment-run'],createdAt:options['assignment-created']}:null;
    const result=assignCommonQaTasks({repoRoot,systemQueue:JSON.parse(fs.readFileSync(queuePath,'utf8')),baseRef:options['sync-base'],headRef:options['sync-head'],excludedGameIds:policy?.ownerCanonicalRules?.ownerExclusiveDevelopment?.gameIds||[],assignmentRun});
    if(result.added.length||result.receiptAdded){
      // 시간 초과 또는 중간 종료가 기존 큐를 훼손하지 않게 동일 디렉터리에서 교체한다.
      const pending=queuePath+'.qa-assignment-'+process.pid+'.tmp';
      try{fs.writeFileSync(pending,JSON.stringify(result.queue,null,2)+'\n',{flag:'wx'});fs.renameSync(pending,queuePath);}
      finally{fs.rmSync(pending,{force:true});}
    }
    console.log('QA_COMMON_ASSIGNMENT_ADDED='+result.added.length);
    console.log('QA_COMMON_ASSIGNMENT_UNRESOLVED='+JSON.stringify(result.unresolved));
    return;
  }
  const sync=options['sync-base']?planQaSourceSynchronization({repoRoot,baseRef:options['sync-base'],headRef:options['sync-head']||''}):null;
  if(options['sync-only']===true){
    if(!sync)throw Error('QA_SYNC_BASE_REQUIRED');
    const applied=options['apply-sync']===true?applyQaSourceSynchronization({repoRoot,plan:sync}):null;
    const report={...qaSyncReport(sync),applied};
    if(options.output)fs.writeFileSync(path.resolve(options.output),JSON.stringify(report,null,2)+'\n');
    console.log('QA_SOURCE_SYNC_AFFECTED='+sync.affected.length);
    console.log('QA_SOURCE_SYNC_SEMANTIC_REVIEW='+sync.semanticReviewRequired.length);
    console.log('QA_SOURCE_SYNC='+JSON.stringify(report));
    if(!applied&&sync.patches.length)process.exitCode=1;
    return;
  }
  const map=buildGameDevelopmentMap({repoRoot});
  const changes=options['changed-files']?
    fs.readFileSync(options['changed-files'],'utf8').split(/\r?\n/).filter(Boolean):[];
  const selected=chooseGameQa({
    games:map.games,changedFiles:changes,
    gameId:options['game-id']||'',all:options.all===true,repoRoot
  });
  const report={
    schemaVersion:1,scope:options['game-id']||options.all&&'ALL' ||'CHANGED_GAME_FILES',
    gamesSelected:selected.length,qaSourceSynchronization:sync?qaSyncReport(sync):null, ...runGameQa({selected,repoRoot,execute:options.run===true})
  };
  if(options.output){
    const target=path.resolve(options.output);
    fs.mkdirSync(path.dirname(target),{recursive:true});
    fs.writeFileSync(target,JSON.stringify(report,null,2)+'\n');
  }
  console.log('GAME_SCOPED_QA_SELECTED='+report.gamesSelected);
  console.log('GAME_SCOPED_QA_PASSED='+report.gameQaPassedCount);
  console.log('GAME_SCOPED_QA_FAILED='+report.gameQaFailedCount);
  console.log('GAME_SCOPED_QA_NO_TEST='+report.gameQaMissingCount);
  console.log('GAME_SCOPED_QA_MERGE_READY='+report.mergeReady);
  for(const group of report.failureGroups)console.log('GAME_SCOPED_QA_FAILURE_GROUP='+group.signature+':'+group.gameIds.join(','));
  for(const r of report.results)console.log('GAME_SCOPED_QA='+r.gameId+':'+r.state);
  for(const r of report.results)for(const name of (r.failedSubtests||[]))
    console.log('GAME_SCOPED_QA_FAILED_SUBTEST='+r.gameId+':'+name);
  for(const r of report.results)for(const row of (r.failedReasons||[]))
    console.log('GAME_SCOPED_QA_FAILED_ASSERTION='+r.gameId+':'+row.name+':'+row.reason);
  if(sync){console.log('QA_SOURCE_SYNC_AFFECTED='+sync.affected.length);console.log('QA_SOURCE_SYNC_UNCOMMITTED='+sync.patches.length);console.log('QA_SOURCE_SYNC_SEMANTIC_REVIEW='+sync.semanticReviewRequired.length);}
  if(!report.pass||sync?.patches.length||(options['require-merge-ready']===true&&!report.mergeReady))process.exitCode=1;
}
if(process.argv[1]===fileURLToPath(import.meta.url))main();
