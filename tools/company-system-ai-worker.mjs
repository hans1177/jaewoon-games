// 파일명: tools/company-system-ai-worker.mjs
// 역할: 외부 Gemini API가 배정된 시스템 작업을 격리 후보 브랜치에서 수행한다. 로컬 AI 대체 실행은 금지한다.
// 안전: 게임 소스/중앙 정책 직접 수정 금지, 정확 일치 편집만 허용, 원문 모델 출력 저장 금지.

import fs from 'node:fs';
import {requestGeminiFreePair} from './vibe2-gemini-free-rotation.mjs';
import path from 'node:path';
import crypto from 'node:crypto';
import {execFileSync} from 'node:child_process';
import { pathToFileURL } from 'node:url';
import { buildNeuralDiagnosis } from './vibe2-neural-diagnosis.mjs';
import { reviewSystemAiQaContract } from './company-system-ai-qa-contract-review.mjs';

const clean=v=>String(v??'').trim();
const MODEL=process.env.SYSTEM_AI_GEMINI_MODEL||'gemini-3.8-flash';
const TIMEOUT=Math.max(30000,Math.min(600000,Number(process.env.SYSTEM_AI_TIMEOUT_MS||360000)));
const NUM_PREDICT=Math.max(4096,Math.min(16384,Number(process.env.SYSTEM_AI_NUM_PREDICT||8192)));
const MAX_TOTAL_CONTEXT=420000;
const MAX_FILE_CONTEXT=140000;
const MAX_EDITS=12;
const GAME_SOURCE_PREFIXES=['web-games/','roblox-games/','unity-games/','unreal-games/','godot-games/','uefn-games/'];
const FORBIDDEN_PREFIXES=[];
const FORBIDDEN_FILES=new Set(['company-learning/platform-release-roadmap.json','company-learning/company-log-map.json','company-learning/company-architecture-map.json','company-learning/security-immune-system.json']);
const ALLOWED_PREFIXES=['tools/','qa/','assets/','.github/workflows/','company-learning/'];
// 게임의 실제 소스는 기존 Vibe2 소스 작업자만 작성한다. 시스템 AI에는 읽기 근거만 허용한다.
const READABLE_PREFIXES=[...ALLOWED_PREFIXES,...GAME_SOURCE_PREFIXES];
const READ_ONLY_CONTEXT_FILES=new Set(['game-catalog.json']);
function readJson(file){return JSON.parse(fs.readFileSync(file,'utf8'));}
function writeJson(file,value){fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,JSON.stringify(value,null,2)+'\n','utf8');}
function parseArgs(argv=process.argv.slice(2)){return Object.fromEntries(argv.filter(x=>x.startsWith('--')&&x.includes('=')).map(x=>{const [k,...v]=x.slice(2).split('=');return[k,v.join('=')]}));}
function posix(v){return clean(v).replaceAll('\\','/').replace(/^\.\//,'');}
function unique(xs=[]){return [...new Set((xs||[]).map(clean).filter(Boolean))];}
function validateBasePath(file){const p=posix(file);if(!p||p.startsWith('/')||p.includes('..'))throw new Error(`SYSTEM_AI_PATH_INVALID:${p}`);if(FORBIDDEN_PREFIXES.some(prefix=>p.startsWith(prefix)))throw new Error(`SYSTEM_AI_PATH_FORBIDDEN:${p}`);return p;}
function safeReadPath(file){const p=validateBasePath(file);if(!READABLE_PREFIXES.some(prefix=>p.startsWith(prefix))&&!READ_ONLY_CONTEXT_FILES.has(p))throw new Error(`SYSTEM_AI_READ_PATH_OUTSIDE_ALLOWED_SCOPE:${p}`);return p;}
function safeWritePath(file){const p=validateBasePath(file);if(GAME_SOURCE_PREFIXES.some(prefix=>p.startsWith(prefix)))throw new Error(`SYSTEM_AI_GAME_SOURCE_WRITE_FORBIDDEN:${p}`);if(!ALLOWED_PREFIXES.some(prefix=>p.startsWith(prefix))||READ_ONLY_CONTEXT_FILES.has(p))throw new Error(`SYSTEM_AI_WRITE_PATH_OUTSIDE_ALLOWED_SCOPE:${p}`);if(FORBIDDEN_FILES.has(p))throw new Error(`SYSTEM_AI_POLICY_WRITE_FORBIDDEN:${p}`);return p;}
export function validateAutoQaSourceRevision(task={},repoRoot=process.cwd()){
  if(!unique(task.evidence).includes('qa-auto-source-sync:v1'))return;
  const files=unique(task.responsibleFiles);
  if(files.length!==1||!/^qa\/[A-Za-z0-9_-]+\.test\.mjs$/.test(files[0]))throw Error('QA_AUTO_ASSIGNMENT_SCOPE_INVALID');
  const bindings=unique(task.evidence).filter(e=>e.startsWith('qa-auto-source-blob:'));
  if(!bindings.length)throw Error('QA_AUTO_SOURCE_BINDING_REQUIRED');
  const bound=new Set();
  for(const binding of bindings){
    const m=/^qa-auto-source-blob:([a-f0-9]{40}):([A-Za-z0-9_./-]+)$/.exec(binding);
    if(!m)throw Error('QA_AUTO_SOURCE_BINDING_INVALID');
    const source=safeReadPath(m[2]);
    if(source.startsWith('qa/')||source.startsWith('company-learning/'))throw Error('QA_AUTO_SOURCE_BINDING_INVALID');
    const file=path.resolve(repoRoot,source);
    if(!fs.existsSync(file)||!fs.lstatSync(file).isFile()||fs.lstatSync(file).isSymbolicLink()||!fs.realpathSync(file).startsWith(fs.realpathSync(repoRoot)+path.sep))throw Error('QA_AUTO_SOURCE_MISSING:'+source);
    const actual=execFileSync('git',['hash-object','--',file],{cwd:repoRoot,encoding:'utf8'}).trim();
    if(actual!==m[1])throw Error('QA_AUTO_SOURCE_REVISION_CHANGED:'+source);
    bound.add(source);
  }
  if(unique(task.contextFiles).some(file=>!bound.has(file)))throw Error('QA_AUTO_SOURCE_CONTEXT_UNBOUND');
}
export function validateSystemAiTaskPreflight(task={}){validateAutoQaSourceRevision(task);if(clean(task.status)!=='running')throw new Error('SYSTEM_AI_TASK_NOT_RESERVED');const responsibleFiles=unique(task.responsibleFiles).map(safeWritePath);if(!responsibleFiles.length)throw new Error('SYSTEM_AI_RESPONSIBLE_FILES_REQUIRED');const contextFiles=unique(task.contextFiles).map(safeReadPath);return{taskId:clean(task.id),responsibleFiles,contextFiles,infrastructureClass:'PREFLIGHT_PASS'};}
function excerpt(file,patterns=[]){const text=fs.existsSync(file)?fs.readFileSync(file,'utf8'):'';if(text.length<=MAX_FILE_CONTEXT&&!patterns.length)return text;const lines=text.split('\n'),hits=[];for(let i=0;i<lines.length;i++)if(patterns.some(p=>lines[i].includes(p)))hits.push(i);if(!hits.length)return text.slice(0,MAX_FILE_CONTEXT);const ranges=[];for(const hit of hits.slice(0,12)){const a=Math.max(0,hit-55),b=Math.min(lines.length-1,hit+55),last=ranges.at(-1);if(last&&a<=last[1]+1)last[1]=Math.max(last[1],b);else ranges.push([a,b]);}return ranges.map(([a,b])=>`[LINES ${a+1}-${b+1}]\n${lines.slice(a,b+1).join('\n')}`).join('\n\n').slice(0,MAX_FILE_CONTEXT);}
function parseModelJson(raw=''){const text=clean(raw).replace(/^```(?:json)?/i,'').replace(/```$/,'').trim();const a=text.indexOf('{'),b=text.lastIndexOf('}');if(a<0||b<a)throw new Error('SYSTEM_AI_MODEL_JSON_MISSING');return JSON.parse(text.slice(a,b+1));}
async function requestModel(prompt,{maxPredict=NUM_PREDICT,invocation=null,preferredRole='CODE_REPAIR'}={}){
  const key=clean(process.env.GEMINI_API_KEY);
  if(!key)throw new Error('SYSTEM_AI_GEMINI_KEY_MISSING_NO_LOCAL_FALLBACK');
  const declared=clean(process.env.SYSTEM_AI_GEMINI_MODEL||'gemini-3.8-flash');
  if(declared!=='gemini-3.8-flash')throw new Error('SYSTEM_AI_GEMINI_MODEL_INVALID');
  const {text,model,provider}=await requestGeminiFreePair({
    apiKey:key,
    contents:[{role:'user',parts:[{text:String(prompt)}]}],
    temperature:.05,maxOutputTokens:Math.min(16384,Math.max(512,maxPredict)),
    timeoutMs:TIMEOUT,responseMimeType:'application/json',preferredRole
  });
  if(invocation){invocation.model=clean(model);invocation.provider=clean(provider);}
  return text;
}

function strategyHash(value){return crypto.createHash('sha256').update(String(value??''),'utf8').digest('hex');}
function failedStrategyFingerprints(task={}){
  const direct=unique(task.failedStrategyFingerprints);
  const evidence=unique(task.evidence).filter(x=>x.startsWith('failed-strategy-fingerprint:')).map(x=>clean(x.slice('failed-strategy-fingerprint:'.length)));
  return unique([...direct,...evidence]).filter(x=>/^[a-f0-9]{64}$/i.test(x));
}
function repairStrategyFingerprint(task={},edits=[],newFiles=[]){
  const causal=causalTaskContext(task);
  const shape={
    failureSignature:causal.failureSignature||null,
    // [전략 지문] 서로 다른 파일의 순서는 무시하고, 같은 파일의 연속 수정 순서는 보존한다.
    edits:(edits||[]).map((row,index)=>({path:posix(row.path),findSha256:strategyHash(String(row.find??'')),replaceSha256:strategyHash(String(row.replace??'')),index}))
      .sort((a,b)=>a.path.localeCompare(b.path)||a.index-b.index)
      .map(({index,...row})=>row),
    newFiles:(newFiles||[]).map(row=>({path:posix(row.path),contentSha256:strategyHash(String(row.content??''))})).sort((a,b)=>a.path.localeCompare(b.path))
  };
  return strategyHash(JSON.stringify(shape));
}
function evidenceValue(task={},prefix=''){
  const row=[...unique(task.evidence)].reverse().find(x=>x.startsWith(prefix));
  return row?clean(row.slice(prefix.length)):null;
}
function knownGoodReference(task={}){
  return clean(task.knownGoodRevision||task.knownGoodSourceRevision)
    ||evidenceValue(task,'known-good-revision:')
    ||evidenceValue(task,'known-good-source:')
    ||null;
}
function systemAiHypothesisPlan(task={}){
  const diagnosis=buildNeuralDiagnosis({task,project:{}});
  const rejected=new Set(unique([
    ...(task.failedHypothesisIds||[]),
    ...unique(task.evidence).filter(x=>x.startsWith('hypothesis-rejected:')).map(x=>clean(x.slice('hypothesis-rejected:'.length)))
  ]));
  let hypotheses=(diagnosis.hypotheses||[]).map(row=>({
    id:clean(row.id),
    system:clean(row.system)||'UNKNOWN',
    confidence:Number(row.confidence||0),
    reason:clean(row.reason),
    rejected:rejected.has(clean(row.id))
  }));
  if(hypotheses.length<2){
    const fallback=[
      {id:'responsible-source-defect',system:'RESPONSIBLE_SOURCE',confidence:.48,reason:'Assigned responsible implementation may contain the causal defect'},
      {id:'execution-integration-path-defect',system:'EXECUTION_PATH',confidence:.34,reason:'Execution, runner, integration, or evidence transport may be the causal defect'},
      {id:'contract-or-evidence-mismatch',system:'CONTRACT_EVIDENCE',confidence:.18,reason:'Observed failure may be caused by a stale contract or evidence mismatch'}
    ];
    for(const row of fallback)if(!hypotheses.some(x=>x.id===row.id))hypotheses.push({...row,rejected:rejected.has(row.id)});
  }
  hypotheses=hypotheses.slice(0,6);
  const viable=hypotheses.filter(row=>!row.rejected);
  const selected=viable[0]||hypotheses[0]||null;
  const knownGood=knownGoodReference(task);
  return{
    hypotheses,
    selectedHypothesisId:selected?.id||null,
    rejectedHypothesisIds:[...rejected],
    knownGoodRevision:knownGood,
    diagnosisResponsibility:clean(diagnosis.responsibility?.system)||'UNKNOWN',
    diagnosisFailureStage:clean(diagnosis.actionRecommendation?.failureStage)||null,
    requiresFalsification:Boolean(task.taskType==='bottleneck-repair'||task.retries>0||task.sourceMutationRequired===true)
  };
}
function causalTaskContext(task={}){
  const evidence=unique(task.evidence);
  const fromEvidence=prefix=>clean([...evidence].reverse().find(x=>x.startsWith(prefix))?.slice(prefix.length));
  const failureStage=clean(task.failureStage||task.currentStep||task.phase)||fromEvidence('recovery-exact-stage:')||fromEvidence('failure-stage:')||null;
  const failureSignature=clean(task.failureSignature)||fromEvidence('system-steward:failure-signature:')||fromEvidence('failure-cause:')||clean(task.blocker||task.lastOutcome)||null;
  const retryCount=Math.max(0,Number(task.retries||task.recoveryGeneration||0)||0);
  const priorEvidence=evidence.slice(-24);
  const priorFailedStrategyFingerprints=failedStrategyFingerprints(task);
  return{failureStage,failureSignature,retryCount,priorEvidence,priorFailedStrategyFingerprints};
}

function shouldUseDeepReasoning(task={}){
  const evidence=unique(task.evidence);
  return clean(task.taskType).toLowerCase()==='bottleneck-repair'
    ||Number(task.retries||0)>0
    ||task.sourceMutationRequired===true
    ||evidence.some(x=>x==='system-ai-common-bottleneck:YES'
      ||x.startsWith('system-ai-representative-canary:')
      ||x==='primary-ai-collaboration-reason:COMMON_BOTTLENECK'
      ||x==='primary-ai-collaboration-reason:SHARED_SYSTEM_AI_INFRASTRUCTURE');
}
function buildRepairCriticPrompt(task={},answer={},contexts=[]){
  const causal=causalTaskContext(task),hypothesisPlan=systemAiHypothesisPlan(task);
  const compactContext=contexts.slice(0,6).map(x=>({path:x.path,content:String(x.content||'').slice(0,6000)}));
  return[
    'You are the adversarial critic for a Vibe-directed bottleneck repair proposal.',
    'Do not edit files directly. Evaluate whether the proposed causal hypothesis and repair strategy are actually supported by the supplied evidence.',
    'Prefer the smallest assigned-file blast radius that can satisfy the exact verification.',
    'Reject QA bypasses, fake PASS evidence, wrapper-only patches, authority expansion, unassigned files, and repeated failed strategies.',
    'If the proposal is weak, return REVISE with a corrected revisedAnswer using the same implementation schema. If it is sound, return PASS.',
    'Do not output private chain-of-thought. Return concise weak points and corrections only.',
    'Schema: {"verdict":"PASS|REVISE","preferredStrategyId":"...","weakPoints":["..."],"requiredCorrections":["..."],"revisedAnswer":null OR {"summary":"...","selectedHypothesisId":"...","falsifiedHypothesisIds":["..."],"knownGoodComparison":"...","strategyOptions":[{"id":"...","summary":"...","risk":"LOW|MEDIUM|HIGH","files":["assigned/file"]}],"selectedStrategyId":"...","edits":[{"path":"...","find":"small exact unique text","replace":"replacement"}],"newFiles":[{"path":"...","content":"..."}],"recommendedTests":["..."],"risks":["..."]}}.',
    'TASK ID: '+clean(task.id),
    'FAILURE STAGE: '+(causal.failureStage||'UNSPECIFIED'),
    'FAILURE SIGNATURE: '+(causal.failureSignature||'UNSPECIFIED'),
    'RESPONSIBLE FILES: '+unique(task.responsibleFiles).join(', '),
    'ACCEPTANCE: '+unique(task.acceptanceCriteria).join(' | '),
    'FAILED STRATEGY FINGERPRINTS: '+(causal.priorFailedStrategyFingerprints.join(',')||'NONE'),
    'HYPOTHESES: '+JSON.stringify(hypothesisPlan.hypotheses),
    'RECENT EVIDENCE: '+causal.priorEvidence.join(' | '),
    'PROPOSED ANSWER: '+JSON.stringify(answer),
    'SCOPED CONTEXT: '+JSON.stringify(compactContext)
  ].join('\n').slice(0,MAX_TOTAL_CONTEXT);
}
function normalizeRepairCritic(input={}){
  const verdict=clean(input.verdict).toUpperCase();
  if(!['PASS','REVISE'].includes(verdict))throw new Error('SYSTEM_AI_CRITIC_VERDICT_INVALID:'+verdict);
  if(verdict==='REVISE'&&(!input.revisedAnswer||typeof input.revisedAnswer!=='object'))throw new Error('SYSTEM_AI_CRITIC_REVISED_ANSWER_REQUIRED');
  return{
    verdict,
    preferredStrategyId:clean(input.preferredStrategyId)||null,
    weakPoints:unique(input.weakPoints).slice(0,12),
    requiredCorrections:unique(input.requiredCorrections).slice(0,12),
    revisedAnswer:verdict==='REVISE'?input.revisedAnswer:null
  };
}

function buildPrompt(task,contexts,learningContext={}){
  const learning=clean(learningContext.guidance),causal=causalTaskContext(task),hypothesisPlan=systemAiHypothesisPlan(task);
  const hypothesisRows=hypothesisPlan.hypotheses.map(row=>`VALID_HYPOTHESIS_ID=${row.id} system=${row.system} confidence=${row.confidence.toFixed(2)} rejected=${row.rejected?'YES':'NO'} reason=${row.reason}`);
  return[
    'You are an external system-engineering AI worker supervised by the primary AI.',
    'You may modify ONLY the explicitly listed responsible system files. Game source editing belongs exclusively to the canonical external-Gemini Vibe2 source worker; never modify game source from this system worker.',
    'Never modify central policy/log/architecture/security policy files. Never weaken QA, runtime, release, security, or regression gates.',
    'If this is a verified stale-QA-contract repair, change tests only when current central policy and current responsible implementation prove the contract drift. Never turn a real implementation failure into a test-only fix, and never reduce assertion or test coverage.',
    'Solve the assigned root cause directly; do not add catch-and-ignore bypasses, fake PASS evidence, or wrapper-only patches.',
    'For recovery work, use the exact failure stage and failure signature as causal constraints. Do not repeat a previously failed repair strategy without new causal evidence.',
    'Before editing, compare multiple causal hypotheses against the supplied evidence. Explicitly reject contradicted hypotheses and repair only the strongest surviving hypothesis.',
    'For bottleneck-repair, retry, common-bottleneck, or sourceMutationRequired work, include at least two distinct strategyOptions with unique nonempty string IDs, assigned-file scopes, and select one of those IDs.',
    'selectedHypothesisId MUST exactly match one non-rejected VALID_HYPOTHESIS_ID shown below. Do not use list numbers, generic words, invented IDs, or a rejected hypothesis.',
    'For deep repair, the strategyOptions JSON array MUST contain at least two different strategies; selectedStrategyId MUST exactly match an option ID. Return all required schema keys even when concise.',
    'If a known-good revision is supplied, compare the failing responsibility area against that known-good reference before choosing a repair. If none is supplied, do not invent one.',
    'Preserve already verified checkpoints and change the responsible source before revalidating the same failure signature when sourceMutationRequired is true.',
    'Only edit EXISTING assigned files. For missing assigned files, use newFiles only if creation is explicitly needed for this task. Never invent missing paths.',
    'Return compact JSON only. Do not use markdown or repeat unchanged file content.',
    'Schema: {"summary":"...","selectedHypothesisId":"...","falsifiedHypothesisIds":["..."],"knownGoodComparison":"...","strategyOptions":[{"id":"...","summary":"...","risk":"LOW|MEDIUM|HIGH","files":["assigned/file"]}],"selectedStrategyId":"...","edits":[{"path":"...","find":"small exact unique text","replace":"replacement"}],"newFiles":[{"path":"...","content":"..."}],"recommendedTests":["..."],"risks":["..."]}.',
    'Keep find strings to the smallest unique blocks and keep prose concise so JSON cannot be truncated.',
    `TASK ID: ${clean(task.id)}`,
    `GOAL: ${clean(task.goal)}`,
    `FAILURE STAGE: ${causal.failureStage||'UNSPECIFIED'}`,
    `FAILURE SIGNATURE: ${causal.failureSignature||'UNSPECIFIED'}`,
    `RETRY COUNT: ${causal.retryCount}`,
    `SOURCE MUTATION REQUIRED: ${task.sourceMutationRequired===true?'YES':'NO'}`,
    `FAILED REPAIR STRATEGY FINGERPRINTS: ${causal.priorFailedStrategyFingerprints.join(',')||'NONE'}`,
    `KNOWN GOOD REVISION: ${hypothesisPlan.knownGoodRevision||'NONE_DO_NOT_INVENT'}`,
    `HYPOTHESIS FALSIFICATION REQUIRED: ${hypothesisPlan.requiresFalsification?'YES':'NO'}`,
    'CAUSAL HYPOTHESES:',
    ...hypothesisRows,
    `DETERMINISTIC LEADING HYPOTHESIS: ${hypothesisPlan.selectedHypothesisId||'NONE'}`,
    `ACCEPTANCE: ${unique(task.acceptanceCriteria).join(' | ')}`,
    `RESPONSIBLE FILES: ${unique(task.responsibleFiles).join(', ')}`,
    `MISSING ASSIGNED FILES (edits forbidden): ${contexts.filter(row=>row.missing).map(row=>row.path).join(', ')||'NONE'}`,
    ...(causal.priorEvidence.length?['RECENT CAUSAL EVIDENCE:',causal.priorEvidence.join(' | ')]:[]),
    ...(learning?['VERIFIED VIBE LEARNING (advisory only; fresh verification remains mandatory):',learning]:[]),
    'CONTEXT:',
    ...contexts.map(x=>`\n--- ${x.path} ---\n${x.content}`)
  ].join('\n').slice(0,MAX_TOTAL_CONTEXT);
}
export async function runSystemAiWorker({taskFile,outputFile='/tmp/company-system-ai-result.json',responseFile='',criticResponseFile='',learningContextFile=''}={}){const task=readJson(taskFile);const preflight=validateSystemAiTaskPreflight(task);const files=preflight.responsibleFiles;const contextFiles=unique([...(task.contextFiles||[]),...files]).map(safeReadPath),focus=task.focusPatterns&&typeof task.focusPatterns==='object'?task.focusPatterns:{},contexts=[];for(const file of contextFiles){if(!fs.existsSync(file)&&!files.includes(file))continue;const missing=!fs.existsSync(file);contexts.push({path:file,content:missing?'[FILE_MISSING_IN_CHECKOUT]':excerpt(file,Array.isArray(focus[file])?focus[file].map(clean):[]),missing});}const learningContext=learningContextFile&&fs.existsSync(learningContextFile)?readJson(learningContextFile):{};const prompt=buildPrompt(task,contexts,learningContext);const appliedModel={model:'',provider:''};let raw;if(responseFile)raw=fs.readFileSync(responseFile,'utf8');else{try{raw=await requestModel(prompt,{invocation:appliedModel});}catch(firstError){raw=await requestModel(prompt+'\nSTRICT RETRY: the previous model request aborted. Return one compact valid JSON object only, make only necessary assigned-file changes, and avoid repetitive prose.',{maxPredict:4096,invocation:appliedModel});}}let answer;try{answer=parseModelJson(raw);}catch(firstError){if(responseFile)throw firstError;raw=await requestModel(prompt+'\nSTRICT RETRY: return exactly one valid JSON object only; no prose, markdown, or reasoning.',{maxPredict:Math.min(16384,NUM_PREDICT+4096),invocation:appliedModel});answer=parseModelJson(raw);}let edits=Array.isArray(answer.edits)?answer.edits:[],newFiles=Array.isArray(answer.newFiles)?answer.newFiles:[];if(!responseFile&&!edits.length&&!newFiles.length){raw=await requestModel(prompt+'\nSTRICT RETRY: the previous response made no change. Produce at least one necessary scoped edit or new assigned file that directly satisfies the acceptance criteria. Do not invent work outside RESPONSIBLE FILES.',{maxPredict:Math.min(16384,NUM_PREDICT+4096),invocation:appliedModel});answer=parseModelJson(raw);edits=Array.isArray(answer.edits)?answer.edits:[];newFiles=Array.isArray(answer.newFiles)?answer.newFiles:[];}// [외부 무료 모델 응답 검증] 잘못된 가설 식별자·전략 목록은 한 번만 정확한 형식으로 재생성한다. 기준을 완화하거나 자동 승인하지 않는다.
const deepReasoningUsed=shouldUseDeepReasoning(task);
if(!responseFile){
  const schemaPlan=systemAiHypothesisPlan(task);
  const allowedHypothesisIds=schemaPlan.hypotheses.filter(row=>!row.rejected).map(row=>row.id);
  const allowedFiles=new Set(files);
  const answerIsSchemaValid=value=>{
    const selected=clean(value.selectedHypothesisId)||schemaPlan.selectedHypothesisId;
    if(selected&&!allowedHypothesisIds.includes(selected))return false;
    if(!deepReasoningUsed)return true;
    const options=Array.isArray(value.strategyOptions)?value.strategyOptions:[];
    const optionIds=options.map(row=>clean(row.id));
    return optionIds.length>=2
      &&optionIds.every(Boolean)
      &&new Set(optionIds).size===optionIds.length
      &&options.every(row=>unique(row.files).map(posix).every(file=>allowedFiles.has(file)))
      &&optionIds.includes(clean(value.selectedStrategyId));
  };
  if(!answerIsSchemaValid(answer)){
    const allowed=allowedHypothesisIds.join(', ');
    raw=await requestModel(prompt+'\nSTRICT SCHEMA REPAIR: The previous response was invalid. selectedHypothesisId must be one EXACT non-rejected ID from: '+allowed+'. Do not use numeric list indexes. For deep repair provide at least TWO distinct strategyOptions with different string IDs and only assigned files, and selectedStrategyId must name one option. Include necessary edits; output one compact JSON object with all required keys. Do not weaken any verification requirement.',{maxPredict:Math.min(16384,NUM_PREDICT+2048),invocation:appliedModel});
    answer=parseModelJson(raw);
    edits=Array.isArray(answer.edits)?answer.edits:[];
    newFiles=Array.isArray(answer.newFiles)?answer.newFiles:[];
    if(!answerIsSchemaValid(answer))throw new Error('SYSTEM_AI_MODEL_SEMANTIC_SCHEMA_INVALID');
  }
}
let critic={verdict:deepReasoningUsed?'TEST_INJECTED_PASS':'NOT_USED',preferredStrategyId:null,weakPoints:[],requiredCorrections:[],revisedAnswer:null};if(deepReasoningUsed){if(criticResponseFile){critic=normalizeRepairCritic(parseModelJson(fs.readFileSync(criticResponseFile,'utf8')));}else if(!responseFile){const criticRaw=await requestModel(buildRepairCriticPrompt(task,answer,contexts),{maxPredict:4096,preferredRole:'VERIFY'});critic=normalizeRepairCritic(parseModelJson(criticRaw));}if(critic.verdict==='REVISE'){answer=critic.revisedAnswer;edits=Array.isArray(answer.edits)?answer.edits:[];newFiles=Array.isArray(answer.newFiles)?answer.newFiles:[];}}const hypothesisPlan=systemAiHypothesisPlan(task);const validHypothesisIds=new Set(hypothesisPlan.hypotheses.filter(x=>!x.rejected).map(x=>x.id));let selectedHypothesisId=clean(answer.selectedHypothesisId)||hypothesisPlan.selectedHypothesisId;if(selectedHypothesisId&&!validHypothesisIds.has(selectedHypothesisId))throw new Error('SYSTEM_AI_INVALID_OR_REJECTED_HYPOTHESIS:'+selectedHypothesisId);const strategyOptions=(Array.isArray(answer.strategyOptions)?answer.strategyOptions:[]).map(row=>({id:clean(row.id),summary:clean(row.summary).slice(0,600),risk:['LOW','MEDIUM','HIGH'].includes(clean(row.risk).toUpperCase())?clean(row.risk).toUpperCase():'MEDIUM',files:unique(row.files).map(posix)})).filter(row=>row.id);const assignedStrategyFiles=new Set(files);if(deepReasoningUsed&&!responseFile&&strategyOptions.length<2)throw new Error('SYSTEM_AI_DEEP_STRATEGY_OPTIONS_REQUIRED');for(const row of strategyOptions)if(row.files.some(file=>!assignedStrategyFiles.has(file)))throw new Error('SYSTEM_AI_DEEP_STRATEGY_SCOPE_EXPANSION:'+row.id);const selectedStrategyId=clean(answer.selectedStrategyId)||(strategyOptions[0]?.id)||null;if(strategyOptions.length&&selectedStrategyId&&!strategyOptions.some(row=>row.id===selectedStrategyId))throw new Error('SYSTEM_AI_SELECTED_STRATEGY_INVALID:'+selectedStrategyId);if(deepReasoningUsed&&!responseFile&&critic.preferredStrategyId&&selectedStrategyId!==critic.preferredStrategyId)throw new Error('SYSTEM_AI_CRITIC_STRATEGY_NOT_FOLLOWED:'+selectedStrategyId);// [원인 반증 증거] 모델이 단독으로 주장한 반증은 검증된 실패 가설 목록에 올리지 않는다.
const falsifiedHypothesisIds=unique(answer.falsifiedHypothesisIds)
  .filter(id=>hypothesisPlan.hypotheses.some(x=>x.id===id&&x.rejected));const knownGoodComparison=clean(answer.knownGoodComparison)||(hypothesisPlan.knownGoodRevision?'KNOWN_GOOD_REFERENCE_AVAILABLE_NOT_EXPLICITLY_COMPARED':'NO_KNOWN_GOOD_REFERENCE');const strategyFingerprint=repairStrategyFingerprint(task,edits,newFiles),priorFailedStrategies=failedStrategyFingerprints(task);if(priorFailedStrategies.includes(strategyFingerprint))throw new Error('SYSTEM_AI_REPEATED_FAILED_STRATEGY:'+strategyFingerprint);const rawSha256=crypto.createHash('sha256').update(raw).digest('hex'),appliedAnswerSha256=crypto.createHash('sha256').update(JSON.stringify(answer)).digest('hex'),criticDecisionSha256=deepReasoningUsed?crypto.createHash('sha256').update(JSON.stringify({verdict:critic.verdict,preferredStrategyId:critic.preferredStrategyId,weakPoints:critic.weakPoints,requiredCorrections:critic.requiredCorrections})).digest('hex'):null,allowed=new Set(files);
// [자가복구 원자성] 전체 수정 내용을 메모리에서 검증하고, QA 승인 전에는 소스를 쓰지 않는다.
const qaEvolutionRequested=unique(task.evidence).includes('qa-auto-source-sync:v1')||clean(task.failureClass).toUpperCase()==='STALE_QA_CONTRACT'||clean(task.taskType).toLowerCase()==='qa-contract-repair'||unique(task.evidence).includes('qa-contract-drift:VERIFIED');
if(edits.length+newFiles.length>MAX_EDITS)throw new Error('SYSTEM_AI_EDIT_LIMIT');
const staged=new Map(),originals=new Map();
const qaBeforeByPath={};
if(qaEvolutionRequested)for(const file of files)if(file.startsWith('qa/')&&fs.existsSync(file))qaBeforeByPath[file]=fs.readFileSync(file,'utf8');
for(const edit of edits){
  const p=safeWritePath(edit.path);
  if(!allowed.has(p))throw new Error(`SYSTEM_AI_UNASSIGNED_FILE:${p}`);
  if(!fs.existsSync(p))throw new Error(`SYSTEM_AI_EDIT_FILE_MISSING:${p}`);
  if(!originals.has(p))originals.set(p,fs.readFileSync(p,'utf8'));
  const original=staged.has(p)?staged.get(p):originals.get(p);
  const find=String(edit.find??''),replace=String(edit.replace??'');
  if(!find)throw new Error(`SYSTEM_AI_EMPTY_FIND:${p}`);
  const first=original.indexOf(find);
  if(first<0)throw new Error(`SYSTEM_AI_FIND_MISSING:${p}`);
  if(original.indexOf(find,first+find.length)>=0)throw new Error(`SYSTEM_AI_FIND_NOT_UNIQUE:${p}`);
  if(find===replace)throw new Error(`SYSTEM_AI_NO_OP_EDIT:${p}`);
  staged.set(p,original.slice(0,first)+replace+original.slice(first+find.length));
}
for(const row of newFiles){
  const p=safeWritePath(row.path);
  if(!allowed.has(p))throw new Error(`SYSTEM_AI_UNASSIGNED_NEW_FILE:${p}`);
  if(staged.has(p)||fs.existsSync(p))throw new Error(`SYSTEM_AI_NEW_FILE_EXISTS:${p}`);
  staged.set(p,String(row.content??''));
}
const changedFiles=[...staged.keys()].filter(p=>!originals.has(p)||staged.get(p)!==originals.get(p));
if(!changedFiles.length)throw new Error('SYSTEM_AI_NO_CHANGE');
let qaContractReview={version:1,required:false,allowed:true,verifiedContractDrift:false,reason:'NOT_REQUESTED',evidence:['system-ai-qa-contract-review:NOT_REQUIRED']};
if(qaEvolutionRequested&&changedFiles.some(file=>file.startsWith('qa/'))){
  const qaAfterByPath={};
  for(const file of changedFiles)if(file.startsWith('qa/'))qaAfterByPath[file]=staged.get(file);
  const policyPath=clean(process.env.COMPANY_VERIFIED_POLICY_PATH);
  if(!policyPath||!fs.existsSync(policyPath))throw new Error('SYSTEM_AI_QA_VERIFIED_POLICY_REQUIRED');
  const policy=readJson(policyPath),securityPolicy=readJson('company-learning/security-immune-system.json');
  qaContractReview=reviewSystemAiQaContract({task,beforeByPath:qaBeforeByPath,afterByPath:qaAfterByPath,policy,securityPolicy});
  if(!qaContractReview.allowed)throw new Error('SYSTEM_AI_QA_EVOLUTION_REJECTED:'+qaContractReview.reason);
}
const gameSourceWrite=changedFiles.some(file=>GAME_SOURCE_PREFIXES.some(prefix=>file.startsWith(prefix)));if(gameSourceWrite)throw new Error('SYSTEM_AI_GAME_SOURCE_WRITE_FORBIDDEN_POST_EDIT');const causal=causalTaskContext(task);const result={version:3,kind:'company-system-ai-result',taskId:clean(task.id),model:clean(appliedModel.model)||MODEL,provider:clean(appliedModel.provider)||(responseFile?'TEST_FIXTURE_NOT_LIVE':'UNVERIFIED'),summary:clean(answer.summary).slice(0,1200),changedFiles,recommendedTests:unique(answer.recommendedTests).slice(0,12),risks:unique(answer.risks).slice(0,12),failureStage:causal.failureStage,failureSignature:causal.failureSignature,retryCount:causal.retryCount,causalEvidenceCount:causal.priorEvidence.length,causalContextBound:true,sourceMutationRequired:task.sourceMutationRequired===true,hypothesisPlanBound:true,hypothesisCandidates:hypothesisPlan.hypotheses.map(x=>({id:x.id,system:x.system,confidence:x.confidence,rejected:x.rejected})),selectedHypothesisId,falsifiedHypothesisIds,knownGoodRevision:hypothesisPlan.knownGoodRevision,knownGoodComparison,deepReasoningUsed,strategyOptions,selectedStrategyId,criticVerdict:critic.verdict,criticPreferredStrategyId:critic.preferredStrategyId,criticWeakPoints:critic.weakPoints,criticRequiredCorrections:critic.requiredCorrections,criticDecisionSha256,criticRawStored:false,appliedAnswerSha256,repairStrategyFingerprint:strategyFingerprint,previousFailedStrategyCount:priorFailedStrategies.length,repeatedFailedStrategyBlocked:true,rawModelOutputSha256:rawSha256,rawModelOutputStored:false,gameSourceWrite,gameSourceWriteMode:gameSourceWrite?'ISOLATED_ASSIGNED_CANDIDATE_ONLY':'NONE',centralPolicyWrite:false,qaGateWeakening:false,supervisorReviewRequired:true,workerSelfAcceptance:false,learningCandidate:true,learningRoute:'EXISTING_VIBE_LEARNING_MOTOR',learningKnowledgeIds:unique(learningContext.exactKnowledgeIds).slice(0,20),verifiedLearningApplied:unique(learningContext.exactKnowledgeIds).length>0,qaContractReview};// [자가복구 확정] 파일 쓰기 중 실패하면 이번 변경을 원래 상태로 복구한다.
const written=[];
try{
  for(const p of changedFiles){
    written.push(p);
    fs.mkdirSync(path.dirname(p),{recursive:true});
    fs.writeFileSync(p,staged.get(p),'utf8');
  }
  writeJson(outputFile,result);
}catch(error){
  for(const p of written.reverse()){
    if(originals.has(p))fs.writeFileSync(p,originals.get(p),'utf8');
    else fs.rmSync(p,{force:true});
  }
  throw error;
}
return result;}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){const args=parseArgs();if(clean(args.preflight)==='true'){const result=validateSystemAiTaskPreflight(readJson(clean(args.task)));console.log('COMPANY_SYSTEM_AI_PREFLIGHT=PASS');console.log(`COMPANY_SYSTEM_AI_TASK=${result.taskId}`);console.log(`COMPANY_SYSTEM_AI_PREFLIGHT_RESPONSIBLE=${result.responsibleFiles.length}`);console.log(`COMPANY_SYSTEM_AI_PREFLIGHT_CONTEXT=${result.contextFiles.length}`);}else{const result=await runSystemAiWorker({taskFile:clean(args.task),outputFile:clean(args.output)||'/tmp/company-system-ai-result.json',responseFile:clean(args.response),criticResponseFile:clean(args['critic-response']),learningContextFile:clean(args['learning-context'])});console.log('COMPANY_SYSTEM_AI_WORKER=PASS');console.log(`COMPANY_SYSTEM_AI_TASK=${result.taskId}`);console.log(`COMPANY_SYSTEM_AI_CHANGED=${result.changedFiles.join(',')}`);console.log(`COMPANY_SYSTEM_AI_DEEP_REASONING=${result.deepReasoningUsed?'YES':'NO'}`);console.log(`COMPANY_SYSTEM_AI_CRITIC_VERDICT=${result.criticVerdict||'NOT_USED'}`);console.log(`COMPANY_SYSTEM_AI_SELECTED_STRATEGY=${result.selectedStrategyId||'NOT_USED'}`);console.log(`COMPANY_SYSTEM_AI_GAME_SOURCE_WRITE=${result.gameSourceWrite?'YES':'NO'}`);console.log(`COMPANY_SYSTEM_AI_VERIFIED_LEARNING_APPLIED=${result.verifiedLearningApplied?'YES':'NO'}`);console.log(`COMPANY_SYSTEM_AI_VERIFIED_LEARNING_IDS=${(result.learningKnowledgeIds||[]).join(',')}`);console.log('COMPANY_SYSTEM_AI_SUPERVISOR_REVIEW=REQUIRED');}}
