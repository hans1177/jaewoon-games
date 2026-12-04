// 파일명: qa/company-design-pre-gate-resume.test.mjs
// 임포트
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {spawnSync} from 'node:child_process';
import {runInNewContext} from 'node:vm';
import {EventEmitter} from 'node:events';
import {createHash} from 'node:crypto';
import {buildAllGameDynamicLibraryBindingPlan,buildAssetSupplyDecisionSummary,buildNativeAuthoringExecution} from '../tools/vibe2-asset-production-plan.mjs';
import {validateDesignAuthoringContent,scoreDesignGateV2,designPlayabilityRequirements} from '../tools/company-design-gate-scoring-v2.mjs';
import {activeSeedForGame,normalizeSeedState} from '../tools/game-seed-state.mjs';
import {ownerDesignResetSeedForGame} from '../tools/owner-design-reset.mjs';
import {makeAutoMissingDesignSeed,latestUsableDesign,autoEnrollMissingDesignSeeds} from '../tools/company-all-games-design-reset.mjs';
import {validateGameSeed} from '../tools/company-game-seed-contract.mjs';
import {normalizeWebCanonicalAndExpansionPolicy} from '../tools/company-design-prepromotion-repair.mjs';

const design=fs.readFileSync('tools/company-design-cycle.mjs','utf8');
// Independent VM tests must load the same state-handoff helpers as the production authoring module.
const authoredHandoffSource=design.slice(design.indexOf('function authoredStateHandoffContract('),design.indexOf('const DESIGN_BASE='));
const assertDesignSchema=runInNewContext(design.slice(design.indexOf('function assertSchemaValue('),design.indexOf('function normalizeSchemaValue('))+'\nassertSchemaValue');

// 메인: 새 게임 디자이너 접수는 임시 스케치를 지운 뒤 참조하지 않고 V5 문법으로 시작한다.
test('new designer intake preserves un-authored V5 sketch and cannot fall back to legacy V1 grammar',()=>{
  const start=design.indexOf('function resolveDesignerSeedInput(');
  const end=design.indexOf('\nconst gameId=',start);
  assert.ok(start>=0&&end>start);
  const resolve=runInNewContext(design.slice(start,end)+'\nresolveDesignerSeedInput',{
    path,
    clean:value=>String(value??'').replace(/\s+/g,' ').trim(),
    activeSeedForGame:()=>null,
    ownerDesignResetSeedForGame:()=>null,
    makeAutoMissingDesignSeed:game=>({
      gameId:game.id,gameName:game.name,GAMEPLAY_SKETCH:{version:5,source:'AUTO_INTAKE_NOT_AUTHORED'},
      novelGrammarBackfill:{authoringPending:true}
    }),
    latestUsableDesign:()=>null,
    validateGameSeed:input=>{
      if(!input.GAMEPLAY_SKETCH)input.GAMEPLAY_SKETCH={version:1,source:'LEGACY_COMPATIBILITY_DOWNGRADE'};
      return{pass:true,errors:[]};
    }
  });
  const state={seeds:[]};
  const {seed,created}=resolve({
    state,gameId:'design-auto-test',
    catalog:{games:[{id:'design-auto-test',name:'설계 자동 접수',lifecycleState:'ACTIVE'}]}
  });
  assert.equal(created,true);
  assert.equal(seed.GAMEPLAY_SKETCH.version,5);
  assert.equal(seed.GAMEPLAY_SKETCH.source,'DESIGNER_INTAKE_COMPATIBILITY_INPUT_NOT_AUTHORED_DESIGN');
  assert.equal(seed.novelGrammarBackfill.authoringPending,true);
  assert.doesNotMatch(design.slice(start,end),/delete input\.GAMEPLAY_SKETCH/);
  assert.equal(seed.seedAuthoring.stage,'identity-core');
  assert.equal(state.seeds.length,1);
  assert.match(design,/seedGameplaySketchVersion=Math\.max\(5,Number\(seed\?\.novelGrammarBackfill\?\.version\|\|0\),inputGameplaySketchVersion\)/);
  assert.match(design,/authoringPending===true\s*\|\|\s*!seedGameplaySketch/);
  const gate=fs.readFileSync('tools/company-design-gate-scoring-v2.mjs','utf8');
  assert.match(gate,/seed\?\.GAMEPLAY_SKETCH==null/);
});

// 메인: 문법 작성 대기와 최종 설계 검증을 혼동해 설계 엔진을 멈추지 않도록 회귀 검사.
test('canonical un-authored V5 A/B/C/@ input starts design without weakening completed-seed validation',()=>{
  const sketch={version:5,novelGameGrammar:{delveLayer:{formulaSuffix:'+ @',role:'DELVE_LAYER_NOT_GENERAL_SYSTEM_AXIS',elements:[]}}};
  const input={GAMEPLAY_SKETCH:sketch,novelGrammarBackfill:{source:'CANONICAL_OWNER_MAIN_A_B_C_UNBOUNDED_DELVE_20261009',authoringPending:true}};
  const blocked=validateGameSeed({...input,novelGrammarBackfill:{...input.novelGrammarBackfill,authoringPending:false}});
  const pending=validateGameSeed(input);
  const authoredOnly=new Set([
    'GAMEPLAY_SKETCH.novelGameGrammar.delveLayer.elements requires at least 4 @ elements',
    'GAMEPLAY_SKETCH C requires two creative theme sources',
    'GAMEPLAY_SKETCH C requires two distinct PRIMARY and SECONDARY genres that causally change gameplay',
    'GAMEPLAY_SKETCH C themes must causally change A/B gameplay and story/world'
  ]);
  const isAuthoredOnly=error=>authoredOnly.has(error)||/^GAMEPLAY_SKETCH A\/B [AB] missing (?:systemFamily|sourceMaterial|sourceDomain|materialRule): system plus unique creative source required$/.test(error);
  assert.ok(blocked.errors.some(isAuthoredOnly),'authored designs must have A/B/C/@ creative content');
  assert.ok(!pending.errors.some(isAuthoredOnly),'canonical seed intake cannot invent un-authored grammar');
  assert.deepEqual(pending.errors,blocked.errors.filter(error=>!isAuthoredOnly(error)),'every unrelated input validation remains enforced');
  const untrusted=validateGameSeed({...input,novelGrammarBackfill:{source:'UNVERIFIED_INPUT',authoringPending:true}});
  assert.ok(untrusted.errors.some(isAuthoredOnly),'unverified flags cannot bypass any grammar requirement');
});

test('V5 role generation rejects broken reciprocal handoffs and invalidates stale rule checkpoints',()=>{
  assert.match(design,/validateDesignAuthoringContent\(\{design:\{signatureSystems:signature\},seed,fields:\['signatureSystems'\]\}\)/);
  assert.match(design,/designCheckpoint\.sliceDependencies\[taskKey\]!==dependencyHash/);
  assert.match(design,/delete designCheckpoint\.tasks\[taskKey\]/);
  const rows=[
    {id:'MAIN_RULE',grammarRole:'MAIN',name:'기본 감염 상태',purpose:'현재 감염된 참가자와 해제된 경로를 관리한다',playerChoice:'다음 인원 변화와 남은 복귀 경로를 확인한다',stateInputs:['FlowState'],stateOutputs:['AState']},
    {id:'ACTION_A',grammarRole:'A',name:'인간 구조 행동',purpose:'인간이 위험 경로와 복구 가능성을 비교한다',playerChoice:'사거리 밖 구조 지점을 먼저 확보한다',stateInputs:['AState'],stateOutputs:['BState']},
    {id:'ACTION_B',grammarRole:'B',name:'몬스터 압박 행동',purpose:'몬스터가 추격과 감염 타이밍을 조절한다',playerChoice:'인간의 방어 시간과 우회 경로 중 하나를 고른다',stateInputs:['DisconnectedState'],stateOutputs:['ReturnState']},
    {id:'DISCOVERY_RULE',grammarRole:'DELVE',name:'감염 경로 발견',purpose:'지난 감염 기록에서 추가 역전 경로를 해금한다',playerChoice:'새로 발견한 길과 안전 복귀 길을 비교한다',stateInputs:['ReturnState'],stateOutputs:['FlowState']}
  ];
  const result=validateDesignAuthoringContent({design:{signatureSystems:rows},seed:{GAMEPLAY_SKETCH:{version:5}},fields:['signatureSystems']});
  assert.ok(result.some(row=>row.code==='DESIGN_RULE_STATE_HANDOFF_UNAVAILABLE'),
    'A와 B 사이의 상태 전달이 끊어지면 작성 시점에서 반드시 차단한다');
  const scorer=fs.readFileSync('tools/company-design-gate-scoring-v2.mjs','utf8');
  assert.match(scorer,/DESIGN_RULE_STATE_HANDOFF_UNAVAILABLE/);
  assert.match(scorer,/DESIGN_RULE_GRAPH_DISCONNECTED/);
});

test('V5 designer instructions require creative C without inventing a legacy c mechanical axis',()=>{
  const draftStart=design.indexOf('async function generateDesignerDraft(){');
  const draftEnd=design.indexOf('function scoreCurrentDesign(',draftStart);
  const draft=design.slice(draftStart,draftEnd);
  const authorStart=design.indexOf('async function authorDesignInCheckpointedSlices(');
  const authorEnd=design.indexOf('function ',authorStart+15);
  const author=design.slice(authorStart,authorEnd);
  assert.ok(draftStart>=0&&draftEnd>draftStart&&authorStart>=0);
  assert.match(draft,/MAIN\/A\/B\/C\/@와 상태 변화를 직접 생성한다/);
  assert.doesNotMatch(draft,/MAIN\/A\/B\/c\/@/);
  assert.match(draft,/소문자 c 보조 시스템을 필수로 생성하지 않는다/);
  assert.match(draft,/기존 c 규칙이 실제 원본에 있으면 그대로 보존한다/);
  assert.match(author,/MAIN\/A\/B\/C\/@와 causalDNA 연결/);
  assert.doesNotMatch(author,/MAIN\/A\/B\/c\/@/);
});


test('incomplete auto-enrolled V5 seeds do not force invented names and causal DNA into designer authoring',()=>{
  assert.match(design,/pendingSeedGrammarNotAuthored=seedGameplaySketchVersion>=5/);
  assert.match(design,/V5_DESIGNER_AUTHORING_PENDING_INPUT/);
  assert.match(design,/seedGameplaySketchVersion>=5&&!pendingSeedGrammarNotAuthored&&seedGameplaySketch\?\.novelGameGrammar/);
  const scorer=fs.readFileSync('tools/company-design-gate-scoring-v2.mjs','utf8');
  assert.match(scorer,/pendingIntakeV5=seedV5/);
  assert.match(scorer,/pendingSeedStillRequiresCreativeDesign:pendingIntakeV5/);
  assert.match(scorer,/validateDesignAuthoringContent\(\{/);
  const contextStart=design.indexOf('const seedDesignDepthContext=');
  const contextEnd=design.indexOf('// 원본 구현 수치는',contextStart);
  assert.ok(contextStart>=0&&contextEnd>contextStart);
  const expression=design.slice(contextStart,contextEnd)+'\nseedDesignDepthContext';
  const input={
    seedGameplaySketchVersion:5,
    inputGameplaySketchVersion:5,
    pendingSeedGrammarNotAuthored:true,
    advancedSeedDesignDepth:true,
    seedGameplaySketch:{identityCore:{oneLineFantasy:'자동 임시 정체성'},novelGameGrammar:{emergentGenre:{name:'자동 임시 장르'}}},
    seedFlowArchitecture:{flowDNA:[],phaseArc:[]},
    seedFlowSystemBlueprint:{requiredSystems:[],expansionSystems:[],novelGrammarContract:{formula:'PLACEHOLDER'}},
    seedFlowAssetRequirements:[],
    clean:value=>String(value??'').trim()
  };
  const pending=runInNewContext(expression,input);
  assert.equal(pending.compatibilityMode,'V5_DESIGNER_AUTHORING_PENDING_INPUT');
  assert.equal(pending.identityCore,null);
  assert.equal(pending.novelGameGrammar,null);
  assert.equal(pending.flowArchitecture.systemBlueprint.novelGrammarContract,null);
  const authored=runInNewContext(expression,{...input,pendingSeedGrammarNotAuthored:false});
  assert.equal(authored.compatibilityMode,'V5_OWNER_CREATIVE_GRAMMAR_INPUT');
  assert.equal(authored.novelGameGrammar.emergentGenre.name,'자동 임시 장르');
  assert.equal(authored.flowArchitecture.systemBlueprint.novelGrammarContract.formula,'PLACEHOLDER');
});

test('connection authoring restricts IDs and state keys to existing V5 rule handoffs',()=>{
  const start=design.indexOf('function authoredStateHandoffContract(');
  const end=design.indexOf('const DESIGN_BASE=',start);
  assert.ok(start>=0&&end>start);
  const factory=fields=>({
    type:'object',required:fields,
    properties:{systemInterconnections:{type:'array',items:{type:'object',properties:{
      fromId:{type:'string'},toId:{type:'string'},
      stateKeys:{type:'array',items:{type:'string'}}
    }}}}
  });
  const helpers=runInNewContext(
    design.slice(start,end)+'\n({authoredStateHandoffContract,designSliceSchemaWithAuthoredHandoffs})',
    {clean:value=>String(value??'').trim(),uniq:values=>[...new Set(values)],designSliceSchema:factory}
  );
  const rows=[
    {id:'MAIN_RULE',grammarRole:'MAIN',stateInputs:['SchoolSafety'],stateOutputs:['SchoolBudget']},
    {id:'BUILD_A',grammarRole:'A',stateInputs:['SchoolSafety'],stateOutputs:['SchoolBudget','SchoolSafety']},
    {id:'ACTION_B',grammarRole:'B',stateInputs:['SchoolBudget'],stateOutputs:['SchoolSafety']},
    {id:'DISCOVERY_AT',grammarRole:'DELVE',stateInputs:['SchoolSafety'],stateOutputs:['SchoolBudget']}
  ];
  const contract=helpers.authoredStateHandoffContract(rows);
  assert.equal(JSON.stringify(contract.ruleIds),JSON.stringify(['MAIN_RULE','BUILD_A','ACTION_B','DISCOVERY_AT']));
  assert.ok(contract.handoffs.some(edge=>edge.fromId==='BUILD_A'&&edge.toId==='ACTION_B'&&edge.stateKeys.includes('SchoolBudget')));
  assert.ok(contract.handoffs.some(edge=>edge.fromId==='ACTION_B'&&edge.toId==='BUILD_A'&&edge.stateKeys.includes('SchoolSafety')));
  const schema=helpers.designSliceSchemaWithAuthoredHandoffs(['systemInterconnections'],rows);
  const item=schema.properties.systemInterconnections.items;
  assert.equal(JSON.stringify(item.properties.fromId.enum),JSON.stringify(contract.ruleIds));
  assert.equal(JSON.stringify(item.properties.toId.enum),JSON.stringify(contract.ruleIds));
  assert.equal(JSON.stringify(item.properties.stateKeys.items.enum),JSON.stringify(contract.stateKeys));
  assert.equal(item.properties.fromId.enum.includes('coreFun'),false);
  assert.equal(item.properties.stateKeys.items.enum.includes('InventedState'),false);
  const missingHandoff=rows.map(row=>({...row,stateInputs:['InputOnly'],stateOutputs:['OutputOnly']}));
  assert.equal(helpers.designSliceSchemaWithAuthoredHandoffs(['systemInterconnections'],missingHandoff)
    .properties.systemInterconnections.items.properties.fromId.enum,undefined,'never fabricate handoff candidates');
  assert.match(design,/designSliceSchemaWithAuthoredHandoffs\(requestedFields,merged.signatureSystems\)/);
  assert.match(design,/AUTHORED_RULE_IDS_AND_HANDOFFS=/);
  assert.match(design,/SYSTEM_INTERCONNECTION_AUTHORING_RULE=/);
});

// 설계 대상 선정: 일부 게임의 실패와 엔진 검증 표식이 독립 게임을 막지 않는다.
test('design target selection never waits for three other games to validate the engine',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const section=workflow.slice(workflow.indexOf('- name: Resolve central-policy active incomplete GAME_SEED targets'));
  const source=section.slice(section.indexOf('import fs'),section.indexOf('\n          NODE')).replace(/^\s*import .*;\s*$/gm,'');
  for(const limit of [null,4]){
    const output=[];
    const files={
      'company-learning/platform-release-roadmap.json':{developmentSpeedExecution:{globalSelectedPlatformDevelopmentWipMax:limit,externalMatrixBatchMax:256,internalArtificialConcurrencyCapsForbidden:true}},
      'company-directive.json':{},
      'game-seed-state.json':{seeds:Array.from({length:6},(_,index)=>({gameId:`game-${index}`,seedId:`seed-${index}`,status:'ACTIVE',createdAt:'2026-10-08'}))},
      'owner-design-reset-queue.json':{requests:[]}
    };
    runInNewContext(source,{
      fs:{readFileSync:file=>{if(file.startsWith('tools/'))return 'current engine';if(file in files)return JSON.stringify(files[file]);throw new Error('missing '+file);},existsSync:()=>false},
      path,createHash,execFileSync:()=>'',process:{env:{COMPANY_RUNTIME_BRANCH:'company-runtime'}},
      console:{log:line=>output.push(line),error:()=>{}}
    });
    const targets=JSON.parse(output.find(line=>line.startsWith('targets=')).slice('targets='.length));
    assert.equal(targets.length,limit||6,'missing engine canary must not hide independent pending games');
    assert.equal(Number(output.find(line=>line.startsWith('parallel_max=')).split('=')[1]),limit||6);
  }
  assert.match(workflow,/fail-fast: false/);
  assert.match(workflow,/cancel-in-progress: false/);
  assert.doesNotMatch(workflow,/mark-design-engine-canary:|CANARY_SELECTED_GAMES_BEFORE_CENTRAL_POLICY_BATCH/);
  assert.match(workflow,/Apply strict 30-minute design review/);
});

test('final review consumes the current designer seed without demanding a second prepared seed',()=>{
  const baseline=fs.readFileSync('tools/company-baseline-gate.mjs','utf8');
  const section=baseline.slice(baseline.indexOf('  const revisedRecord='),baseline.indexOf('  designMultiplayerMode=clean(revised?.multiplayerMode)'));
  const fields=['identity','playerFantasy','coreFun','coreLoop','signatureSystems','multiplayerMode'];
  const content={identity:'검사용 게임의 정체성',playerFantasy:'검사용 플레이어의 역할',coreFun:'검사용 실제 선택과 상태 변화',coreLoop:['입력','판정','상태 변화'],signatureSystems:[{id:'MAIN'}],multiplayerMode:'COMPETITIVE'};
  const seed={gameId:'demo',date:'2026-10-08',seedId:'input',authorRole:'GAME_DESIGNER_AI',authorModel:'ollama:test',sourceStage:'identity-core',engineDigest:'engine',content,contentDigest:createHash('sha256').update(JSON.stringify(content)).digest('hex')};
  const revised={authorModel:seed.authorModel,gameSeedSource:'design/demo/2026-10-08/design-seed.json',content};
  const evaluate=(candidate,record=revised)=>runInNewContext(section+'\n({blockers,designerSeedEvidence})',{
    path,crypto:{createHash},gameId:'demo',date:'2026-10-08',seedActive:{seedId:'input'},status:{runtimeMetrics:{checkpoint:{engineDigest:'engine'}}},blockers:[],designerSeedEvidence:null,
    clean:v=>String(v??'').trim(),hasValue:v=>Array.isArray(v)?v.length>0:Boolean(v),GAME_SEED_REQUIRED_FIELDS:['DISTINCT_IDENTITY','CORE_LOOP'],readJson:file=>file.endsWith('design-seed.json')?candidate:record
  });
  assert.equal(evaluate(seed).blockers.length,0);
  assert.equal(evaluate(seed).designerSeedEvidence.source,revised.gameSeedSource);
  for(const changed of [{...seed,engineDigest:'stale'},{...seed,contentDigest:'wrong'},{...seed,authorRole:'INTAKE_SCRIPT'},{...seed,date:'2026-10-07'}])assert.ok(evaluate(changed).blockers.includes('designer-authored-seed-evidence-mismatch'));
  assert.ok(evaluate(seed,{...revised,content:{...content,coreFun:'다른 설계'}}).blockers.includes('designer-authored-seed-evidence-mismatch'));
  assert.ok(evaluate(null).blockers.includes('designer-authored-seed-evidence-mismatch'));
});

test('design admission accepts a missing seed while skipping superseded work and retaining final review',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const decision=workflow.split('\n').filter(line=>/const (targetStillCurrent|shouldRun)=/.test(line)).join('\n');
  for(const [seed,due,superseded,expected] of [[null,true,false,true],[{},true,false,true],[{seedId:'current'},true,false,true],[{seedId:'newer'},true,false,false],[null,false,false,false],[null,true,true,false]]){
    assert.equal(runInNewContext(decision+'\nshouldRun',{seed,seedId:'current',targetDue:due,supersededByNewerPass:superseded}),expected);
  }
  assert.doesNotMatch(workflow,/DESIGN_SEED_NORMALIZATION_STAGE=PRE_DESIGN|name: Static strict contracts/);
  assert.doesNotMatch(design,/GAME_SEED_REQUIRED:|DESIGN_ONLY_CLASS_REQUIRED:|designCheckpoint\.status='PRE_GATE_BLOCKED'/);
  assert.match(workflow,/Apply strict 30-minute design review/);
  assert.match(workflow,/strict.verdict==='PASS'/);
});

// 메인: 대기 중 생긴 이전 개정의 PASS가 새 오너 설계 요청을 소거하지 않는다.
test('queued design supersession requires the same owner revision even when an older revision passes later',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const step=workflow.split('- name: Skip only superseded design work')[1]
    .split('- name: Recover verified deterministic design checkpoint')[0];
  const script=step.split("<<'NODE' >> \"$GITHUB_OUTPUT\"")[1].split('\n          NODE')[0]
    .replace(/^\s*import .*$/gm,'');
  const gameId='cozy-island',seedId='OWNER-DESIGN-COZY-ISLAND';
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'design-owner-supersession-'));
  try{
    const base=path.join(root,'design',gameId,'2026-10-12');
    fs.mkdirSync(base,{recursive:true});
    fs.writeFileSync(path.join(root,'game-seed-state.json'),JSON.stringify({seeds:[{
      gameId,seedId,status:'ACTIVE',ownerResetRevision:'OWNER-COZY-A-SEED-AUTO-20261012-5'
    }]}));
    fs.writeFileSync(path.join(base,'cycle-status.json'),JSON.stringify({baselineGate:{state:'DESIGN_BASELINE_READY',ready:true}}));
    const review={verdict:'PASS',totalScore:80,hardFailures:[],reviewedAt:'2026-10-12T05:13:50Z'};
    fs.writeFileSync(path.join(base,'strict-design-review.json'),JSON.stringify(review));
    const evaluate=record=>{
      const revisedPath=path.join(base,'design-revised.json');
      if(record===null)fs.rmSync(revisedPath,{force:true});
      else fs.writeFileSync(revisedPath,JSON.stringify(record));
      const output=[];
      const resolve=file=>path.resolve(root,file);
      runInNewContext(script,{
        fs:{readFileSync:(file,...args)=>fs.readFileSync(resolve(file),...args),
          existsSync:file=>fs.existsSync(resolve(file)),readdirSync:(file,...args)=>fs.readdirSync(resolve(file),...args)},
        path,console:{log:value=>output.push(value)},process:{env:{
          TARGET_GAME_ID:gameId,TARGET_SEED_ID:seedId,TARGET_DESIGN_EVOLUTION_DUE:'true',
          TARGET_DESIGN_EVOLUTION_REASON:'NEW_OWNER_EVENT',
          TARGET_BASELINE_REVIEW_AT:String(Date.parse('2026-10-12T05:00:00Z'))
        }}
      });
      return output;
    };
    for(const record of [null,{}, {ownerDesignEventId:'OWNER-COZY-FRESH-GRAMMAR-20261012-3'}]){
      assert.ok(evaluate(record).includes('should_run=true'),'missing or older owner evidence cannot satisfy the newest request');
    }
    const exact={ownerDesignEventId:'OWNER-COZY-A-SEED-AUTO-20261012-5'};
    assert.ok(evaluate(exact).includes('should_run=false'),'a newer verified PASS of the exact request suppresses duplicate work');
    fs.writeFileSync(path.join(base,'strict-design-review.json'),JSON.stringify({...review,verdict:'REVISE',hardFailures:['CORE_FUN_WEAK']}));
    assert.ok(evaluate(exact).includes('should_run=true'),'an exact revision still needs a strict PASS');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('incomplete intake remains input for the designer instead of failing a seed quality pre-gate',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'designer-incomplete-intake-'));
  try{
    const catalog={games:[{id:'incomplete',name:'Incomplete',description:'사용자 원본에서 게임을 설계한다',lifecycleState:'ACTIVE',selectedPlatform:'ROBLOX'}]};
    fs.writeFileSync(path.join(root,'game-catalog.json'),JSON.stringify(catalog));
    fs.writeFileSync(path.join(root,'game-seed-state.json'),JSON.stringify({seeds:[{gameId:'incomplete',seedId:'input',status:'ACTIVE'}]}));
    const result=autoEnrollMissingDesignSeeds({root,gameId:'incomplete'});
    assert.deepEqual(result.grammarUpgraded,['incomplete']);
    const input=JSON.parse(fs.readFileSync(path.join(root,'game-seed-state.json'),'utf8')).seeds[0];
    assert.ok(input.inputRepairNotes.length>0);
    assert.equal(input.status,'ACTIVE');
    assert.equal(input.designerSeed,undefined,'normalizing input is not AI authorship');
    assert.equal(validateGameSeed(input).pass,false,'record diagnostics do not fabricate a seed PASS');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

// 메인: 기존 오너 브리프 V1은 원본 그대로 두고 최신 V5 자동 디자이너 대상으로 전환한다.
test('legacy owner brief enters V5 authoring without rewriting original seed or claiming PASS',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'owner-brief-v5-intake-'));
  try{
    fs.writeFileSync(path.join(root,'game-catalog.json'),JSON.stringify({games:[{
      id:'owner-brief',name:'기존 브리프 게임',description:'기존 사용자 규칙을 보존한다',lifecycleState:'ACTIVE'
    }]}));
    const originalSketch={version:1,source:'OWNER_BRIEF_COMPATIBILITY_INPUT_NOT_AUTHORED_DESIGN'};
    fs.writeFileSync(path.join(root,'game-seed-state.json'),JSON.stringify({seeds:[{
      gameId:'owner-brief',seedId:'original-brief',status:'ACTIVE',
      designInputMode:'OWNER_BRIEF_AND_ORIGINAL_ONLY',
      OWNER_LATEST_DESIGN_REQUEST:'원본 전투 규칙과 저장은 그대로 둔다',
      GAMEPLAY_SKETCH:originalSketch
    }]}));
    const result=autoEnrollMissingDesignSeeds({root,gameId:'owner-brief'});
    assert.deepEqual(result.grammarUpgraded,['owner-brief']);
    const current=JSON.parse(fs.readFileSync(path.join(root,'game-seed-state.json'),'utf8')).seeds[0];
    assert.deepEqual(current.GAMEPLAY_SKETCH,originalSketch);
    assert.equal(current.OWNER_LATEST_DESIGN_REQUEST,'원본 전투 규칙과 저장은 그대로 둔다');
    assert.equal(current.novelGrammarBackfill.version,5);
    assert.equal(current.novelGrammarBackfill.authoringPending,true);
    const failures=validateDesignAuthoringContent({
      seed:current,design:{signatureSystems:[]},fields:['signatureSystems']
    });
    assert.ok(failures.some(item=>item.code==='DESIGN_MAIN_A_B_DELVE_REQUIRED'));
    assert.equal(autoEnrollMissingDesignSeeds({root,gameId:'owner-brief'}).grammarUpgraded.length,0);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('designer starts from owner identity without treating legacy MAIN-only design as creative authority',()=>{
  const source=design.slice(design.indexOf('function resolveDesignerSeedInput('),design.indexOf('const gameId='));
  const resolve=runInNewContext(source+'\nresolveDesignerSeedInput',{path,activeSeedForGame,ownerDesignResetSeedForGame,makeAutoMissingDesignSeed,latestUsableDesign,validateGameSeed,clean:v=>String(v??'').trim()});
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'designer-self-seed-'));
  try{
    const original={gameId:'demo',content:{identity:'원본은 네 명씩 두 팀으로 시작하는 감염 게임이다',coreFun:'공격을 맞힌 뒤 진영과 다음 선택이 실제로 바뀐다',coreLoop:['위치를 확인한다','공격을 맞혀 진영을 바꾼다','남은 인원으로 다시 협력한다'],multiplayerMode:'COMPETITIVE',technicalAssumptions:['제한 시간 240초를 보존한다']}};
    const folder=path.join(root,'design/demo/2026-10-08');fs.mkdirSync(folder,{recursive:true});
    fs.writeFileSync(path.join(folder,'design-revised.json'),JSON.stringify(original));
    const state={seeds:[]},catalog={games:[{id:'demo',name:'Demo',description:'원본 감염전을 구체화',selectedPlatform:'ROBLOX',lifecycleState:'ACTIVE'}]};
    const input=resolve({state,gameId:'demo',catalog,root});
    assert.equal(input.created,true);assert.equal(state.seeds.length,1);
    assert.equal(validateGameSeed(input.seed).pass,true);
    assert.equal(input.seed.designInputMode,'DESIGNER_SELF_SEED');
    assert.equal(latestUsableDesign(root,'demo'),null,'MAIN-only legacy design cannot authorize the new game grammar');
    assert.equal(input.seed.originalDesignContext,undefined,'incomplete legacy creative design must not be copied as canonical');
    assert.notEqual(input.seed.REUSE_PRIOR_DESIGN_BASELINE,true);
    assert.equal(input.seed.MULTIPLAYER_DESIGN_MODE,'SINGLE','intake mode is provisional until source-grounded designer authors multiplayer');
    assert.equal(input.seed.GAMEPLAY_SKETCH.version,5);
    assert.ok(input.seed.GAMEPLAY_SKETCH.novelGameGrammar?.gameplaySystemFusion);
    assert.equal(input.seed.novelGrammarBackfill.authoringPending,true);
    assert.match(input.seed.GAMEPLAY_SKETCH.source,/NOT_AUTHORED_DESIGN/);
    assert.equal(input.seed.seedAuthoring.externalSeedRequired,false);
    assert.equal(resolve({state,gameId:'demo',catalog,root}).created,false);
    assert.equal(state.seeds.length,1,'resume must keep the same intake identity');
    delete input.seed.seedId;
    assert.equal(resolve({state,gameId:'demo',catalog,root}).seed.seedId,'DESIGNER-DEMO');
    assert.equal(state.seeds.length,1,'restoring routing identity must not duplicate the seed');
    const fresh=resolve({state,gameId:'new-concept',catalog,root,brief:'수중 탐험 게임의 씨앗부터 직접 설계해'});
    assert.equal(fresh.created,true);assert.equal(fresh.seed.OWNER_LATEST_DESIGN_REQUEST,'수중 탐험 게임의 씨앗부터 직접 설계해');
    assert.throws(()=>resolve({state,gameId:'unknown',catalog,root}),/DESIGN_BRIEF_OR_ORIGINAL_REQUIRED/);
    assert.throws(()=>resolve({state,gameId:'demo',catalog:{...catalog,permanentRemovalPolicy:{ids:['demo']}},root}),/DESIGN_GAME_REMOVED/);
    assert.throws(()=>resolve({state,gameId:'../other',catalog,root}),/DESIGN_GAME_ID_INVALID/);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('the same designer authors and checkpoints the seed before detailed slices without a second model lane',async()=>{
  const fixture=playableFixture();
  const content={identity:'검사용 감염 게임에서 공격 적중으로 팀 구성이 바뀐다',playerFantasy:'상대의 선택을 읽고 동료와 합류하는 참가자',coreFun:'공격과 회피의 결과가 다음 진영의 협력 선택으로 이어진다',coreLoop:['상대 위치와 자원을 읽는다','공격이나 회피로 상태를 바꾼다','바뀐 팀 구성으로 다시 경로를 고른다'],signatureSystems:fixture.design.signatureSystems,multiplayerMode:'COMPETITIVE'};
  const fields=Object.keys(content),slices=[{id:'identity-core',fields,predict:1200},{id:'next-detail',fields:['progressionDirection'],predict:900}];
  const schemaFor=keys=>({type:'object',required:keys,properties:Object.fromEntries(keys.map(k=>[k,{type:Array.isArray(content[k])?'array':'string'}])),additionalProperties:false});
  const checkpoint={tasks:{},effectiveDesignerModel:'ollama:test-model'},writes=[],calls=[];
  const source=authoredHandoffSource+'\n'+design.slice(design.indexOf('function persistDesignerSeed('),design.indexOf('function mergeDesignerDesign('));
  let failDetail=true;
  const author=runInNewContext(source+'\nauthorDesignInCheckpointedSlices',{
    ownerPreservationDesign:false,allGamesMultiplayerRequired:false,MULTIPLAYER_MODES:['COOP','COMPETITIVE','HYBRID'],designAssetLibrary:null,designAssetFamilies:[],playableRequirements:designPlayabilityRequirements(fixture.seed),currentRuleSourceContext:{},currentRuleSource:'',
    seed:{...fixture.seed,seedId:'test',designInputMode:'DESIGNER_SELF_SEED'},seedDesignDepthContext:{invented:'automatic sketch must not be input'},gameId:'demo',date:'2026-10-08',designerSeedPath:'design/demo/2026-10-08/design-seed.json',engineDigest:'engine',checkpointFingerprint:'input',activeDesignerRoute:{id:'ollama:test-model'},
    clip:(v,n)=>{const s=typeof v==='string'?v:JSON.stringify(v);return s.slice(0,n);},clean:v=>String(v??'').trim(),createHash,DESIGN_AUTHORING_SLICES:slices,designSliceSchema:schemaFor,repairStructureContract:v=>v,designCheckpoint:checkpoint,
    validateDesignAuthoringContent,assertSchemaValue:assertDesignSchema,writeJson:(file,value)=>writes.push({file,value:structuredClone(value)}),persistDesignCheckpoint(){},console:{log(){}},
    buildConceptSystemBlueprint:()=>({libraryReusePolicy:{knownReusableLibraries:[]}}),fs:{existsSync:()=>false},
    runCheckpointTask:async(phase,id,work)=>checkpoint.tasks[id]||(checkpoint.tasks[id]=await work()),
    callDesignerModel:async(system,user)=>{calls.push(user);if(user.includes('SLICE_ID=identity-core'))return structuredClone(content);if(failDetail)throw new Error('MODEL_TEMPORARILY_UNAVAILABLE');return{progressionDirection:'검사용 후속 설계가 같은 인원과 자원 상태를 이어받는다'};},
    repairDesignRequiredFields:value=>({value}),factPack:{},enforceOwnerPreservationDesign:v=>v,DESIGN:{}
  });
  await assert.rejects(author({phase:'designer_draft',system:'single designer',sharedContext:'owner original'}),/MODEL_TEMPORARILY_UNAVAILABLE/);
  assert.equal(writes.length,1,'seed is available even if a later detail call fails');
  assert.deepEqual(writes[0].value.content,content);assert.equal(writes[0].value.authorRole,'GAME_DESIGNER_AI');
  assert.equal(writes[0].value.authorModel,'ollama:test-model');assert.equal(writes[0].value.designPass,false);assert.equal(writes[0].value.runtimePass,false);
  assert.ok(calls[1].includes('"identity":"'+content.identity+'"'));assert.ok(calls.every(p=>!p.includes('GAME_SEED_DESIGN_DEPTH=')));
  failDetail=false;
  await author({phase:'designer_draft',system:'single designer',sharedContext:'owner original'});
  assert.equal(calls.filter(p=>p.includes('SLICE_ID=identity-core')).length,1,'resume reuses the same model-authored seed');
  const invalid={...content,signatureSystems:[{...content.signatureSystems[0],grammarRole:'MAIN'}]};
  const save=runInNewContext(design.slice(design.indexOf('function persistDesignerSeed('),design.indexOf('async function authorDesignInCheckpointedSlices('))+'\npersistDesignerSeed',{
    DESIGN_AUTHORING_SLICES:slices,designSliceSchema:schemaFor,assertSchemaValue:assertDesignSchema,validateDesignAuthoringContent,clean:v=>String(v??'').trim(),seed:fixture.seed,ownerPreservationDesign:false,allGamesMultiplayerRequired:false,MULTIPLAYER_MODES:['COOP','COMPETITIVE','HYBRID'],currentRuleSource:'',writeJson(){throw new Error('invalid seed must never be saved');},
    buildConceptSystemBlueprint:()=>({libraryReusePolicy:{knownReusableLibraries:[]}}),fs:{existsSync:()=>false}
  });
  assert.throws(()=>save(invalid,'designer_draft'),/DESIGNER_SEED_REPAIR_REQUIRED/);
});

// 게임별 최종 검수와 중앙 병렬 한도를 지키며 독립 대상은 모두 작성한다.
test('independent design games run concurrently without a portfolio success gate',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const selection=workflow.split('\n').find(line=>line.trim().startsWith('const selected='));
  const concurrency=workflow.split('\n').find(line=>line.trim().startsWith('const parallelMax='));
  for(const [count,wip,expected] of [
    [14,256,14],[1,256,1],[0,256,1],[2,1,1]
  ]){
    const result=runInNewContext(selection+'\nconst targets=selected;\n'+concurrency+'\n({selected:selected.length,parallelMax})',{
      pending:Array.from({length:count},(_,id)=>({id})),designWipMax:wip
    });
    assert.equal(result.parallelMax,expected);
    assert.equal(result.selected,count,'another game failure must not remove a pending target');
  }
  assert.match(workflow,/fail-fast: false/);
  assert.match(workflow,/max-parallel: \$\{\{ fromJSON\(needs\.resolve-seed-targets\.outputs\.parallel_max\) \}\}/);
  assert.match(workflow,/target_count: \$\{\{ steps\.targets\.outputs\.target_count \}\}/);
  assert.doesNotMatch(workflow,/canary_mode|VERIFIED_GAME_COUNT/);
});

// 내부 모델 시간 제한·준비·재개 회귀 검증
// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: local authoring owns a bounded five-minute budget independently of external timeout

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: local transport accepts a late completed response and rejects incomplete output without a false success

test('real repeated-sentence output rejects only its field without treating repeated rule IDs as prose',()=>{
  const repeated='병력과 자원은 서버 권한으로 집계된다.';
  const content={identity:'나무와 식량을 모으고 주민 자동화와 협동 지원으로 전략 거점을 점령한다. '+repeated.repeat(25),coreFun:'다음 거점의 방어를 보고 주민 생산과 병사 모집 중 먼저 투자할 대상을 선택한다.',signatureSystems:[{id:'MAIN',stateInputs:['WOOD','WOOD','WOOD'],stateOutputs:['WOOD']}]};
  const before=JSON.stringify(content);
  const failures=validateDesignAuthoringContent({design:content,fields:['identity','coreFun','signatureSystems']});
  const repeatFailures=failures.filter(row=>row.code==='DESIGN_REPEATED_CONTENT');
  assert.equal(repeatFailures.length,1);
  assert.deepEqual(repeatFailures[0].fields,['identity']);
  assert.equal(repeatFailures[0].evidence.path,'identity');
  assert.equal(repeatFailures[0].evidence.count,25);
  assert.equal(JSON.stringify(content),before,'validation must not trim or rewrite designer content');
  const valid={identity:'병력은 거점을 공격한다. 자원은 주민 생산으로 모은다. 병력과 자원은 다음 공략 대상을 선택할 때 함께 사용한다.'};
  assert.equal(validateDesignAuthoringContent({design:valid,fields:['identity']}).some(row=>row.code==='DESIGN_REPEATED_CONTENT'),false);
});

test('preservation design rejects action descriptions in input and output state keys without mutating healthy fields',()=>{
  const seed={REUSE_EXISTING_GAMEPLAY_IMPLEMENTATION:true,OWNER_REBUILD_MODE:'PRESERVATION_PRESENTATION_UPGRADE'};
  const valid={identity:'기존 플레이 규칙과 저장 의미를 그대로 보존하며 시각적 표현만 개선한다.',signatureSystems:['MAIN','A','B','c','DELVE'].map((role,index)=>({id:`RULE_${index}`,grammarRole:role,stateInputs:['WOOD'],stateOutputs:['WOOD']}))};
  assert.equal(validateDesignAuthoringContent({design:valid,seed,fields:['identity','signatureSystems']}).some(row=>row.code==='DESIGN_STATE_KEY_IS_INSTRUCTION'),false);
  for(const field of ['stateInputs','stateOutputs']){
    const content=structuredClone(valid);
    content.signatureSystems[0][field]=['INPUT: 직접 채집 → STATE: 나무 증가'];
    const before=JSON.stringify(content);
    const failures=validateDesignAuthoringContent({design:content,seed,fields:['identity','signatureSystems']}).filter(row=>row.code==='DESIGN_STATE_KEY_IS_INSTRUCTION');
    assert.equal(failures.length,1);
    assert.deepEqual(failures[0].fields,['signatureSystems']);
    assert.equal(failures[0].evidence.path,`signatureSystems.RULE_0.${field}`);
    assert.equal(JSON.stringify(content),before,'validator must keep original designer fields intact');
  }
});

// 메인: MAIN/A/B/c/@ 실제 역할을 원본 디자이너가 각각 작성·복구하는지 검증한다.
// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: cloned MAIN A B c DELVE rules retry repeated invalid IDs and retain verified siblings

// 검증: 이름만 바꾼 MAIN/A/B/c/@ 복제는 설계 품질 통과가 아니다.
test('MAIN A B c DELVE authoring gate rejects copied rule meaning with distinct IDs',()=>{
  const roles=['MAIN','A','B','c','DELVE'];
  const systems=roles.map(role=>({
    id:'RULE_'+role,grammarRole:role,
    name:role+' 시스템',
    purpose:role+' 단계에서 원본의 서로 다른 상태 판정과 결과를 다음 선택으로 전달한다.',
    playerChoice:role+'의 대응에 사용할 자원과 다음 행동의 우선순위를 선택한다.',
    stateInputs:['WoodCount'],stateOutputs:['WoodCount']
  }));
  const baseline=validateDesignAuthoringContent({design:{signatureSystems:systems},fields:['signatureSystems']});
  assert.equal(baseline.some(reason=>reason.code==='DESIGN_GRAMMAR_ROLE_CONTENT_CLONED'),false);
  const copied=structuredClone(systems);
  copied[1].name=copied[0].name;
  copied[1].purpose=copied[0].purpose;
  const before=JSON.stringify(copied);
  const invalid=validateDesignAuthoringContent({design:{signatureSystems:copied},fields:['signatureSystems']});
  assert.ok(invalid.some(reason=>reason.code==='DESIGN_GRAMMAR_ROLE_CONTENT_CLONED'));
  assert.equal(JSON.stringify(copied),before,'invalid design content must not be silently rewritten or accepted');
});

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: local designer authors connected state handoff fields in one cohesive model request


// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: truncated local output splits required fields and resumes only the unfinished part

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: long seed descriptions keep a usable output budget after splitting

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: an indivisible truncated field expands once and resumes at the learned budget without double-counting time

test('native design workflow never installs or warms a generative model',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  assert.doesNotMatch(workflow,/prepare-ollama|ollama\.com\/install|DESIGN_LOCAL_WARMUP|COMPANY_VIBE_LOCAL_MODEL|qwen3:1\.7b/);
  assert.match(workflow,/DESIGN_PROVIDER_GOVERNOR=VIBE_NATIVE_CAUSAL_FUNCTION/);
  assert.match(workflow,/DESIGN_NATIVE_AUTHORING_REQUIRED=YES/);
  assert.match(workflow,/DESIGN_EXTERNAL_AI_ALLOWED=NO/);
  assert.match(workflow,/node tools\/company-design-cycle\.mjs/);
});

test('a local timeout preserves finished slices and resumes only the failed slice',async()=>{
  const source=design.slice(design.indexOf('async function runCheckpointTask('),design.indexOf('function isParallelPressure('));
  const checkpoint={tasks:{'designer_draft_slices::identity-core':{identity:'4v4 infection'}}};
  let saves=0,calls=0;
  const run=runInNewContext(source+'\nrunCheckpointTask',{designCheckpoint:checkpoint,persistDesignCheckpoint:()=>saves++,console:{log(){}},clean:String});
  assert.equal((await run('designer_draft_slices','identity-core',()=>{throw new Error('must not replay');})).identity,'4v4 infection');
  await assert.rejects(run('designer_draft_slices','systems-progression',async()=>{calls++;throw new Error('OLLAMA_DESIGN_TIMEOUT 300000ms');}),/OLLAMA_DESIGN_TIMEOUT/);
  assert.equal(checkpoint.failedTask,'systems-progression');
  assert.equal(Object.keys(checkpoint.tasks).length,1);
  await run('designer_draft_slices','systems-progression',async()=>{calls++;return {progression:'preserved'};});
  assert.equal(calls,2);assert.equal(saves,2);assert.equal(checkpoint.failedTask,null);
  assert.equal(checkpoint.tasks['designer_draft_slices::identity-core'].identity,'4v4 infection');
  assert.match(design,/81b77ec5e350f8737109235df27ddb3a375a99cf53bfce58e356fcdea285920b/);
});

test('PRE_GATE_BLOCKED resume regenerates only targeted repair checkpoints',()=>{
  assert.match(design,/const priorCheckpointStatus=clean\(designCheckpoint\?\.status\)\.toUpperCase\(\)/);
  assert.match(design,/priorCheckpointStatus==='PRE_GATE_BLOCKED'/);
  for(const phase of [
    'designer_pre_gate_repair_1',
    'deterministic_pre_gate_after_repair_1',
    'designer_pre_gate_repair_2',
    'deterministic_pre_gate_after_repair_2'
  ]) assert.match(design,new RegExp(phase));
  assert.match(design,/delete designCheckpoint\.phases\[phase\]/);
  assert.match(design,/preGateRepairGeneration=Math\.max\(0,Number\(designCheckpoint\.preGateRepairGeneration\|\|0\)\)\+1/);
  assert.match(design,/DESIGN_PRE_GATE_REPAIR_RETRY_GENERATION=/);
  assert.match(design,/fullCycleRestart=NO/);
  assert.match(design,/Object\.prototype\.hasOwnProperty\.call\(designCheckpoint\.phases\|\|\{\},'designer_draft'\)/);
});

test('blocked resume preserves the current designer draft and gate threshold',()=>{
  const start=design.indexOf("if(priorCheckpointStatus==='PRE_GATE_BLOCKED'");
  const end=design.indexOf('const PROGRESS_STAGE_ORDER=',start);
  assert.ok(start>0&&end>start);
  const section=design.slice(start,end);
  assert.doesNotMatch(section,/delete designCheckpoint\.phases\.designer_draft/);
  assert.doesNotMatch(section,/designCheckpoint\.phases\s*=\s*\{\}/);
  assert.doesNotMatch(section,/DESIGN_GATE_PASS_MINIMUM\s*=/);
  assert.doesNotMatch(design,/designCheckpoint\.status='PRE_GATE_BLOCKED'/);
  assert.match(design,/DESIGN_PRE_GATE=REMOVED/);
  assert.match(design,/strictGateStillAuthoritative:true/);
});

test('current blocked checkpoint engine remains compatible with targeted resume migration',()=>{
  assert.match(design,/24c3c41118092b683ffd377cd948df67544a935d6871fa290e985263cf5f3c03/);
  assert.match(design,/checkpointV3CompatibleEngineMigrationEligible/);
  assert.match(design,/QUOTA_VIBE_REPAIR_COMPATIBLE_ENGINE_CHANGE_NO_REPLAY/);
});


test('design runtime finishes active work across engine pushes and continuations',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  assert.match(workflow,/group: company-seed-design-runtime/);
  assert.match(workflow,/cancel-in-progress: false/);
  assert.doesNotMatch(workflow,/cancel-in-progress: true/);
  assert.match(workflow,/push:[\s\S]*tools\/company-design-cycle\.mjs/);
  assert.match(workflow,/workflow_dispatch:/);
  assert.match(workflow,/schedule:/);
});


test('design authoring has no external model transport or secret injection',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  assert.doesNotMatch(design,/generativelanguage|googleapis|callExternalDesignerModel|externalAiEnabled|process\.env\.GEMINI_API_KEY|async function callModel\(/);
  assert.doesNotMatch(workflow,/secrets\.GEMINI_API_KEY|COMPANY_EXTERNAL_AI_ENABLED:|COMPANY_GEMINI_/);
});

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: design always uses the internal model even if external credentials and opt-in are present

test('native workflow keeps exact design checkpoint and starts without external model availability',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const start=workflow.indexOf('      - name: Resolve local design authoring from the current checkpoint');
  const end=workflow.indexOf('      - name: Run seed-backed DESIGN_ONLY pipeline',start);
  assert.ok(start>=0&&end>start);
  const step=workflow.slice(start,end);
  const script=step.split("<<'NODE' | tee /tmp/local-design-authoring.txt\n")[1]?.split('          NODE')[0].replace(/^          /gm,'');
  assert.ok(script);
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'native-design-route-'));
  try{
    const folder=path.join(root,'design','demo','2026-10-06');fs.mkdirSync(folder,{recursive:true});
    const original={currentPhase:'DEPARTMENT_REVIEWS',tasks:{completed:{identity:'preserved'}},modelHealth:{'ollama:old':{lastError:'MODEL_UNAVAILABLE'}}};
    const cp=path.join(folder,'design-checkpoint.json');fs.writeFileSync(cp,JSON.stringify(original));
    const output=path.join(root,'output.txt');
    const run=spawnSync(process.execPath,['--input-type=module','-e',script],{cwd:root,encoding:'utf8',
      env:{...process.env,ARTBOOK_GAME_ID:'demo',ARTBOOK_DATE:'2026-10-06',GITHUB_OUTPUT:output,COMPANY_VIBE_LOCAL_MODEL:'not-installed'}});
    assert.equal(run.status,0,run.stderr);
    assert.match(fs.readFileSync(output,'utf8'),/run_design_cycle=true\nquota_state=VIBE_NATIVE_FUNCTION/);
    assert.deepEqual(JSON.parse(fs.readFileSync(cp,'utf8')),original);
    assert.match(run.stdout,/DESIGN_NATIVE_AUTHORING_REQUIRED=YES/);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
  assert.doesNotMatch(workflow,/WAITING_FOR_GEMINI_QUOTA|all_quota_blocked/);
});

test('design continuation dispatches canonical work without external quota or AI review approval',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const start=workflow.lastIndexOf("          echo 'DESIGN_EXTERNAL_AI_WAIT=DISABLED'");
  const end=workflow.indexOf("          echo 'DESIGN_GATE_REPAIR_LIMIT=UNLIMITED'",start);
  const script=workflow.slice(start,end).replace(/^          /gm,'');
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'design-continuation-'));
  try{
    fs.writeFileSync(path.join(root,'gh'),'#!/bin/sh\nprintf "%s\\n" "$*" >> "$CALL_LOG"\n',{mode:0o755});
    const log=path.join(root,'calls');
    const run=spawnSync('bash',['-euo','pipefail','-c',script],{encoding:'utf8',env:{...process.env,PATH:root+path.delimiter+process.env.PATH,pending:'1',active_other:'0',GITHUB_REPOSITORY:'fixture/demo',CALL_LOG:log}});
    assert.equal(run.status,0,run.stderr);
    const calls=fs.readFileSync(log,'utf8').trim().split('\n');
    assert.deepEqual(calls,['workflow run company-game-seed-bootstrap.yml --repo fixture/demo --ref main','workflow run company-seed-design-runtime.yml --repo fixture/demo --ref main']);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('design persistence shell parses its target-seed merge heredoc',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const start=workflow.indexOf('      - name: Persist validated design evidence to company runtime branch');
  const end=workflow.indexOf('      - name:',start+1);
  const step=workflow.slice(start,end<0?undefined:end);
  const script=step.split('        run: |\n')[1]?.replace(/^          /gm,'').replace(/\$\{\{[\s\S]*?\}\}/g,'fixture');
  assert.ok(script);
  const result=spawnSync('bash',['-n'],{input:script,encoding:'utf8'});
  assert.equal(result.status,0,result.stderr);
});

test('seed scheduler prioritizes valid resumable checkpoints within the existing platform order',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  assert.match(workflow,/const checkpointResumePriority=seed=>/);
  assert.match(workflow,/design-checkpoint\.json/);
  assert.match(workflow,/checkpoint\.updatedAt\|\|checkpoint\.lastSuccessfulModelCallAt\|\|checkpoint\.createdAt/);
  assert.match(workflow,/if\(checkpointAt&&checkpointAt<resetAt\)continue/);
  assert.match(workflow,/if\(!checkpointAt&&date<=resetDate\)continue/);
  assert.match(workflow,/\['COMPLETE','PASS','DONE','DESIGN_BASELINE_READY'\]\.includes\(status\)/);
  const sort=workflow.match(/const pending=eligible\.filter\(seed=>designEvolutionDueFor\(seed\)\.due\)\.sort\(\(a,b\)=>[\s\S]*?\)\.slice\(0,preservationOnly\?1:designWipMax\);/)?.[0]||'';
  assert.match(sort,/Number\(strictPassFor\(a\)\)-Number\(strictPassFor\(b\)\)[\s\S]*platformPriority\(a\)-platformPriority\(b\)[\s\S]*checkpointResumePriority\(a\)-checkpointResumePriority\(b\)/);
  assert.match(workflow,/designEvolutionDueFor/);
  assert.match(workflow,/PERIODIC_DEEP_HEALTH_REVIEW/);
});


// 실제 라이브러리 사실이 컨셉 단계와 모델 요청에 전달되는지 검증한다.
// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: design library facts preserve compatibility and separate audit scores from runtime verification

// 생성 실패 복구와 동일 입력 체크포인트 재사용만 검증한다.
// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: local timeout subdivides required fields and never swallows an atomic timeout

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: nested alternatives are checkpointed as distinct complete items before oversized generation

test('slice input keeps the owner original in a stable prefix and omits compatibility-only seed duplication',async()=>{
  const source=authoredHandoffSource+'\n'+design.slice(design.indexOf('async function authorDesignInCheckpointedSlices('),design.indexOf('function mergeDesignerDesign('));
  const calls=[];
  const author=runInNewContext(source+'\nauthorDesignInCheckpointedSlices',{
    ownerPreservationDesign:false,allGamesMultiplayerRequired:false,MULTIPLAYER_MODES:['COOP','COMPETITIVE','HYBRID'],designAssetLibrary:null,playableRequirements:designPlayabilityRequirements({}),currentRuleSourceContext:{},currentRuleSource:"",designAssetFamilies:[],
    seed:{designInputMode:'OWNER_BRIEF_AND_ORIGINAL_ONLY'},seedDesignDepthContext:{duplicate:'x'.repeat(9000)},
    clip:(value,n)=>{const s=typeof value==='string'?value:JSON.stringify(value);return s.slice(0,n);},
    DESIGN_AUTHORING_SLICES:[{id:'first',fields:['identity'],predict:1200},{id:'second',fields:['coreFun'],predict:1200}],
    designSliceSchema:fields=>({properties:Object.fromEntries(fields.map(field=>[field,{}]))}),repairStructureContract:fields=>fields,
    designCheckpoint:{tasks:{},failedTask:'second',lastError:'OLLAMA_DESIGN_TIMEOUT 300000ms'},
    createHash,validateDesignAuthoringContent,persistDesignCheckpoint(){},
    runCheckpointTask:async(phase,id,work)=>work(),callDesignerModel:async(system,user,schema,options)=>{
      calls.push({user,options});return Object.fromEntries(Object.keys(schema.properties).map(field=>[field,'authored']));
    },repairDesignRequiredFields:value=>({value}),factPack:{},enforceOwnerPreservationDesign:value=>value,assertSchemaValue:assertDesignSchema,DESIGN:{},console:{log(){}}
  });
  const original='OWNER_ORIGINAL_DESIGN_INPUT='+JSON.stringify({locked:'4v4 infection',source:'original'});
  const result=await author({phase:'designer_draft',system:'system',sharedContext:original});
  assert.equal(result.coreFun,'authored');
  assert.ok(calls.every(x=>x.user.startsWith('SHARED_CONTEXT='+original)));
  assert.ok(calls.every(x=>!x.user.includes('GAME_SEED_DESIGN_DEPTH=')));
  assert.equal(calls[1].options.recoverOversized,true);
  assert.ok(calls.every(x=>x.options.includeAssetContext===false),'play-flow calls do not repeat the asset catalog');
  assert.ok(calls[1].user.includes('"identity":"authored"'),'later work keeps prior authored continuity');
});

// 실제 초안에서 확인된 잘못된 내용이 저장 성공만으로 통과하지 않게 한다.
test('authoring rejects observed multiplayer, platform, placeholder and duplicated-plan defects',()=>{
  const plan={label:'PLAN_A',coreLoopShift:'같은 추격 행동과 같은 판정',mapTopologyRegionRoles:'학교와 병원을 같은 방식으로 순환',enemyEcosystemCounterplay:'같은 공격과 같은 대응',progressionEconomy:'같은 보상과 같은 해금'};
  const draft={multiplayerMode:'SINGLE',platformProfiles:{UNITY:{internalReleaseTarget:'OPEN_CLOUD_PRIVATE_OR_RESTRICTED_TEST_EXPERIENCE',validationEvidence:'Exact Rojo artifact identity'}},webCanonicalDesign:{worldAndTraversal:'WEB_2_5D_HORROR_ESCAPE_ROOM'},designAlternatives:[plan,{...plan,label:'PLAN_B'}]};
  const reasons=validateDesignAuthoringContent({design:draft,seed:{MULTIPLAYER_DESIGN_MODE:'COMPETITIVE'}});
  for(const code of ['DESIGN_MULTIPLAYER_CONTRADICTION','DESIGN_PLATFORM_NATIVE_CONTRADICTION','DESIGN_PLACEHOLDER_CONTENT','DESIGN_ALTERNATIVES_DUPLICATED'])assert.ok(reasons.some(row=>row.code===code),code);
  const scored=scoreDesignGateV2({seed:{MULTIPLAYER_DESIGN_MODE:'COMPETITIVE'},designRecord:{content:draft}});
  for(const row of reasons)assert.ok(scored.hardFailures.includes(row.code));
  assert.ok(reasons.every(row=>row.fields.length&&row.bypassAllowed===false));
});

test('preservation trace identifiers stay valid while their evidence must still be prose',()=>{
  const implementationTraceability=['ASSET_ADAPTATION','LIVING_MOTION_AND_ANIMATION_FEEL','VFX_AUDIO_CAMERA_POLISH_MOBILE'].map(designElement=>({designElement,responsibleSystem:'기존 표현과 상태 이벤트 책임 함수',validationEvidence:'같은 입력에서 게임 상태를 유지하며 실제 렌더링 결과를 비교한다.'}));
  assert.deepEqual(validateDesignAuthoringContent({design:{implementationTraceability}}),[]);
  implementationTraceability[0].validationEvidence='WEB_UNVERIFIED_PLACEHOLDER';
  assert.ok(validateDesignAuthoringContent({design:{implementationTraceability}}).some(row=>row.code==='DESIGN_PLACEHOLDER_CONTENT'));
});

test('one complete playthrough preserves state continuity and needs duration evidence',()=>{
  const states=['배정된 인간과 몬스터가 각 출발 지점에서 준비한다','첫 추격을 마치고 감염으로 양쪽 인원 구성이 바뀌었다','남은 인간과 몬스터가 마지막 정화와 감염 기회를 겨룬다','승패 또는 제한시간 종료 결과를 확인하고 다음 라운드를 준비한다'];
  const playthrough=['OPENING','DEVELOPMENT','RESOLUTION'].map((phase,index)=>({phase,entryState:states[index],playerChoice:'주변의 동료와 추격자의 위치를 보고 이동 경로를 고른다',actionAndResponse:'원본 도구 조건을 확인한 뒤 입력하고 서버 판정과 적의 대응을 확인한다',exitState:states[index+1],nextDecision:'바뀐 인원과 도구 상태를 보고 다음 경로 또는 재시도를 선택한다'}));
  const selectedDesignPlan={label:'PLAN_A',playthrough,durationRationale:'기존 240초 제한은 보존한다. 첫 접촉, 인원 변화, 결판에 필요한 시간을 실제 실행에서 확인하고 여러 라운드의 세션 길이와 구분한다.'};
  assert.deepEqual(validateDesignAuthoringContent({design:{selectedDesignPlan}}),[]);
  const broken=structuredClone(selectedDesignPlan);broken.playthrough[1].entryState='앞 장면과 관계없는 새 라운드의 처음 상태로 돌아간다';
  assert.ok(validateDesignAuthoringContent({design:{selectedDesignPlan:broken}}).some(row=>row.code==='DESIGN_PLAYTHROUGH_DISCONNECTED'));
  delete broken.playthrough;
  assert.ok(validateDesignAuthoringContent({design:{selectedDesignPlan:broken}}).some(row=>row.code==='DESIGN_PLAYTHROUGH_MISSING'));
});

test('CC0 role-grounded selection rejects unrelated score and unlicensed originals',()=>{
  const registry={assets:[
    {id:'bed',family:'MOTION',role:'BED_LIE_DOWN',platform:'ROBLOX',license:'CC0',status:'REPO_ASSET',sourceUrl:'https://example.org/cc0/motion',licenseEvidenceUrl:'https://example.org/cc0/license',sourceHash:'a'.repeat(64),productionVerified:false,internalAuditScore:999},
    {id:'walk',family:'MOTION',role:'WALK',platform:'ROBLOX',license:'CC0',status:'REPO_ASSET',sourceUrl:'https://example.org/cc0/motion',licenseEvidenceUrl:'https://example.org/cc0/license',sourceHash:'a'.repeat(64),productionVerified:false,internalAuditScore:10}
  ]};
  // [Rule 5] 원본 제작 자료는 점수나 역할이 정확해도 자동 재사용 불가.
  const rejected=buildAssetSupplyDecisionSummary({gameId:'g',target:'ROBLOX',requirements:[{family:'MOTION',role:'WALK'}],registry:{assets:registry.assets.map(row=>({...row,license:'project-original'}))}});
  assert.equal(rejected.nextActions.some(row=>row.assetId==='walk'&&['USE','ADAPT'].includes(row.action)),false);
  assert.equal(rejected.runtimeVerificationGranted,false);
  const explicit=buildAssetSupplyDecisionSummary({gameId:'g',target:'ROBLOX',requirements:[{family:'MOTION',role:'WALK'}],registry});
  assert.equal(explicit.nextActions[0].assetId,'walk');
  assert.deepEqual([...explicit.nextActions[0].roleEvidence.matchedRoles],['walk']);
  assert.equal(explicit.runtimeVerificationGranted,false);
  const unknown=buildAssetSupplyDecisionSummary({gameId:'g',target:'ROBLOX',requirements:[{family:'MOTION'}],registry});
  assert.equal(unknown.nextActions[0].action,'HOLD');
  assert.equal(unknown.nextActions[0].reason,'ROLE_REQUIREMENT_UNRESOLVED');
  const missing=buildAssetSupplyDecisionSummary({gameId:'g',target:'ROBLOX',requirements:[{family:'MOTION',role:'RUN'}],registry});
  assert.equal(missing.nextActions[0].action,'HOLD','without a verified matching existing asset, automatic authoring is forbidden');
  assert.equal(missing.nextActions[0].reason,'CURRENT_GAME_MISSING_ROLE_UNRESOLVED');
  assert.equal(missing.libraryDownloadRequests[0]?.state,'VERIFIED_SOURCE_CATALOG_GAP');
  assert.equal(missing.libraryDownloadRequests[0]?.autoSourceFetchAllowed,false);
  assert.equal(missing.libraryDownloadRequests[0]?.directGameReplacementAuthorized,false);
  assert.equal(missing.runtimeVerificationGranted,false);
  const current=buildAssetSupplyDecisionSummary({gameId:'g',target:'ROBLOX',requirements:[{family:'MOTION'}],registry:{assets:[{...registry.assets[0],consumerGameIds:['g']} ]}});
  assert.equal(current.nextActions[0].assetId,'bed','existing consumers remain reusable and quality work is not globally stopped');
});

test('first supply of an empty asset family retains every required role independently',()=>{
  const entry=(id,role,license='CC0')=>({id,family:'MOTION',role,platform:'ROBLOX',license,status:'REPO_ASSET',
    sourceUrl:'https://example.org/cc0/motion',licenseEvidenceUrl:'https://example.org/cc0/license',sourceHash:'a'.repeat(64),
    productionVerified:false,internalAuditScore:10});
  const registry={assets:[entry('walk','WALK'),entry('run','RUN'),entry('jump-unlicensed','JUMP','project-original'),entry('unrelated','BED_LIE_DOWN')]};
  const requirements=['WALK','RUN','JUMP','JUMP'].map(role=>({family:'MOTION',role}));
  const result=buildAssetSupplyDecisionSummary({gameId:'g',target:'ROBLOX',requirements,registry});
  assert.equal(result.families.MOTION.used,0);
  assert.equal(result.missingRoleCount,3);
  assert.equal(result.nextActions.length,3);
  assert.deepEqual(result.nextActions.map(row=>[row.requestedRole,row.action,row.assetId]),[
    ['walk','ADAPT','walk'],['run','ADAPT','run'],['jump','HOLD',null]
  ]);
  assert.equal(result.libraryDownloadRequests.length,1);
  assert.equal(result.libraryDownloadRequests[0].requestedRole,'jump');
  assert.equal(result.libraryDownloadRequests[0].autoSourceFetchAllowed,false);
  assert.equal(result.runtimeVerificationGranted,false);
  const empty=buildAssetSupplyDecisionSummary({gameId:'g',target:'ROBLOX',requirements,registry:{assets:[]}});
  assert.deepEqual(empty.nextActions.map(row=>row.requestedRole),['walk','run','jump']);
  assert.ok(empty.nextActions.every(row=>row.action==='HOLD'));
  assert.equal(empty.libraryDownloadRequests.length,3);
});

test('downloaded exact CC0 role gaps enter existing model-free Blender recipes independently',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-native-gap-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const makeSource=(role,byte)=>{
    const relative='assets/external/simple-rpg/'+role+'.obj',file=path.join(root,relative);
    fs.mkdirSync(path.dirname(file),{recursive:true});
    const bytes=Buffer.from('# '+String(byte).repeat(600)+'\nv 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n');
    fs.writeFileSync(file,bytes);
    const hash=createHash('sha256').update(bytes).digest('hex');
    return {action:'ACQUIRE_ADAPT',reason:'CURRENT_GAME_MISSING_ROLE_CC0_SOURCE',family:'PROP',requestedRole:role,
      automaticSourceSelectionAuthorized:true,roleEvidence:{matchedRoles:[role]},
      externalAcquisition:{sourceId:'shared-original-'+hash.slice(0,16),localSourcePath:relative,sourceHash:hash,
        sourceType:'SHARED_ORIGINAL_ARCHIVE',downloaded:true,license:'CC0-1.0',sourceUrl:'https://example.org/source',
        licenseEvidenceUrl:'https://example.org/license'}};
  };
  const chair=makeSource('chair',1),table=makeSource('table',2);
  const task={gameId:'g',goal:'prop'},decisions=[{type:'prop',required:true,directAuthoring:['blender-python-original-mesh-rig-and-glb']}];
  const plan=(rows,gameId='g',taskOverrides={},target='roblox')=>buildNativeAuthoringExecution({target,task:{...task,...taskOverrides},decisions,repoRoot:root,
    assetSupplySummary:{gameId,nextActions:rows}});
  const result=plan([chair,table,chair]);
  const recipes=result.dcc.executionRecipes;
  assert.equal(recipes.length,2);
  assert.deepEqual(recipes.map(r=>r.role),['CHAIR','TABLE']);
  assert.equal(new Set(recipes.map(r=>r.outputs[0])).size,2);
  assert.ok(recipes.every(r=>r.automaticLibraryDerivative&&r.executor==='BLENDER_PYTHON'&&!r.companyPromotionAllowed));
  for(const [i,row] of [chair,table].entries()){
    assert.equal(recipes[i].sourceModel,row.externalAcquisition.localSourcePath);
    assert.equal(recipes[i].librarySourceSha256,row.externalAcquisition.sourceHash);
  }
  assert.equal(plan([{...chair,externalAcquisition:{...chair.externalAcquisition,downloaded:false}}]).dcc.executionRecipes.length,0);
  assert.equal(plan([{...chair,similarCC0VisualProxy:true}]).dcc.executionRecipes.length,0);
  assert.equal(plan([chair],'different-game').dcc.executionRecipes.length,0);
  for(const target of ['unity','web','fortnite_uefn']){
    assert.equal(plan([chair],'g',{},target).dcc.executionRecipes.length,0);
  }
  assert.equal(plan([chair],'g',{imageToAsset:true}).dcc.executionRecipes.length,0);
  assert.equal(plan([chair],'g',{assetAuthoring:{mode:'IMAGE_TO_3D'}}).dcc.executionRecipes.length,0);
  assert.equal(plan([{...chair,externalAcquisition:{...chair.externalAcquisition,license:'CC-BY-NC'}}]).dcc.executionRecipes.length,0);
  const original=path.join(root,chair.externalAcquisition.localSourcePath);
  const bytes=fs.statSync(original).size;
  const pending={...chair,externalAcquisition:{...chair.externalAcquisition,downloaded:false,
    archiveBytes:bytes,acquisitionState:'PINNED_ARCHIVE_ON_DEMAND_DOWNLOAD_REQUIRED'}};
  assert.equal(plan([pending]).dcc.executionRecipes.length,1);
  for(const target of ['unity','web','fortnite_uefn']){
    assert.equal(plan([pending],'g',{},target).dcc.executionRecipes.length,0);
  }
  fs.writeFileSync(original,'version https://git-lfs.github.com/spec/v1\noid sha256:'+chair.externalAcquisition.sourceHash+'\nsize '+bytes+'\n');
  assert.deepEqual(plan([pending]).dcc.executionRecipes[0].outputs,recipes[0].outputs);
  fs.writeFileSync(original,'version https://git-lfs.github.com/spec/v1\noid sha256:'+'0'.repeat(64)+'\nsize '+bytes+'\n');
  assert.equal(plan([pending]).dcc.executionRecipes.length,0);
  fs.unlinkSync(original);
  assert.equal(plan([pending]).dcc.executionRecipes.length,1);
  assert.equal(plan([chair]).dcc.executionRecipes.length,0);
  fs.writeFileSync(original,'corrupt');
  assert.equal(plan([pending]).dcc.executionRecipes.length,0);
  assert.equal(plan([chair]).dcc.executionRecipes.length,0);
  // 건물은 환경용 실물 제작기로 연결하되 환경/배경과 중복 제작하지 않는다.
  const house={...makeSource('house',3),family:'BUILDING'};
  const tree={...makeSource('tree',4),family:'ENVIRONMENT'};
  const envDecisions=['background','environment'].map(type=>({type,required:true,directAuthoring:['blender-python-original-mesh-rig-and-glb']}));
  const envPlan=(rows,target='roblox',overrides={})=>buildNativeAuthoringExecution({target,
    task:{gameId:'g',goal:'environment and building',...overrides},decisions:envDecisions,repoRoot:root,
    assetSupplySummary:{gameId:'g',nextActions:rows}});
  const buildingRecipes=envPlan([house,house]).dcc.executionRecipes.filter(row=>row.family==='BUILDING');
  assert.equal(buildingRecipes.length,1);
  assert.equal(buildingRecipes[0].role,'HOUSE');
  assert.deepEqual(buildingRecipes[0].types,['environment']);
  assert.equal(buildingRecipes[0].sourceModel,house.externalAcquisition.localSourcePath);
  assert.equal(buildingRecipes[0].librarySourceSha256,house.externalAcquisition.sourceHash);
  assert.ok(buildingRecipes[0].outputs.every(file=>file.includes('environment-building-house-')));
  const combined=envPlan([house,tree]).dcc.executionRecipes;
  assert.equal(combined.filter(row=>row.family==='BUILDING').length,1);
  assert.ok(combined.some(row=>row.family==='ENVIRONMENT'&&row.role==='TREE'));
  assert.equal(new Set(combined.map(row=>row.outputs[0])).size,combined.length);
  assert.equal(envPlan([house],'unity').dcc.executionRecipes.filter(row=>row.family==='BUILDING').length,0);
  assert.equal(envPlan([house],'roblox',{imageToAsset:true}).dcc.executionRecipes.filter(row=>row.family==='BUILDING').length,0);
  assert.equal(envPlan([{...house,similarCC0VisualProxy:true}]).dcc.executionRecipes.filter(row=>row.family==='BUILDING').length,0);
  assert.equal(envPlan([{...house,externalAcquisition:{...house.externalAcquisition,license:'CC-BY-NC'}}]).dcc.executionRecipes.filter(row=>row.family==='BUILDING').length,0);
  assert.equal(plan([house]).dcc.executionRecipes.filter(row=>row.family==='BUILDING').length,0);
  assert.equal(result.completion.promotionRequiresRuntimeVerifiedConsumer,true);
});

test('bad cached slices refresh nested identities across retries and valid results are reused',async()=>{
  const source=authoredHandoffSource+'\n'+design.slice(design.indexOf('async function authorDesignInCheckpointedSlices('),design.indexOf('function mergeDesignerDesign('));
  const checkpoint={tasks:{'designer_draft_slices::mode':{multiplayerMode:'SINGLE'}}};
  let calls=0;
  const localParts=new Map();
  const author=runInNewContext(source+'\nauthorDesignInCheckpointedSlices',{
    ownerPreservationDesign:false,allGamesMultiplayerRequired:false,MULTIPLAYER_MODES:['COOP','COMPETITIVE','HYBRID'],designAssetLibrary:null,playableRequirements:designPlayabilityRequirements({}),currentRuleSourceContext:{},currentRuleSource:"",designAssetFamilies:[],
    seed:{MULTIPLAYER_DESIGN_MODE:'COMPETITIVE'},seedDesignDepthContext:{},createHash,validateDesignAuthoringContent,
    clip:(value,n)=>JSON.stringify(value).slice(0,n),clean:value=>String(value),
    DESIGN_AUTHORING_SLICES:[{id:'mode',fields:['multiplayerMode'],predict:900}],designSliceSchema:()=>({type:'object',required:['multiplayerMode'],properties:{multiplayerMode:{type:'string'}},additionalProperties:false}),
    repairStructureContract:()=>[],designCheckpoint:checkpoint,persistDesignCheckpoint(){},
    runCheckpointTask:async(phase,id,work)=>checkpoint.tasks[`${phase}::${id}`]??(checkpoint.tasks[`${phase}::${id}`]=await work()),
    callDesignerModel:async(system,user)=>{assert.match(user,/DESIGN_MULTIPLAYER_CONTRADICTION/);if(!localParts.has(user)){calls++;localParts.set(user,{multiplayerMode:calls===1?'SINGLE':'COMPETITIVE'});}return localParts.get(user);},
    repairDesignRequiredFields:value=>({value}),factPack:{},enforceOwnerPreservationDesign:value=>value,assertSchemaValue:assertDesignSchema,DESIGN:{},console:{log(){}}
  });
  await assert.rejects(author({phase:'designer_draft',system:'s',sharedContext:'c'}),/DESIGN_CONTENT_REPAIR_REQUIRED/);
  assert.equal(checkpoint.sliceRepairAttempts['designer_draft_slices::mode'],2);
  assert.equal((await author({phase:'designer_draft',system:'s',sharedContext:'c'})).multiplayerMode,'COMPETITIVE');
  assert.equal((await author({phase:'designer_draft',system:'s',sharedContext:'c'})).multiplayerMode,'COMPETITIVE');
  assert.equal(calls,2);
  assert.equal(Object.keys(checkpoint.sliceRepairFeedback).length,0);
});

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: repeated placeholder repair isolates nested fields and resumes without replaying completed parts

test('placeholder feedback keeps audit evidence while retries receive paths and still fail invalid content',async()=>{
  const source=authoredHandoffSource+'\n'+design.slice(design.indexOf('async function authorDesignInCheckpointedSlices('),design.indexOf('function mergeDesignerDesign('));
  const key='designer_draft_slices::progression';
  const feedback=validateDesignAuthoringContent({design:{progressionDirection:'SYSTEM_INTERCONNECTIONS_EXPANSION'},fields:['progressionDirection']});
  assert.ok(feedback.some(row=>row.code==='DESIGN_PLACEHOLDER_CONTENT'));
  const checkpoint={tasks:{},sliceRepairAttempts:{[key]:16},sliceRepairFeedback:{[key]:feedback}};
  let valid=false,calls=0;
  const author=runInNewContext(source+'\nauthorDesignInCheckpointedSlices',{
    ownerPreservationDesign:false,allGamesMultiplayerRequired:false,MULTIPLAYER_MODES:['COOP','COMPETITIVE','HYBRID'],designAssetLibrary:null,playableRequirements:designPlayabilityRequirements({}),currentRuleSourceContext:{},currentRuleSource:'',designAssetFamilies:[],
    seed:{},seedDesignDepthContext:{},createHash,validateDesignAuthoringContent,
    clip:(value,n)=>JSON.stringify(value).slice(0,n),clean:String,
    DESIGN_AUTHORING_SLICES:[{id:'progression',fields:['progressionDirection'],predict:900}],designSliceSchema:()=>({type:'object',required:['progressionDirection'],properties:{progressionDirection:{type:'string'}},additionalProperties:false}),
    repairStructureContract:()=>[],designCheckpoint:checkpoint,persistDesignCheckpoint(){},
    runCheckpointTask:async(phase,id,work)=>checkpoint.tasks[`${phase}::${id}`]??(checkpoint.tasks[`${phase}::${id}`]=await work()),
    callDesignerModel:async(system,user,schema,options)=>{
      calls++;assert.equal(options.isolateFields,true);assert.match(user,/DESIGN_PLACEHOLDER_CONTENT/);
      assert.doesNotMatch(user,/SYSTEM_INTERCONNECTIONS_EXPANSION/);
      const promptFeedback=JSON.parse(user.split('AUTHORING_REPAIR_FEEDBACK=')[1]);
      assert.equal(promptFeedback[0].evidence.path,feedback[0].evidence.path);
      assert.equal(promptFeedback[0].requiredAction,feedback[0].requiredAction);
      assert.equal(checkpoint.sliceRepairFeedback[key][0].evidence.value,'SYSTEM_INTERCONNECTIONS_EXPANSION','original checkpoint evidence is not erased');
      return {progressionDirection:valid?'탈출 경로 선택을 익힌 뒤 감염으로 바뀐 인원에 맞춰 동료 구조와 우회 중 하나를 고른다.':'SYSTEM_INTERCONNECTIONS_EXPANSION'};
    },
    repairDesignRequiredFields:value=>({value}),factPack:{},enforceOwnerPreservationDesign:value=>value,assertSchemaValue:assertDesignSchema,DESIGN:{},console:{log(){}}
  });
  await assert.rejects(author({phase:'designer_draft',system:'s',sharedContext:'c'}),/DESIGN_CONTENT_REPAIR_REQUIRED/);
  assert.equal(checkpoint.sliceRepairAttempts[key],18);
  assert.equal(checkpoint.tasks[key],undefined,'invalid isolated output is never promoted');
  valid=true;
  assert.match((await author({phase:'designer_draft',system:'s',sharedContext:'c'})).progressionDirection,/감염/);
  assert.equal(calls,3);
  assert.equal(checkpoint.sliceRepairFeedback[key],undefined);
});

test('historical three-platform checkpoint migration stays SHA-bound while only Roblox is active',()=>{
  const snippet=design.slice(design.indexOf('const checkpointThreePlatformPolicyMigrationEligible='),design.indexOf('const checkpointV3CompatibleEngineMigrationEligible='));
  const prior='0fda28f71ac3a214ad795ba2e2df1e0f6e7da837204b05182cdebecce33c9ade',oldEngine='dac95f134b0ededc03820f0bcdc338c5fdb495164c8cd165653789fa6a468cc4';
  const context={contractVersion:4,gameId:'cozy-island',date:'2026-10-08',seed:{seedId:'original'},evidence:{source:'unchanged'},policyDigest:'current',engineDigest:'current'};
  const checkpoint={contractVersion:4,gameId:'cozy-island',date:'2026-10-08',seedId:'original',policyDigest:prior,engineDigest:oldEngine,phases:{},tasks:{authored:'preserved'},modelHealth:{}};
  checkpoint.fingerprint=createHash('sha256').update(JSON.stringify({...context,policyDigest:prior,engineDigest:oldEngine})).digest('hex');
  const allowed=(cp=checkpoint,ctx=context,only=true)=>runInNewContext(snippet+'\ncheckpointThreePlatformPolicyMigrationEligible',{designCheckpoint:cp,checkpointInputContext:ctx,DESIGN_CHECKPOINT_CONTRACT_VERSION:4,threePlatformOnlyPolicyRevision:only,gameId:'cozy-island',date:'2026-10-08',seed:{seedId:'original'},engineDigest:'current',checkpointCompatibleEngineDigests:new Set(),createHash,clean:String});
  assert.equal(Boolean(allowed()),true);
  assert.equal(Boolean(allowed({...checkpoint,fingerprint:'tampered'})),false);
  assert.equal(Boolean(allowed({...checkpoint,policyDigest:'other-policy'})),false);
  assert.equal(Boolean(allowed(checkpoint,{...context,evidence:{source:'changed'}})),false);
  assert.equal(Boolean(allowed(checkpoint,context,false)),false);
  assert.equal(Boolean(allowed({...checkpoint,engineDigest:'unrecognized'})),false);
});

test('transport repair reuses previous drafts only when every original input still matches',()=>{
  const source=design.slice(design.indexOf('const checkpointV3CompatibleEngineMigrationEligible='),design.indexOf('if(!checkpointReusable'));
  for(const oldEngine of ['cc088ad7a8676ded2864387d1c00a39b024f9e9a4e72f50308346406aea805a9','d789690b56a2166b9da23297ff8d43b1b23973637551823b312dca69908c8904','dac95f134b0ededc03820f0bcdc338c5fdb495164c8cd165653789fa6a468cc4','90e6e16e20dfb1bc6796b44a24100a21a965daefee38c94a33b39a3bc8371f71']){
  const checkpointInputContext={gameId:'g',date:'d',seed:{seedId:'s'},evidence:{librarySha:'unchanged'},policyDigest:'p',engineDigest:'new-engine'};
  const fingerprint=createHash('sha256').update(JSON.stringify({...checkpointInputContext,engineDigest:oldEngine})).digest('hex');
  const cp={contractVersion:4,gameId:'g',date:'d',seedId:'s',policyDigest:'p',engineDigest:oldEngine,fingerprint,phases:{},tasks:{identity:'authored'},modelHealth:{}};
  const eligible=context=>runInNewContext(source+'\ncheckpointV3CompatibleEngineMigrationEligible',{
    designCheckpoint:cp,checkpointInputContext:context,DESIGN_CHECKPOINT_CONTRACT_VERSION:4,gameId:'g',date:'d',seed:{seedId:'s'},policyDigest:'p',checkpointCompatibleEngineDigests:new Set(),clean:String,createHash
  });
  assert.equal(Boolean(eligible(checkpointInputContext)),true);
  assert.equal(Boolean(eligible({...checkpointInputContext,evidence:{librarySha:'changed'}})),false);
  assert.equal(Boolean(eligible({...checkpointInputContext,seed:{seedId:'s',newOwnerRequest:'changed'}})),false);
  }
});

// 플레이 계약 회귀: 아래 데이터는 검사기 전용 합성 사례이며 실제 게임 설계/런타임 증거가 아니다.
function playableFixture(){
  const seed={INITIAL_PLAY_MODE:'FOUR_VS_FOUR_INFECTION_WITH_AI_FILL',originalDesignContext:{content:{technicalAssumptions:['TargetPopulation=8','SurvivorSlots=4','MonsterSlots=4','RoundSeconds=240','InfectRange=8','InfectAttackCost=30','InfectAttackCooldown=1.2','PurifyDistance=8','PurifyCooldown=5']}}};
  const keys=['HumanCount','MonsterCount','EliminatedCount','Energy'];
  // 시뮬레이션 원본의 각 규칙은 독립된 책임과 선택이 있어야 한다. ID만 다른 복제는 설계 오류다.
  const ruleContracts={
    MAIN:['진영 인원 총괄','인간·괴물의 현재 인원과 라운드 목표를 연결한다','남은 인원과 탈출 가능성을 보고 다음 목표를 선택한다'],
    A:['인간 경로 탐색','구조 가능한 복도와 공격 회피 자원 소비를 관리한다','좁은 통로를 피하고 동료 구조 순서를 선택한다'],
    B:['괴물 감염 추격','감염 사거리와 인간 방어 상태를 확인해 전환을 판정한다','전조를 노출한 추격과 측면 우회를 비교한다'],
    c:['현장 소음 변주','소음과 시야의 지역적 차이로 양측 접근 정보를 바꾼다','조용한 계단과 열린 운동장 중 노출 위험을 고른다'],
    DELVE:['역전 경로 발견','지난 라운드의 인원 변화에서 새로운 우회 가능성을 찾는다','발견한 비밀 복도와 기존 복귀 경로 중 선택한다']
  };
  const signatureSystems=['MAIN','A','B','c','DELVE'].map(grammarRole=>{
    const [name,purpose,playerChoice]=ruleContracts[grammarRole];
    return {id:grammarRole,grammarRole,name,purpose,playerChoice,stateInputs:keys,stateOutputs:keys};
  });
  const ability=(id,kind,cost,cooldownSeconds)=>({id,name:id,kind,ownerId:'BASE',ruleId:'MAIN',trigger:'현재 진영과 자원 조건을 만족할 때 명시적으로 입력한다',range:8,rangeUnit:'stud',resource:'Energy',cost,cooldownSeconds,telegraph:'공격 방향을 먼저 보고 옆 복도로 진입해 피한다',avoidance:'전조가 보이면 사거리 밖으로 이동하고 대기한다',effect:'서버 적중 판정이 나면 해당 상대의 진영 상태를 바꾼다',stateInputs:keys,stateOutputs:keys,source:'검사 전용 원본 technicalAssumptions의 수치를 사용한다',rangeKey:kind==='INFECTION'?'InfectRange':'PurifyDistance',costKey:kind==='INFECTION'?'InfectAttackCost':'',cooldownKey:kind==='INFECTION'?'InfectAttackCooldown':'PurifyCooldown'});
  const abilities=[ability('infect','INFECTION',30,1.2),ability('purify','PURIFICATION',35,5)];
  const participants=[...Array.from({length:4},(_,i)=>({id:`h${i+1}`,role:'HUMAN',classId:'HUMAN'})),...Array.from({length:4},(_,i)=>({id:`m${i+1}`,role:'MONSTER',classId:'MONSTER'}))];
  const action=(abilityId,actorId,targetId,atSeconds,hit=true)=>({abilityId,actorId,targetId,atSeconds,distance:7,energyBefore:100,energyAfter:abilityId==='infect'?70:65,hit,response:'상대는 복도 모퉁이를 돌아 사거리 밖으로 이탈하려 한다'});
  const values=[[4,4,0],[4,4,0],[4,4,0],[3,5,0],[2,6,0],[2,5,1],[0,7,1]];
  const times=[0,10,30,50,80,120,200],texts=values.map((x,i)=>`장면 ${i}에서 인간 ${x[0]}명과 몬스터 ${x[1]}명이 남아 다음 선택을 준비한다`);
  const actions=[[],[action('infect','m1','h1',20,false)],[action('infect','m1','h1',40)],[action('infect','m2','h2',70)],[action('purify','h3','m1',100)],[action('infect','m2','h3',170),action('infect','m3','h4',180)]];
  const playthrough=designPlayabilityRequirements(seed).phases.map((phase,i)=>({phase,entryState:texts[i],playerChoice:'상대의 진영과 남은 능력을 확인하고 이동한다',actionAndResponse:'발동 조건과 사거리를 확인하고 상대의 회피에 대응한다',exitState:texts[i+1],nextDecision:'다음 장면에서 바뀐 진영과 남은 경로를 다시 확인한다',startSeconds:times[i],endSeconds:times[i+1],timeReason:'이동과 조우 뒤 재사용 대기를 포함한 검사 전용 장면 시간이다',before:values[i].map((value,j)=>({key:keys[j],value})),after:values[i+1].map((value,j)=>({key:keys[j],value})),actions:actions[i],ruleIds:['MAIN'],outcome:i===5?'MONSTER_WIN':'ONGOING'}));
  const strategy={routeEdges:[{from:'north',to:'south'}],resourceSites:[{stateKey:'Energy',regionId:'north'}],cooperation:[{ruleId:'A',regionId:'north',abilityId:'infect'}],advantage:'북쪽 자원에서 시작하여 합류 전에 충전을 확보한다',cost:'반대쪽 경로에 있는 동료의 합류를 기다려야 한다',bestSituation:'상대가 반대쪽에 집중돼 북쪽 자원이 비어 있을 때'};
  const design={signatureSystems,systemInterconnections:signatureSystems.map((row,i)=>({fromId:row.id,toId:signatureSystems[(i+1)%5].id,stateKeys:keys,fromSystem:'앞 장면을 처리하는 역할 상태 책임 시스템',toSystem:'다음 장면의 선택을 처리하는 역할 상태 시스템',trigger:'참가자의 현재 상태가 바뀌었을 때 다음 역할이 읽는다',stateChange:'인원과 자원 값이 다음 시스템의 유효 선택에 반영된다'})),contentVarietyPlan:{regions:[{id:'north',ruleIds:['A']},{id:'south',ruleIds:['B']}],abilities,roleTransitions:[]},designAlternatives:[{label:'PLAN_A',strategy,coreLoopShift:'북쪽 진입',mapTopologyRegionRoles:'북쪽 회전'},{label:'PLAN_B',strategy:{...strategy,routeEdges:[{from:'south',to:'north'}],resourceSites:[{stateKey:'Energy',regionId:'south'}]},coreLoopShift:'남쪽 진입',mapTopologyRegionRoles:'남쪽 회전'}],selectedDesignPlan:{label:'PLAN_A',participants,roundSeconds:240,sessionSeconds:1200,durationRationale:'원본의 240초 제한을 유지하고 여러 라운드로 구성한 전체 세션 시간과 구분한다',playthrough},artAudioDirection:{assetBindings:[{family:'CREATURE',role:'WEREWOLF',bodyPlan:'두 발로 추격하는 긴 팔의 늑대 체형',behavior:'복도에서 방향을 바꾸며 추격하는 행동',presentation:'돌진 방향과 종료를 읽을 수 있는 전조',ruleIds:['MAIN'],useLocation:'첫 접촉과 역전 장면의 북쪽 복도',assetId:'wolf',decision:'ADAPT',selectionReason:'추격 동작과 늑대 체형을 모두 제공하는 후보',improvement:'복도 조명에서 공격 전조를 더 구분되게 개선',platformAdaptation:'각 플랫폼의 원본 권한 이벤트에 표현만 연결',validation:'같은 사건에서 체형과 공격 전조가 읽히는지 확인'}]},designIntegrityPlan:{authoringVersion:2,flowAudit:playthrough.map((step,i)=>({phase:step.phase,reachableBy:['infect','purify'],blockedCase:'자원이 모자라면 즉시 공격을 사용할 수 없다',recovery:'엄폐 뒤 자원 회복을 기다리고 다른 경로로 합류한다',nextPhase:playthrough[i+1]?.phase||'END'}))}};
  return {seed,design,requirePlayableContract:true,assetLibrary:{assets:[{id:'wolf',family:'CREATURE',role:'WEREWOLF'}]}};
}

test('playable contract replays one infection round without changing original numbers',()=>{
  const fixture=playableFixture();
  assert.deepEqual(validateDesignAuthoringContent(fixture),[]);
  for(const [change,code] of [
    [d=>d.selectedDesignPlan.playthrough[3].before[0].value=4,'DESIGN_STATE_TRACE_BROKEN'],
    [d=>d.selectedDesignPlan.playthrough[2].actions[0].energyBefore=10,'DESIGN_ACTION_INFEASIBLE'],
    [d=>d.selectedDesignPlan.playthrough[2].actions[0].distance=20,'DESIGN_ACTION_INFEASIBLE'],
    [d=>d.selectedDesignPlan.playthrough[3].actions[0].targetId='h1','DESIGN_ROLE_ACTION_INVALID'],
    [d=>d.selectedDesignPlan.playthrough[5].actions[0].actorId='m1','DESIGN_ROLE_ACTION_INVALID'],
    [d=>d.selectedDesignPlan.playthrough[5].outcome='DRAW','DESIGN_ROUND_END_INVALID'],
    [d=>d.selectedDesignPlan.roundSeconds=200,'DESIGN_DURATION_UNGROUNDED'],
    [d=>d.contentVarietyPlan.abilities[0].cost=1,'DESIGN_ORIGINAL_NUMBER_CHANGED'],
    [d=>d.contentVarietyPlan.abilities[0].telegraph='','DESIGN_ABILITY_CONTRACT_MISSING'],
    [d=>d.systemInterconnections[0].stateKeys=['invented'],'DESIGN_STATE_EXCHANGE_BROKEN'],
    [d=>d.signatureSystems[0].stateInputs=['INPUT: 직접 채집 → STATE: 나무·식량 수집 상태 변화'],'DESIGN_STATE_KEY_IS_INSTRUCTION'],
    [d=>d.artAudioDirection.assetBindings[0].assetId='spider','DESIGN_ASSET_ROLE_MISMATCH'],
    [d=>d.designIntegrityPlan.flowAudit[2].recovery='','DESIGN_FULL_FLOW_AUDIT_MISSING']
  ]){
    const changed=structuredClone(fixture);change(changed.design);
    assert.ok(validateDesignAuthoringContent(changed).some(row=>row.code===code),code);
  }
});

test('paraphrased alternatives remain the same strategy and unknown identifiers cannot create novelty',()=>{
  const fixture=playableFixture(),plans=fixture.design.designAlternatives;
  plans[1].strategy=structuredClone(plans[0].strategy);
  plans[1].strategy.advantage='표현을 완전히 새롭게 써도 같은 관계를 반복한 전략이다';
  assert.ok(validateDesignAuthoringContent(fixture).some(row=>row.code==='DESIGN_STRATEGY_EQUIVALENT'));
  plans[1].strategy.routeEdges[0].to='invented-region';
  assert.ok(validateDesignAuthoringContent(fixture).some(row=>row.code==='DESIGN_STRATEGY_UNGROUNDED'));
});

test('every original human class needs its own human to infected ability connection',()=>{
  const fixture=playableFixture();
  fixture.seed.originalDesignContext.content.humanRoster=[{id:'BROADCAST',tool:'신호 송신기',infectedAbility:'가짜 경보'}];
  assert.ok(validateDesignAuthoringContent(fixture).some(row=>row.code==='DESIGN_ROLE_TRANSITION_MISSING'));
  const base=fixture.design.contentVarietyPlan.abilities[0];
  fixture.design.contentVarietyPlan.abilities.push({...base,id:'signal',name:'교란 송신',kind:'HUMAN',ownerId:'BROADCAST'},{...base,id:'alarm',name:'가짜 경보',kind:'INFECTED',ownerId:'BROADCAST'});
  fixture.design.contentVarietyPlan.roleTransitions=[{humanId:'BROADCAST',humanTool:'신호 송신기',humanAbilityId:'signal',infectedAbilityId:'alarm',retainedState:'같은 참가자 식별자와 직업 유래를 유지한다',removedState:'인간 전용 정화와 도구 입력은 더 이상 사용하지 않는다',changedChoice:'옛 동료의 이동 방향에 거짓 경보를 보내 추격한다'}];
  assert.equal(validateDesignAuthoringContent(fixture).some(row=>row.code==='DESIGN_ROLE_TRANSITION_MISSING'),false);
});

test('schema refuses string numbers and negative ability costs instead of treating them as valid',()=>{
  assert.throws(()=>assertDesignSchema('30',{type:'number',minimum:0}),/number mismatch/);
  assert.throws(()=>assertDesignSchema(-1,{type:'number',minimum:0}),/minimum mismatch/);
  assert.throws(()=>assertDesignSchema('true',{type:'boolean'}),/boolean mismatch/);
  assertDesignSchema(30,{type:'number',minimum:0});
});

test('current source fixes human and infected ability values without letting the writer rebalance them',()=>{
  const seed={INITIAL_PLAY_MODE:'INFECTION',originalDesignContext:{content:{humanRoster:[{id:'BROADCAST',tool:'신호 송신기',infectedAbility:'가짜 경보'}],monsterRoster:[{id:'MUMMY'}]}}};
  const source=`MonsterAbilityCooldown=7,AbilityCost=45,
HumanForms={
 {Id="BROADCAST",ActiveAbility="SIGNAL_JAM",InfectedAbility="FALSE_ALARM"},
},
MonsterForms={
 {Id="MUMMY",Ability="CURSE_SLOW"},
},
HumanAbilities={
 SIGNAL_JAM={Name="교란 송신",Cost=30,Cooldown=8,Radius=24},
},
InfectedAbilities={
 FALSE_ALARM={Name="가짜 경보",Radius=30,Duration=3},
},
MonsterAbilities={
 CURSE_SLOW={Name="저주의 모래",Radius=22,Duration=3},
},`;
  const facts=designPlayabilityRequirements(seed,source).abilityFacts;
  assert.deepEqual(facts.find(row=>row.id==='SIGNAL_JAM'),{id:'SIGNAL_JAM',kind:'HUMAN',ownerId:'BROADCAST',name:'교란 송신',range:24,cost:30,cooldownSeconds:8});
  assert.deepEqual(facts.find(row=>row.id==='FALSE_ALARM'),{id:'FALSE_ALARM',kind:'INFECTED',ownerId:'BROADCAST',name:'가짜 경보',range:30,cost:45,cooldownSeconds:7});
  assert.equal(facts.find(row=>row.id==='CURSE_SLOW').ownerId,'MUMMY');
  const fixture=playableFixture();fixture.sourceText=source;fixture.seed=seed;
  assert.ok(validateDesignAuthoringContent({...fixture,fields:['contentVarietyPlan']}).some(row=>row.code==='DESIGN_SOURCE_ABILITY_CHANGED'));
});

test('cooldown reuse, missing required asset family and unused matching assets fail closed',()=>{
  const fixture=playableFixture();
  fixture.design.selectedDesignPlan.playthrough[5].actions[1]={...fixture.design.selectedDesignPlan.playthrough[5].actions[1],actorId:'m2',atSeconds:170.5};
  assert.ok(validateDesignAuthoringContent(fixture).some(row=>row.code==='DESIGN_ACTION_INFEASIBLE'));
  fixture.assetFamilies=['CREATURE','MOTION'];
  assert.ok(validateDesignAuthoringContent(fixture).some(row=>row.code==='DESIGN_ASSET_FAMILY_MISSING'));
  fixture.design.artAudioDirection.assetBindings[0].decision='AUTHOR';
  fixture.design.artAudioDirection.assetBindings[0].assetId='';
  assert.ok(validateDesignAuthoringContent(fixture).some(row=>row.code==='DESIGN_ASSET_REUSE_NOT_EVALUATED'));
});

test('platform copy and embedded temporary prose are rejected where written',()=>{
  const reasons=validateDesignAuthoringContent({design:{platformProfiles:{UNITY:{inputModel:'ScreenGui 버튼으로 모바일 조작을 구성한다'}},webCanonicalDesign:{combatAndInteraction:'공격 대응 방식은 추후 작성하고 일단 이름만 표시한다'}}});
  assert.ok(reasons.some(row=>row.code==='DESIGN_PLATFORM_NATIVE_CONTRADICTION'));
  assert.ok(reasons.some(row=>row.code==='DESIGN_PLACEHOLDER_CONTENT'));
});

test('ability authoring applies infection-only instructions to infection games',()=>{
  const source=design.slice(design.indexOf('function repairStructureContract('),design.indexOf('function impactedRolesFromScores('));
  const requirementsFor=infection=>runInNewContext(source+'\nrepairStructureContract',{
    playableRequirements:{infection},seedGameplaySketchVersion:0
  })(['contentVarietyPlan']).join('\n');
  assert.doesNotMatch(requirementsFor(false),/기본 감염\/정화|roleTransitions|원본 이름 그대로의 감염 능력/);
  assert.match(requirementsFor(true),/기본 감염\/정화/);
  assert.match(requirementsFor(true),/roleTransitions/);
});

test('bound rule and ability identifiers are valid while identifier-only prose is rejected',()=>{
  const fixture=playableFixture();
  const rename={MAIN:'MAIN_INFECT_LOOP',infect:'INFECT_ATTACK_COMMAND',north:'SCHOOL_NORTH_CORRIDOR'};
  fixture.design=JSON.parse(JSON.stringify(fixture.design,(key,value)=>key!=='grammarRole'&&typeof value==='string'&&rename[value]?rename[value]:value));
  assert.deepEqual(validateDesignAuthoringContent(fixture),[]);
  fixture.design.contentVarietyPlan.abilities[0].trigger='INFECT_ATTACK_COMMAND';
  assert.ok(validateDesignAuthoringContent(fixture).some(row=>row.code==='DESIGN_PLACEHOLDER_CONTENT'&&row.evidence.path.endsWith('.trigger')));
});




test('repair keeps valid sibling fields and asks the designer only for the contradictory mode',async()=>{
  const source=authoredHandoffSource+'\n'+design.slice(design.indexOf('async function authorDesignInCheckpointedSlices('),design.indexOf('function mergeDesignerDesign('));
  const checkpoint={tasks:{}},calls=[];
  const author=runInNewContext(source+'\nauthorDesignInCheckpointedSlices',{
    ownerPreservationDesign:false,allGamesMultiplayerRequired:true,MULTIPLAYER_MODES:['COMPETITIVE'],designAssetLibrary:null,designAssetFamilies:[],
    playableRequirements:designPlayabilityRequirements({}),currentRuleSourceContext:{},currentRuleSource:'',
    seed:{MULTIPLAYER_DESIGN_MODE:'COMPETITIVE'},seedDesignDepthContext:{},createHash,validateDesignAuthoringContent,
    clip:(value,n)=>JSON.stringify(value).slice(0,n),clean:String,
    DESIGN_AUTHORING_SLICES:[{id:'partial',fields:['identity','multiplayerMode'],predict:1200},{id:'web-canonical',fields:['webCanonicalDesign'],derived:true},{id:'platform-expansion',fields:['platformExpansionPolicy'],derived:true}],
    designSliceSchema:fields=>({type:'object',required:fields,properties:Object.fromEntries(fields.map(field=>[field,{type:'string'}])),additionalProperties:false}),
    repairStructureContract:()=>[],designCheckpoint:checkpoint,persistDesignCheckpoint(){},
    runCheckpointTask:async(phase,id,work)=>checkpoint.tasks[`${phase}::${id}`]??(checkpoint.tasks[`${phase}::${id}`]=await work()),
    callDesignerModel:async(system,user,schema)=>{
      calls.push(Object.keys(schema.properties));
      return calls.length===1?{identity:'사용자가 정한 원본의 대표 행동과 상태 변화를 유지하는 게임',multiplayerMode:'SINGLE'}:{multiplayerMode:'COMPETITIVE'};
    },
    repairDesignRequiredFields:value=>({value}),factPack:{},enforceOwnerPreservationDesign:value=>value,assertSchemaValue:assertDesignSchema,DESIGN:{},console:{log(){}}
  });
  const result=await author({phase:'designer_draft',system:'s',sharedContext:'original'});
  assert.deepEqual(calls.map(fields=>Array.from(fields)),[['identity','multiplayerMode'],['multiplayerMode']]);
  assert.equal(result.identity,'사용자가 정한 원본의 대표 행동과 상태 변화를 유지하는 게임');
  assert.equal(result.multiplayerMode,'COMPETITIVE');
  assert.equal(Object.keys(checkpoint.slicePartialResults).length,0);
});

test('mandatory multiplayer upgrades legacy single input but preserves existing cooperative and competitive rules',()=>{
  const check=(original,actual)=>validateDesignAuthoringContent({seed:{MULTIPLAYER_DESIGN_MODE:original},design:{multiplayerMode:actual},fields:['multiplayerMode'],multiplayerRequired:true});
  assert.equal(check('SINGLE','COOP').length,0);
  assert.equal(check('SINGLE','COMPETITIVE').length,0);
  assert.ok(check('SINGLE','SINGLE').some(row=>row.code==='DESIGN_MULTIPLAYER_CONTRADICTION'));
  assert.ok(check('COMPETITIVE','COOP').some(row=>row.code==='DESIGN_MULTIPLAYER_CONTRADICTION'));
  assert.equal(check('COMPETITIVE','COMPETITIVE').length,0);
  const declaration=design.slice(design.indexOf('const allGamesMultiplayerRequired='),design.indexOf('const MULTIPLAYER_MODES=')+design.slice(design.indexOf('const MULTIPLAYER_MODES=')).indexOf(';')+1);
  for(const [mode,expected] of [['SINGLE',['COOP','COMPETITIVE','HYBRID']],['COOP',['COOP']],['COMPETITIVE',['COMPETITIVE']]]){
    const result=runInNewContext(declaration+'\nMULTIPLAYER_MODES',{seed:{MULTIPLAYER_DESIGN_MODE:mode},CANONICAL_POLICY_PATH:'policy',clean:String,readJson:()=>({directNativeDualPlatformDevelopment:{multiplayerImplementation:{required:true}}})});
    assert.deepEqual(Array.from(result),expected);
  }
});

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: grammar content repair keeps a whole rule atomic without supplying authored rules


// 검증: 버전 5에서 A/B/@의 고유 상태와 기존 왕복 연결을 함께 보존하고 무한 전체 재작성을 방지한다.
// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: V5 focused handoff repair keeps unique authored role states

// 메인: V5 시스템은 기존 상태를 연결하고 자체 상태를 추가할 수 있어야 한다.
// 검증: 문장만 달라지고 동일한 V5 역할 실패가 세 번 계속되면 현재 실행을 닫고 다음 체크포인트에서 다시 시도한다.
// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: V5 no-progress stops repeated invalid role replies

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: V5 designer state handoffs are schema-constrained and require distinct authored roles

test('bootstrap creative diagnostics do not stop designer intake or fake a design pass and copying still fails',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'designer-intake-diagnostic-'));
  try{
    const state=normalizeSeedState({seeds:[{seedId:'incomplete',gameId:'incomplete',status:'ACTIVE',GAME_CATEGORY:'CASUAL',INITIAL_TARGET_PLATFORM:'ROBLOX',CORE_LOOP:[]}]});
    const seed=state.seeds[0];
    const file=path.join(root,'state.json');
    const run=()=>spawnSync(process.execPath,['tools/company-game-seed-quality-gate.mjs','--designer-intake'],{encoding:'utf8',env:{...process.env,GAME_SEED_STATE_FILE:file}});
    fs.writeFileSync(file,JSON.stringify(state));
    const pending=run();
    assert.equal(pending.status,0,pending.stdout+pending.stderr);
    assert.match(pending.stdout,/GAME_SEED_SEMANTIC_QUALITY=DESIGNER_AUTHORING_PENDING/);
    assert.doesNotMatch(pending.stdout,/GAME_SEED_SEMANTIC_QUALITY=PASS/);
    seed.COPY_SOURCE_CODE=true;fs.writeFileSync(file,JSON.stringify(state));
    const forbidden=run();assert.notEqual(forbidden.status,0);assert.match(forbidden.stderr,/direct.copy/);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

// 최종 점수 수리도 실패한 필드와 실제로 낮은 점수 축에만 한정한다.
test('final repair preserves healthy fields and never asks for a second platform original',()=>{
  const source=design.slice(design.indexOf('function repairFields('),design.indexOf('function repairStructureContract('));
  const repair=runInNewContext(source+'\nrepairFields',{
    uniq:values=>[...new Set(values)],
    AXIS_FIELDS:{CATEGORY_IDENTITY:['identity','coreFun','multiplayerMode'],PLATFORM_FIT_DESIGN:['platformProfiles','webCanonicalDesign','platformExpansionPolicy']},
    DESIGN:{required:['identity','coreFun','coreLoop','signatureSystems','multiplayerMode','platformProfiles','webCanonicalDesign','platformExpansionPolicy','contentVarietyPlan','progressionEconomyBalance','failureRetryRisk','uxAccessibilityPlan','artAudioDirection']}
  });
  assert.deepEqual(Array.from(repair({rejectionReasons:[{axis:'CATEGORY_IDENTITY',fields:['multiplayerMode']}]})),['multiplayerMode']);
  const fields=Array.from(repair({criticalAxisFailures:['PLATFORM_FIT_DESIGN']}));
  assert.ok(fields.includes('platformProfiles'));
  assert.ok(fields.includes('signatureSystems'));
  assert.ok(!fields.includes('webCanonicalDesign'));
  assert.ok(!fields.includes('platformExpansionPolicy'));
});

test('platform views derive from the authored original without changing rules or hiding invalid content',()=>{
  const fixture=playableFixture();
  const original=structuredClone(fixture.design);
  fixture.design.webCanonicalDesign={role:'WEB_DETAILED_GAME_ORIGINAL',combatAndInteraction:'별도 원본에서 감염 대신 단순 처치 게임으로 바꾼다'};
  const repairs=[];
  normalizeWebCanonicalAndExpansionPolicy(fixture.design,fixture.seed,fixture.design.multiplayerMode,repairs);
  assert.deepEqual(fixture.design.signatureSystems,original.signatureSystems);
  assert.deepEqual(fixture.design.contentVarietyPlan,original.contentVarietyPlan);
  assert.deepEqual(fixture.design.selectedDesignPlan,original.selectedDesignPlan);
  assert.equal(fixture.design.webCanonicalDesign.role,'SHARED_DESIGN_WEB_APPLICATION');
  assert.doesNotMatch(fixture.design.webCanonicalDesign.combatAndInteraction,/단순 처치 게임/);
  assert.deepEqual(validateDesignAuthoringContent({...fixture,fields:['webCanonicalDesign','platformExpansionPolicy']}),[]);
  const stable=JSON.stringify(fixture.design);
  normalizeWebCanonicalAndExpansionPolicy(fixture.design,fixture.seed,fixture.design.multiplayerMode,[]);
  assert.equal(JSON.stringify(fixture.design),stable);
  fixture.design.signatureSystems[0].purpose='추후 작성';
  normalizeWebCanonicalAndExpansionPolicy(fixture.design,fixture.seed,fixture.design.multiplayerMode,[]);
  assert.ok(validateDesignAuthoringContent(fixture).some(row=>row.code==='DESIGN_PLACEHOLDER_CONTENT'));
});

test('model-authored basic coding specification remains non-authoritative until verified design promotion',()=>{
  const start=design.indexOf('function persistDesignerSeed(');
  const end=design.indexOf('async function authorDesignInCheckpointedSlices(',start);
  const source=design.slice(start,end);
  assert.match(source,/codingBasis:\s*\{/);
  assert.match(source,/codeGenerationAuthorized:false/);
  assert.match(source,/signatureSystems:content\.signatureSystems/);
  assert.match(source,/DESIGN_BASELINE_READY_AND_STRICT_PASS_GTE_80_NO_HARD_FAILURE/);
  assert.match(design,/codingBlueprint:\s*\{/);
});

test('missing role IDs cannot be silently treated as validated source rules',()=>{
  const start=design.indexOf('const originalRoles=');
  const end=design.indexOf('const rulePlan=originalRoles',start);
  assert.ok(start>0&&end>start);
  const source=design.slice(start,end);
  assert.match(source,/row\.id&&Array\.isArray\(row\.stateInputs\)/);
  assert.match(source,/validateDesignAuthoringContent\(\{design:\{signatureSystems:signature\}/);
  const broken=['MAIN','A','B','DELVE'].map(role=>({
    id:role==='A'?'':'RULE_'+role,grammarRole:role,
    name:role+' 관련 규칙',purpose:role+'의 고유 선택으로 원본 상태를 유지한다',
    playerChoice:role+'의 안전 입력과 복구 조건을 구별해 선택한다',
    stateInputs:['RunState'],stateOutputs:['RunState']
  }));
  const failures=validateDesignAuthoringContent({design:{signatureSystems:broken},seed:{GAMEPLAY_SKETCH:{version:5}},fields:['signatureSystems']});
  assert.ok(failures.some(row=>row.code==='DESIGN_MAIN_A_B_DELVE_REQUIRED'),
    '빈 역할 ID는 자동으로 정상인 척 채우지 말고 원본 설계 재작성 대상으로 남긴다');
});

test('current reset priority correctly binds timestamps in both canonical checkpoint selectors',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  for(const name of ['deterministicCheckpointPriority','checkpointResumePriority']){
    const start=workflow.indexOf('const '+name+'=seed=>{');
    const end=workflow.indexOf('\n          };',start);
    assert.ok(start>0&&end>start,name);
    const source=workflow.slice(start,end);
    assert.match(source,/const resetAt=resetGameIds\.has/);
    assert.match(source,/const resetDate=resetAt\?/);
  }
});

test('novel grammar dilution explicitly reopens creativeGrammar while unrelated axis failures stay focused',()=>{
  const source=design.slice(design.indexOf('function repairFields('),design.indexOf('function repairStructureContract('));
  const repair=runInNewContext(source+'\nrepairFields',{
    uniq:values=>[...new Set(values)],
    AXIS_FIELDS:{IDEA_AND_DISTINCTNESS:['identity','coreFun']},
    DESIGN:{required:['creativeGrammar','identity','coreFun']}
  });
  const dilution=Array.from(repair({rejectionReasons:[{code:'NOVEL_GRAMMAR_DILUTED',axis:'IDEA_AND_DISTINCTNESS'}],criticalAxisFailures:[]}));
  assert.deepEqual(dilution,['creativeGrammar','identity','coreFun']);
  const ordinary=Array.from(repair({rejectionReasons:[{code:'CORE_FUN_WEAK',axis:'IDEA_AND_DISTINCTNESS'}],criticalAxisFailures:[]}));
  assert.deepEqual(ordinary,['identity','coreFun']);
});

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: V5 canonical state handoff reuses authored interfaces when focused model cannot echo keys

test('authored MAIN A B C delve grammar is carried into downstream checkpoint anchors and coding basis',()=>{
  const writer=design.slice(design.indexOf('async function authorDesignInCheckpointedSlices('),design.indexOf('function mergeDesignerDesign('));
  assert.ok(writer.length>1000,'canonical design authoring function must exist');
  assert.match(writer,/const priorRules=Object\.fromEntries\(\['identity','creativeGrammar','coreFun'/);
  assert.match(writer,/const dependencyHash=createHash\('sha256'\)\.update\(JSON\.stringify\(priorRules\)\)/);
  for(const marker of ['mainIdentity:value.mainIdentity','abEvolution:value.abEvolution','dCreations:value.dCreations','cGenres:value.cGenres','cGenreInterlock:value.cGenreInterlock','delveGrowthRule:value.delveGrowthRule']){
    assert.ok(writer.includes(marker),'missing authored grammar handoff: '+marker);
  }
  assert.ok(writer.includes('SHARED_RULE_ANCHORS=${JSON.stringify({...anchors,...partial})}'));
  assert.match(design,/identity:content\.identity,creativeGrammar:content\.creativeGrammar,coreFun:content\.coreFun/);
});

test('V5 resumes valid authored states but reauthors stale natural-language role keys',()=>{
  const start=design.indexOf('const invalidRoleStateTasks=');
  const end=design.indexOf("if(priorCheckpointStatus==='PRE_GATE_BLOCKED'",start);
  assert.ok(start>=0&&end>start,'canonical checkpoint cleanup must exist');
  const fake={
    tasks:{
      'local_authoring_parts::x:signatureSystems:0:source':{
        grammarRole:'MAIN',stateInputs:['incoming wave pattern analysis'],stateOutputs:['WorldState']},
      'local_authoring_parts::x:signatureSystems:1:source':{
        grammarRole:'A',stateInputs:['WorldState'],stateOutputs:['RiskState']},
      'local_authoring_parts::x:signatureSystems:2:source':{
        grammarRole:'B',stateInputs:['OUTPUT: vague prose → result'],stateOutputs:['RiskState']},
      'unrelated-work':{status:'VERIFIED'}
    },
    sliceRepairFeedback:{'local_authoring_parts::x:signatureSystems:0:source':[{'code':'OLD_FAILURE'}]},
    sliceRepairAttempts:{'local_authoring_parts::x:signatureSystems:0:source':166}
  };
  const writes=[],logs=[];
  const ctx={designCheckpoint:fake,checkpointPath:'checkpoint.json',
    writeJson:(p,record)=>writes.push(p),console:{log:line=>logs.push(line)}};
  const result=runInNewContext(design.slice(start,end)+'\ninvalidRoleStateTasks',ctx);
  assert.equal(result.length,2);
  assert.equal(Object.keys(fake.tasks).length,2);
  assert.ok(Object.hasOwn(fake.tasks,'local_authoring_parts::x:signatureSystems:1:source'));
  assert.ok(Object.hasOwn(fake.tasks,'unrelated-work'));
  assert.equal(fake.sliceRepairAttempts['local_authoring_parts::x:signatureSystems:0:source'],undefined);
  assert.deepEqual(writes,['checkpoint.json']);
  assert.ok(logs.some(row=>row.includes('DESIGN_INVALID_STALE_ROLE_STATE_KEYS_REAUTHOR=2')));
});

// 기존 모델 전송 검증은 모델이 제거되어 바이브 함수 검증으로 교체됨: V5 system connections use real reciprocal MAIN A B delve state paths, not five guessed edges

test('canonical native writer caches one deterministic design and never calls a model',async()=>{
  const start=design.indexOf('let cachedVibeNativeDesign=');
  const end=design.indexOf('async function generateDesignerDraft(',start);
  assert.ok(start>0&&end>start);
  const snippet=design.slice(start,end);
  let computes=0,saves=0;
  const checkpoint={};
  const authored={identity:'인과 게임 본문',creativeGrammar:{mainIdentity:'첫 세계 상태와 선택'},coreLoop:['A','B','A']};
  const write=runInNewContext(snippet+'\ncallDesignerModel',{
    computeVibeNativeDesign:()=>{computes++;return structuredClone(authored);},
    designerRoute:{id:'vibe-native:causal-design-v1'},designCheckpoint:checkpoint,
    persistDesignCheckpoint:()=>saves++,console:{log(){}},
    assertSchemaValue:(candidate,schema)=>{for(const key of schema.required||[])if(!(key in candidate)||candidate[key]===undefined)throw new Error('NATIVE_MISSING_FIELD:'+key);}
  });
  const schema={type:'object',required:['identity','coreLoop'],properties:{identity:{type:'string'},coreLoop:{type:'array'}}};
  const a=await write('unused system','unused user',schema);
  const b=await write('another system','another user',schema);
  assert.equal(a.identity,authored.identity);assert.deepEqual(Array.from(b.coreLoop),authored.coreLoop);
  assert.equal(computes,1);assert.equal(saves,2);
  assert.equal(checkpoint.effectiveDesignerProvider,'VIBE_NATIVE_FUNCTION');
  assert.equal(checkpoint.effectiveDesignerModel,'vibe-native:causal-design-v1');
  await assert.rejects(write('unused','unused',{type:'object',required:['missingField'],properties:{missingField:{type:'string'}}}),/NATIVE_MISSING_FIELD/);
});
test('native grammar authoring uses same repository systems and does not mint fake deployment proof',()=>{
  const start=design.indexOf('function computeVibeNativeDesign(){');
  const end=design.indexOf('let cachedVibeNativeDesign=',start);
  const native=design.slice(start,end);
  assert.match(native,/computeVibeSeedProposal\(/);
  assert.match(native,/buildConceptSystemBlueprint\(/);
  assert.match(native,/fs\.existsSync\(file\)/);
  assert.match(native,/A/);
  assert.match(native,/sourceMaterial/);
  assert.match(native,/delveDiscoveries/);
  assert.match(native,/targetPlatform:clean\(seed\.INITIAL_TARGET_PLATFORM\)==='UNITY'\?'UNITY':'ROBLOX'/);
  assert.match(native,/원본 언어는 Roblox Luau/);
  assert.match(native,/revised\.platformProfiles\.ROBLOX/);
  assert.match(native,/기존 F0~F9 및 Roblox 클라우드 API/);
  assert.doesNotMatch(native,/unityWebSpatialPresentation:\{/);
  assert.match(native,/delete revised\.platformProfiles\.UNITY\.unityWebSpatialPresentation/);
  assert.match(native,/유니티 웹 빌드 대상은 제외한다/);
  assert.match(native,/실제 플레이 측정 전/);
  assert.match(design,/reusableCodeModules:/);
  assert.match(design,/CANDIDATE_ONLY_VALIDATE_LICENSE_AND_EXISTING_FUNCTION_OWNER/);
  assert.doesNotMatch(design,/async function requestLocalDesignerRaw|async function callLocalDesignerModel|127\.0\.0\.1:11434/);
});
test('native engine fingerprint tracks both causal seed and reusable module grammar',()=>{
  assert.match(design,/engineFiles=\[[\s\S]*tools\/company-game-seed-bootstrap\.mjs/);
  assert.match(design,/engineFiles=\[[\s\S]*tools\/company-vibe2-game-flow-architect\.mjs/);
  assert.match(design,/fingerprint:checkpointFingerprint,engineDigest/);
  assert.match(design,/strictGateStillAuthoritative:true/);
  assert.match(design,/externalSeedRequired:false,designPass:false,runtimePass:false/);
});


test('native design repairs only failing fields and requires scored improvement without model calls',()=>{
  const start=design.indexOf('for(let repairAttempt=1;repairAttempt<=2&&!preGatePass(preGate);repairAttempt++){');
  const end=design.indexOf('const designSemanticText=',start);
  assert.ok(start>0&&end>start);
  const repair=design.slice(start,end);
  assert.match(repair,/repairFields\(preGate\)/);
  assert.match(repair,/const packet=repairPacket\(preGate\)/);
  assert.match(repair,/computeVibeNativeDesign\(\)/);
  assert.match(repair,/Object\.fromEntries\(fields\.map\(field=>\[field,candidate\[field\]\]\)\)/);
  assert.match(repair,/deterministicPreGate\(next\)/);
  assert.match(repair,/scored\.hardFailures/);
  assert.match(repair,/previousFailures\.has\(code\)/);
  assert.match(repair,/scored\.totalScore/);
  assert.match(repair,/finally\{nativeDesignVariation=0;\}/);
  assert.match(repair,/DESIGN_NATIVE_REPAIR_UNRESOLVED=/);
  assert.doesNotMatch(repair,/callDesignerModel\(/);
  // A free-topic design must not inherit the old owner-supplied game name or brief.
  // An older original-context design still requires the original identity fields.
  if(design.includes('const freeTopicMode=')){
    assert.match(design,/gameName:freeTopicMode\?'':clean\(seed\.gameName\|\|game\.name\)/);
    assert.match(design,/ownerBrief:freeTopicMode\?'':clean\(seed\.OWNER_LATEST_DESIGN_REQUEST\|\|seed\.OWNER_DESIGN_INTENT\)/);
    assert.match(design,/designTopicMode:freeTopicMode\?'VIBE_FREE_TOPIC':'ORIGINAL_CONTEXT'/);
  }else{
    assert.match(design,/gameName:clean\(seed\.gameName\|\|game\.name\)/);
    assert.match(design,/ownerBrief:clean\(seed\.OWNER_LATEST_DESIGN_REQUEST\|\|seed\.OWNER_DESIGN_INTENT\)/);
  }
  assert.doesNotMatch(design,/KARMA_RETURN','TRICKSTER_REVERSAL','TESTIMONY_CONSENSUS_REALITY','EXILE_RETURN'/);
});


// 회귀검증: 기본 설계 원본의 형식만 채워진 규칙을 실제 상태 그래프 없이 재사용하지 않는다.
test('native design authoring reuses only validated original grammar and causal role graph',()=>{
  const start=design.indexOf('function computeVibeNativeDesign(){');
  const end=design.indexOf('  const rulePlan=originalRoles',start);
  assert.ok(start>=0&&end>start);
  const originalChoice=design.slice(start,end);
  assert.match(originalChoice,/validateDesignAuthoringContent\(\{design:\{creativeGrammar:original\.creativeGrammar\}/);
  assert.match(originalChoice,/validateDesignAuthoringContent\(\{design:\{signatureSystems:signature\}/);
  const source=originalChoice+'\nreturn {originalRoles,preserved};\n}\ncomputeVibeNativeDesign';
  const evaluate=(signatureSystems,creativeGrammar=null)=>runInNewContext(source,{
    seed:{
      gameName:'원본 검증 게임',GAME_CATEGORY:'CASUAL',INITIAL_TARGET_PLATFORM:'ROBLOX',
      originalDesignContext:{content:{signatureSystems,creativeGrammar}}
    },
    game:{name:'원본 검증 게임'},gameId:'native-grammar-test',
    seedState:{seedMaterials:[]},seedGameplaySketch:null,pendingSeedGrammarNotAuthored:true,
    ownerPreservationDesign:false,
    allGamesMultiplayerRequired:false,originalMultiplayerMode:'COOP',nativeDesignVariation:0,
    clean:value=>String(value??'').trim(),
    validateDesignAuthoringContent,
    computeVibeSeedProposal:()=>({gameplaySketch:{novelGameGrammar:{
      gameplaySystemFusion:{majorAxes:[{key:'A'},{key:'B'}],themeFusion:{},main:{name:'메인'}},
      delveLayer:{elements:[]}
    }}})
  })();
  const valid=['MAIN','A','B','DELVE'].map(role=>({
    id:'RULE_'+role,grammarRole:role,
    name:role+' 고유 동작',purpose:role+' 선택의 목표와 세계 결과를 구체적으로 연결한다.',
    playerChoice:role+' 상황에서 서로 다른 다음 행동을 선택한다.',
    stateInputs:['SharedRunState'],stateOutputs:['SharedRunState']
  }));
  assert.equal(evaluate(valid).originalRoles,true,'연결된 검증 원본은 보존');
  assert.equal(evaluate(valid,{a:{material:'옛 소재'},b:{material:'다른 소재'}}).preserved,false,
    '소재명만 있고 인과 문법이 없으면 보존 대상으로 보지 않는다');
  const disconnected=valid.map(row=>row.grammarRole==='A'
    ?{...row,stateInputs:['IsolatedAState'],stateOutputs:['IsolatedBState']}
    :row);
  assert.equal(evaluate(disconnected).originalRoles,false,
    '상태 입출력 배열의 존재만으로 끊어진 원본을 재사용할 수 없다');
});

// 회귀검증: 오래된 PASS가 현재 기본 설계 문법 결함을 감추지 않으며 동일 게임은 한 번만 검사한다.
test('design runtime scheduler requeues structurally stale strict PASS and memoizes game lookup',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const stage=workflow.slice(workflow.indexOf('- name: Resolve central-policy active incomplete GAME_SEED targets'));
  assert.match(stage,/import \{evaluateMinimumDesignContract\} from '\.\/tools\/company-minimum-design-contract\.mjs';/);
  const start=stage.indexOf('const latestStrictPassCache=new Map();');
  const end=stage.indexOf('const strictPassFor=seed=>',start);
  assert.ok(start>=0&&end>start);
  const scheduler=stage.slice(start,end)+'\nlatestStrictPassFor';
  assert.match(scheduler,/evaluateMinimumDesignContract\(revised,\{seed,requireGrammar:true\}\)\.pass/);
  const files=new Map([
    ['design/demo/2026-10-10/cycle-status.json',JSON.stringify({baselineGate:{state:'DESIGN_BASELINE_READY',ready:true}})],
    ['design/demo/2026-10-10/strict-design-review.json',JSON.stringify({
      verdict:'PASS',totalScore:91,hardFailures:[],reviewedAt:'2026-10-10T10:00:00Z'
    })],
    ['design/demo/2026-10-10/design-revised.json',JSON.stringify({
      gameId:'demo',ownerDesignEventId:'owner-1',content:{}
    })]
  ]);
  let reads=0;
  const check=allowed=>runInNewContext(scheduler,{
    designDatesFor:gameId=>gameId==='demo'?['2026-10-10']:[],
    readDesignJson:file=>{reads++;const source=files.get(file);return source?JSON.parse(source):null;},
    path,resetGameIds:new Set(),resetTimestamp:0,
    evaluateMinimumDesignContract:()=>({pass:allowed})
  });
  const invalid=check(false);
  assert.equal(invalid({gameId:'demo'}),null,'과거 PASS도 현재 설계 문법 결함이면 재작성 대상');
  const firstReads=reads;
  assert.equal(invalid({gameId:'demo'}),null);
  assert.equal(reads,firstReads,'동일 실행의 중복 실패 검사 제거');
  const valid=check(true);
  assert.equal(valid({gameId:'demo'}).ownerDesignEventId,'owner-1');
  const passingReads=reads;
  assert.equal(valid({gameId:'demo'}).date,'2026-10-10');
  assert.equal(reads,passingReads,'동일 실행의 중복 성공 검사 제거');
});

// 설계 장면: 기존 상태 전달과 원본 시간은 유지하며 실제 실행 증거로 승격하지 않는다.
test('detailed opening carries input cancellation and next choice through the original phase states',()=>{
  const start=design.indexOf("  const phases=playableRequirements.phases||",design.indexOf('function computeVibeNativeDesign(){'));
  const end=design.indexOf('  const assetFamilies=',start);
  const rules={
    A:{id:'A',name:'길 선택',stateInputs:['route'],stateOutputs:['risk']},
    B:{id:'B',name:'위험 대응',stateInputs:['risk'],stateOutputs:['route']},
    DELVE:{id:'D',name:'숨은 길',stateInputs:['route'],stateOutputs:['risk']}
  };
  const phases=runInNewContext(design.slice(start,end)+'\nplaythrough',{
    playableRequirements:{phases:['OPENING','MIDDLE','END'],lockedNumbers:{RoundSeconds:300}},
    stateNames:['route','risk'],roles:rules,
    abilities:[{id:'choose',ruleId:'A',trigger:'기존 접근 조건',avoidance:'취소하고 원래 길로 복귀',cost:3}],
    handoffs:[{from:rules.A,key:'risk'},{from:rules.B,key:'route'},{from:rules.DELVE,key:'risk'}],
    regions:[{name:'기존 입구',landmark:'기존 탑'}],
    a:{playerChoice:'길을 선택한다',materialRule:'선택이 위험을 바꾼다'},
    b:{playerChoice:'위험에 대응한다',materialRule:'대응이 다음 길을 바꾼다'},
    delve:[{discoveryCondition:'단서를 비교한다',gameplayEffect:'다른 접근을 발견한다'}]
  });
  assert.equal(phases.length,3);
  assert.match(phases[0].entryState,/기존 입구.*기존 탑/);
  assert.match(phases[0].actionAndResponse,/입력:.*판정:.*성공:.*실패·취소:/);
  assert.match(phases[0].actionAndResponse,/기존 상태를 보존/);
  assert.equal(phases[1].entryState,phases[0].exitState);
  assert.deepEqual(JSON.parse(JSON.stringify(phases[1].before)),JSON.parse(JSON.stringify(phases[0].after)));
  assert.equal(phases.at(-1).endSeconds,300);
  assert.ok(phases.every(row=>row.actions[0].hit===false&&row.timeReason.includes('미검증')));
});

test('A and B keep every shared state key in both directions',()=>{
  const start=design.indexOf('  const handoffs=[];',design.indexOf('function computeVibeNativeDesign(){'));
  const end=design.indexOf('  const baseLoop=',start);
  const roles={MAIN:{id:'MAIN',name:'목표',stateInputs:['intent'],stateOutputs:['route'],playerChoice:'경로 확인'},
    A:{id:'A',name:'탐색',stateInputs:['route'],stateOutputs:['risk','resource'],playerChoice:'위험과 재료 선택'},
    B:{id:'B',name:'제작',stateInputs:['risk','resource'],stateOutputs:['route'],playerChoice:'다음 경로를 열 도구 선택'},
    DELVE:{id:'DELVE',name:'발견',stateInputs:['route'],stateOutputs:['intent'],playerChoice:'다시 탐색'}};
  const edges=runInNewContext(design.slice(start,end)+'\ninterconnections',{
    roles,rules:Object.values(roles),shorten:(value,max)=>String(value).slice(0,max)
  });
  assert.deepEqual(Array.from(edges.find(row=>row.fromId==='A'&&row.toId==='B').stateKeys),['risk','resource']);
  assert.deepEqual(Array.from(edges.find(row=>row.fromId==='B'&&row.toId==='A').stateKeys),['route']);
  assert.match(edges.find(row=>row.fromId==='A'&&row.toId==='B').stateChange,/취소·조건 미충족이면 출력과 후속 선택을 보존/);
});

test('design resolver reads only indexed strict evidence, never the entire runtime design tree',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const overlay=workflow.slice(workflow.indexOf('- name: Load latest company runtime state'),workflow.indexOf('- name: Synchronize active owner design reset seeds'));
  assert.match(overlay,/COMPANY_RUNTIME_DESIGN_EVIDENCE=LAZY_READ_ONLY/);
  assert.doesNotMatch(overlay,/git checkout "origin\/\$COMPANY_RUNTIME_BRANCH" -- "\$runtime_path"/);
  assert.doesNotMatch(overlay,/game-seed-state\.json design; do/);
  const section=workflow.slice(workflow.indexOf('- name: Resolve central-policy active incomplete GAME_SEED targets'));
  const source=section.slice(section.indexOf('import fs'),section.indexOf('\n          NODE')).replace(/^\s*import .*;\s*$/gm,'');
  const now=new Date().toISOString();
  const root='design/ready/2026-10-12/';
  const exactEvidence={
    [root+'cycle-status.json']:{baselineGate:{state:'DESIGN_BASELINE_READY',ready:true}},
    [root+'strict-design-review.json']:{reviewedAt:now,verdict:'PASS',totalScore:92,hardFailures:[]},
    [root+'design-revised.json']:{content:{identity:'ready',creativeGrammar:{}}},
    [root+'design-checkpoint.json']:{status:'COMPLETE'},
  };
  const tree=[...Object.keys(exactEvidence),root+'core-artbook.json','design/pending/2026-10-12/GAME_DESIGN.md'].join('\n');
  const reads=[],output=[];
  const files={
    'company-learning/platform-release-roadmap.json':{developmentSpeedExecution:{globalSelectedPlatformDevelopmentWipMax:null,externalMatrixBatchMax:256,internalArtificialConcurrencyCapsForbidden:true}},
    'company-directive.json':{},
    'game-seed-state.json':{seeds:[
      {gameId:'ready',seedId:'seed-ready',status:'ACTIVE',createdAt:'2026-10-12'},
      {gameId:'pending',seedId:'seed-pending',status:'ACTIVE',createdAt:'2026-10-12'},
    ]},
    'owner-design-reset-queue.json':{requests:[]},
  };
  runInNewContext(source,{
    fs:{readFileSync:file=>{if(file.startsWith('tools/'))return 'unchanged engine';if(file in files)return JSON.stringify(files[file]);throw new Error('unexpected local read '+file);}},
    path,createHash,evaluateMinimumDesignContract:()=>({pass:true}),
    execFileSync:(program,args)=>{
      assert.equal(program,'git');
      if(args[0]==='ls-tree')return tree;
      assert.equal(args[0],'show');
      const name=args[1].split(':').slice(1).join(':');
      reads.push(name);
      if(!Object.hasOwn(exactEvidence,name))throw new Error('unexpected design blob '+name);
      return JSON.stringify(exactEvidence[name]);
    },
    process:{env:{COMPANY_RUNTIME_BRANCH:'company-runtime'}},
    console:{log:line=>output.push(line),error:()=>{}},
  });
  const targets=JSON.parse(output.find(line=>line.startsWith('targets=')).slice('targets='.length));
  assert.deepEqual(targets.map(t=>t.game_id),['pending']);
  assert.deepEqual(new Set(reads),new Set([root+'cycle-status.json',root+'strict-design-review.json',root+'design-revised.json']));
  assert.equal(reads.length,3,'each needed blob is read once, checkpoint and artbook are not fetched');
});

test('design persistence uses index-only runtime worktrees without deleting unrelated files',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const checkpoint=workflow.slice(workflow.indexOf('persist_design_checkpoint() {'),workflow.indexOf('      - name: Resolve deterministic-or-model design candidate'));
  assert.match(checkpoint,/git worktree add --detach --no-checkout "\$worktree"/);
  assert.match(checkpoint,/git -C "\$worktree" read-tree HEAD/);
  assert.match(checkpoint,/if \[ -f \/tmp\/design-progress\.json \]; then git -C "\$worktree" add -- "\$progress_path"; fi/);
  const final=workflow.slice(workflow.indexOf('      - name: Persist validated design evidence to company runtime branch'),workflow.indexOf('      - name: Dispatch per-game promotion reconciliation'));
  assert.match(final,/git worktree add --detach --no-checkout "\$runtime_worktree"/);
  assert.match(final,/git -C "\$runtime_worktree" read-tree HEAD/);
  assert.match(final,/git -C "\$runtime_worktree" show HEAD:game-seed-state\.json/);
  const minimum=workflow.slice(workflow.indexOf('      - name: Persist minimum dual-platform design before strict review'),workflow.indexOf('      - name: Apply strict 30-minute design review'));
  assert.match(minimum,/git worktree add --detach --no-checkout "\$worktree"/);
  assert.match(minimum,/git -C "\$worktree" read-tree HEAD/);
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'design-sparse-index-'));
  const git=(cwd,...args)=>spawnSync('git',args,{cwd,encoding:'utf8'});
  try{
    assert.equal(git(dir,'init','-q').status,0);
    assert.equal(git(dir,'config','user.name','qa').status,0);
    assert.equal(git(dir,'config','user.email','qa@example.com').status,0);
    fs.mkdirSync(path.join(dir,'design','one'),{recursive:true});
    fs.writeFileSync(path.join(dir,'design','one','status.json'),'original');
    fs.writeFileSync(path.join(dir,'game-seed-state.json'),'saved');
    fs.writeFileSync(path.join(dir,'unrelated-file.json'),'keep');
    assert.equal(git(dir,'add','.').status,0);
    assert.equal(git(dir,'commit','-qm','base').status,0);
    const worktree=path.join(dir,'checkout');
    assert.equal(git(dir,'worktree','add','--detach','--no-checkout',worktree,'HEAD').status,0);
    assert.equal(git(worktree,'read-tree','HEAD').status,0);
    fs.mkdirSync(path.join(worktree,'design','one'),{recursive:true});
    fs.writeFileSync(path.join(worktree,'design','one','status.json'),'changed');
    assert.equal(git(worktree,'add','--','design/one/status.json').status,0);
    assert.equal(git(worktree,'commit','-qm','only game design').status,0);
    const other=git(worktree,'show','HEAD:unrelated-file.json');
    assert.equal(other.status,0,other.stderr);
    assert.equal(other.stdout,'keep');
    assert.equal(git(worktree,'show','HEAD:game-seed-state.json').stdout,'saved');
  }finally{fs.rmSync(dir,{recursive:true,force:true});}
});

test('strict-score fan-in uses sparse review checkout without suppressing other game evidence',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const block=workflow.slice(workflow.indexOf('      - name: Bind latest post-reset strict design scores once'),workflow.indexOf('      - name: Continue seed supply and immediately repeat failed design gates'));
  assert.match(block,/git fetch --no-tags --depth=1 --filter=blob:none/);
  assert.match(block,/git sparse-checkout init --no-cone/);
  assert.match(block,/git sparse-checkout set --no-cone '\/game-seed-state\.json' '\/game-catalog\.json' '\/design\/\*\/\*\/strict-design-review\.json'/);
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'design-score-sparse-'));
  const git=(...args)=>spawnSync('git',args,{cwd:dir,encoding:'utf8'});
  try{
    assert.equal(git('init','-qb','main').status,0);
    assert.equal(git('config','user.name','qa').status,0);
    assert.equal(git('config','user.email','qa@example.com').status,0);
    fs.writeFileSync(path.join(dir,'readme.md'),'source');
    assert.equal(git('add','.').status,0);
    assert.equal(git('commit','-qm','main').status,0);
    assert.equal(git('checkout','-qb','runtime').status,0);
    fs.mkdirSync(path.join(dir,'design','first','2026-10-12'),{recursive:true});
    fs.writeFileSync(path.join(dir,'game-seed-state.json'),'{}');
    fs.writeFileSync(path.join(dir,'game-catalog.json'),'{}');
    fs.writeFileSync(path.join(dir,'design','first','2026-10-12','strict-design-review.json'),'{}');
    fs.writeFileSync(path.join(dir,'design','first','2026-10-12','design-checkpoint.json'),'large-content');
    assert.equal(git('add','.').status,0);
    assert.equal(git('commit','-qm','runtime').status,0);
    assert.equal(git('checkout','-q','main').status,0);
    assert.equal(git('sparse-checkout','init','--no-cone').status,0);
    assert.equal(git('sparse-checkout','set','--no-cone','/game-seed-state.json','/game-catalog.json','/design/*/*/strict-design-review.json').status,0);
    assert.equal(git('checkout','-q','-B','score','runtime').status,0);
    assert.equal(fs.existsSync(path.join(dir,'game-seed-state.json')),true);
    assert.equal(fs.existsSync(path.join(dir,'design','first','2026-10-12','strict-design-review.json')),true);
    assert.equal(fs.existsSync(path.join(dir,'design','first','2026-10-12','design-checkpoint.json')),false);
    assert.equal(git('show','HEAD:design/first/2026-10-12/design-checkpoint.json').stdout,'large-content');
  }finally{fs.rmSync(dir,{recursive:true,force:true});}
});

test('forty-five independently authored games do not fail runtime persistence after four shared-ref races',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  const blocks=[
    workflow.slice(workflow.indexOf('persist_design_checkpoint() {'),workflow.indexOf('          pipeline_pid=0')),
    workflow.slice(workflow.indexOf('      - name: Persist minimum dual-platform design before strict review'),workflow.indexOf('      - name: Apply strict 30-minute design review')),
    workflow.slice(workflow.indexOf('      - name: Persist validated design evidence to company runtime branch'),workflow.indexOf('      - name: Dispatch per-game promotion reconciliation')),
    workflow.slice(workflow.indexOf('      - name: Bind latest post-reset strict design scores once'),workflow.indexOf('      - name: Continue seed supply and immediately repeat failed design gates')),
  ];
  for(const block of blocks){
    assert.match(block,/for attempt in \$\(seq 1 24\); do/);
    assert.match(block,/sleep "\$\(\(1 \+ RANDOM % 5\)\)"/);
    assert.doesNotMatch(block,/push --force|push -f|update-ref -f/);
  }
  assert.match(workflow,/max-parallel:\s*\$\{\{ fromJSON\(needs\.resolve-seed-targets\.outputs\.parallel_max\) \}\}/);
  assert.match(workflow,/group: company-seed-design-game-\$\{\{ matrix\.target\.game_id \}\}/);
  assert.match(workflow,/fail-fast: false/);
});


test('design library handoff keeps newly authored asset replacement target gated by runtime QA',()=>{
 const source=fs.readFileSync('tools/company-design-cycle.mjs','utf8');
 assert.match(source,/replacesCandidateAssetId,automaticReplacementAuthorized,independentNativeRuntimeQaRequired/);
 assert.match(source,/replacesCandidateAssetId\?\{replacesCandidateAssetId,automaticReplacementAuthorized:false,independentNativeRuntimeQaRequired:true\}/);
});

// 상세 설계 후보는 기존 제작 경로에 전달하지만 실제 게임 적용·네이티브 QA를 대신하지 않는다.
test('detailed design asset handoff reaches canonical production plan without granting application',()=>{
  const designSource=fs.readFileSync('tools/company-design-cycle.mjs','utf8');
  const directiveSource=fs.readFileSync('tools/company-build-up-directive.mjs','utf8');
  const productionSource=fs.readFileSync('tools/vibe2-asset-production-plan.mjs','utf8');
  const workerSource=fs.readFileSync('tools/vibe2-source-worker.mjs','utf8');
  assert.ok(designSource.includes('const detailedAssetLibraryHandoff={'));
  assert.ok(designSource.includes('registrySha256:designAssetLibraryContext.sha256'));
  assert.ok(designSource.includes('  detailedAssetLibraryHandoff,'));
  assert.ok(directiveSource.includes('detailedAssetLibraryHandoff:asObject(record?.detailedAssetLibraryHandoff'));
  assert.ok(directiveSource.includes('detailedAssetLibraryHandoff:design.detailedAssetLibraryHandoff'));
  assert.ok(productionSource.includes('detailedAssetHandoff=verifiedDesign?.detailedAssetLibraryHandoff'));
  assert.ok(productionSource.includes('    detailedAssetCandidateReview,'));
  assert.ok(workerSource.includes('detailedReview=order?.assetProduction?.detailedAssetCandidateReview'));
  assert.ok(workerSource.includes('Source metadata alone never counts as APPLIED'));
  assert.ok(productionSource.includes('automaticReplacementAuthorized:false'));
  assert.ok(productionSource.includes('sourceBindingVerified:false,runtimeVerified:false'));
});
