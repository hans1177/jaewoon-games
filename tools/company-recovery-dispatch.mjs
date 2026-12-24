// 파일명: tools/company-recovery-dispatch.mjs
// 역할: 복구큐의 queued 작업을 해당 실행 풀(Vibe2/Vibe3 또는 supervised system-AI)로 실제 지시한다.

import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { isSafeSecurityRepairFile } from './company-recovery-queue.mjs';
import { systemAiRepairWorkIdentity } from './company-system-ai-queue.mjs';

const clean=v=>String(v??'').trim();
const uniq=xs=>[...new Set((xs||[]).map(clean).filter(Boolean))];
const now=()=>new Date().toISOString();
const GAME_SOURCE_PREFIXES=['web-games/','roblox-games/','unity-games/','unreal-games/','godot-games/'];
function readJson(file,fallback={}){try{return JSON.parse(fs.readFileSync(file,'utf8'));}catch{return fallback;}}
function writeJson(file,value){fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,JSON.stringify(value,null,2)+'\n','utf8');}
function parseArgs(argv=process.argv.slice(2)){const out={};for(const raw of argv){if(!raw.startsWith('--'))continue;const body=raw.slice(2),at=body.indexOf('=');if(at<0)out[body]=true;else out[body.slice(0,at)]=body.slice(at+1);}return out;}
function clearReservation(t){return{...t,reservationId:null,reservationRunId:null,reservationRunAttempt:0,reservedAt:null};}
function securityRepairFiles(rec={}){
  return uniq((rec.evidence||[])
    .map(clean)
    .filter(x=>x.startsWith('security-repair-file:'))
    .map(x=>clean(x.slice('security-repair-file:'.length)))
    .filter(isSafeSecurityRepairFile));
}

export function dispatchRecovery({recoveryInput={},gameQueueInput={},systemAiQueueInput={},route='all',sourceTaskId=''}={}){
  const stamp=now(), mode=clean(route).toLowerCase(), targetSourceTaskId=clean(sourceTaskId);
  const recovery={...recoveryInput,tasks:(recoveryInput.tasks||[]).map(x=>({...x}))};
  const gameQueue={...gameQueueInput,tasks:(gameQueueInput.tasks||[]).map(x=>({...x}))};
  const systemAi={...systemAiQueueInput,tasks:(systemAiQueueInput.tasks||[]).map(x=>({...x}))};
  const dispatched=[];
  // 이번 복구가 대기열로 돌려보낸 작업만 예약 알림에 사용한다. 실행 중 예약은 보존한다.
  const gameRequeuedTaskIds=new Set();

  // 오래된 게임 소스 복구 예약은 기존 GAME_PRIMARY 작업에 귀속한다.
  // 후속 시스템 작업은 게임 소스 수정 및 검증이 확인되기 전까지 해제하지 않는다.
  const legacyGroups=new Map();
  for(const task of systemAi.tasks){
    if(!['queued','blocked'].includes(clean(task.status)))continue;
    if(!clean(task.id).startsWith('recovery-recovery-')&&!clean(task.id).startsWith('game-'))continue;
    const files=uniq(task.responsibleFiles).map(file=>file.replaceAll('\\','/').replace(/^\.\//,''));
    if(files.length!==1)continue;
    const match=files[0].match(/^(web|roblox|unity)-games\/([a-z0-9-]+)\//);
    if(!match)continue;
    const key=files[0];
    if(!legacyGroups.has(key))legacyGroups.set(key,[]);
    legacyGroups.get(key).push(task);
  }
  for(const [file,legacy] of (mode==='all'||mode==='vibe'?legacyGroups:new Map())){
    if(legacy.length===0)continue;
    const match=file.match(/^(web|roblox|unity)-games\/([a-z0-9-]+)\//);
    const gameId=match[2],platform=match[1];
    // 중앙정책의 활성 ROBLOX/WEB만 복구한다. UNITY 등 보류 플랫폼은 재개하지 않는다.
    if(!['roblox','web'].includes(platform))continue;
    const existing=gameQueue.tasks.find(task=>clean(task.gameId)===gameId
      &&!['cancelled','done','completed','verified'].includes(clean(task.status).toLowerCase())
      &&task.ownerDevelopmentHold!==true&&task.ownerDevelopmentStopped!==true
      &&clean(task.target).toLowerCase()===platform
      &&(clean(task.sourceRoot).startsWith(platform+'-games/'+gameId)
        ||clean(task.id).includes(platform))
      &&(clean(task.id).includes('repair')||clean(task.id).includes('implementation')));
    if(!existing)continue; // 새 게임 작업 생성 금지
    const ids=new Set(legacy.map(task=>clean(task.id)));
    if(targetSourceTaskId&&!legacy.some(task=>clean(task.id)===targetSourceTaskId))continue;
    const verified=['done','verified','completed'].includes(clean(existing.status).toLowerCase())
      &&uniq(existing.evidence).some(value=>/verification:(?:PASS|VERIFIED)|runtime-qa:PASS|qa:PASS/i.test(value));
    if(!verified){
      gameQueue.tasks=gameQueue.tasks.map(task=>{
        if(clean(task.id)!==clean(existing.id))return task;
        const evidence=uniq([...(task.evidence||[]),...legacy.map(row=>'legacy-system-ai-repair:'+clean(row.id)),
          'legacy-recovery-source:'+file,'legacy-recovery-verification:REQUIRED']);
        if(task.priority==='critical'&&task.sourceMutationRequired===true
          &&evidence.length===(task.evidence||[]).length)return task;
        return{...task,priority:'critical',sourceMutationRequired:true,evidence,updatedAt:stamp};
      });
    }
    systemAi.tasks=systemAi.tasks.map(task=>{
      if(ids.has(clean(task.id))){
        const status=verified?'cancelled':'blocked';
        const blocker=verified?null:'vibe-game-repair-pending:'+clean(existing.id);
        const evidence=uniq([...(task.evidence||[]),'legacy-recovery-routed-to-vibe:'+clean(existing.id),
          ...(verified?['legacy-recovery-verified-by-vibe:'+clean(existing.id)]:[])]);
        if(task.status===status&&task.blocker===blocker
          &&!task.reservationId&&!task.reservationRunId&&!task.reservedAt
          &&evidence.length===(task.evidence||[]).length)return task;
        return{...clearReservation(task),status,blocker,evidence,updatedAt:stamp};
      }
      if(!verified)return task; // 검증 전 원래 의존성을 유지한다
      const deps=uniq(task.dependencies);
      if(!deps.some(id=>ids.has(id)))return task;
      return{...task,dependencies:deps.filter(id=>!ids.has(id)),
        evidence:uniq([...(task.evidence||[]),'legacy-recovery-dependency-verified:'+clean(existing.id)]),
        updatedAt:stamp};
    });
  }

  recovery.tasks=recovery.tasks.map(rec=>{
    if(clean(rec.status)!=='queued')return rec;
    if(targetSourceTaskId&&clean(rec.sourceTaskId)!==targetSourceTaskId)return rec;
    const requestedOwner=clean(rec.recoveryOwner).toUpperCase();
    // Existing System AI worker cannot write game source. Recover legacy misrouted work in-place.
    const gameSourceOwned=uniq(rec.responsibleFiles).some(file=>GAME_SOURCE_PREFIXES.some(prefix=>clean(file).replaceAll('\\','/').replace(/^\.\//,'').startsWith(prefix)));
    const owner=requestedOwner==='SYSTEM_AI'&&gameSourceOwned?'VIBE2_VIBE3':requestedOwner;
    // 게임마다 실행 플랫폼과 책임 소스가 달라야 한다. 보류 플랫폼이나 교차 게임 범위는 실행하지 않는다.
    const normalizedFiles=uniq(rec.responsibleFiles).map(file=>clean(file).replaceAll('\\','/').replace(/^\.\//,''));
    const explicitlyBoundFiles=normalizedFiles.filter(file=>GAME_SOURCE_PREFIXES.some(prefix=>file.startsWith(prefix)));
    // Tester F0/runtime tickets may arrive without a file. Bind only to a unique existing
    // game task that independently proves the exact platform, source root and failure.
    // Never synthesize a file path or broaden a source-less ticket to the whole game.
    const testerPlatform=uniq(rec.evidence).map(value=>value.match(/^tester-debug-surface:(WEB|ROBLOX)$/i)?.[1]?.toLowerCase())
      .find(Boolean)||'';
    const inferredCandidates=clean(rec.sourceQueue).toLowerCase()==='tester-debug'
      &&normalizedFiles.length===0&&['web','roblox'].includes(testerPlatform)
      &&/^[a-z0-9][a-z0-9-]*$/.test(clean(rec.gameId))
      &&clean(rec.failureStage)&&clean(rec.failureSignature)
      ?gameQueue.tasks.filter(task=>{
        const gameId=clean(rec.gameId),root=testerPlatform+'-games/'+gameId;
        if(clean(task.gameId)!==gameId||clean(task.target).toLowerCase()!==testerPlatform)return false;
        if(clean(task.sourceRoot).replaceAll('\\','/').replace(/^\.\//,'').replace(/\/+$/,'')!==root)return false;
        const files=uniq(task.responsibleFiles).map(file=>file.replaceAll('\\','/').replace(/^\.\//,''));
        if(!files.length||files.some(file=>!file.startsWith(root+'/')||file.includes('..')))return false;
        if(task.ownerDevelopmentHold===true||task.ownerDevelopmentStopped===true
          ||task.requiresOwnerDecision===true||task.paidResourceRequired===true
          ||task.protectedChange===true||task.securityReviewRequired===true
          ||task.securityQuarantined===true||clean(task.blocker)==='OFFLINE_RECIPE_UNAVAILABLE')return false;
        if(['done','completed','cancelled','verified'].includes(clean(task.status).toLowerCase()))return false;
        const taskEvidence=uniq(task.evidence);
        const storedStage=[...taskEvidence].reverse().find(row=>row.startsWith('recovery-exact-stage:'))||'';
        const recordedStage=clean(task.failureStage||task.currentStep)
          ||clean(storedStage.slice('recovery-exact-stage:'.length));
        // A shared F0/runtime stage does not prove that two distinct failures are identical.
        // Never bind a source-less tester ticket to a different explicit failure signature.
        const storedCause=[...taskEvidence].reverse().find(row=>row.startsWith('failure-cause:'))||'';
        const recordedSignature=clean(task.failureSignature)
          ||clean(storedCause.slice('failure-cause:'.length));
        return recordedStage===clean(rec.failureStage)
          &&(!recordedSignature||recordedSignature===clean(rec.failureSignature));
      }):[];
    const sourceBoundCandidate=inferredCandidates.length===1?inferredCandidates[0]:null;
    const studioAssetTaskId=uniq(rec.evidence).find(value=>value.startsWith('studio-asset-task:'))?.slice('studio-asset-task:'.length)||'';
    const studioAssetRoute=owner==='VIBE2_VIBE3'&&clean(rec.sourceQueue)==='deployment'
      &&clean(rec.failureStage)==='STUDIO_GAME_RUNTIME'
      &&['STUDIO_ASSET_AUDIT_FAILED','STUDIO_FEATURE_AUDIT_FAILED','STUDIO_OBSERVED_RUNTIME_WARNINGS'].includes(clean(rec.failureSignature))
      &&normalizedFiles.length===0&&uniq(rec.relatedTaskIds).includes(studioAssetTaskId)
      &&/^[a-z0-9][a-z0-9-]*$/.test(clean(rec.gameId));
    const gameSourceFiles=explicitlyBoundFiles.length?explicitlyBoundFiles
      :sourceBoundCandidate?uniq(sourceBoundCandidate.responsibleFiles)
        .map(file=>file.replaceAll('\\','/').replace(/^\.\//,'')):[];
    const scopes=gameSourceFiles.map(file=>file.match(/^(web|roblox|unity|unreal|godot)-games\/([a-z0-9-]+)\//));
    const scopePlatform=scopes[0]?.[1]||'';
    const scopedGameId=clean(rec.gameId);
    if(owner==='VIBE2_VIBE3'&&gameSourceFiles.length){
      if(!['web','roblox'].includes(scopePlatform)||!scopedGameId
        ||scopes.some((match,index)=>!match||match[1]!==scopePlatform||match[2]!==scopedGameId||gameSourceFiles[index].includes('..'))
        ||gameQueue.tasks.some(task=>clean(task.gameId)===scopedGameId
          &&(task.ownerDevelopmentHold===true||task.ownerDevelopmentStopped===true)))return rec;
    }
    if(owner==='VIBE2_VIBE3'&&normalizedFiles.some(file=>
      /^(?:unity|unreal|godot)-games\//.test(file)))return rec;
    if(mode!=='all'&&mode==='vibe'&&owner!=='VIBE2_VIBE3')return rec;
    if(mode!=='all'&&mode==='system-ai'&&owner!=='SYSTEM_AI')return rec;
    // 증거가 없는 tester ticket은 대기열에 남긴다. sourceTaskId가 우연히 일치해도 실행 금지.
    if(owner==='VIBE2_VIBE3'&&clean(rec.sourceQueue).toLowerCase()==='tester-debug'
      &&normalizedFiles.length===0&&!sourceBoundCandidate)return rec;
    // 복구 원본이 승인·보안 격리 상태라면 관련 작업으로 권한을 우회하지 않는다.
    const restricted=task=>task?.requiresOwnerDecision===true||task?.protectedChange===true
      ||task?.paidResourceRequired===true||task?.securityReviewRequired===true
      ||task?.securityQuarantined===true;
    if(owner==='VIBE2_VIBE3'&&(restricted(rec)||gameQueue.tasks.some(task=>
      clean(task.id)===clean(rec.sourceTaskId)&&restricted(task))))return rec;
    const ids=uniq([rec.sourceTaskId,...(rec.relatedTaskIds||[])]);
    let touched=0;
    if(owner==='VIBE2_VIBE3'){
      const set=new Set(ids);
      const recoveryGameId=clean(rec.gameId);
      // [게임별 사후검증] 같은 게임의 다른 Web 파일·플랫폼까지 재예약하지 않는다.
      // 소스 생성 레시피가 없는 차단 작업은 검증된 능력 회복 전까지 그대로 보존한다.
      const exactWebPlaytest=clean(rec.sourceQueue).toLowerCase()==='tester-debug'
        &&scopePlatform==='web'&&clean(rec.failureStage)==='WEB_POST_PUBLICATION_PLAYTEST';
      const exactWebOwner=task=>clean(task.gameId)===recoveryGameId
        &&clean(task.target).toLowerCase()==='web'
        &&clean(task.sourceRoot)==='web-games/'+recoveryGameId
        &&clean(task.department).toLowerCase()==='development'
        &&clean(task.type||'implementation').toLowerCase()==='implementation'
        &&task.ownerDevelopmentHold!==true&&task.ownerDevelopmentStopped!==true
        &&task.requiresOwnerDecision!==true&&task.protectedChange!==true
        &&task.paidResourceRequired!==true
        &&clean(task.blocker)!=='OFFLINE_RECIPE_UNAVAILABLE'
        &&uniq(task.responsibleFiles).some(file=>gameSourceFiles.includes(clean(file).replaceAll('\\','/').replace(/^\.\//,'')));
      if(recoveryGameId&&clean(rec.sourceQueue).toLowerCase()==='tester-debug'){
        for(const task of gameQueue.tasks||[]){
          if(clean(task.gameId)!==recoveryGameId)continue;
          if(exactWebPlaytest&&!exactWebOwner(task))continue;
          if(['done','completed','cancelled','verified'].includes(clean(task.status).toLowerCase()))continue;
          if(clean(task.id))set.add(clean(task.id));
        }
      }
      // 다른 플랫폼 관련 작업의 개수를 동일 실패의 재발 횟수로 간주하지 않는다.
      const recurrenceCount=Math.max(1,Number(rec.recurrenceCount||0));
      const repairMode=recurrenceCount>=3?'ROOT_CAUSE_MODE':'FOCUSED_REPAIR';
      const saveRepairRequired=uniq(rec.evidence).some(value=>/(?:save|load|migration|persist|storage|저장|불러오기)/i.test(value));
      const multiplayerRepairRequired=uniq(rec.evidence).some(value=>/(?:multiplayer|network|sync|join|rejoin|server|client|remote|멀티|협동|동기화)/i.test(value));
      gameQueue.tasks=gameQueue.tasks.map(task=>{
        if(!set.has(clean(task.id)))return task;
        if(sourceBoundCandidate&&clean(task.id)!==clean(sourceBoundCandidate.id))return task;
        // 동일 실패 서명이나 relatedTaskIds에 타 게임 작업이 있어도 해당 게임만 재개한다.
        if(recoveryGameId&&clean(task.gameId)!==recoveryGameId)return task;
        if(exactWebPlaytest&&!exactWebOwner(task))return task;
        if(recoveryGameId){
          const taskRoot=clean(task.sourceRoot).replaceAll('\\','/').replace(/^\.\//,'').replace(/\/+$/,'');
          const taskFiles=uniq(task.responsibleFiles).map(file=>clean(file).replaceAll('\\','/').replace(/^\.\//,''))
            .filter(file=>GAME_SOURCE_PREFIXES.some(prefix=>file.startsWith(prefix)));
          const taskTarget=clean(task.target).toLowerCase();
          if(scopePlatform){
            const expectedRoot=scopePlatform+'-games/'+recoveryGameId;
            // 플랫폼만 같은 다른 게임의 소스 또는 같은 게임의 무관한 책임 파일을 재예약하지 않는다.
            if(taskRoot&&taskRoot!==expectedRoot&&!taskRoot.startsWith(expectedRoot+'/'))return task;
            if(taskFiles.some(file=>!file.startsWith(expectedRoot+'/')||file.includes('..')))return task;
            if(taskTarget&&taskTarget!==scopePlatform)return task;
            const primary=clean(task.id)===clean(rec.sourceTaskId);
            if(!primary&&(!taskFiles.length||!taskFiles.some(file=>gameSourceFiles.includes(file))))return task;
            if(primary&&!taskRoot&&!taskFiles.length&&taskTarget!==scopePlatform)return task;
          }else if(clean(task.id)!==clean(rec.sourceTaskId)
            &&!(studioAssetRoute&&clean(task.id)===studioAssetTaskId
              &&task.assetProductionLane===true&&clean(task.target).toLowerCase()==='roblox'
              &&clean(task.id).includes('studio-evolution')
              &&task.ownerDevelopmentHold!==true&&task.ownerDevelopmentStopped!==true
              &&task.requiresOwnerDecision!==true&&task.protectedChange!==true
              &&task.paidResourceRequired!==true&&task.securityReviewRequired!==true
              &&task.securityQuarantined!==true))return task;
        }
        // 결정권·유료 자원·보호 정책 변경은 일반 게임별 자동복구 권한 밖이다.
        if(task.ownerDevelopmentHold===true||task.ownerDevelopmentStopped===true
          ||restricted(task)||clean(task.blocker)==='OFFLINE_RECIPE_UNAVAILABLE')return task;
        const freshStudioRun=uniq(rec.evidence).find(value=>/^studio-qa-run:\d+$/.test(value));
        const reopenVerifiedAsset=studioAssetRoute&&clean(task.id)===studioAssetTaskId
          &&clean(task.status).toLowerCase()==='verified'
          &&clean(rec.failureSignature)==='STUDIO_ASSET_AUDIT_FAILED'
          &&/^[0-9a-f]{40}$/i.test(clean(rec.checkpoint))
          &&clean(task.sourceRevision).toLowerCase()===clean(rec.checkpoint).toLowerCase()
          &&freshStudioRun&&!uniq(task.evidence).includes(freshStudioRun)
          &&!gameQueue.tasks.some(other=>['queued','running','blocked'].includes(clean(other.status).toLowerCase())
            &&uniq(other.dependencies).includes(clean(task.id)));
        if(['done','completed','cancelled','verified'].includes(clean(task.status).toLowerCase())&&!reopenVerifiedAsset)return task;
        touched++;
        const running=clean(task.status)==='running';
        if(!running)gameRequeuedTaskIds.add(clean(task.id));
        return{
          ...(running?task:clearReservation(task)),
          status:running?'running':'queued',
          priority:'critical',
          blocker:running?task.blocker:null,
          retries:running?task.retries:0,
          ...(reopenVerifiedAsset?{lastOutcome:'STUDIO_ASSET_QUALITY_REOPENED',runtimeEvidenceCandidate:null}:{}),
          // 정확한 게임별 실패를 기존 작업 항목에도 기록해 다음 예약·진단에 전달한다.
          failureStage:clean(rec.failureStage)||task.failureStage||null,
          failureSignature:clean(rec.failureSignature)||task.failureSignature||null,
          sourceMutationRequired:rec.sourceMutationRequired!==false,
          sourceMutationBaseline:reopenVerifiedAsset?clean(rec.checkpoint):clean(task.sourceMutationBaseline||task.sourceRevision||task.candidateSha||task.baseMainSha||rec.sourceMutationBaseline||rec.checkpoint)||null,
          recurrenceCount,
          repairMode,
          userAssistanceRequired:false,
          gameRepairContract:{
            ...(task.gameRepairContract||{}),
            version:1,
            mode:repairMode,
            prePatchReproductionRequired:true,
            causalResponsibleSystemRequired:true,
            compareLastKnownGoodFirstBrokenCurrentRequired:repairMode==='ROOT_CAUSE_MODE',
            originalScenarioReplayRequired:true,
            invariantValidationRequired:true,
            saveMigrationValidationRequired:saveRepairRequired,
            multiplayerLifecycleValidationRequired:multiplayerRepairRequired,
            multiplayerUserAssistanceRequired:false,
            multiplayerMinimumAutomatedClients:multiplayerRepairRequired?2:0,
            impactRegressionRequired:true,
            fullRegressionFanInRequired:true,
            repeatedSameApproachWithoutNewCausalEvidenceForbidden:repairMode==='ROOT_CAUSE_MODE'
          },
          evidence:uniq([
            ...(task.evidence||[]).filter(value=>!reopenVerifiedAsset||!/^signal-state:VERIFIED_CHECKPOINT$|^signal-continuity:NEXT_CAUSAL_INPUT$/.test(value)),
            ...(reopenVerifiedAsset?['studio-asset-quality-reopened:REVIEW_REQUIRED']:[]),
            ...uniq(rec.evidence).filter(value=>value.startsWith('system-ai-external-application-')
              ||value.startsWith('studio-qa-')||value.startsWith('studio-asset-task:')),
            ...(requestedOwner!==owner?['recovery-owner-routing:VIBE_GAME_SOURCE']:[]),
            'recovery-queue:'+clean(rec.id),
            ...(sourceBoundCandidate?['recovery-source-bound-from-canonical-game-task:'+clean(sourceBoundCandidate.id)]:[]),
            'recovery-strategy:'+clean(rec.recoveryStrategy),
            'recovery-exact-stage:'+clean(rec.failureStage),
            ...(clean(rec.failureSignature)?['failure-cause:'+clean(rec.failureSignature)]:[]),
            'source-mutation-required:YES',
            'game-repair-mode:'+repairMode,
            'game-repair-repeat-count:'+recurrenceCount,
            'game-repair-user-assistance-required:NO',
            'game-repair-save-migration:'+(saveRepairRequired?'REQUIRED':'NOT_APPLICABLE'),
            'game-repair-multiplayer-lifecycle:'+(multiplayerRepairRequired?'MACHINE_REQUIRED':'NOT_APPLICABLE')
          ]),
          updatedAt:stamp
        };
      });
      // Failed deployment without an active Vibe reservation becomes a normal scoped GAME_PRIMARY
      // implementation task. Never generate a game task from an unverified workflow-only path.
      if(touched===0&&clean(rec.sourceQueue).toLowerCase()==='deployment'&&recoveryGameId){
        const sourceFiles=uniq(rec.responsibleFiles);
        const first=sourceFiles[0]||'';
        const scope=first.match(/^(web|unity|roblox)-games\/([a-z0-9-]+)\//);
        const valid=scope&&scope[2]===recoveryGameId&&sourceFiles.every(file=>
          file.startsWith(scope[1]+'-games/'+recoveryGameId+'/')&&!file.includes('..'));
        const productionClass=uniq(rec.evidence).map(value=>value.startsWith('deployment-production-class:')?value.slice('deployment-production-class:'.length):'')
          .find(value=>['RELEASE_CONFIRMED','DEVELOPMENT_CONFIRMED'].includes(value));
        if(valid&&productionClass){
          const id='recovery-'+clean(rec.id);
          const exists=gameQueue.tasks.find(task=>clean(task.id)===id);
          if(!exists){
            const platform=scope[1],unityWeb=platform==='unity'&&uniq(rec.evidence).includes('deployment-platform:UNITY_WEB');
            gameQueue.tasks.push({
              id,gameId:recoveryGameId,target:platform,sourceRoot:platform+'-games/'+recoveryGameId,
              unityWebDevelopment:unityWeb,department:'development',type:'implementation',
              executionLane:'GAME_PRIMARY',status:'queued',priority:'critical',
              releaseState:productionClass.toLowerCase().replace('_','-'),productionClass,
              goal:clean(rec.goal),responsibleFiles:sourceFiles,contextFiles:uniq(rec.contextFiles),
              dependencies:[],sourceMutationRequired:true,sourceMutationBaseline:clean(rec.sourceMutationBaseline||rec.checkpoint)||null,
              failureStage:clean(rec.failureStage),failureSignature:clean(rec.failureSignature),
              retryPolicy:'UNLIMITED_CAUSAL_REPAIR',retries:0,maxRetries:null,
              reservationId:null,reservationRunId:null,reservationRunAttempt:0,reservedAt:null,
              repairMode,recurrenceCount,gameRepairContract:{
                version:1,mode:repairMode,prePatchReproductionRequired:true,causalResponsibleSystemRequired:true,
                originalScenarioReplayRequired:true,invariantValidationRequired:true,
                saveMigrationValidationRequired:saveRepairRequired,multiplayerLifecycleValidationRequired:multiplayerRepairRequired,
                multiplayerUserAssistanceRequired:false,multiplayerMinimumAutomatedClients:multiplayerRepairRequired?2:0,
                impactRegressionRequired:true,fullRegressionFanInRequired:true,
                repeatedSameApproachWithoutNewCausalEvidenceForbidden:repairMode==='ROOT_CAUSE_MODE'
              },
              acceptanceCriteria:[
                'identify actual root cause from the original failed deployment run',
                'directly modify only responsible source files with no wrapper or override',
                'preserve existing gameplay saves balance and released contracts',
                'prove changed source and rerun the exact failed stage',
                'run relevant platform runtime QA and full regression fan-in',
                'resume the existing release/publish workflow only after all gates pass'
              ],
              verificationCommands:uniq(rec.verificationPlan),
              evidence:uniq([...(rec.evidence||[]),'recovery-queue:'+clean(rec.id),
                'deployment-game-repair:CANONICAL_GAME_PRIMARY','recovery-exact-stage:'+clean(rec.failureStage),
                'source-mutation-required:YES','game-repair-mode:'+repairMode]),
              createdAt:stamp,updatedAt:stamp
            });
            touched++;
            gameRequeuedTaskIds.add(id);
          }else if(!['done','completed','cancelled','verified'].includes(clean(exists.status).toLowerCase())){
            // Exact task already queued/running. The Work Lock owns deduplication.
            touched++;
          }
        }
      }
    }else if(owner==='SYSTEM_AI'){
      const sharedCanary=clean(rec.sourceQueue).toLowerCase()==='system-ai'&&clean(rec.blastRadius).startsWith('shared-worker-contract:');
      if(sharedCanary){
        const proposedRepairTaskId='recovery-'+clean(rec.id);
        const proposedRepairTask={
          id:proposedRepairTaskId,status:'queued',priority:'critical',department:'recovery',taskType:'bottleneck-repair',
          gameId:null,
          goal:clean(rec.goal)||`Repair shared System AI infrastructure failure ${clean(rec.failureSignature)} and release the dependent cohort only after deterministic verification.`,
          responsibleFiles:uniq(rec.responsibleFiles),contextFiles:uniq(rec.contextFiles),
          failureStage:clean(rec.failureStage)||null,failureSignature:clean(rec.failureSignature)||null,
          relatedTaskIds:ids,blockedTaskIds:ids,blastRadius:clean(rec.blastRadius)||null,recurrenceCount:Math.max(1,ids.length),
          sourceMutationRequired:true,sourceMutationBaseline:clean(rec.sourceMutationBaseline||rec.checkpoint)||null,
          acceptanceCriteria:['repair only assigned System AI infrastructure files','produce a real responsible-source mutation','rerun deterministic System AI worker QA','clear the repeated shared failure signature','release dependent cohort only after repair task is done','no central policy write','no self acceptance'],
          verificationCommands:uniq(rec.verificationPlan),
          dependencies:[],retries:0,retryPolicy:'UNLIMITED_CAUSAL_REPAIR',maxRetries:null,reservationId:null,reservedAt:null,candidateBranch:null,pullRequestUrl:null,lastOutcome:null,blocker:null,
          evidence:uniq([...(rec.evidence||[]),'recovery-queue:'+clean(rec.id),'shared-signature-canary:YES','shared-signature:'+clean(rec.failureSignature),'cohort-size:'+ids.length,'learning-route:existing-vibe-learning-motor','primary-ai-collaboration:REQUESTED']),
          supervisorReviewRequired:true,workerSelfAcceptance:false,learningCandidate:true,createdAt:stamp,updatedAt:stamp
        };
        const proposedIdentity=systemAiRepairWorkIdentity(proposedRepairTask);
        const terminalStatuses=new Set(['done','completed','cancelled','verified']);
        const existingRepair=systemAi.tasks.find(task=>
          !terminalStatuses.has(clean(task.status).toLowerCase())
          &&systemAiRepairWorkIdentity(task)===proposedIdentity
        )||null;
        const repairTaskId=clean(existingRepair?.id)||proposedRepairTaskId;
        const set=new Set(ids);
        systemAi.tasks=systemAi.tasks.map(task=>{
          if(!set.has(clean(task.id))||clean(task.status)==='done')return task;
          touched++;
          return{
            ...clearReservation(task),
            status:'queued',
            priority:'critical',
            dependencies:uniq([...(task.dependencies||[]),repairTaskId]),
            blocker:'shared-signature-canary-pending:'+repairTaskId,
            evidence:uniq([...(task.evidence||[]),'recovery-queue:'+clean(rec.id),'shared-signature-canary:'+repairTaskId,'shared-signature:'+clean(rec.failureSignature)]),
            updatedAt:stamp
          };
        });
        if(existingRepair){
          systemAi.tasks=systemAi.tasks.map(task=>clean(task.id)!==repairTaskId?task:{
            ...task,
            relatedTaskIds:uniq([...(task.relatedTaskIds||[]),...ids]),
            blockedTaskIds:uniq([...(task.blockedTaskIds||[]),...ids]),
            recurrenceCount:Math.max(Number(task.recurrenceCount||0),ids.length),
            evidence:uniq([
              ...(task.evidence||[]),
              ...(rec.evidence||[]),
              'recovery-queue:'+clean(rec.id),
              'system-ai-producer-dedupe:REUSED_EXISTING_REPAIR',
              'primary-ai-collaboration:REQUESTED',
              'primary-ai-collaboration-task:'+repairTaskId
            ]),
            updatedAt:stamp
          });
          touched++;
        }else{
          systemAi.tasks.push({
            ...proposedRepairTask,
            evidence:uniq([...(proposedRepairTask.evidence||[]),'primary-ai-collaboration-task:'+repairTaskId])
          });
          touched++;
        }
      }else{
        const set=new Set(ids);
        systemAi.tasks=systemAi.tasks.map(task=>{
          if(!set.has(clean(task.id)))return task;
          if(clean(task.status)==='done')return task;
          touched++;
          const running=clean(task.status)==='running';
          return{
            ...task,
            status:running?'running':'queued',
            priority:'critical',
            retries:running?task.retries:0,
            blocker:running?task.blocker:null,
            reservationId:running?task.reservationId:null,
            reservedAt:running?task.reservedAt:null,
            failureStage:clean(rec.failureStage)||task.failureStage||null,
            failureSignature:clean(rec.failureSignature)||task.failureSignature||null,
            relatedTaskIds:uniq([...(task.relatedTaskIds||[]),...ids]),
            blockedTaskIds:uniq([...(task.blockedTaskIds||[]),...ids.filter(id=>id!==clean(task.id))]),
            blastRadius:clean(rec.blastRadius)||task.blastRadius||null,
            recurrenceCount:Math.max(Number(task.recurrenceCount||0),Number(rec.recurrenceCount||0),ids.length),
            repairMode:Math.max(Number(task.recurrenceCount||0),Number(rec.recurrenceCount||0),ids.length)>=3?'ROOT_CAUSE_MODE':'FOCUSED_REPAIR',
            userAssistanceRequired:false,
            gameRepairContract:{
              ...(task.gameRepairContract||{}),
              version:1,
              mode:Math.max(Number(task.recurrenceCount||0),Number(rec.recurrenceCount||0),ids.length)>=3?'ROOT_CAUSE_MODE':'FOCUSED_REPAIR',
              prePatchReproductionRequired:true,
              causalResponsibleSystemRequired:true,
              originalScenarioReplayRequired:true,
              invariantValidationRequired:true,
              impactRegressionRequired:true,
              fullRegressionFanInRequired:true,
              multiplayerUserAssistanceRequired:false
            },
            sourceMutationRequired:rec.sourceMutationRequired!==false,
            sourceMutationBaseline:clean(rec.sourceMutationBaseline||rec.checkpoint)||null,
            evidence:uniq([...(task.evidence||[]),'recovery-queue:'+clean(rec.id),'recovery-strategy:'+clean(rec.recoveryStrategy),'recovery-exact-stage:'+clean(rec.failureStage),'failure-cause:'+clean(rec.failureSignature),'source-mutation-required:YES']),
            updatedAt:stamp
          };
        });
      }
      if(touched===0&&['vibe2','deployment'].includes(clean(rec.sourceQueue).toLowerCase())&&uniq(rec.responsibleFiles).length){
        const taskId='recovery-'+clean(rec.id);
        const exists=systemAi.tasks.some(task=>clean(task.id)===taskId);
        if(!exists){
          const gameSourceWrite=uniq(rec.responsibleFiles).some(file=>GAME_SOURCE_PREFIXES.some(prefix=>clean(file).startsWith(prefix)));
          const recurrenceCount=Math.max(1,Number(rec.recurrenceCount||0),ids.length);
          const repairMode=recurrenceCount>=3?'ROOT_CAUSE_MODE':'FOCUSED_REPAIR';
          const saveRepairRequired=uniq(rec.evidence).some(value=>/(?:save|load|migration|persist|storage|저장|불러오기)/i.test(value));
          const multiplayerRepairRequired=uniq(rec.evidence).some(value=>/(?:multiplayer|network|sync|join|rejoin|server|client|remote|멀티|협동|동기화)/i.test(value));
          systemAi.tasks.push({
            id:taskId,status:'queued',priority:'critical',department:'recovery',taskType:'bottleneck-repair',
            gameId:clean(rec.gameId)||null,
            goal:clean(rec.goal)||`Repair exact failed stage ${clean(rec.failureStage)} for recovery ${clean(rec.id)} without expanding scope. Failure signature: ${clean(rec.failureSignature)}.`,
            responsibleFiles:uniq(rec.responsibleFiles),contextFiles:uniq(rec.contextFiles),
            failureStage:clean(rec.failureStage)||null,failureSignature:clean(rec.failureSignature)||null,
            relatedTaskIds:ids,blockedTaskIds:ids,blastRadius:clean(rec.blastRadius)||null,recurrenceCount,
            repairMode,userAssistanceRequired:false,
            sourceMutationRequired:true,sourceMutationBaseline:clean(rec.sourceMutationBaseline||rec.checkpoint)||null,
            gameRepairContract:{
              version:1,mode:repairMode,
              prePatchReproductionRequired:true,
              causalResponsibleSystemRequired:true,
              compareLastKnownGoodFirstBrokenCurrentRequired:repairMode==='ROOT_CAUSE_MODE',
              originalScenarioReplayRequired:true,
              invariantValidationRequired:true,
              saveMigrationValidationRequired:saveRepairRequired,
              multiplayerLifecycleValidationRequired:multiplayerRepairRequired,
              multiplayerUserAssistanceRequired:false,
              multiplayerMinimumAutomatedClients:multiplayerRepairRequired?2:0,
              impactRegressionRequired:true,
              fullRegressionFanInRequired:true,
              repeatedSameApproachWithoutNewCausalEvidenceForbidden:repairMode==='ROOT_CAUSE_MODE'
            },
            acceptanceCriteria:[
              'repair only assigned responsible files',
              'reproduce the exact failure before patch or preserve existing verified reproduction evidence',
              'identify the causal responsible system before widening scope',
              ...(repairMode==='ROOT_CAUSE_MODE'?['stop micro patch accumulation','compare last known good first broken and current revisions when history exists','reclassify implementation design mixed or unresolved cause before another repair approach']:[]),
              'produce a real responsible-source mutation before rerunning the same failed signature',
              'unchanged-source revalidation is forbidden',
              'rerun the original player-visible failure scenario after source mutation',
              'validate affected game-state invariants',
              ...(saveRepairRequired?['validate old-save load migration play save and reload without silent progress loss']:[]),
              ...(multiplayerRepairRequired?['machine-run at least two clients through join play leave rejoin late-join and authoritative sync; user assistance is not required or accepted as pass evidence']:[]),
              'run impact-scoped regression',
              'full regression fan-in remains required before acceptance',
              'preserve verified checkpoint and gameplay semantics',
              'no central policy write',
              'no self acceptance'
            ],
            verificationCommands:uniq(rec.verificationPlan),
            dependencies:[],retries:0,retryPolicy:'UNLIMITED_CAUSAL_REPAIR',maxRetries:null,reservationId:null,reservedAt:null,candidateBranch:null,pullRequestUrl:null,lastOutcome:null,blocker:null,
            evidence:uniq([
              ...(rec.evidence||[]),
              'recovery-queue:'+clean(rec.id),
              'recovery-exact-stage:'+clean(rec.failureStage),
              'system-ai-scoped-game-repair:'+(gameSourceWrite?'YES':'NO'),
              'game-repair-mode:'+repairMode,
              'game-repair-repeat-count:'+recurrenceCount,
              'game-repair-save-migration:'+(saveRepairRequired?'REQUIRED':'NOT_APPLICABLE'),
              'game-repair-multiplayer-lifecycle:'+(multiplayerRepairRequired?'MACHINE_REQUIRED':'NOT_APPLICABLE'),
              'learning-route:existing-vibe-learning-motor',
              'primary-ai-collaboration:REQUESTED',
              'primary-ai-collaboration-task:'+taskId
            ]),
            supervisorReviewRequired:true,workerSelfAcceptance:false,learningCandidate:true,createdAt:stamp,updatedAt:stamp
          });
          touched++;
        }
      }
    }else return rec;
    if(touched===0){
      if(owner==='SYSTEM_AI'&&clean(rec.sourceQueue).toLowerCase()==='security'){
        const repairFiles=securityRepairFiles(rec);
        return{
          ...rec,
          status:repairFiles.length?'blocked-primary-ai-assignment-required':'blocked-executor-missing',
          dispatchEvidence:uniq([
            ...(rec.dispatchEvidence||[]),
            'security-recovery-executor-missing',
            ...(repairFiles.length?['primary-ai-assignment-required',...repairFiles.map(file=>'primary-ai-repair-file:'+file)]:[]),
            'recovery-dispatch-blocked-at:'+stamp
          ]),
          updatedAt:stamp
        };
      }
      return rec;
    }
    dispatched.push({id:rec.id,owner,touched});
    return{...rec,status:'dispatched',recoveryOwner:owner,dispatchEvidence:uniq([...(rec.dispatchEvidence||[]),'recovery-dispatched:'+owner.toLowerCase(),'recovery-dispatched-at:'+stamp]),updatedAt:stamp};
  });
  // 시스템 유지보수 작업은 게임 Web 예약 경로가 아니라 기존 System AI 예약 경로에서 수행한다.
  // 작업 ID를 유지하고 이미 이관되었거나 실행 중이면 중복 생성하지 않는다.
  if(['all','system-ai'].includes(mode)){
    const task=gameQueue.tasks.find(row=>clean(row.id)==='owner-policy-dependency-qa-repair-20261016');
    if(task&&clean(task.status)==='queued'&&!systemAi.tasks.some(row=>clean(row.id)===clean(task.id))){
      const responsibleFiles=uniq([
        ...(task.responsibleFiles||[]),
        'qa/vibe2-source-worker.test.mjs',
        'tools/vibe2-queue-control.mjs'
      ]);
      systemAi.tasks.push({
        id:clean(task.id),status:'queued',priority:'critical',department:'system',
        taskType:'bottleneck-repair',gameId:'company',goal:clean(task.goal),
        responsibleFiles,contextFiles:[
          '.github/workflows/vibe2-continuous-core.yml',
          '.github/workflows/company-system-ai-workers.yml',
          'tools/company-system-ai-queue.mjs'
        ],
        failureStage:'VIBE2_RESERVE',
        failureSignature:'RETIRED_POLICY_FIXTURE_ENOENT_AND_WRONG_QUEUE_ROUTE',
        sourceMutationRequired:true,sourceMutationBaseline:clean(process.env.GITHUB_SHA)||null,
        acceptanceCriteria:[
          'retain security authority QA and save compatibility validation',
          'do not restore retired policy files or add mandatory policy dependency',
          'verify actual reservation and exact regression before reviewed PR merge',
          'report missing Luau compiler as unverified'
        ],
        verificationCommands:[
          'node --test qa/vibe2-source-worker.test.mjs',
          'node --test qa/company-long-horizon-vision.test.mjs',
          'node --test qa/company-game-seed-flow.test.mjs',
          'node --test qa/company-system-ai-worker.test.mjs'
        ],
        dependencies:[],retries:0,retryPolicy:'UNLIMITED_CAUSAL_REPAIR',
        maxRetries:null,reservationId:null,reservedAt:null,
        candidateBranch:null,pullRequestUrl:null,lastOutcome:null,blocker:null,
        evidence:uniq([...(task.evidence||[]),'system-ai-existing-worker-route:issue-8147']),
        supervisorReviewRequired:true,workerSelfAcceptance:false,learningCandidate:true,
        createdAt:stamp,updatedAt:stamp
      });
      dispatched.push({id:clean(task.id),owner:'SYSTEM_AI',touched:1});
    }
  }
  return{recovery,gameQueue,systemAi,dispatched,gameRequeuedTaskIds:[...gameRequeuedTaskIds]};
}

if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
  const args=parseArgs();
  const recoveryFile=clean(args.recovery)||'.vibe2/recovery-queue.json';
  const gameFile=clean(args.queue)||'.vibe2/queue.json';
  const systemFile=clean(args['system-ai'])||'.vibe2/system-ai-queue.json';
  const result=dispatchRecovery({
    recoveryInput:readJson(recoveryFile,{tasks:[]}),
    gameQueueInput:readJson(gameFile,{tasks:[]}),
    systemAiQueueInput:readJson(systemFile,{tasks:[]}),
    route:clean(args.route)||'all',
    sourceTaskId:args['source-task']
  });
  writeJson(recoveryFile,result.recovery);
  if(['all','vibe'].includes(clean(args.route||'all').toLowerCase()))writeJson(gameFile,result.gameQueue);
  if(['all','vibe','system-ai'].includes(clean(args.route||'all').toLowerCase()))writeJson(systemFile,result.systemAi);
  console.log('RECOVERY_DISPATCH_COUNT='+result.dispatched.length);
  console.log('RECOVERY_GAME_REQUEUED_COUNT='+result.gameRequeuedTaskIds.length);
  for(const row of result.dispatched)console.log('RECOVERY_DISPATCH='+row.id+':'+row.owner+':'+row.touched);
}
