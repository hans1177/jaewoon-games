import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import {
  claimPortFailureImage,planPortErrorOnly,readPortProbe,reviewedPortLocalFailure,summarizePortDiagnostic
} from '../tools/company-studio-port-error-only.mjs';

const source=new URL('../roblox-games/mare-essentia/tools/devloop/generate_studio_survey.cjs',import.meta.url);
const fixtures=new URL('../roblox-games/mare-essentia/tools/devloop/studio-scripts/',import.meta.url);
const generator=fs.readFileSync(source,'utf8');
const inputs=Object.fromEntries(['mare-town.json','mare-qa-click.json'].map(name=>[name,fs.readFileSync(new URL(name,fixtures),'utf8')]));
function generate(batch,...options){
  let out;
  const mock={
    readFileSync(file){const name=path.basename(file);assert.ok(inputs[name],name);return inputs[name];},
    writeFileSync(file,value){assert.equal(file,'/fixture/plan.json');out=JSON.parse(value);}
  };
  vm.runInNewContext(generator,{
    require(name){if(name==='node:fs')return mock;if(name==='node:path')return path;throw Error(name);},
    process:{argv:['node','generate_studio_survey.cjs','/fixture/tools/devloop/studio-scripts','/fixture/plan.json',String(batch),...options]},
    console:{log(){}}
  });
  return out;
}
test('normal harbor survey preserves photo and assertion counts; diagnostics boot the ports without menu clicks',()=>{
  const normal=generate(1);
  assert.equal(normal.length,485);
  assert.equal(normal.filter(x=>x.type==='capture').length,100);
  assert.equal(normal.filter(x=>x.code?.includes('PORT_SURVEY_ECONOMY_LOCK_STATE')).length,10);
  assert.equal(planPortErrorOnly(normal),null);
  const error=generate(1,'--errors-only');
  const plan=planPortErrorOnly(error,true);
  assert.equal(plan.byStep.size,140);
  assert.deepEqual(plan.requested,['london','amsterdam','rouen','copenhagen','gothenburg','antwerp','hamburg','bergen','edinburgh','dublin']);
  assert.ok(error.every(x=>['wait','luau'].includes(x.type)));
  assert.equal(error.filter(x=>x.code?.includes('D.portInventory')).length,10);
  assert.equal(error.filter(x=>x.code?.includes('D.portMotion')).length,10);
  assert.equal(error.filter(x=>x.code?.includes('D.portOutfits')).length,100);
  assert.equal(error.filter(x=>x.code?.includes('TOWN_LIVE_SPACING_PASS')).length,10);
  assert.match(error[1].code,/PORT_DIAG_APP_STARTUP_INCOMPLETE/);
  assert.throws(()=>planPortErrorOnly(error),/OPT_IN_REQUIRED/);
  assert.throws(()=>planPortErrorOnly(normal,true),/INVALID_PLAN/);
  assert.throws(()=>generate(20,'--errors-only'),/SCOPE_INVALID/);
  assert.throws(()=>generate(1,'--fixture=london'),/OPTION_INVALID/);
  assert.throws(()=>generate(1,'--errors-only','--fixture=goa'),/FIXTURE_INVALID/);
  const fewer=error.filter(x=>!(x.portProbe?.kind==='outfit'&&x.portProbe.fixture==='london'&&x.portProbe.page===7));
  assert.throws(()=>planPortErrorOnly(fewer,true),/PROBE_COVERAGE/);
});
test('exact resume selection is a new fixture boot; omitted fixtures are never marked observed',()=>{
  const error=generate(147,'--errors-only','--fixture=london_tier_5');
  const plan=planPortErrorOnly(error,true);
  const report=summarizePortDiagnostic(plan,new Map(),true,{captured:false});
  assert.deepEqual(report.selectedFixtures,['london_tier_5']);
  assert.equal(report.omittedFixtures.length,13);
  assert.equal(report.mode,'PORT_ERROR_ONLY_NOT_VISUAL_EVIDENCE');
  assert.equal(report.status,'ABORTED');
  assert.equal(report.counts.notRun,13);
  assert.equal(report.attempted,0);
  assert.ok(error.some(x=>x.ctx==='Server'&&x.code.includes('local id="london"')));
  assert.ok(error.some(x=>x.portProbe?.kind==='launch'&&x.code.includes('CitySourceLevel")==5')));
});
test('existing typed reports record incomplete, actual failure and not-run separately',()=>{
  const plan=planPortErrorOnly(generate(1,'--errors-only','--fixture=london'),true);
  const inv=[...plan.byStep].find(([,p])=>p.kind==='inventory');
  const motion=[...plan.byStep].find(([,p])=>p.kind==='motion');
  const outfit=[...plan.byStep].find(([,p])=>p.kind==='outfit');
  const town=[...plan.byStep].find(([,p])=>p.kind==='town');
  const reports=new Map();
  reports.set(inv[0],readPortProbe(inv[1],'PORT_INVENTORY london NEEDS_REVIEW residents=7\n{"facilities":[["tech","missing_entry"]]}'));
  reports.set(motion[0],readPortProbe(motion[1],'PORT_MOTION london NOT_EXERCISED CLOCK_NOT_APPLIED'));
  const slots='0/0/1/0/0 1/0/0/0/0 0/0/0/1/0 1/0/0/0/0 1/0/0/0/0 1/0/0/0/0';
  reports.set(outfit[0],readPortProbe(outfit[1],'PORT_OUTFITS london COMPLETE page=1/1 groups=1 scheduledRows=1 rows=1\n{}\n'+JSON.stringify([['dock/culture/gender/fit/work',1,slots,false]])));
  assert.equal(reports.get(outfit[0]).signature,'PORT_OUTFITS_EXPECTED_MISSING');
  assert.equal(readPortProbe({...outfit[1],page:2},'PORT_OUTFITS london COMPLETE page=2/1 groups=1 scheduledRows=1 rows=0 END').state,'OBSERVED');
  assert.throws(()=>readPortProbe(outfit[1],'PORT_OUTFITS london COMPLETE page=1/1 groups=1 scheduledRows=1 rows=1\n{}\n[]'),/ROW_COUNT/);
  assert.throws(()=>readPortProbe(inv[1],'PORT_INVENTORY fake OBSERVED'),/MALFORMED/);
  const local=reviewedPortLocalFailure(town[1],'assert(m(),"TOWN_ECONOMY_LOT_OVERLAP")','execute_luau: AssistantCommand:30: TOWN_ECONOMY_LOT_OVERLAP:Yard');
  assert.equal(local,'TOWN_ECONOMY_LOT_OVERLAP');
  assert.equal(reviewedPortLocalFailure(town[1],'TOWN_ECONOMY_LOT_OVERLAP','AssistantCommand:30: TOWN_ECONOMY_LOT_OVERLAP MCP timeout:'),'');
  assert.equal(reviewedPortLocalFailure(town[1],'PORT_SURVEY_WRONG_SCENE','AssistantCommand:1: PORT_SURVEY_WRONG_SCENE:london'),'');
  assert.equal(reviewedPortLocalFailure(outfit[1],'return D.portOutfits(id,"london",1,10)','AssistantCommand:1: PORT_OUTFIT_ROW_OVER_BUDGET'),'PORT_OUTFIT_ROW_OVER_BUDGET');
  reports.set(town[0],{state:'FAILED',signature:local});
  const summary=summarizePortDiagnostic(plan,reports,false,{captured:true,errorCount:0});
  assert.equal(summary.status,'ISSUES');
  assert.deepEqual(summary.counts,{observed:0,issues:2,incomplete:1,failed:1,notRun:10});
  assert.equal(summary.attempted,4);
});
test('diagnostic images are deduplicated, capped, and never count as planned photo evidence',()=>{
  const images=new Set();
  assert.equal(claimPortFailureImage(images,{fixture:'london',kind:'outfit'}),true);
  assert.equal(claimPortFailureImage(images,{fixture:'london',kind:'outfit'}),false);
  for(let i=1;i<24;i++)assert.ok(claimPortFailureImage(images,{fixture:'p'+i,kind:'inventory'}));
  assert.equal(claimPortFailureImage(images,{fixture:'last',kind:'town'}),false);
  const plan=planPortErrorOnly(generate(19,'--errors-only'),true);
  const observed=new Map([...plan.byStep.keys()].map(i=>[i,{state:'OBSERVED'}]));
  assert.equal(summarizePortDiagnostic(plan,observed,false,{captured:true}).status,'DIAGNOSTIC_CLEAR');
  assert.equal(summarizePortDiagnostic(plan,observed,false,{captured:false}).status,'INCOMPLETE');
  assert.equal(summarizePortDiagnostic(plan,observed,false,{captured:true,errorCount:1}).status,'ISSUES');
});
