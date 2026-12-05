// 파일명: tools/company-system-ai-queue.mjs
// 역할: 총괄이 외부 무료 AI에 배정한 시스템 작업을 충돌 없이 예약하고 결과를 감독 대기로 모은다.

import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { isSafeSecurityRepairFile } from './company-recovery-queue.mjs';
import { classifySystemAiFailure } from './company-system-ai-failure-classifier.mjs';

const clean=v=>String(v??'').trim();
const unique=xs=>[...new Set((xs||[]).map(clean).filter(Boolean))];
const now=()=>new Date().toISOString();
export const PRIMARY_AI_SECURITY_RECOVERY_ASSIGN_DECISION='PRIMARY_AI_SECURITY_RECOVERY_ASSIGN=APPROVE';
export const PRIMARY_AI_SECURITY_RECOVERY_REVIEW_PASS='PRIMARY_AI_SECURITY_RECOVERY_REVIEW=PASS';
export const PRIMARY_AI_SECURITY_RECOVERY_REVIEW_REWORK='PRIMARY_AI_SECURITY_RECOVERY_REVIEW=REWORK';
function securityRecoveryRepairFiles(rec={}){
  return unique([...(rec.evidence||[]),...(rec.dispatchEvidence||[])]
    .map(clean)
    .filter(x=>x.startsWith('security-repair-file:')||x.startsWith('primary-ai-repair-file:'))
    .map(x=>clean(x.slice(x.indexOf(':')+1)))
    .filter(isSafeSecurityRepairFile));
}

function readJson(file,fallback={}){try{return JSON.parse(fs.readFileSync(file,'utf8'));}catch{return fallback;}}
function writeJson(file,value){fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,JSON.stringify(value,null,2)+'\n','utf8');}
export function ownerExclusiveSystemAiGameIds(roadmap={}){
  return unique(roadmap?.ownerCanonicalRules?.ownerExclusiveDevelopment?.gameIds);
}
function parseArgs(argv=process.argv.slice(2)){const out={};for(const raw of argv){if(!raw.startsWith('--'))continue;const body=raw.slice(2),at=body.indexOf('=');if(at<0)out[body]=true;else out[body.slice(0,at)]=body.slice(at+1);}return out;}
function normalizeTask(row={}){
  const retryPolicy=clean(row.retryPolicy).toUpperCase()==='UNLIMITED_CAUSAL_REPAIR'?'UNLIMITED_CAUSAL_REPAIR':'BOUNDED_RETRY';
  return{
    id:clean(row.id),status:clean(row.status)||'queued',priority:clean(row.priority)||'normal',
    department:clean(row.department)||null,taskType:clean(row.taskType)||null,gameId:clean(row.gameId)||null,
    jointDecisionRequired:row.jointDecisionRequired===true,
    goal:clean(row.goal),responsibleFiles:unique(row.responsibleFiles),contextFiles:unique(row.contextFiles),
    focusPatterns:row.focusPatterns&&typeof row.focusPatterns==='object'?row.focusPatterns:{},
    acceptanceCriteria:unique(row.acceptanceCriteria),verificationCommands:unique(row.verificationCommands),
    dependencies:unique(row.dependencies),relatedTaskIds:unique(row.relatedTaskIds),blockedTaskIds:unique(row.blockedTaskIds),
    retries:Math.max(0,Number(row.retries||0)),recurrenceCount:Math.max(0,Number(row.recurrenceCount||0)),
    failureStage:clean(row.failureStage)||null,failureSignature:clean(row.failureSignature)||null,failureClass:clean(row.failureClass)||null,
    handoffCount:Math.max(0,Number(row.handoffCount||0)),previousReservationId:clean(row.previousReservationId)||null,
    blastRadius:clean(row.blastRadius)||null,knownGoodRevision:clean(row.knownGoodRevision||row.knownGoodSourceRevision)||null,
    repairRisk:Math.max(0,Math.min(10,Number(row.repairRisk??1)||0)),
    sourceMutationRequired:row.sourceMutationRequired===true,sourceMutationBaseline:clean(row.sourceMutationBaseline)||null,
    retryPolicy,maxRetries:retryPolicy==='UNLIMITED_CAUSAL_REPAIR'?null:Math.max(0,Math.min(5,Number(row.maxRetries??2))),reservationId:clean(row.reservationId)||null,
    reservedAt:clean(row.reservedAt)||null,candidateBranch:clean(row.candidateBranch)||null,
    pullRequestUrl:clean(row.pullRequestUrl)||null,lastOutcome:clean(row.lastOutcome)||null,
    blocker:clean(row.blocker)||null,evidence:unique(row.evidence),supervisorReviewRequired:row.supervisorReviewRequired!==false,
    impactScore:Number.isFinite(Number(row.impactScore))?Number(row.impactScore):null,
    impactComponents:row.impactComponents&&typeof row.impactComponents==='object'?row.impactComponents:null,
    createdAt:clean(row.createdAt)||now(),updatedAt:clean(row.updatedAt)||now()
  };
}
// [공용 검사 회수 기록] 작업 큐 정규화 과정에서도 검증된 처리 기록을 보존한다.
// 기존 보고서 보관 기간과 동일한 7일, 최대 4096건으로 제한한다.
export function normalizeQaAssignmentReceipts(input=[],at=Date.now()){
  const rows=new Map();
  for(const row of Array.isArray(input)?input:[]){
    const runId=clean(row?.runId),head=clean(row?.head),created=Date.parse(row?.createdAt);
    if(!/^\d+$/.test(runId)||!/^[a-f0-9]{40}$/.test(head)||!Number.isFinite(created)||created<at-7*86400000||created>at+60000)continue;
    rows.set(runId+':'+head,{runId,head,createdAt:new Date(created).toISOString()});
  }
  return [...rows.values()].sort((a,b)=>a.createdAt.localeCompare(b.createdAt)||a.runId.localeCompare(b.runId)).slice(-4096);
}
export function normalizeSystemAiQueue(input={}){
  const qaAssignmentReceipts=normalizeQaAssignmentReceipts(input.qaAssignmentReceipts);
  return{version:1,kind:'company-system-ai-queue',policy:'PRIMARY_AI_SUPERVISED_FREE_EXTERNAL_AI_SYSTEM_WORK',
    worker:'tools/company-system-ai-worker.mjs',tasks:(input.tasks||[]).map(normalizeTask),
    ...(qaAssignmentReceipts.length?{qaAssignmentReceipts}:{})};
}
function rank(p){return({critical:4,high:3,normal:2,low:1})[clean(p).toLowerCase()]||2;}
function failureSignatureOf(task={}){
  const explicit=clean(task.failureSignature);
  if(explicit)return explicit;
  const evidence=unique(task.evidence);
  for(const prefix of ['shared-signature:','system-steward:failure-signature:','failure-cause:']){
    const row=[...evidence].reverse().find(x=>x.startsWith(prefix));
    if(row)return clean(row.slice(prefix.length));
  }
  return clean(task.blocker||task.lastOutcome)||null;
}
function numericEvidence(task={},prefix=''){
  const row=[...unique(task.evidence)].reverse().find(x=>x.startsWith(prefix));
  const value=Number(row?clean(row.slice(prefix.length)):NaN);
  return Number.isFinite(value)?value:null;
}
function stableRepairFailureSignature(task={}){
  const signature=clean(task.failureSignature);
  return /^shared-signature-canary-pending:/i.test(signature)?'':signature;
}
export function systemAiRepairWorkIdentity(task={}){
  if(clean(task.taskType).toLowerCase()!=='bottleneck-repair')return null;
  const responsibleFiles=unique(task.responsibleFiles).sort();
  if(!responsibleFiles.length||!clean(task.goal))return null;
  return JSON.stringify({
    department:clean(task.department).toLowerCase(),
    taskType:'bottleneck-repair',
    gameId:clean(task.gameId),
    goal:clean(task.goal).replace(/\s+/g,' '),
    responsibleFiles,
    acceptanceCriteria:unique(task.acceptanceCriteria).sort(),
    verificationCommands:unique(task.verificationCommands).sort(),
    sourceMutationRequired:task.sourceMutationRequired===true,
    sourceMutationBaseline:clean(task.sourceMutationBaseline),
    knownGoodRevision:clean(task.knownGoodRevision),
    failureClass:clean(task.failureClass).toUpperCase(),
    failureStage:clean(task.failureStage).toUpperCase(),
    failureSignature:stableRepairFailureSignature(task)
  });
}
function duplicateRepairIdentity(task={}){
  if(clean(task.status).toLowerCase()!=='queued')return null;
  return systemAiRepairWorkIdentity(task);
}
function verifiedCompletedRepairIdentity(task={}){
  if(clean(task.status).toLowerCase()!=='done'||task.sourceMutationRequired!==true||!clean(task.sourceMutationBaseline))return null;
  const evidence=unique(task.evidence);
  const verified=clean(task.lastOutcome)==='PRIMARY_AI_ACCEPTED'
    ||clean(task.lastOutcome)==='DETERMINISTIC_CURRENT_MAIN_SATISFIED'
    ||evidence.includes('primary-ai-review:PASS')
    ||evidence.includes('deterministic-current-main-satisfied');
  return verified?systemAiRepairWorkIdentity(task):null;
}
export function coalesceQueuedSystemAiDuplicateRepairs(queueInput,{at=Date.now()}={}){
  const queue=normalizeSystemAiQueue(queueInput);
  const historicalCanonicalByDuplicate=new Map();
  for(const task of queue.tasks){
    const evidence=unique(task.evidence);
    const row=[...evidence].reverse().find(x=>x.startsWith('system-ai-duplicate-repair-superseded-by:'));
    const target=row?clean(row.slice('system-ai-duplicate-repair-superseded-by:'.length)):'';
    if(target)historicalCanonicalByDuplicate.set(clean(task.id),target);
  }

  const completedByIdentity=new Map();
  for(const task of queue.tasks){
    const identity=verifiedCompletedRepairIdentity(task);
    if(!identity)continue;
    const prior=completedByIdentity.get(identity);
    if(!prior||clean(prior.updatedAt).localeCompare(clean(task.updatedAt))<0)completedByIdentity.set(identity,task);
  }

  const completedReuseByDuplicate=new Map();
  for(const task of queue.tasks){
    const identity=duplicateRepairIdentity(task);
    if(!identity||!clean(task.sourceMutationBaseline))continue;
    const completed=completedByIdentity.get(identity);
    if(completed)completedReuseByDuplicate.set(clean(task.id),clean(completed.id));
  }

  const groups=new Map();
  for(const task of queue.tasks){
    const identity=duplicateRepairIdentity(task);
    if(!identity||completedReuseByDuplicate.has(clean(task.id)))continue;
    if(!groups.has(identity))groups.set(identity,[]);
    groups.get(identity).push(task);
  }

  const canonicalByDuplicate=new Map([...historicalCanonicalByDuplicate,...completedReuseByDuplicate]),canonicalMeta=new Map(),newlySuperseded=new Set(completedReuseByDuplicate.keys());
  const completedReused=completedReuseByDuplicate.size;
  let coalesced=completedReused;
  for(const rows of groups.values()){
    if(rows.length<2)continue;
    const ordered=[...rows].sort((a,b)=>rank(b.priority)-rank(a.priority)
      ||Number(b.impactScore||0)-Number(a.impactScore||0)
      ||clean(a.createdAt).localeCompare(clean(b.createdAt))
      ||clean(a.id).localeCompare(clean(b.id)));
    const canonical=ordered[0],duplicates=ordered.slice(1);
    for(const row of duplicates){
      canonicalByDuplicate.set(row.id,canonical.id);
      newlySuperseded.add(row.id);
    }
    canonicalMeta.set(canonical.id,{
      duplicateIds:duplicates.map(x=>x.id),
      recurrenceCount:Math.max(canonical.recurrenceCount||0,...rows.map(x=>Number(x.recurrenceCount||0)))+duplicates.length
    });
    coalesced+=duplicates.length;
  }

  const stamp=new Date(at).toISOString();
  const canonicalFor=id=>{
    let current=clean(id),guard=0;
    while(canonicalByDuplicate.has(current)&&guard++<queue.tasks.length)current=canonicalByDuplicate.get(current);
    return current;
  };
  const taskById=new Map(queue.tasks.map(task=>[clean(task.id),task]));
  const sharedInfrastructureRepair=task=>unique(task?.evidence).includes('shared-system-ai-infrastructure-repair:YES');
  let rewired=0,scopeReconciled=0;
  const tasks=queue.tasks.map(task=>{
    const supersededBy=newlySuperseded.has(task.id)?canonicalByDuplicate.get(task.id):null;
    if(supersededBy){
      const completedReuse=completedReuseByDuplicate.has(clean(task.id));
      return{
        ...task,
        status:'cancelled',
        blocker:completedReuse?'system-ai-completed-repair-reused':'system-ai-duplicate-repair-superseded',
        lastOutcome:completedReuse?'SUPERSEDED_VERIFIED_COMPLETED_REPAIR':'SUPERSEDED_DUPLICATE_WORK',
        reservationId:null,
        reservedAt:null,
        updatedAt:stamp,
        evidence:unique([
          ...(task.evidence||[]),
          'system-ai-duplicate-repair-coalesced:YES',
          'system-ai-duplicate-repair-superseded-by:'+canonicalFor(supersededBy),
          ...(completedReuse?['system-ai-completed-exact-repair-reused:YES']:[]),
          'retry-budget-consumed:NO',
          'learning-penalty:NO'
        ])
      };
    }

    const remappedDependencies=unique((task.dependencies||[]).map(canonicalFor).filter(id=>id!==task.id));
    const validDependencies=remappedDependencies.filter(id=>{
      const dep=taskById.get(id);
      if(!dep||clean(dep.taskType).toLowerCase()!=='bottleneck-repair')return true;
      if(sharedInfrastructureRepair(dep))return true;
      return overlap(task,dep);
    });
    const scopeRemoved=validDependencies.length!==remappedDependencies.length;
    const blockerMatch=clean(task.blocker).match(/^shared-signature-canary-pending:(.+)$/i);
    const blockerCanonical=blockerMatch?canonicalFor(blockerMatch[1]):null;
    const blockerTarget=blockerCanonical?taskById.get(blockerCanonical):null;
    const blockerScopeValid=!blockerMatch||!blockerTarget||sharedInfrastructureRepair(blockerTarget)||overlap(task,blockerTarget);
    const nextBlocker=blockerMatch&&!blockerScopeValid?null:(blockerMatch&&blockerCanonical?('shared-signature-canary-pending:'+blockerCanonical):task.blocker);
    const dependencyRewired=JSON.stringify(validDependencies)!==JSON.stringify(unique(task.dependencies||[]))
      ||nextBlocker!==task.blocker;
    const meta=canonicalMeta.get(task.id);
    if(!meta&&!dependencyRewired)return task;
    if(dependencyRewired)rewired+=1;
    if(scopeRemoved||!blockerScopeValid)scopeReconciled+=1;
    return{
      ...task,
      dependencies:validDependencies,
      blocker:nextBlocker,
      ...(meta?{
        recurrenceCount:meta.recurrenceCount,
        relatedTaskIds:unique([...(task.relatedTaskIds||[]),...meta.duplicateIds])
      }:{}),
      updatedAt:stamp,
      evidence:unique([
        ...(task.evidence||[]),
        ...(meta?['system-ai-duplicate-repair-coalesced:YES','system-ai-coalesced-count:'+(meta.duplicateIds.length+1)]:[]),
        ...(dependencyRewired?['system-ai-duplicate-dependency-rewired:YES']:[]),
        ...((scopeRemoved||!blockerScopeValid)?['system-ai-cross-scope-canary-dependency-removed:YES']:[])
      ])
    };
  });
  if(!coalesced&&!rewired&&!scopeReconciled)return{queue,coalesced:0,groups:0,rewired:0,scopeReconciled:0,completedReused:0};
  return{queue:{...queue,tasks},coalesced,groups:canonicalMeta.size,rewired,scopeReconciled,completedReused};
}
export function systemAiImpactProfile(taskInput={},queueInput={tasks:[]},{at=Date.now()}={}){
  const task=normalizeTask(taskInput);
  const signature=failureSignatureOf(task);
  // 우선순위: 다른 작업의 본문·검증 명령·전체 근거를 반복 복사하지 않고 의존성과 실패 식별만 읽는다.
  const live=(queueInput.tasks||[])
    .filter(x=>!['done','completed','cancelled','verified'].includes(clean(x.status).toLowerCase()))
    .map(x=>({id:clean(x.id),dependencies:unique(x.dependencies),failureSignature:clean(x.failureSignature),
      evidence:x.evidence,blocker:clean(x.blocker),lastOutcome:clean(x.lastOutcome)}));
  // HEFT-inspired critical-path priority with unit task costs (no invented runtime estimates).
  // Topcuoglu et al., IEEE TPDS 2002, doi:10.1109/71.993206.
  // Reach only recorded dependencies; preserve cycle safety and existing task authority.
  const dependentMap=new Map(live.map(x=>[x.id,[]]));
  for(const child of live){
    for(const dependency of child.dependencies||[]){
      if(dependency!==child.id&&dependentMap.has(dependency))dependentMap.get(dependency).push(child.id);
    }
  }
  const directDependents=dependentMap.get(task.id)||[];
  const transitiveDependents=new Set(),visited=new Set([task.id]);
  let frontier=[task.id],breadthDepth=0;
  while(frontier.length){
    const next=[];
    for(const parentId of frontier){
      for(const childId of dependentMap.get(parentId)||[]){
        if(visited.has(childId))continue;
        visited.add(childId);
        transitiveDependents.add(childId);
        next.push(childId);
      }
    }
    if(next.length)breadthDepth++;
    frontier=next;
  }
  // Kahn longest-path DP: a converging downstream node must retain its longest
  // upstream chain, not merely the earliest breadth-first visit.
  const reachableIds=[task.id,...transitiveDependents];
  const incoming=new Map(reachableIds.map(id=>[id,0]));
  for(const id of reachableIds){
    for(const childId of dependentMap.get(id)||[]){
      if(childId!==task.id&&incoming.has(childId))incoming.set(childId,incoming.get(childId)+1);
    }
  }
  const depths=new Map([[task.id,0]]),readyIds=[task.id];
  for(let index=0;index<readyIds.length;index++){
    const parentId=readyIds[index],parentDepth=depths.get(parentId)||0;
    for(const childId of dependentMap.get(parentId)||[]){
      if(childId===task.id||!incoming.has(childId))continue;
      depths.set(childId,Math.max(depths.get(childId)||0,parentDepth+1));
      const remaining=incoming.get(childId)-1;
      incoming.set(childId,remaining);
      if(remaining===0)readyIds.push(childId);
    }
  }
  // Invalid cyclic dependencies cannot execute; keep scoring finite and
  // preserve the observed breadth-depth floor without inventing runtime costs.
  const criticalPathDepth=Math.max(breadthDepth,...depths.values());
  const signatureCohort=signature?live.filter(x=>x.id!==task.id&&failureSignatureOf(x)===signature).map(x=>x.id):[];
  const explicitCohort=Math.max(0,Number(numericEvidence(task,'cohort-size:')??0));
  const blockedIds=unique([...(task.blockedTaskIds||[]),...(task.relatedTaskIds||[]),...transitiveDependents,...signatureCohort]);
  const blockedTaskCount=Math.max(blockedIds.length,Math.max(0,explicitCohort-1));
  const recurrenceCount=Math.max(task.recurrenceCount||0,task.retries||0,signatureCohort.length);
  const dependencyCentrality=Math.max(directDependents.length,task.relatedTaskIds?.length||0);
  const createdMs=Date.parse(task.createdAt);
  const ageHours=Number.isFinite(createdMs)?Math.max(0,Math.min(168,(at-createdMs)/3600000)):0;
  const severity=rank(task.priority);
  const repairRisk=Math.max(0,Math.min(10,Number(task.repairRisk||0)));
  // [바이브 5.9 작업 우선순위] 실제 관문 장애와 정책 대조가 확인된 검사 복구만 가중한다.
  // 단순 검사 확장·미검증 주장에는 가중하지 않으며 기존 의존성/위험/명시 배정 순서는 유지한다.
  const verifiedQaPriority=task.taskType==='qa-contract-repair'
    &&Boolean(task.failureStage&&signature)
    &&task.evidence.includes('qa-contract-drift:VERIFIED')
    &&task.evidence.includes('current-policy-implementation-agreement:PASS')
    &&transitiveDependents.size>0?180:0;
  const score=Math.max(0,Math.round(
    severity*100+verifiedQaPriority+
    Math.min(50,blockedTaskCount)*28+
    Math.min(20,recurrenceCount)*22+
    Math.min(50,dependencyCentrality)*16+
    Math.min(20,criticalPathDepth)*8+
    ageHours*0.75-
    repairRisk*24
  ));
  return{
    score,
    signature,
    commonBottleneck:Boolean(signature&&(signatureCohort.length>0||explicitCohort>1||task.relatedTaskIds?.length>1||task.blockedTaskIds?.length>1)),
    blockedTaskCount,
    blockedTaskIds:blockedIds,
    transitiveBlockedTaskCount:transitiveDependents.size,
    criticalPathDepth,
    recurrenceCount,
    dependencyCentrality,
    ageHours:Number(ageHours.toFixed(2)),
    severity,
    repairRisk,
    cohortSize:Math.max(1,signatureCohort.length+1,explicitCohort,blockedTaskCount+1),
    components:{severity,verifiedQaPriority,blockedTaskCount,recurrenceCount,dependencyCentrality,criticalPathDepth,transitiveBlockedTaskCount:transitiveDependents.size,ageHours:Number(ageHours.toFixed(2)),repairRisk}
  };
}
function overlap(a,b){const s=new Set(a.responsibleFiles||[]);return (b.responsibleFiles||[]).some(x=>s.has(x));}
function dependencyReady(task,queue){
  const byId=new Map(queue.tasks.map(x=>[x.id,x]));
  return (task.dependencies||[]).every(id=>byId.get(id)?.status==='done');
}
export function reclaimStaleSystemAiReservations(queueInput,{leaseMinutes=30,at=Date.now()}={}){
  const queue=normalizeSystemAiQueue(queueInput),stamp=new Date(at).toISOString();
  const leaseMs=Math.max(1,Number(leaseMinutes)||30)*60*1000;
  let reclaimed=0;
  const tasks=queue.tasks.map(task=>{
    if(task.status!=='running')return task;
    const missingReservation=!clean(task.reservationId);
    const reservedMs=Date.parse(clean(task.reservedAt)||clean(task.updatedAt));
    const expired=Number.isFinite(reservedMs)&&(at-reservedMs)>=leaseMs;
    if(!missingReservation&&!expired)return task;
    reclaimed+=1;
    const priorReservation=clean(task.reservationId)||null;
    return{
      ...task,
      status:'queued',
      blocker:'stale-system-ai-reservation-reclaimed',
      previousReservationId:priorReservation,
      handoffCount:Math.max(0,Number(task.handoffCount||0))+1,
      reservationId:null,
      reservedAt:null,
      updatedAt:stamp,
      evidence:unique([
        ...(task.evidence||[]),
        'system-ai-stale-reservation-reclaimed:YES',
        missingReservation?'stale-reservation-cause:MISSING_RESERVATION_ID':'stale-reservation-cause:LEASE_EXPIRED',
        'system-ai-handoff-state:STALE_RECLAIM',
        ...(priorReservation?['system-ai-handoff-from-reservation:'+priorReservation]:[]),
        'system-ai-handoff-to-reservation:PENDING',
        'system-ai-exact-checkpoint-resume:YES',
        'retry-budget-consumed:NO',
        'learning-penalty:NO'
      ])
    };
  });
  return{queue:{...queue,tasks},reclaimed};
}
export function assignSecurityRecovery(queueInput,recoveryInput,{recoveryId='',decision=''}={}){
  const queue=normalizeSystemAiQueue(queueInput);
  const recovery={...recoveryInput,tasks:(recoveryInput.tasks||[]).map(x=>({...x}))};
  if(clean(decision)!==PRIMARY_AI_SECURITY_RECOVERY_ASSIGN_DECISION)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_EXPLICIT_APPROVAL_REQUIRED');
  const id=clean(recoveryId);
  if(!id)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_ID_REQUIRED');
  const rec=recovery.tasks.find(x=>clean(x.id)===id);
  if(!rec)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_NOT_FOUND:'+id);
  if(clean(rec.status)!=='blocked-primary-ai-assignment-required')throw new Error('SYSTEM_AI_SECURITY_RECOVERY_NOT_ASSIGNABLE:'+id+':'+clean(rec.status));
  if(clean(rec.sourceQueue).toLowerCase()!=='security'||clean(rec.recoveryOwner).toUpperCase()!=='SYSTEM_AI')throw new Error('SYSTEM_AI_SECURITY_RECOVERY_ROUTE_INVALID:'+id);
  const responsibleFiles=securityRecoveryRepairFiles(rec);
  if(!responsibleFiles.length)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_SAFE_SCOPE_REQUIRED:'+id);
  const taskId=clean(rec.sourceTaskId);
  if(!taskId)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_SOURCE_TASK_REQUIRED:'+id);
  if(queue.tasks.some(x=>clean(x.id)===taskId))throw new Error('SYSTEM_AI_SECURITY_RECOVERY_TASK_EXISTS:'+taskId);
  const stamp=now();
  const task=normalizeTask({
    id:taskId,
    status:'queued',
    priority:'critical',
    goal:'Repair quarantined security findings only within the Primary-AI-approved responsible files while preserving all existing authority and review boundaries.',
    responsibleFiles,
    contextFiles:unique([...responsibleFiles,'tools/company-security-steward.mjs','tools/company-security-incident.mjs']),
    acceptanceCriteria:[
      'Remove or remediate the quarantined security finding without weakening security, QA, review, or main-write gates',
      'Modify only the Primary-AI-approved responsible files',
      'Security verification must return PASS before candidate PR publication',
      'Primary-AI supervisor review remains required before acceptance'
    ],
    verificationCommands:['node --test qa/company-security-steward.test.mjs'],
    dependencies:[],
    retries:0,
    retryPolicy:'UNLIMITED_CAUSAL_REPAIR',
    maxRetries:null,
    evidence:unique([
      ...(rec.evidence||[]),
      'security-recovery:'+id,
      'primary-ai-security-recovery-assignment:APPROVE',
      'recovery-source-task:'+taskId
    ]),
    supervisorReviewRequired:true,
    createdAt:stamp,
    updatedAt:stamp
  });
  const tasks=[...queue.tasks,task];
  recovery.tasks=recovery.tasks.map(x=>clean(x.id)!==id?x:{
    ...x,
    status:'queued',
    evidence:unique([
      ...(x.evidence||[]),
      'primary-ai-security-recovery-assignment:APPROVE',
      'system-ai-assignment:'+taskId
    ]),
    updatedAt:stamp
  });
  return{queue:{...queue,tasks},recovery,task};
}

export function reviewSecurityRecovery(queueInput,recoveryInput,{recoveryId='',decision='',evidence=[]}={}){
  const queue=normalizeSystemAiQueue(queueInput);
  const recovery={...recoveryInput,tasks:(recoveryInput.tasks||[]).map(x=>({...x}))};
  const review=clean(decision);
  if(![PRIMARY_AI_SECURITY_RECOVERY_REVIEW_PASS,PRIMARY_AI_SECURITY_RECOVERY_REVIEW_REWORK].includes(review))throw new Error('SYSTEM_AI_SECURITY_RECOVERY_EXACT_REVIEW_REQUIRED');
  const id=clean(recoveryId);
  if(!id)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_ID_REQUIRED');
  const rec=recovery.tasks.find(x=>clean(x.id)===id);
  if(!rec)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_NOT_FOUND:'+id);
  if(clean(rec.status)!=='awaiting-primary-ai-review')throw new Error('SYSTEM_AI_SECURITY_RECOVERY_NOT_REVIEWABLE:'+id+':'+clean(rec.status));
  if(clean(rec.sourceQueue).toLowerCase()!=='security'||clean(rec.recoveryOwner).toUpperCase()!=='SYSTEM_AI')throw new Error('SYSTEM_AI_SECURITY_RECOVERY_ROUTE_INVALID:'+id);
  const taskId=clean(rec.sourceTaskId);
  if(!taskId||!(rec.evidence||[]).includes('system-ai-assignment:'+taskId))throw new Error('SYSTEM_AI_SECURITY_RECOVERY_ASSIGNMENT_LINK_REQUIRED:'+id);
  const task=queue.tasks.find(x=>x.id===taskId);
  if(!task)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_TASK_NOT_FOUND:'+taskId);
  if(!(task.evidence||[]).includes('primary-ai-security-recovery-assignment:APPROVE'))throw new Error('SYSTEM_AI_SECURITY_RECOVERY_ASSIGNMENT_EVIDENCE_REQUIRED:'+taskId);
  if(!(task.evidence||[]).includes('security-recovery:'+id))throw new Error('SYSTEM_AI_SECURITY_RECOVERY_TASK_LINK_MISMATCH:'+taskId+':'+id);
  const stamp=now();
  const reviewEvidence=unique([...(evidence||[]),'security-recovery-review:'+id,'security-recovery-review-decision:'+review]);
  let tasks;
  let recoveryTasks;
  if(review===PRIMARY_AI_SECURITY_RECOVERY_REVIEW_PASS){
    const candidateReady=task.status==='awaiting-supervisor';
    const currentMainReady=task.status==='done'&&task.lastOutcome==='DETERMINISTIC_CURRENT_MAIN_SATISFIED';
    if(!candidateReady&&!currentMainReady)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_TASK_NOT_REVIEWABLE:'+taskId+':'+task.status+':'+clean(task.lastOutcome));
    tasks=queue.tasks.map(x=>x.id!==taskId?x:{
      ...x,
      status:'done',
      blocker:null,
      lastOutcome:candidateReady?'PRIMARY_AI_ACCEPTED':x.lastOutcome,
      evidence:unique([...(x.evidence||[]),...reviewEvidence,'primary-ai-review:PASS']),
      updatedAt:stamp,
      reservationId:null,
      reservedAt:null
    });
    recoveryTasks=recovery.tasks.map(x=>clean(x.id)!==id?x:{
      ...x,
      status:'verified',
      primaryAiReview:'PASS',
      evidence:unique([...(x.evidence||[]),...reviewEvidence,'primary-ai-recovery-review:PASS']),
      updatedAt:stamp
    });
  }else{
    tasks=queue.tasks.map(x=>x.id!==taskId?x:{
      ...x,
      status:'queued',
      blocker:'security-recovery-primary-ai-rework',
      candidateBranch:null,
      pullRequestUrl:null,
      reservationId:null,
      reservedAt:null,
      evidence:unique([...(x.evidence||[]),...reviewEvidence,'primary-ai-rework:security-recovery-primary-ai-rework']),
      updatedAt:stamp
    });
    recoveryTasks=recovery.tasks.map(x=>clean(x.id)!==id?x:{
      ...x,
      status:'queued',
      primaryAiReview:'REWORK',
      evidence:unique([...(x.evidence||[]),...reviewEvidence,'primary-ai-recovery-review:REWORK']),
      updatedAt:stamp
    });
  }
  return{queue:{...queue,tasks},recovery:{...recovery,tasks:recoveryTasks},taskId,recoveryId:id,decision:review};
}

// Game source mutations belong to the canonical Vibe game worker, never System AI.
function requiresVibeSourceWorker(task={}){
  return unique(task.responsibleFiles).some(file=>
    /^(?:web|roblox|unity|unreal|godot)-games\//.test(clean(file).replaceAll('\\','/').replace(/^\.\//,'')));
}
export function reserveSecurityRecoveryTask(queueInput,{id='',reservationId='',at=Date.now()}={}){
  const compacted=coalesceQueuedSystemAiDuplicateRepairs(queueInput,{at});
  const queue=compacted.queue;
  const taskId=clean(id);
  if(!taskId)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_TARGET_ID_REQUIRED');
  const task=queue.tasks.find(x=>x.id===taskId);
  if(!task)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_TARGET_NOT_FOUND:'+taskId);
  if(task.status!=='queued')throw new Error('SYSTEM_AI_SECURITY_RECOVERY_TARGET_NOT_QUEUED:'+taskId+':'+task.status);
  if(requiresVibeSourceWorker(task))throw new Error('SYSTEM_AI_GAME_SOURCE_REQUIRES_VIBE_WORKER:'+taskId);
  if(task.supervisorReviewRequired!==true)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_SUPERVISION_REQUIRED:'+taskId);
  if(!(task.evidence||[]).includes('primary-ai-security-recovery-assignment:APPROVE'))throw new Error('SYSTEM_AI_SECURITY_RECOVERY_ASSIGNMENT_EVIDENCE_REQUIRED:'+taskId);
  if(!(task.evidence||[]).some(x=>clean(x).startsWith('security-recovery:')))throw new Error('SYSTEM_AI_SECURITY_RECOVERY_LINK_EVIDENCE_REQUIRED:'+taskId);
  if(!dependencyReady(task,queue))throw new Error('SYSTEM_AI_SECURITY_RECOVERY_DEPENDENCY_NOT_READY:'+taskId);
  const active=queue.tasks.filter(t=>t.status==='running'&&t.id!==taskId);
  if(active.some(other=>overlap(task,other)))throw new Error('SYSTEM_AI_SECURITY_RECOVERY_ACTIVE_FILE_CONFLICT:'+taskId);
  const stamp=new Date(at).toISOString();
  const rid=clean(reservationId)||`system-ai-security-recovery:${at}`;
  const tasks=queue.tasks.map(t=>t.id===taskId?{...t,status:'running',reservationId:rid,reservedAt:stamp,updatedAt:stamp,blocker:null}:t);
  return{queue:{...queue,tasks},reserved:tasks.filter(t=>t.id===taskId),reservationId:rid,coalesced:compacted.coalesced,coalescedGroups:compacted.groups,rewired:compacted.rewired,scopeReconciled:compacted.scopeReconciled,completedReused:compacted.completedReused||0};
}

export function reserveSystemAiBatch(queueInput,{max=16,reservationId='',leaseMinutes=30,at=Date.now(),preferredIds=[],excludedGameIds=[]}={}){
  const reclaimed=reclaimStaleSystemAiReservations(queueInput,{leaseMinutes,at});
  const compacted=coalesceQueuedSystemAiDuplicateRepairs(reclaimed.queue,{at});
  const queue=compacted.queue, active=queue.tasks.filter(t=>t.status==='running');
  const profiles=new Map(queue.tasks.map(task=>[task.id,systemAiImpactProfile(task,queue,{at})]));
  const preferredOrder=new Map(unique(preferredIds).map((id,index)=>[id,index]));
  const preferredRank=task=>preferredOrder.has(task.id)?preferredOrder.get(task.id):Number.MAX_SAFE_INTEGER;
  const excluded=new Set(unique(excludedGameIds));
  const candidates=queue.tasks.filter(t=>t.status==='queued'&&!excluded.has(clean(t.gameId))&&!requiresVibeSourceWorker(t)&&dependencyReady(t,queue))
    .sort((a,b)=>preferredRank(a)-preferredRank(b)
      ||(profiles.get(b.id)?.score||0)-(profiles.get(a.id)?.score||0)
      ||rank(b.priority)-rank(a.priority)
      ||a.createdAt.localeCompare(b.createdAt));
  const requestedBatch=Math.max(0,Math.floor(Number(max)||0));
  const chosen=[],commonCanarySignatures=new Set(active.map(task=>profiles.get(task.id)).filter(profile=>profile?.commonBottleneck===true&&clean(profile.signature)).map(profile=>clean(profile.signature)));
  for(const task of candidates){
    if(chosen.length>=requestedBatch)break;
    if([...active,...chosen].some(other=>overlap(task,other)))continue;
    const impact=profiles.get(task.id);
    const signature=clean(impact?.signature);
    if(impact?.commonBottleneck===true&&signature){
      if(commonCanarySignatures.has(signature))continue;
      commonCanarySignatures.add(signature);
    }
    chosen.push(task);
  }
  const ids=new Set(chosen.map(x=>x.id)),stamp=now();
  const rid=clean(reservationId)||`system-ai:${Date.now()}`;
  const tasks=queue.tasks.map(t=>{
    if(!ids.has(t.id))return t;
    const impact=profiles.get(t.id)||systemAiImpactProfile(t,queue,{at});
    return{
      ...t,status:'running',reservationId:rid,reservedAt:stamp,updatedAt:stamp,blocker:null,
      impactScore:impact.score,impactComponents:impact.components,
      evidence:unique([...(t.evidence||[]),`system-ai-impact-score:${impact.score}`,`system-ai-blocked-task-count:${impact.blockedTaskCount}`,`system-ai-common-bottleneck:${impact.commonBottleneck?'YES':'NO'}`,...(impact.commonBottleneck&&impact.signature?[`system-ai-representative-canary:${impact.signature}`]:[]),...(t.previousReservationId?[`system-ai-handoff-to-reservation:${rid}`]:[])])
    };
  });
  return{queue:{...queue,tasks},reserved:tasks.filter(t=>ids.has(t.id)),reservationId:rid,reclaimed:reclaimed.reclaimed,coalesced:compacted.coalesced,coalescedGroups:compacted.groups,rewired:compacted.rewired,scopeReconciled:compacted.scopeReconciled,completedReused:compacted.completedReused||0,preferredIds:unique(preferredIds),impactProfiles:Object.fromEntries(chosen.map(t=>[t.id,profiles.get(t.id)]))};
}
export function reserveSystemAiTargets(queueInput,{ids=[],reservationId='',leaseMinutes=30,at=Date.now(),excludedGameIds=[]}={}){
  const reclaimed=reclaimStaleSystemAiReservations(queueInput,{leaseMinutes,at});
  const compacted=coalesceQueuedSystemAiDuplicateRepairs(reclaimed.queue,{at});
  const queue=compacted.queue,active=queue.tasks.filter(t=>t.status==='running');
  const wanted=unique(ids),excluded=new Set(unique(excludedGameIds));
  if(!wanted.length)throw new Error('SYSTEM_AI_TARGET_IDS_REQUIRED');
  const byId=new Map(queue.tasks.map(t=>[t.id,t]));
  const profiles=new Map(queue.tasks.map(task=>[task.id,systemAiImpactProfile(task,queue,{at})]));
  const commonCanarySignatures=new Set(active.map(task=>profiles.get(task.id))
    .filter(profile=>profile?.commonBottleneck===true&&clean(profile.signature))
    .map(profile=>clean(profile.signature)));
  const chosen=[];
  for(const id of wanted){
    const task=byId.get(id);
    if(!task)throw new Error('SYSTEM_AI_TARGET_NOT_FOUND:'+id);
    if(requiresVibeSourceWorker(task))throw new Error('SYSTEM_AI_GAME_SOURCE_REQUIRES_VIBE_WORKER:'+id);
    if(excluded.has(clean(task.gameId)))continue;
    if(task.status!=='queued')continue;
    if(!dependencyReady(task,queue))throw new Error('SYSTEM_AI_TARGET_DEPENDENCY_NOT_READY:'+id);
    if([...active,...chosen].some(other=>overlap(task,other)))continue;
    // 센서가 제공한 타깃도 일반 batch와 동일하게 공통 실패 canary 한 건만 예약한다.
    const impact=profiles.get(task.id);
    const signature=clean(impact?.signature);
    if(impact?.commonBottleneck===true&&signature){
      if(commonCanarySignatures.has(signature))continue;
      commonCanarySignatures.add(signature);
    }
    chosen.push(task);
  }
  const chosenIds=new Set(chosen.map(x=>x.id)),stamp=now();
  const rid=clean(reservationId)||`system-ai-target:${Date.now()}`;
  const tasks=queue.tasks.map(t=>{
    if(!chosenIds.has(t.id))return t;
    const impact=profiles.get(t.id);
    return{
      ...t,status:'running',reservationId:rid,reservedAt:stamp,updatedAt:stamp,blocker:null,
      impactScore:impact.score,impactComponents:impact.components,
      evidence:unique([...(t.evidence||[]),
        `system-ai-impact-score:${impact.score}`,
        `system-ai-blocked-task-count:${impact.blockedTaskCount}`,
        `system-ai-common-bottleneck:${impact.commonBottleneck?'YES':'NO'}`,
        ...(impact.commonBottleneck&&impact.signature?[`system-ai-representative-canary:${impact.signature}`]:[]),
        ...(t.previousReservationId?[`system-ai-handoff-to-reservation:${rid}`]:[])
      ])
    };
  });
  return{queue:{...queue,tasks},reserved:tasks.filter(t=>chosenIds.has(t.id)),reservationId:rid,reclaimed:reclaimed.reclaimed,coalesced:compacted.coalesced,coalescedGroups:compacted.groups,rewired:compacted.rewired,scopeReconciled:compacted.scopeReconciled,completedReused:compacted.completedReused||0};
}
export function applySystemAiResults(queueInput,results=[]){
  let queue=normalizeSystemAiQueue(queueInput);const byResult=new Map((results||[]).map(r=>[clean(r.taskId),r]).filter(([id])=>id));
  const stamp=now();
  queue={...queue,tasks:queue.tasks.map(task=>{
    const row=byResult.get(task.id);if(!row)return task;
    if(task.status!=='running')return task;
    let outcome=clean(row.outcome).toUpperCase();
    const rowEvidence=unique(row.evidence);
    const mutationEvidence=rowEvidence.some(x=>x.startsWith('source-mutation-sha:'))&&rowEvidence.some(x=>x.startsWith('changed-file:'));
    if(task.sourceMutationRequired===true&&!mutationEvidence&&['PASS','CURRENT_MAIN_SATISFIED'].includes(outcome))outcome='FAIL';
    const baseEvidence=unique([...(task.evidence||[]),...rowEvidence,...(task.sourceMutationRequired===true&&!mutationEvidence?['source-mutation-gate:BLOCKED_UNCHANGED_SOURCE_REVALIDATION']:[])]);
    if(outcome==='CURRENT_MAIN_SATISFIED')return{...task,status:'done',candidateBranch:null,pullRequestUrl:null,lastOutcome:'DETERMINISTIC_CURRENT_MAIN_SATISFIED',blocker:null,evidence:unique([...baseEvidence,'deterministic-current-main-satisfied','worker-self-acceptance:NO']),updatedAt:stamp,reservationId:null,reservedAt:null};
    if(outcome==='PASS'&&row.jointAccepted===true&&clean(task.department).toLowerCase()==='planning-growth-marketing')return{...task,status:'done',candidateBranch:null,pullRequestUrl:clean(row.pullRequestUrl)||null,lastOutcome:'PRIMARY_AI_VIBE_JOINT_ACCEPTED',blocker:null,evidence:unique([...baseEvidence,'primary-ai-vibe-joint-accept:YES']),updatedAt:stamp,reservationId:null,reservedAt:null};
    if(outcome==='PASS')return{...task,status:'awaiting-supervisor',candidateBranch:clean(row.candidateBranch)||null,pullRequestUrl:clean(row.pullRequestUrl)||null,lastOutcome:'PASS',blocker:'primary-ai-review-pending',evidence:baseEvidence,updatedAt:stamp,reservationId:null,reservedAt:null};

    const classification=classifySystemAiFailure({task,result:{...row,outcome}});
    const retryIncrement=classification.retryBudgetConsumed?1:0;
    const retries=task.retries+retryIncrement;
    const unlimited=task.retryPolicy==='UNLIMITED_CAUSAL_REPAIR';
    const retry=unlimited||retries<=task.maxRetries;
    const collaborationEvidence=classification.primaryAiCollaborationRequired?[
      'primary-ai-collaboration:REQUESTED',
      'primary-ai-collaboration-reason:'+classification.failureClass,
      'primary-ai-collaboration-task:'+task.id
    ]:[];
    const evidence=unique([
      ...baseEvidence,
      ...classification.evidence,
      ...collaborationEvidence,
      ...(classification.workerHandoffRecommended?['system-ai-handoff-state:REQUEUE_NEW_WORKER','system-ai-exact-checkpoint-resume:YES']:[]),
      ...(unlimited?['system-ai-retry:UNLIMITED_CAUSAL_REPAIR']:[])
    ]);
    const blocker=task.sourceMutationRequired===true&&!mutationEvidence
      ?'source-mutation-required-before-revalidation'
      :classification.failureClass==='STALE_QA_CONTRACT'
        ?'qa-contract-drift-repair-required'
        :clean(row.blocker)||'system-ai-worker-failed';
    return{...task,status:retry?'queued':'failed',retries,failureClass:classification.failureClass,lastOutcome:outcome||'FAIL',blocker,evidence,updatedAt:stamp,previousReservationId:classification.workerHandoffRecommended?clean(task.reservationId)||task.previousReservationId:task.previousReservationId,reservationId:null,reservedAt:null};
  })};
  return queue;
}

export function handoffMissingSystemAiResults(queueInput,{reservationId='',resultTaskIds=[],at=Date.now()}={}){
  const queue=normalizeSystemAiQueue(queueInput),rid=clean(reservationId);
  if(!rid)throw new Error('SYSTEM_AI_HANDOFF_RESERVATION_REQUIRED');
  const completed=new Set(unique(resultTaskIds));
  const stamp=new Date(at).toISOString();let handedOff=0;
  const tasks=queue.tasks.map(task=>{
    if(task.status!=='running'||clean(task.reservationId)!==rid||completed.has(task.id))return task;
    handedOff+=1;
    const nextHandoff=Math.max(0,Number(task.handoffCount||0))+1;
    return{
      ...task,
      status:'queued',
      blocker:'system-ai-worker-missing-result-handoff',
      previousReservationId:rid,
      handoffCount:nextHandoff,
      reservationId:null,
      reservedAt:null,
      updatedAt:stamp,
      evidence:unique([
        ...(task.evidence||[]),
        'system-ai-handoff-state:MISSING_RESULT_REQUEUED',
        'system-ai-handoff-from-reservation:'+rid,
        'system-ai-handoff-to-reservation:PENDING',
        'system-ai-exact-checkpoint-resume:YES',
        'retry-budget-consumed:NO',
        'learning-penalty:NO',
        ...(nextHandoff>=2?['primary-ai-collaboration:REQUESTED','primary-ai-collaboration-reason:REPEATED_WORKER_HANDOFF','primary-ai-collaboration-task:'+task.id]:[])
      ])
    };
  });
  return{queue:{...queue,tasks},handedOff};
}

export function requeueSystemAiTask(queueInput,{id,reason='primary-ai-rework'}={}){
  const queue=normalizeSystemAiQueue(queueInput),stamp=now();let found=false;
  const tasks=queue.tasks.map(t=>{if(t.id!==clean(id))return t;found=true;return{...t,status:'queued',blocker:clean(reason),candidateBranch:null,pullRequestUrl:null,reservationId:null,reservedAt:null,updatedAt:stamp,evidence:unique([...(t.evidence||[]),`primary-ai-rework:${clean(reason)}`])};});
  if(!found)throw new Error(`SYSTEM_AI_TASK_NOT_FOUND:${clean(id)}`);return{...queue,tasks};
}
export function acceptSystemAiTask(queueInput,{id,evidence=[]}={}){
  const queue=normalizeSystemAiQueue(queueInput),stamp=now();let found=false;
  const tasks=queue.tasks.map(t=>{if(t.id!==clean(id))return t;found=true;if(t.status!=='awaiting-supervisor')throw new Error(`SYSTEM_AI_TASK_NOT_REVIEWABLE:${t.id}:${t.status}`);return{...t,status:'done',blocker:null,lastOutcome:'PRIMARY_AI_ACCEPTED',updatedAt:stamp,evidence:unique([...(t.evidence||[]),...evidence,'primary-ai-review:PASS'])};});
  if(!found)throw new Error(`SYSTEM_AI_TASK_NOT_FOUND:${clean(id)}`);return{...queue,tasks};
}
export function runSystemAiQueue(args={}){
  const file=clean(args.queue)||'.vibe2/system-ai-queue.json',command=clean(args.command).toLowerCase();
  let queue=normalizeSystemAiQueue(readJson(file,{tasks:[]}));
  const roadmapFile=clean(args.roadmap)||clean(process.env.COMPANY_VERIFIED_POLICY_PATH);
  // Never implicitly load an owner-retired policy. Preserve existing empty-policy behavior when no verified source is supplied.
  const excludedGameIds=ownerExclusiveSystemAiGameIds(roadmapFile?readJson(roadmapFile,{}):{});
  if(command==='assign-security-recovery'){
    const recoveryFile=clean(args.recovery);
    if(!recoveryFile)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_FILE_REQUIRED');
    const result=assignSecurityRecovery(queue,readJson(recoveryFile,{tasks:[]}),{
      recoveryId:args['recovery-id'],
      decision:args.decision
    });
    writeJson(file,result.queue);
    writeJson(recoveryFile,result.recovery);
    return{command,...result};
  }
  if(command==='review-security-recovery'){
    const recoveryFile=clean(args.recovery);
    if(!recoveryFile)throw new Error('SYSTEM_AI_SECURITY_RECOVERY_FILE_REQUIRED');
    const result=reviewSecurityRecovery(queue,readJson(recoveryFile,{tasks:[]}),{
      recoveryId:args['recovery-id'],
      decision:args.decision,
      evidence:unique(clean(args.evidence).split(','))
    });
    writeJson(file,result.queue);
    writeJson(recoveryFile,result.recovery);
    return{command,...result};
  }
  if(command==='reserve-security-recovery'){
    const result=reserveSecurityRecoveryTask(queue,{id:args.id,reservationId:args.reservation});
    writeJson(file,result.queue);if(clean(args.output))writeJson(args.output,{version:1,reservationId:result.reservationId,tasks:result.reserved});
    return{command,...result};
  }
  if(command==='reserve'){
    const result=reserveSystemAiBatch(queue,{
      max:Number(args.max||16),
      reservationId:args.reservation,
      leaseMinutes:Number(args['lease-minutes']||30),
      preferredIds:clean(args.preferred).split(',').map(clean).filter(Boolean),
      excludedGameIds
    });
    writeJson(file,result.queue);if(clean(args.output))writeJson(args.output,{version:1,reservationId:result.reservationId,tasks:result.reserved});
    return{command,...result};
  }
  if(command==='reserve-targets'){
    const result=reserveSystemAiTargets(queue,{ids:clean(args.ids).split(',').map(clean).filter(Boolean),reservationId:args.reservation,leaseMinutes:Number(args['lease-minutes']||30),excludedGameIds});
    writeJson(file,result.queue);if(clean(args.output))writeJson(args.output,{version:1,reservationId:result.reservationId,tasks:result.reserved});
    return{command,...result};
  }
  if(command==='fan-in'){
    const dir=clean(args.results);const rows=[];
    if(dir&&fs.existsSync(dir))for(const name of fs.readdirSync(dir).filter(x=>x.endsWith('.json')).sort())rows.push(readJson(path.join(dir,name),{}));
    queue=applySystemAiResults(queue,rows);writeJson(file,queue);return{command,queue,results:rows.length};
  }
  if(command==='handoff-missing'){
    const dir=clean(args.results),rows=[];
    if(dir&&fs.existsSync(dir))for(const name of fs.readdirSync(dir).filter(x=>x.endsWith('.json')).sort())rows.push(readJson(path.join(dir,name),{}));
    const result=handoffMissingSystemAiResults(queue,{reservationId:args.reservation,resultTaskIds:rows.map(row=>row.taskId)});
    writeJson(file,result.queue);return{command,...result};
  }
  if(command==='requeue'){queue=requeueSystemAiTask(queue,{id:args.id,reason:args.reason});writeJson(file,queue);return{command,queue};}
  if(command==='accept'){queue=acceptSystemAiTask(queue,{id:args.id,evidence:unique(clean(args.evidence).split(','))});writeJson(file,queue);return{command,queue};}
  if(command==='summary')return{command,queue,counts:queue.tasks.reduce((m,t)=>(m[t.status]=(m[t.status]||0)+1,m),{})};
  throw new Error(`SYSTEM_AI_QUEUE_COMMAND_UNKNOWN:${command}`);
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
  const result=runSystemAiQueue(parseArgs());
  const counts=result.queue.tasks.reduce((m,t)=>(m[t.status]=(m[t.status]||0)+1,m),{});
  console.log(`COMPANY_SYSTEM_AI_QUEUE=${result.command.toUpperCase()}`);
  console.log(`COMPANY_SYSTEM_AI_COUNTS=${JSON.stringify(counts)}`);
  if(Number.isFinite(Number(result.reclaimed)))console.log(`COMPANY_SYSTEM_AI_STALE_RESERVATIONS_RECLAIMED=${Number(result.reclaimed)}`);
  if(Number.isFinite(Number(result.coalesced)))console.log(`COMPANY_SYSTEM_AI_DUPLICATE_REPAIRS_COALESCED=${Number(result.coalesced)}`);
  if(Number.isFinite(Number(result.coalescedGroups)))console.log(`COMPANY_SYSTEM_AI_DUPLICATE_REPAIR_GROUPS=${Number(result.coalescedGroups)}`);
  if(Number.isFinite(Number(result.rewired)))console.log(`COMPANY_SYSTEM_AI_SUPERSEDED_DEPENDENCIES_REWIRED=${Number(result.rewired)}`);
  if(Number.isFinite(Number(result.scopeReconciled)))console.log(`COMPANY_SYSTEM_AI_CROSS_SCOPE_CANARY_DEPENDENCIES_REMOVED=${Number(result.scopeReconciled)}`);
}
