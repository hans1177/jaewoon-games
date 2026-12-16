// 파일명: tools/company-recovery-escalation.mjs
// 역할: 일반 작업큐와 시스템-AI 큐의 반복 실패/공통 병목을 복구큐로 자동 승격한다.

import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { normalizeRecoveryQueue, enqueueRecovery } from './company-recovery-queue.mjs';
import { discoverExistingRobloxGames } from './company-development-queue-reconcile.mjs';

const clean=v=>String(v??'').trim();
const uniq=xs=>[...new Set((xs||[]).map(clean).filter(Boolean))];
const VERIFIED_EXTERNAL_APPLICATION_FAILURE=/\b(?:VERIFIED_EXTERNAL_LEARNING_(?:MISSING|PARTIAL_APPLICATION|TRUNCATED|SILENTLY_IGNORED|NATIVE_SOURCE_STALE)|RAW_COMMERCIAL_EXPRESSION_COPY_DETECTED)\b/i;
function readJson(file,fallback={}){try{return JSON.parse(fs.readFileSync(file,'utf8'));}catch{return fallback;}}
function writeJson(file,value){fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,JSON.stringify(value,null,2)+'\n','utf8');}
function parseArgs(argv=process.argv.slice(2)){const out={};for(const raw of argv){if(!raw.startsWith('--'))continue;const body=raw.slice(2),at=body.indexOf('=');if(at<0)out[body]=true;else out[body.slice(0,at)]=body.slice(at+1);}return out;}
function evidenceSignature(task={}){
  const ev=uniq(task.evidence);
  // 보안 격리 신호는 새 복구 항목의 일반 실패 서명으로 덮어쓸 수 없다.
  if([task.failureSignature,task.blocker,task.lastOutcome,
    ...ev.filter(value=>/^(?:failure-cause:|failure-stage:|system-steward:failure-signature:|security-quarantine:)/i.test(value))]
    .some(value=>/\bRAW_COMMERCIAL_EXPRESSION_COPY_DETECTED\b/i.test(clean(value))))
    return 'RAW_COMMERCIAL_EXPRESSION_COPY_DETECTED';
  // 직전 게임 복구가 기록한 현재 실패 서명은 과거 failure-cause보다 우선한다.
  const currentSignature=clean(task.failureSignature);
  if(currentSignature)return currentSignature;
  // 실제 실패 서명만 허용한다. 외부 학습 후보/알고리즘 추천 문구는 복구 트리거가 아니다.
  const currentFanInMissing=clean(task.lastOutcome)==='FAN_IN_REVIEW_BLOCKED_REQUEUE'
    ?[...ev].reverse().find(x=>x.startsWith('package-review-missing:'))||'':'';
  const observed=[task.failureSignature,task.blocker,currentFanInMissing,task.lastOutcome,...[...ev].reverse()
    .filter(x=>/^(?:failure-cause:|failure-stage:|system-steward:failure-signature:)/i.test(x))].map(clean);
  for(const row of observed){
    const match=row.match(VERIFIED_EXTERNAL_APPLICATION_FAILURE);
    if(match)return match[0].toUpperCase();
  }
  const steward=[...ev].reverse().find(x=>x.startsWith('system-steward:failure-signature:'));
  if(steward)return clean(steward.slice('system-steward:failure-signature:'.length));
  const cause=[...ev].reverse().find(x=>x.startsWith('failure-cause:'));
  if(cause)return clean(cause.slice('failure-cause:'.length));
  return clean(task.blocker||task.lastOutcome);
}
function systemAiCohortKey(task={},signature=''){
  if(clean(signature)==='system-ai-infrastructure-contract-failed')return 'SHARED_SYSTEM_AI_INFRASTRUCTURE';
  const files=uniq(task.responsibleFiles).sort();
  return files.length?'RESPONSIBLE_FILES:'+files.join('|'):'TASK:'+clean(task.id);
}
function failureStage(task={}){
  const ev=uniq(task.evidence);
  if(clean(task.lastOutcome)==='FAN_IN_REVIEW_BLOCKED_REQUEUE'
    &&ev.some(x=>x.startsWith('package-review-missing:')&&VERIFIED_EXTERNAL_APPLICATION_FAILURE.test(x)))return'FAN_IN_REVIEW';
  // 재예약된 작업의 명시적인 현재 실패 단계는 누적된 과거 체크포인트보다 우선한다.
  if(clean(task.failureStage))return clean(task.failureStage);
  const recoveryExact=[...ev].reverse().find(x=>x.startsWith('recovery-exact-stage:'));
  if(recoveryExact)return clean(recoveryExact.slice('recovery-exact-stage:'.length));
  const explicit=[...ev].reverse().find(x=>x.startsWith('failure-stage:'));
  if(explicit)return clean(explicit.slice('failure-stage:'.length));
  return clean(task.currentStep||task.phase||task.blocker||'UNKNOWN_STAGE');
}
const CENTRAL_POLICY_FILES=new Set([
  'company-learning/platform-release-roadmap.json',
  'company-learning/company-architecture-map.json',
  'company-learning/company-log-map.json',
  'company-directive.json'
]);
function scopedExternalRepairEligible(task={}){
  const files=uniq(task.responsibleFiles).map(x=>x.replaceAll('\\','/').replace(/^\.\//,''));
  if(!files.length)return false;
  if(files.some(file=>CENTRAL_POLICY_FILES.has(file)))return false;
  if(task.protectedChange===true||task.requiresOwnerDecision===true||task.paidResourceRequired===true)return false;
  return true;
}
function gameRepairRoute(task={}){
  const target=clean(task.target).toLowerCase();
  const source=clean(task.sourceRoot).replaceAll('\\','/').replace(/^\.\//,'');
  const files=uniq(task.responsibleFiles).map(file=>file.replaceAll('\\','/').replace(/^\.\//,''));
  // System AI is read-only for game source. Preserve original Vibe worker authority.
  const gameSource=/^(web|roblox|unity|unreal|godot)-games\//.test(source)
    ||files.some(file=>/^(web|roblox|unity|unreal|godot)-games\//.test(file))
    ||['web','roblox','unity','unreal','godot'].includes(target);
  if(gameSource)return'VIBE2_VIBE3';
  return scopedExternalRepairEligible(task)?'SYSTEM_AI':'VIBE2_VIBE3';
}
function escalationRow({sourceQueue,task,signature,stage,blastRadius='single-task',relatedTaskIds=[]}){
  const exactExternalApplication=VERIFIED_EXTERNAL_APPLICATION_FAILURE.test(clean(signature));
  const gameSourceOwned=/^(?:web|roblox|unity|unreal|godot)-games\//.test(
    clean(task.sourceRoot).replaceAll('\\','/').replace(/^\.\//,''))
    ||uniq(task.responsibleFiles).some(file=>/^(?:web|roblox|unity|unreal|godot)-games\//.test(
      file.replaceAll('\\','/').replace(/^\.\//,'')));
  // System AI는 원인을 분류하고 복구를 예약한다. 게임 소스 변경은 기존 Vibe 게임 작업자가 수행한다.
  const route=sourceQueue==='system-ai'&&!gameSourceOwned?'SYSTEM_AI':gameRepairRoute(task);
  const sharedInfrastructure=sourceQueue==='system-ai'&&signature==='system-ai-infrastructure-contract-failed';
  // 실제 동일 작업의 복구 세대·명시적 반복 횟수만 사용한다.
  // portfolio relatedTaskIds 크기는 같은 오류의 재발 횟수가 아니다.
  const recurrenceCount=Math.max(1,...[task.recurrenceCount,task.recoveryGeneration]
    .map(Number).filter(value=>Number.isSafeInteger(value)&&value>=0));
  const responsibleFiles=sharedInfrastructure
    ?['tools/company-system-ai-worker.mjs','.github/workflows/company-system-ai-workers.yml','qa/company-system-ai-worker.test.mjs','qa/company-system-ai-supervision-loop.test.mjs']
    :uniq(task.responsibleFiles);
  const contextFiles=sharedInfrastructure
    ?uniq([...(task.contextFiles||[]),'company-learning/company-architecture-map.json','company-learning/company-log-map.json','company-learning/security-immune-system.json'])
    :uniq(task.contextFiles);
  return{
    priority:sharedInfrastructure||blastRadius.startsWith('shared-worker-contract')||blastRadius.startsWith('portfolio')?'critical':'high',
    sourceQueue,sourceTaskId:clean(task.id),gameId:clean(task.gameId),responsibleFiles,contextFiles,
    goal:sharedInfrastructure?'Repair the shared System AI worker infrastructure contract for the repeated failure signature, then rerun the exact failed worker stage without expanding writable scope.'
      :exactExternalApplication?clean(task.goal)+' Repair the exact verified external-learning application failure '+clean(signature)+' in existing assigned source; apply game-specific semantic mapping with actual source evidence, preserve verified checkpoints, and re-run the failed canonical stage. Never copy commercial code or assets.'
      :clean(task.goal),
    relatedTaskIds,
    failureStage:stage,failureSignature:signature,blastRadius,recurrenceCount,
    checkpoint:clean(task.candidateSha||task.sourceRevision||task.baseMainSha||task.reservedAt)||null,
    evidence:uniq([...(task.evidence||[]),...(exactExternalApplication?['system-ai-external-application-bottleneck:DETECTED','system-ai-external-application-repair-owner:'+route,'system-ai-external-application-signature:'+clean(signature)]:[]),'recovery-escalated-from:'+sourceQueue,'recovery-route:'+route,'primary-ai-collaboration:REQUESTED','primary-ai-collaboration-reason:'+(sharedInfrastructure?'SHARED_SYSTEM_AI_INFRASTRUCTURE':blastRadius.startsWith('portfolio')||blastRadius.startsWith('shared-worker-contract')?'COMMON_BOTTLENECK':'REPEATED_FAILURE_SIGNATURE'),'primary-ai-collaboration-task:'+clean(task.id),...(sharedInfrastructure?['shared-system-ai-infrastructure-repair:YES','representative-canary-required:YES']:[])]),
    recoveryOwner:route,
    recoveryStrategy:sharedInfrastructure
      ?'REPAIR_SHARED_SYSTEM_AI_INFRASTRUCTURE_WITH_ONE_CANARY_THEN_RELEASE_DEPENDENT_COHORT'
      :route==='VIBE2_VIBE3'
        ?'RESUME_EXACT_FAILED_GAME_STAGE_WITH_VIBE2_VIBE3_AND_PRESERVE_VERIFIED_CHECKPOINT'
        :'ASSIGN_SCOPED_IMPLEMENTATION_REPAIR_TO_SUPERVISED_SYSTEM_AI_CANDIDATE_AND_RERUN_EXACT_FAILED_CHECK',
    verificationPlan:sharedInfrastructure
      ?['node --check tools/company-system-ai-worker.mjs','node --test qa/company-system-ai-worker.test.mjs qa/company-system-ai-supervision-loop.test.mjs']
      :[
        'RERUN_EXACT_FAILED_STAGE',
        'INDEPENDENT_QA_WHEN_APPLICABLE',
        'REGRESSION_WHEN_APPLICABLE',
        'CONFIRM_FAILURE_SIGNATURE_NOT_RECURRING',
        ...(exactExternalApplication?['VERIFY_VERIFIED_EXTERNAL_LEARNING_DISPOSITIONS_AND_GAME_SPECIFIC_SEMANTIC_MAPPING','VERIFY_ACTUAL_OWNED_NATIVE_SOURCE_DELTA_AND_EXACT_STAGE_QA','PRESERVE_F0_F9_SECURITY_SAVE_BALANCE_AND_RELEASE_GATES']:[])
      ]
  };
}
// 배포 실패도 기존 복구 큐/작업자/QA로 돌린다. 별도 재배포 실행기는 만들지 않는다.
const DEPLOYMENT_WORKFLOWS=new Map([
  ['Vibe2 Candidate Release Gate',['WEB','.github/workflows/vibe2-candidate-release.yml']],
  ['Unity Web Development Floor',['UNITY_WEB','.github/workflows/unity-web-first-stage-build.yml']],
  ['Company DEVELOPMENT_CONFIRMED Roblox Private Runtime Candidate Deployment',['ROBLOX','.github/workflows/company-development-roblox-release-promotion.yml']],
  ['Company DEVELOPMENT_CONFIRMED Roblox Runtime',['ROBLOX','.github/workflows/company-development-roblox-runtime.yml']],
  ['Company DEVELOPMENT_CONFIRMED Roblox F0 Source Preflight',['ROBLOX','.github/workflows/company-development-roblox-headless-fast-mvp.yml']],
  ['Vibe2 Roblox Candidate Runtime',['ROBLOX','.github/workflows/vibe2-roblox-candidate-runtime.yml']],
  ['Vibe2 Roblox Candidate Result',['ROBLOX','.github/workflows/vibe2-roblox-candidate-result.yml']],
  ['Vibe2 Roblox Release Handoff',['ROBLOX','.github/workflows/vibe2-roblox-release-handoff.yml']],
  ['Magic Forest Static Play',['WEB','.github/workflows/magic-forest-pages.yml']],
  ['Devloop Studio Capture',['ROBLOX','.github/workflows/devloop-studio.yml']]
]);
function deploymentStepKey(value){
  return clean(value).toUpperCase().replace(/[^A-Z0-9]+/g,'_').replace(/^_+|_+$/g,'').slice(0,72)||'UNKNOWN';
}
function deploymentGameIds(catalogInput={},tasks=[]){
  const ids=[
    ...(Array.isArray(catalogInput.games)?catalogInput.games.map(row=>row?.id):[]),
    ...tasks.map(row=>row?.gameId)
  ];
  for(const root of ['web-games','unity-games','roblox-games']){
    try{ids.push(...fs.readdirSync(root,{withFileTypes:true}).filter(row=>row.isDirectory()).map(row=>row.name));}
    catch{/* A scoped test checkout may not contain every platform root. */}
  }
  return uniq(ids).filter(id=>/^[a-z0-9][a-z0-9-]*$/.test(id));
}
function deploymentSourceFiles(platform,gameId,linkedTask,diagnosticFiles=[]){
  if(!gameId)return[];
  const root=(platform==='UNITY_WEB'?'unity':platform.toLowerCase())+'-games/'+gameId;
  // Exception/compile source paths from the exact failed run take priority, but must exist inside this game.
  const diagnosed=uniq(diagnosticFiles).map(file=>file.replaceAll('\\','/'))
    .map(file=>file.startsWith('Assets/')?root+'/'+file:file)
    .filter(file=>file.startsWith(root+'/')&&!file.includes('..')&&/\.(?:cs|luau|lua|js|html)$/.test(file)
      &&fs.existsSync(file)&&fs.statSync(file).isFile());
  if(diagnosed.length)return diagnosed.slice(0,3);
  const linked=uniq(linkedTask?.responsibleFiles).filter(file=>file.startsWith(root+'/')&&!file.includes('..')&&fs.existsSync(file)&&fs.statSync(file).isFile());
  if(linked.length)return linked;
  if(platform==='WEB'){
    const file=root+'/index.html';
    return fs.existsSync(file)?[file]:[];
  }
  if(platform==='UNITY_WEB'){
    const dir=root+'/Assets/Scripts';
    if(!fs.existsSync(dir))return[];
    // Only one unambiguous canonical source can be selected without an original Vibe work lock.
    const files=fs.readdirSync(dir,{withFileTypes:true}).filter(entry=>entry.isFile()&&entry.name.endsWith('.cs')).map(entry=>dir+'/'+entry.name);
    return files.length===1?files:[];
  }
  if(platform==='ROBLOX'){
    // F0 source failures can span canonical server and client scripts; Work Lock and the causal
    // repair gate choose the actual responsible source after reproduction.
    const files=[root+'/server/Game.server.luau',root+'/client/Game.client.luau']
      .filter(file=>fs.existsSync(file)&&fs.statSync(file).isFile());
    return files;
  }
  return[];
}
export function escalateDeploymentFailure({event={},jobsInput={},gameQueueInput={},recoveryInput={},catalogInput={}}={}){
  const queue=normalizeRecoveryQueue(recoveryInput);
  const run=event?.workflow_run||event;
  // [실제 GitHub 실행명] run-name에는 게임 ID와 SHA가 붙는다.
  // 검증된 워크플로 경로·저장소·실행명·SHA가 모두 일치할 때만 canonical Studio로 분류한다.
  const runName=clean(run?.name);
  const studioLabel=/^Devloop Studio Capture · ([a-z0-9][a-z0-9-]*) · ([a-f0-9]{40})$/.exec(runName);
  const motionLabel=/^Devloop Studio Capture · common-motion · ([A-Z][A-Z0-9_]{0,63})$/.exec(runName);
  const motionAtom=motionLabel&&clean(run?.display_title)===runName&&clean(run?.head_branch)==='main'
    &&(clean(run?.event)==='workflow_dispatch'||(clean(run?.event)==='push'&&motionLabel[1]==='WALK'))?motionLabel[1]:'';
  const canonicalName=motionAtom||(studioLabel&&studioLabel[2]===clean(run?.head_sha).toLowerCase()
    &&clean(run?.display_title)===runName)?'Devloop Studio Capture':runName;
  const definition=DEPLOYMENT_WORKFLOWS.get(canonicalName);
  const repository=clean(run?.head_repository?.full_name||event?.repository?.full_name);
  const runId=Number(run?.id),attempt=Math.max(1,Math.floor(Number(run?.run_attempt)||1));
  const sha=clean(run?.head_sha).toLowerCase();
  if(!definition||clean(run?.path)!==definition[1]||repository!=='hans1177/jaewoon-games'
      ||clean(run?.conclusion)!=='failure'||!Number.isSafeInteger(runId)||runId<1||!/^[0-9a-f]{40}$/.test(sha)){
    return{queue,added:[],reactivated:[],ignored:'NOT_VERIFIED_CANONICAL_DEPLOYMENT_FAILURE'};
  }
  const [platform,workflowFile]=definition;
  const studio=canonicalName==='Devloop Studio Capture';
  // [공식 소스 인수] 누락된 기존 Rojo 게임은 허가된 기존 소스 인수 로직으로만 판정한다.
  const scopedCatalog=studio?discoverExistingRobloxGames(catalogInput).catalog:catalogInput;
  const studioMarkers=uniq(jobsInput.studioMarkers).filter(v=>
    /^STUDIO_QA_(?:GAME_ID|FAILURE_STAGE|FAILURE_SIGNATURE|SOURCE_FILE)=[A-Za-z0-9_./-]{1,160}$/.test(v));
  const studioValue=field=>clean(studioMarkers.find(v=>v.startsWith('STUDIO_QA_'+field+'='))?.slice(('STUDIO_QA_'+field+'=').length));
  const studioStage=['STUDIO_EXECUTION','STUDIO_GAME_RUNTIME','STUDIO_GAME_SOURCE'].includes(studioValue('FAILURE_STAGE'))?studioValue('FAILURE_STAGE'):'';
  const studioSignature=['STUDIO_SCRIPT_REPORTED_ERRORS','STUDIO_MCP_TOOL_TIMEOUT','STUDIO_SCREENSHOTS_MISSING',
    'STUDIO_OBSERVED_RUNTIME_WARNINGS','STUDIO_OBSERVED_SOURCE_RUNTIME_ERROR',
    'STUDIO_ASSET_AUDIT_FAILED','STUDIO_FEATURE_AUDIT_FAILED','STUDIO_FULL_AUDIT_INCOMPLETE',
    'STUDIO_SCREENSHOTS_INCOMPLETE','STUDIO_SCREENSHOT_INVALID_IMAGE',
    'STUDIO_MCP_PLAYCLIENT_UNREACHABLE','STUDIO_CAPTURE_STEP_MISSING',
    'STUDIO_RUNNER_DISK_EXHAUSTED','STUDIO_ARCHIVE_REPORT_FAILED','STUDIO_GRAPHICS_DEVICE_LOST'].includes(studioValue('FAILURE_SIGNATURE'))?studioValue('FAILURE_SIGNATURE'):'';
  const tasks=Array.isArray(gameQueueInput.tasks)?gameQueueInput.tasks:[];
  const failedJobs=(Array.isArray(jobsInput.jobs)?jobsInput.jobs:[]).filter(job=>clean(job?.conclusion)==='failure');
  const failedStep=failedJobs.flatMap(job=>(Array.isArray(job.steps)?job.steps:[])
    .filter(step=>clean(step?.conclusion)==='failure')
    .map(step=>({job:clean(job.name),step:clean(step.name)})))[0]
    ||(failedJobs.length?{job:clean(failedJobs[0].name),step:clean(failedJobs[0].name)}:{job:'UNKNOWN',step:'UNKNOWN'});
  if(motionAtom&&!failedJobs.length)return{queue,added:[],reactivated:[],ignored:'STUDIO_MOTION_FAILED_JOB_UNVERIFIED'};
  const stepKey=deploymentStepKey(failedStep.step);
  // Only strict machine markers extracted from the exact failed GitHub job may identify
  // a Unity compile/QA failure. The generic "repair requirement" step is ambiguous:
  // it can also be caused by a Cloudflare/PR publication failure.
  const markers=uniq(jobsInput.failureMarkers).filter(value=>
    /^UNITY_WEB_REPAIR_FAILURE_(?:STAGE|SIGNATURE)=[A-Za-z0-9_.:/-]{1,160}$/.test(value));
  const exactStage=motionAtom?(stepKey==='LAUNCH_STUDIO_RUN_SCRIPT_CAPTURE_FRAMES'?'STUDIO_EXECUTION':''):studio?studioStage:platform==='UNITY_WEB'
    ?clean(markers.find(value=>value.startsWith('UNITY_WEB_REPAIR_FAILURE_STAGE='))?.slice('UNITY_WEB_REPAIR_FAILURE_STAGE='.length)):'';
  const exactSignature=motionAtom?(stepKey==='LAUNCH_STUDIO_RUN_SCRIPT_CAPTURE_FRAMES'?'STUDIO_MOTION_CONVERSION_FAILED':''):studio?studioSignature:platform==='UNITY_WEB'
    ?clean(markers.find(value=>value.startsWith('UNITY_WEB_REPAIR_FAILURE_SIGNATURE='))?.slice('UNITY_WEB_REPAIR_FAILURE_SIGNATURE='.length)):'';
  const stage=exactStage||'DEPLOYMENT_'+platform+'_'+stepKey;
  const diagnostics=jobsInput.failureDiagnostics&&typeof jobsInput.failureDiagnostics==='object'?jobsInput.failureDiagnostics:{};
  const diagnosticClass=/^UNITY_(?:MISSING_COMPONENT|CSHARP_COMPILE|RUNTIME_EXCEPTION)$/.test(clean(diagnostics.classification))
    ?clean(diagnostics.classification):'';
  const signature=exactSignature&&!['REPAIR_REQUIRED','UNKNOWN'].includes(exactSignature)
    ?exactSignature:'WORKFLOW_FAILED_'+stepKey+(diagnosticClass?'_'+diagnosticClass:'');
  const known=deploymentGameIds(scopedCatalog,tasks);
  const title=clean(run?.display_title)+' '+clean(run?.head_branch);
  const matching=known.filter(id=>new RegExp('(^|[^a-z0-9_-])'+id+'(?=$|[^a-z0-9_-])','i').test(title));
  // [Studio 게임 식별] 신뢰할 수 있는 워크플로 제목과 실행 ID가 일치해야 한다.
  const studioGame=studioValue('GAME_ID');
  const gameId=motionAtom?'':studio
    ? (known.includes(studioGame)&&matching.length===1&&matching[0]===studioGame?studioGame:'')
    :clean(run?.name)==='Magic Forest Static Play'&&known.includes('fantasy-survival')
    ?'fantasy-survival':matching.length===1?matching[0]:'';
  const linkedTask=tasks.find(task=>clean(task.gameId)===gameId&&gameId
    &&(clean(task.candidateBranch)===clean(run.head_branch)
      ||[task.candidateSha,task.sourceRevision,task.baseSourceRevision].map(clean).includes(sha))
    &&uniq(task.responsibleFiles).length>0);
  const studioFile=studioValue('SOURCE_FILE');
  const studioSource=studio&&studioStage==='STUDIO_GAME_SOURCE'&&gameId
    &&studioFile.startsWith('roblox-games/'+gameId+'/')&&!studioFile.includes('..')
    &&/\.luau$/.test(studioFile)&&fs.existsSync(studioFile)&&fs.statSync(studioFile).isFile()
    ?studioFile:'';
  const sourceFailure=studio?Boolean(studioSource):
    diagnosticClass==='UNITY_MISSING_COMPONENT'||diagnosticClass==='UNITY_CSHARP_COMPILE'
    ||(exactStage
    ? !/(?:DEPLOY|PUBLISH|CLOUDFLARE|PAGES|PROMOTION|UPLOAD|RELEASE|BUILD_OR_READINESS|UNKNOWN)/.test(exactStage)
    : /(?:SOURCE|CSHARP|COMPILE|GAMEPLAY|BROWSER|INDEPENDENT_QA|STATIC_QA|REGRESSION|UNIT_TEST|F0_SOURCE)/.test(stepKey)
      &&!/(?:DEPLOY|PUBLISH|CLOUDFLARE|PAGES|PROMOTION|UPLOAD|OPEN_CLOUD|MAIN_MERGE|RELEASE)/.test(stepKey));
  const codeFiles=studio?(studioSource?[studioSource]:[])
    :sourceFailure?deploymentSourceFiles(platform,gameId,linkedTask,diagnostics.sourceFiles):[];
  const catalogGame=(Array.isArray(scopedCatalog.games)?scopedCatalog.games:[]).find(item=>clean(item?.id)===gameId);
  const productionClass=clean(catalogGame?.productionClass||linkedTask?.productionClass).toUpperCase();
  const releaseEligible=['RELEASE_CONFIRMED','DEVELOPMENT_CONFIRMED'].includes(productionClass);
  // [Studio 원인별 배치] 확인된 자산/기능 오류는 유일한 기존 Studio 자산 작업으로만 전달한다.
  const studioAssetTasks=studio&&studioStage==='STUDIO_GAME_RUNTIME'&&gameId
    &&['STUDIO_ASSET_AUDIT_FAILED','STUDIO_FEATURE_AUDIT_FAILED','STUDIO_OBSERVED_RUNTIME_WARNINGS'].includes(studioSignature)
    ?tasks.filter(task=>clean(task.gameId)===gameId&&clean(task.target).toLowerCase()==='roblox'
      &&task.assetProductionLane===true&&clean(task.id).includes('studio-evolution')
      &&(['queued','failed'].includes(clean(task.status).toLowerCase())
        // 완료 자산은 새로운 공식 main 실화면 실패와 정확한 검증 소스가 일치할 때만 다시 검수한다.
        ||(clean(task.status).toLowerCase()==='verified'
          &&studioSignature==='STUDIO_ASSET_AUDIT_FAILED'&&clean(run.head_branch)==='main'
          &&clean(task.sourceRevision).toLowerCase()===sha
          &&!uniq(task.evidence).includes('studio-qa-run:'+runId)
          &&!tasks.some(other=>['queued','running','blocked'].includes(clean(other.status).toLowerCase())
            &&uniq(other.dependencies).includes(clean(task.id)))))
      &&task.ownerDevelopmentHold!==true&&task.ownerDevelopmentStopped!==true
      &&task.requiresOwnerDecision!==true&&task.protectedChange!==true
      &&task.paidResourceRequired!==true&&task.securityReviewRequired!==true
      &&task.securityQuarantined!==true):[];
  const studioAssetTask=studioAssetTasks.length===1?studioAssetTasks[0]:null;
  const studioAssetRepair=Boolean(studioAssetTask)&&releaseEligible;
  const sourceRepair=(sourceFailure&&codeFiles.length>0&&releaseEligible)||studioAssetRepair;
  const owner=sourceRepair?'VIBE2_VIBE3':'SYSTEM_AI';
  const runMarker='deployment-failure-run:'+runId+':'+attempt;
  const sourceKey='deployment:'+workflowFile+':'+sha+':'+(motionAtom?'common-motion-'+motionAtom:gameId||'unresolved-run-'+runId);
  let sourceTaskId=sourceKey;
  const previous=queue.tasks.find(item=>item.sourceQueue==='deployment'&&item.sourceTaskId===sourceKey
    &&item.failureStage===stage&&item.failureSignature===signature);
  if(previous?.evidence?.includes(runMarker))return{queue,added:[],reactivated:[],ignored:'EXACT_WORKFLOW_ATTEMPT_ALREADY_INGESTED'};
  // A fresh failure must not silently reuse a previously verified repair as success.
  if(previous?.status==='verified'||previous?.status==='awaiting-primary-ai-review')sourceTaskId+=':new-'+runId+'-'+attempt;
  // [실패 안전] 게임 소스가 확인되지 않은 실행 오류는 게임 원본 자동 수정 금지.
  // [0건 배치 복구] 소스가 확정되지 않은 Studio 런타임 실패는 기존 실행기를
  // 검증·원인 추적 책임 파일로 지정한다. 게임 파일을 추정하거나 변경 권한을 부여하지 않는다.
  const responsibleFiles=studioAssetRepair?[]:sourceRepair?codeFiles:[workflowFile];
  const result=enqueueRecovery(queue,{
    sourceQueue:'deployment',sourceTaskId,gameId:gameId||null,relatedTaskIds:studioAssetRepair?[clean(studioAssetTask.id)]:sourceRepair&&linkedTask?[clean(linkedTask.id)]:[],
    responsibleFiles,contextFiles:uniq([workflowFile,...(motionAtom?['assets/roblox/common-motion-v1/RobloxCommonMotion.luau','assets/roblox/common-motion-v1/catalog.json','tools/company-development-roblox-studio-local-play.mjs']:[]),...(gameId?[(platform==='UNITY_WEB'?'unity':platform.toLowerCase())+'-games/'+gameId]:[])]),
    priority:'critical',failureStage:stage,failureSignature:signature,checkpoint:sha,
    blastRadius:sourceRepair?'game:'+gameId:'deployment-workflow:'+workflowFile,
    recoveryOwner:owner,
    goal:motionAtom?'Inspect the exact failed official Studio common-motion conversion '+motionAtom+' at source revision '+sha+' and run '+runId+'. Diagnose the existing capture workflow only; shared motion source is read-only context. If source repair is required, hand off the verified cause to the existing authorized asset development owner without granting source write authority here. Revalidate the identical motion atom after the verified repair, preserve hashes and N drive evidence, and never treat conversion as gameplay or release proof. Do not retry unchanged failing code.':(studioAssetRepair?'Inspect the actual archived Studio screenshots and model/feature checklist for run '+runId+', verify the failing asset responsibility within the existing assigned game task before changing it, then rerun the identical Studio scenario. ': '')
      +(studio&&!sourceRepair?(studioSignature==='STUDIO_RUNNER_DISK_EXHAUSTED'
        ?'The verified Studio checkout failed because the authenticated runner E drive has no writable space. Reclaim only known disposable old runner artifacts; preserve runner registration, existing git checkout, current work, game code and saves. Require at least 2 GB free on E before retrying checkout. Never retry the unchanged no-space checkout or mutate game source. '
        :'Studio runtime source is unresolved. Inspect the exact official Studio run and archived evidence first. The assigned workflow file is for diagnostic and capture-reliability repair only; do not treat unknown game source as an infrastructure defect, invent source files, or change gameplay to hide the failure. Preserve unresolved evidence for canonical Vibe game-source intake. '):'')+
      'Analyze the exact failed '+platform+' deployment stage '+stepKey+' for '+(gameId||'an unresolved game')+
      ' using the linked GitHub Actions run and failing job. Reproduce and identify the root cause, directly repair only verified responsible files, rerun the exact failed stage and relevant QA/regression, then resume the existing canonical build and deployment pipeline. Never bypass F0-F9, publication authority, security, saves, gameplay, or balance. Do not retry unchanged failing source.',
    recoveryStrategy:studioAssetRepair?'VIBE_EXISTING_STUDIO_ASSET_REPAIR_WITH_SCREENSHOT_QA_THEN_RECAPTURE'
      :sourceRepair?'VIBE_GAME_SOURCE_CAUSAL_REPAIR_EXACT_QA_THEN_CANONICAL_REDEPLOY'
      :'SYSTEM_AI_CANONICAL_DEPLOYMENT_INFRASTRUCTURE_CAUSAL_REPAIR_THEN_VERIFIED_REDEPLOY',
    verificationPlan:['IDENTIFY_EXACT_FAILURE_CAUSE',...(studioAssetRepair?['REVIEW_SAME_RUN_STUDIO_SCREENSHOT_CHECKS_AND_APPROVED_ASSETS']:[]),'VERIFY_RESPONSIBLE_SOURCE_MUTATION',
      'RERUN_EXACT_FAILED_STAGE','REVALIDATE_RELEVANT_QA_AND_REGRESSION',
      'CANONICAL_REDEPLOY_ONLY_AFTER_REQUIRED_RELEASE_GATES','VERIFY_ACTUAL_DEPLOYMENT_RESULT'],
    recurrenceCount:Math.max(1,Number(previous?.recurrenceCount||0)+1),
    evidence:uniq([runMarker,'deployment-workflow:'+workflowFile,'deployment-platform:'+platform,
      'deployment-game:'+(gameId||'UNRESOLVED'),'deployment-head-sha:'+sha,
      ...(motionAtom?['studio-motion-atom:'+motionAtom,'studio-motion-run:'+runId]:[]),
      ...(studio&&gameId?['studio-qa-run:'+runId,
        'studio-qa-checks:https://github.com/hans1177/jaewoon-games/blob/'+gameId+'-studio-frames/runs/'+runId+'/checks.json',
        'studio-qa-screenshots:https://github.com/hans1177/jaewoon-games/tree/'+gameId+'-studio-frames/runs/'+runId]:[]),
      ...(studioAssetRepair?['studio-asset-task:'+clean(studioAssetTask.id),
      ]:[]),
      'deployment-production-class:'+(releaseEligible?productionClass:'UNVERIFIED'),
      'deployment-failed-job:'+deploymentStepKey(failedStep.job),'deployment-failed-step:'+stepKey,
      ...(diagnosticClass?['deployment-causal-error:'+diagnosticClass]:[]),
      ...(exactStage?['deployment-confirmed-failure-stage:'+exactStage]:[]),
      ...(exactSignature?['deployment-confirmed-failure-signature:'+exactSignature]:[]),
      'deployment-run-url:https://github.com/hans1177/jaewoon-games/actions/runs/'+runId,
      'deployment-failure-triage:'+(sourceRepair?'SCOPED_GAME_SOURCE':'WORKFLOW_INFRASTRUCTURE_OR_UNRESOLVED_SOURCE'),
      'deployment-auto-redeploy:CANONICAL_VERIFIED_ONLY','deployment-release-gates:PRESERVED',
      'source-mutation-required:YES','primary-ai-collaboration:REQUESTED'])
  },{reactivateDispatched:true});
  return{queue:result.queue,added:result.added?[result.id]:[],
    reactivated:result.reactivated?[result.id]:[],ignored:null,gameId:gameId||null,owner,stage};
}

export function escalateRecoveryCandidates({gameQueueInput={},systemAiQueueInput={},recoveryInput={}}={}){
  let queue=normalizeRecoveryQueue(recoveryInput);const added=[],reactivated=[];
  const gameTasks=Array.isArray(gameQueueInput.tasks)?gameQueueInput.tasks:[];
  const sysTasks=Array.isArray(systemAiQueueInput.tasks)?systemAiQueueInput.tasks:[];
  const candidates=[];
  for(const task of gameTasks){
    const status=clean(task.status).toLowerCase();
    if(['done','completed','cancelled','verified'].includes(status))continue;
    const ev=uniq(task.evidence);
    const sig=evidenceSignature(task);
    if(sig==='RAW_COMMERCIAL_EXPRESSION_COPY_DETECTED')continue; // 보안 격리/검토 경로를 일반 자동 소스 수리로 대체하지 않는다.
    const externalApplication=VERIFIED_EXTERNAL_APPLICATION_FAILURE.test(sig);
    const exactQueuedFailure=externalApplication&&status==='queued'&&
      (VERIFIED_EXTERNAL_APPLICATION_FAILURE.test(clean(task.failureSignature||task.blocker))
        ||ev.some(x=>/^(?:failure-cause:|system-steward:failure-signature:)/i.test(x)&&VERIFIED_EXTERNAL_APPLICATION_FAILURE.test(x))
        ||(clean(task.lastOutcome)==='FAN_IN_REVIEW_BLOCKED_REQUEUE'
          &&ev.some(x=>x.startsWith('package-review-missing:')&&VERIFIED_EXTERNAL_APPLICATION_FAILURE.test(x))));
    const repeated=Number(task.recoveryGeneration||0)>0||ev.some(x=>x.startsWith('system-steward:retry-exhausted-regenerated:'))||status==='failed'||exactQueuedFailure;
    if(repeated&&sig)candidates.push({sourceQueue:'vibe2',task,signature:sig,stage:failureStage(task)});
  }
  for(const task of sysTasks){
    const status=clean(task.status).toLowerCase();
    if(['done','completed','cancelled','verified'].includes(status))continue;
    const blocker=clean(task.blocker),lastOutcome=clean(task.lastOutcome);
    if(/^shared-signature-canary-pending:/i.test(blocker))continue;
    if(blocker==='system-ai-duplicate-repair-superseded'||lastOutcome==='SUPERSEDED_DUPLICATE_WORK')continue;
    const repeated=Number(task.retries||0)>=2||status==='failed';
    const sig=evidenceSignature(task)||clean(blocker||lastOutcome);
    if(sig==='RAW_COMMERCIAL_EXPRESSION_COPY_DETECTED')continue;
    const exactQueuedFailure=status==='queued'&&VERIFIED_EXTERNAL_APPLICATION_FAILURE.test(sig)&&
      VERIFIED_EXTERNAL_APPLICATION_FAILURE.test(clean(task.failureSignature||task.blocker));
    if((repeated||exactQueuedFailure)&&sig)candidates.push({sourceQueue:'system-ai',task,signature:sig,stage:failureStage(task)});
  }
  const grouped=new Map();
  for(const row of candidates){
    // 외부 학습 적용 실패는 게임별 책임 파일 단위로 분리해 타 게임 작업을 한 canary로 묶지 않는다.
    const externalScope=VERIFIED_EXTERNAL_APPLICATION_FAILURE.test(row.signature)
      ?'|GAME_SCOPE:'+clean(row.task.gameId)+'|FILES:'+uniq(row.task.responsibleFiles).sort().join('|')
      :'';
    // Game recovery is checkpoint-local. Matching text alone never proves a shared-source defect.
    const gameScope=row.sourceQueue==='vibe2'
      ?'|GAME:'+clean(row.task.gameId||row.task.sourceRoot||row.task.id)
        +'|ROOT:'+clean(row.task.sourceRoot)
        +'|FILES:'+uniq(row.task.responsibleFiles).sort().join('|')
        +'|STAGE:'+clean(row.stage)
      :'';
    const key=row.sourceQueue+'|'+row.signature+(gameScope||externalScope||'|'+systemAiCohortKey(row.task,row.signature));
    if(!grouped.has(key))grouped.set(key,[]);
    grouped.get(key).push(row);
  }
  const handled=new Set();
  for(const rows of grouped.values()){
    if(rows.length<2)continue;
    const first=rows[0],ids=rows.map(x=>clean(x.task.id)).filter(Boolean);
    const result=enqueueRecovery(queue,escalationRow({
      sourceQueue:first.sourceQueue,task:first.task,signature:first.signature,stage:first.stage,
      blastRadius:(first.sourceQueue==='system-ai'?'shared-worker-contract:':'portfolio:')+rows.length,relatedTaskIds:ids
    }),{reactivateDispatched:rows.some(x=>clean(x.task.status).toLowerCase()==='failed')});
    queue=result.queue;if(result.added)added.push(result.id);if(result.reactivated)reactivated.push(result.id);rows.forEach(x=>handled.add(x.sourceQueue+'|'+clean(x.task.id)));
  }
  for(const row of candidates){
    if(handled.has(row.sourceQueue+'|'+clean(row.task.id)))continue;
    const result=enqueueRecovery(queue,escalationRow({sourceQueue:row.sourceQueue,task:row.task,signature:row.signature,stage:row.stage}),{reactivateDispatched:clean(row.task.status).toLowerCase()==='failed'});
    queue=result.queue;if(result.added)added.push(result.id);if(result.reactivated)reactivated.push(result.id);
  }
  return{queue,added,reactivated};
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
  const args=parseArgs();
  const recoveryFile=clean(args.recovery)||'.vibe2/recovery-queue.json';
  const gameQueueInput=readJson(clean(args.queue)||'.vibe2/queue.json',{tasks:[]});
  const initialRecovery=readJson(recoveryFile,{tasks:[]});
  const deployment=clean(args['deployment-event'])
    ?escalateDeploymentFailure({
      event:readJson(clean(args['deployment-event']),{}),
      jobsInput:readJson(clean(args['deployment-jobs']),{jobs:[]}),
      gameQueueInput,
      recoveryInput:initialRecovery,
      catalogInput:readJson(clean(args.catalog)||'game-catalog.json',{games:[]})
    })
    :{queue:initialRecovery,added:[],reactivated:[],ignored:'NO_DEPLOYMENT_EVENT'};
  const result=escalateRecoveryCandidates({
    gameQueueInput,
    systemAiQueueInput:readJson(clean(args['system-ai'])||'.vibe2/system-ai-queue.json',{tasks:[]}),
    recoveryInput:deployment.queue
  });
  writeJson(recoveryFile,result.queue);
  console.log('RECOVERY_ESCALATION_ADDED='+result.added.length);
  console.log('RECOVERY_ESCALATION_REACTIVATED='+result.reactivated.length);
  console.log('DEPLOYMENT_RECOVERY_ADDED='+deployment.added.length);
  console.log('DEPLOYMENT_RECOVERY_REACTIVATED='+deployment.reactivated.length);
  console.log('DEPLOYMENT_RECOVERY_TRIAGE='+(deployment.ignored||((deployment.owner||'UNKNOWN')+':'+(deployment.gameId||'UNRESOLVED'))));
}
