// Port error-only diagnostics never satisfy normal Studio visual evidence.
const FIXTURE=/^[a-z0-9_]{1,70}$/;
const PORT=/^[a-z0-9_]{1,45}$/;
const kinds=new Set(['launch','inventory','motion','outfit','town']);
const MAX_FAILURE_IMAGES=24;
const townAssertions=/\b(?:TOWN_NPC_ROUTE_PREFLIGHT_MISSING|TOWN_ECONOMY_LOT_OVERLAP|TOWN_NPC_FACE_REVERSED|TOWN_NPC_BELOW_GROUND|TOWN_NPC_FACE_AUDIT_NO_VISIBLE_RESIDENTS|TOWN_CENTRAL_PLAZA_RESERVATION_MISSING|TOWN_CENTRAL_PLAZA_STRUCTURE|TOWN_CENTRAL_PLAZA_PART|TOWN_CENTRAL_PLAZA_AUDIT_EMPTY)\b/;
const transport=/Target is not reachable|MCP timeout:|MCP process exited|NO_STUDIO|STUDIO_RPC_|transport disconnected/i;
const requiredCall={
  launch:'require(RS.Shared.PortScene).build(',
  inventory:'return D.portInventory(id,',
  motion:'return D.portMotion(id)',
  outfit:'return D.portOutfits(id,',
  town:'TOWN_LIVE_SPACING_PASS'
};

export function planPortErrorOnly(steps, enabled=false){
  const m=steps?.[0]?.portDiagnostic;
  if(!enabled){
    if(m||steps?.some(st=>st?.portProbe))throw Error('PORT_ERROR_ONLY_OPT_IN_REQUIRED');
    return null;
  }
  if(!Array.isArray(steps)||!m||m.version!==1||steps[0].type!=='wait'||
     !Number.isInteger(m.batch)||!((m.batch>=1&&m.batch<=19)||(m.batch>=147&&m.batch<=327))||
     !Array.isArray(m.allFixtures)||m.allFixtures.length<1||m.allFixtures.length>14||
     m.allFixtures.some(id=>typeof id!=='string'||!FIXTURE.test(id))||
     new Set(m.allFixtures).size!==m.allFixtures.length||
     typeof m.fixture!=='string'||(m.fixture!==''&&!m.allFixtures.includes(m.fixture))||
     !steps[1]?.code?.includes('PORT_DIAG_APP_STARTUP_INCOMPLETE')||
     !steps[2]?.code?.includes('PORT_SURVEY_RUNTIME_CATALOG=181')||
     !steps.at(-1)?.code?.includes('PORT_SURVEY_PRIORITY_RESTORED')||
     steps.some(st=>!['wait','luau'].includes(st.type)))throw Error('PORT_ERROR_ONLY_INVALID_PLAN');
  const variant=m.batch>=147;
  if(m.allFixtures.length!==(variant?14:m.batch===19?1:10))throw Error('PORT_ERROR_ONLY_FIXTURE_CATALOG_SIZE');
  const requested=m.fixture?[m.fixture]:[...m.allFixtures];
  const byStep=new Map();
  const sequence=[];
  for(const [index,st] of steps.entries()){
    if(!st.portProbe)continue;
    const x=st.portProbe;
    if(st.type!=='luau'||st.ctx!=='Client'||!requested.includes(x.fixture)||
       typeof x.port!=='string'||!PORT.test(x.port)||!(x.fixture===x.port||x.fixture.startsWith(x.port+'_'))||
       !kinds.has(x.kind)||!st.code?.includes(requiredCall[x.kind])||
       (x.kind==='outfit'&&(!Number.isInteger(x.page)||x.page<1||x.page>10))||
       (x.kind!=='outfit'&&x.page!==undefined))throw Error('PORT_ERROR_ONLY_INVALID_PROBE');
    if(x.kind==='launch'){
      if(sequence.includes(x.fixture))throw Error('PORT_ERROR_ONLY_DUPLICATE_FIXTURE');
      sequence.push(x.fixture);
    }else if(sequence.at(-1)!==x.fixture){
      throw Error('PORT_ERROR_ONLY_PROBE_WITHOUT_LAUNCH');
    }
    const duplicate=[...byStep.values()].some(v=>v.fixture===x.fixture&&v.kind===x.kind&&v.page===x.page);
    if(duplicate)throw Error('PORT_ERROR_ONLY_DUPLICATE_PROBE');
    byStep.set(index,{fixture:x.fixture,port:x.port,kind:x.kind,...(x.page===undefined?{}:{page:x.page})});
  }
  if(sequence.length!==requested.length||sequence.some((x,i)=>x!==requested[i]))throw Error('PORT_ERROR_ONLY_FIXTURE_COVERAGE');
  for(const fixture of requested){
    const probes=[...byStep.values()].filter(p=>p.fixture===fixture);
    const [entry]=probes;
    const tier=variant?/^(tier_[1-6])$/.exec(fixture.slice(entry.port.length+1))?.[1]:null;
    const expected=['launch'];
    if(!variant||tier)expected.push('inventory');
    if(!variant||tier==='tier_5')expected.push('motion');
    if(!variant||tier)for(let page=1;page<=10;page++)expected.push('outfit:'+page);
    if(!variant)expected.push('town');
    const actual=probes.map(probe=>probe.kind+(probe.page?':'+probe.page:''));
    if((!variant&&fixture!==entry.port)||
       (variant&&!/^(?:tier_[1-6]|season_[1-4]|weather_(?:rain|storm)|era_(?:1517|1800))$/.test(fixture.slice(entry.port.length+1)))||
       expected.length!==actual.length||expected.some((key,index)=>key!==actual[index]))throw Error('PORT_ERROR_ONLY_PROBE_COVERAGE');
  }
  return {version:1,batch:m.batch,fixture:m.fixture,requested,allFixtures:[...m.allFixtures],byStep};
}

function result(state,signature,detail=''){
  return {state,signature,...(detail?{detail:String(detail).slice(0,5200)}:{})};
}

export function readPortProbe(probe, output){
  if(typeof output!=='string')throw Error('PORT_DIAG_OUTPUT_MALFORMED');
  const rows=output.split(/\r?\n/);
  const find=prefix=>rows.find(line=>line.startsWith(prefix));
  if(probe.kind==='launch'){
    if(!find('PORT_SURVEY_SCENE='+probe.port+' '))throw Error('PORT_DIAG_LAUNCH_NOT_PROVEN');
    return result('OBSERVED','PORT_DIAG_SCENE_IDENTITY');
  }
  if(probe.kind==='inventory'){
    const line=find('PORT_INVENTORY '+probe.fixture+' ');
    const status=line?.split(' ')[2];
    if(status==='OBSERVED')return result('OBSERVED','PORT_INVENTORY_OBSERVED');
    if(status==='NEEDS_REVIEW'){
      const row=rows[rows.indexOf(line)+1]||'';
      return result('ISSUE','PORT_INVENTORY_NEEDS_REVIEW',line+'\n'+row);
    }
    if(status==='PORT_TEMPLATES_PENDING')return result('INCOMPLETE','PORT_TEMPLATES_PENDING',line);
  }else if(probe.kind==='motion'){
    const line=find('PORT_MOTION '+probe.port+' ');
    const status=line?.split(' ')[2];
    if(status==='OBSERVED')return result('OBSERVED','PORT_MOTION_OBSERVED');
    if(status==='NEEDS_REVIEW')return result('ISSUE','PORT_MOTION_NEEDS_REVIEW',line+'\n'+(rows[rows.indexOf(line)+1]||''));
    if(status==='NOT_EXERCISED')return result('INCOMPLETE','PORT_MOTION_NOT_EXERCISED',line);
  }else if(probe.kind==='outfit'){
    const line=find('PORT_OUTFITS '+probe.fixture+' ');
    const header=line?.match(/^\S+ \S+ (COMPLETE|INCOMPLETE|EMPTY) page=(\d+)\/(\d+) groups=(\d+) scheduledRows=(\d+) rows=(\d+)( END)?(?: text)?$/);
    if(header&&Number(header[2])===probe.page){
      const [,status,page,total,groups,scheduled,count,end]=header;
      if(status==='EMPTY'||status==='INCOMPLETE')return result('INCOMPLETE','PORT_OUTFITS_'+status,line);
      if(groups!==scheduled||Number(total)<1)throw Error('PORT_DIAG_OUTFITS_INCONSISTENT');
      if(end&&Number(page)>Number(total)&&Number(count)===0)return result('OBSERVED','PORT_OUTFITS_END');
      if(Number(page)<=Number(total)&&Number(count)>0&&!end){
        const payload=rows[rows.indexOf(line)+2];
        let cells;
        try{cells=JSON.parse(payload);}catch{throw Error('PORT_DIAG_OUTFITS_PAYLOAD_INVALID');}
        if(!Array.isArray(cells)||cells.length!==Number(count))throw Error('PORT_DIAG_OUTFITS_ROW_COUNT_INVALID');
        const defects=[];
        for(const cell of cells){
          if(!Array.isArray(cell)||typeof cell[0]!=='string'||typeof cell[2]!=='string')throw Error('PORT_DIAG_OUTFITS_PAYLOAD_INVALID');
          const slots=cell[2].split(' ');
          if(slots.length!==6||slots.some(x=>!/^\d+\/\d+\/\d+\/\d+\/\d+$/.test(x)))throw Error('PORT_DIAG_OUTFITS_SLOT_COUNT_INVALID');
          if(slots.some(x=>Number(x.split('/')[2])>0))defects.push(cell);
        }
        if(defects.length)return result('ISSUE','PORT_OUTFITS_EXPECTED_MISSING',JSON.stringify(defects));
        return result('OBSERVED','PORT_OUTFITS_PAGE_OBSERVED');
      }
    }
  }else if(probe.kind==='town'){
    const line=find('TOWN_LIVE_SPACING_PASS ');
    const metrics=line?.match(/GRAPHIC_AUDIT floating=(\d+) \[[^\]]*\] houseOverlap=(\d+)/);
    if(metrics){
      if(Number(metrics[1])>0||Number(metrics[2])>0)return result('ISSUE','PORT_TOWN_GEOMETRY_NEEDS_REVIEW',line);
      return result('OBSERVED','PORT_TOWN_SPACING_OBSERVED');
    }
  }
  throw Error('PORT_DIAG_OUTPUT_MALFORMED:'+probe.kind+':'+probe.fixture);
}

export function reviewedPortLocalFailure(probe, code, message){
  if(!probe||typeof message!=='string'||transport.test(message)||!message.includes('AssistantCommand:'))return '';
  // Only the existing read-only town assertions may fail locally. Synthetic markers,
  // unexpectedly missing scenes, transport loss and setup errors must stop the run.
  const marker=probe.kind==='town'?townAssertions.exec(message)?.[0]||'':'';
  if(marker&&String(code).includes(marker))return marker;
  if(probe.kind==='outfit'&&String(code).includes('return D.portOutfits(id,'))
    return /\bPORT_OUTFIT_(?:ROW_OVER_BUDGET|SCOPE_CHANGED)\b/.exec(message)?.[0]||'';
  return '';
}
export function claimPortFailureImage(images, probe){
  const key=probe.fixture+':'+probe.kind;
  if(images.size>=MAX_FAILURE_IMAGES||images.has(key))return false;
  images.add(key);
  return true;
}
export function summarizePortDiagnostic(plan, observations, aborted, consoleCapture){
  const rows=[...plan.byStep].map(([step,probe])=>({step,...probe,...(observations.get(step)||{state:'NOT_RUN'})}));
  const counts={observed:0,issues:0,incomplete:0,failed:0,notRun:0};
  const map={OBSERVED:'observed',ISSUE:'issues',INCOMPLETE:'incomplete',FAILED:'failed',NOT_RUN:'notRun'};
  for(const row of rows)counts[map[row.state]]++;
  return {mode:'PORT_ERROR_ONLY_NOT_VISUAL_EVIDENCE',batch:plan.batch,fixture:plan.fixture,
    selectedFixtures:plan.requested,omittedFixtures:plan.allFixtures.filter(x=>!plan.requested.includes(x)),
    attempted:rows.length-counts.notRun,planned:rows.length,counts,
    status:aborted?'ABORTED':counts.failed||counts.issues||Number(consoleCapture?.errorCount)>0?'ISSUES':
      counts.incomplete||counts.notRun||!consoleCapture?.captured?'INCOMPLETE':'DIAGNOSTIC_CLEAR',
    rows};
}
