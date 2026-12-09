import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import http from 'node:http';
import {spawnSync} from 'node:child_process';
import {checkLicense,scanLibrary,approvePack,approvedLibraryParents,ingestInbox,readApprovals,ownedSourceIds} from '../tools/vibe-cc0-library.mjs';
import {countByFamily,shortages,candidateSources,methodFor,plan,acquire} from '../tools/vibe-cc0-fetch.mjs';
import {guardBranch,pull,publish,summarize} from '../tools/vibe-gym-publish.mjs';
import {pythonCmd,runPython,findBlender} from '../tools/vibe-python.mjs';

const tmp=()=>fs.mkdtempSync(path.join(os.tmpdir(),'cc0lib-'));
const mk=(dir,files)=>{for(const [n,c] of Object.entries(files)){fs.mkdirSync(path.dirname(path.join(dir,n)),{recursive:true});fs.writeFileSync(path.join(dir,n),c)}};
const OBJ='o cube\nv 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n';

test('라이선스 증거: CC0 텍스트·provenance는 통과, 증거 없음·다른 조건 섞임·CC0 아닌 provenance는 거절', () => {
  const lib=tmp();
  mk(lib,{'good/LICENSE.txt':'Creative Commons Zero (CC0 1.0)','good/a.obj':OBJ,
    'mixed/License.txt':'CC0 ... but also CC-BY Attribution required','mixed/a.obj':OBJ,
    'none/a.obj':OBJ,
    'prov/provenance.json':JSON.stringify({license:'CC0',licenseEvidenceUrl:'https://example.com/lic',family:'BUILDING'}),'prov/a.obj':OBJ,
    'badprov/provenance.json':JSON.stringify({license:'CC-BY-4.0',licenseEvidenceUrl:'https://example.com'}),'badprov/a.obj':OBJ});
  const ok=n=>checkLicense(path.join(lib,n)).ok;
  assert.deepEqual(['good','mixed','none','prov','badprov'].map(ok),[true,false,false,true,false]);
});

test('실제 CC0 안내 문구는 오탐하지 않는다(No attribution required, 크레딧은 선택)', () => {
  const lib=tmp();
  mk(lib,{'kenneystyle/License.txt':'License (Creative Commons Zero, CC0)\nYou may use these assets in personal and commercial projects.\nCredit (Kenney or www.kenney.nl) would be nice but is not mandatory.','kenneystyle/a.obj':OBJ,
    'noattr/LICENSE':'CC0 1.0 Universal. No attribution required.','noattr/a.obj':OBJ,
    'strict/LICENSE':'CC0 for code. Models: attribution required, must give credit.','strict/a.obj':OBJ});
  const ok=n=>checkLicense(path.join(lib,n)).ok;
  assert.deepEqual([ok('kenneystyle'),ok('noattr'),ok('strict')],[true,true,false]);
});

test('스캔은 후보만 만들고 절대 승인하지 않으며, 증거 없는 팩의 파일은 색인하지 않는다', () => {
  const lib=tmp();
  mk(lib,{'good/LICENSE':'CC0','good/a.obj':OBJ,'good/b.glb':'x','good/t.png':'p','none/a.obj':OBJ});
  const idx=scanLibrary(lib);
  const good=idx.packs.find(p=>p.name==='good'),none=idx.packs.find(p=>p.name==='none');
  assert.equal(good.models,2);assert.equal(good.images,1);assert.equal(none.models,0);
  assert.deepEqual(readApprovals(lib).packs,{});
  assert.deepEqual(approvedLibraryParents(lib),[]);
});

test('승인은 사람이 이름을 남길 때만, CC0 증거 없는 팩은 승인 불가, 승인 뒤 바뀐 파일은 부모에서 빠진다', () => {
  const lib=tmp();
  mk(lib,{'good/LICENSE':'CC0 1.0','good/a.obj':OBJ,'good/b.obj':OBJ+'v 5 5 5\n','none/a.obj':OBJ});
  assert.throws(()=>approvePack(lib,'good',''),/APPROVER_REQUIRED/);
  assert.throws(()=>approvePack(lib,'none','tester'),/PACK_LICENSE_NOT_VERIFIED/);
  approvePack(lib,'good','tester');
  assert.equal(approvedLibraryParents(lib).length,2);
  assert.equal(approvedLibraryParents(lib)[0].license,'CC0');
  fs.appendFileSync(path.join(lib,'good','b.obj'),'v 9 9 9\n'); // 승인 뒤 변조
  assert.deepEqual(approvedLibraryParents(lib).map(p=>path.basename(p.file)),['a.obj']);
});

test('inbox zip 정리: 증거 있는 zip은 팩이 되고, 증거 없는 zip은 거절·삭제, 경로 탈출 zip은 거절', () => {
  const lib=tmp(),inbox=path.join(lib,'_inbox');fs.mkdirSync(inbox);
  const py=`import zipfile\nz=zipfile.ZipFile(${JSON.stringify(path.join(inbox,'ok-pack.zip'))},'w');z.writestr('LICENSE.txt','CC0 public domain');z.writestr('m.obj','${OBJ.replace(/\n/g,'\\n')}');z.close()\nz=zipfile.ZipFile(${JSON.stringify(path.join(inbox,'no-evidence.zip'))},'w');z.writestr('m.obj','x');z.close()\nz=zipfile.ZipFile(${JSON.stringify(path.join(inbox,'evil.zip'))},'w');z.writestr('../escape.txt','x');z.close()`;
  assert.equal(spawnSync('python3',['-c',py]).status,0);
  const r=Object.fromEntries(ingestInbox(lib).map(x=>[x.zip,x.status]));
  assert.equal(r['ok-pack.zip'],'INGESTED');
  assert.equal(r['no-evidence.zip'],'REJECTED_NO_CC0_EVIDENCE');
  assert.equal(r['evil.zip'],'EXTRACT_FAILED');
  assert.ok(fs.existsSync(path.join(lib,'ok-pack','m.obj')));
  assert.ok(!fs.existsSync(path.join(lib,'no-evidence')));
  assert.ok(!fs.existsSync(path.join(lib,'..','escape.txt')));
});

const src=(o={})=>({id:'s1',category:'PROP',license:'CC0',licenseEvidenceUrl:'https://x.example/lic',sourceUrl:'https://github.com/o/r',automaticAcquisitionWhenSelected:true,prefetchAllowed:false,speculativeDownloadAllowed:false,...o});

test('공용 등록부와 확보 원본을 같은 출처로 인식하고 파일 없는 후보는 다운로드 대상으로 유지',()=>{
  const repo=tmp(),lib=tmp();
  const digest=spawnSync('node',['-e',"process.stdout.write(require('crypto').createHash('sha256').update("+JSON.stringify(OBJ)+").digest('hex'))"],{encoding:'utf8'}).stdout;
  const original=src({id:'character',sourceUrl:'https://example.com/character'});
  const absent=src({id:'absent',sourceUrl:'https://example.com/absent'});
  const local=src({id:'local',sourceUrl:'https://example.com/local'});
  const reg={assets:[],externalSources:[original,absent,local,{...original,id:'acquired-character',acquisitionState:'ACQUIRED_ORIGINAL_FILES',localManifest:'actors.json'}]};
  mk(repo,{'actor.fbx':OBJ,'actors.json':JSON.stringify({sources:[{id:'character',license:'CC0',sourceFiles:[{path:'actor.fbx',sha256:digest}]}]})});
  mk(lib,{'renamed/provenance.json':JSON.stringify({license:'CC0',sourceId:'local',sourceUrl:local.sourceUrl}),'renamed/a.obj':OBJ});
  const args={registry:reg,repoRoot:repo,libDir:lib,minPerFamily:{}};
  assert.ok(ownedSourceIds(reg,repo,lib).has('character'));
  assert.equal(plan({...args,sourceId:'character'}).picks.length,0);
  assert.equal(plan({...args,sourceId:'local'}).picks.length,0);
  assert.equal(plan({...args,sourceId:'absent'}).picks.length,1);
  assert.equal(fs.existsSync(path.join(lib,'library-index.json')),false);
  fs.appendFileSync(path.join(repo,'actor.fbx'),'changed');
  assert.equal(plan({...args,sourceId:'character'}).picks.length,1);
});
test('공용 원본 압축파일은 해시가 고정된 출처에만 기존 로컬 재사용 경로로 연결',()=>{
  const repo=tmp(),lib=tmp(),digest='a'.repeat(64),sourcePath='assets/external/shared.zip';
  const selected=src({id:'archive',sourceUrl:'https://example.com/pack',downloadUrl:'https://example.com/pack.zip',downloadSha256:digest});
  const reg={assets:[],externalSources:[selected,{...selected,id:'other',downloadSha256:'b'.repeat(64)}]};
  mk(repo,{[sourcePath]:'zip bytes','assets/asset-manifest.json':JSON.stringify({sharedOriginalArchives:{packs:[{sourcePath,sourceOnly:true,licenseDeclared:'CC0',sha256:digest,bytes:9}]}})});
  const args={registry:reg,repoRoot:repo,libDir:lib,minPerFamily:{}};
  assert.equal(plan({...args,sourceId:'archive'}).picks[0].src.mareSharedArchive.path,path.join(repo,sourcePath));
  assert.equal(plan({...args,sourceId:'other'}).picks[0].src.mareSharedArchive,undefined);
});
test('중앙 음향 원본 URL로 기존 압축파일 해시를 연결하고 충돌 및 유사 이름을 제외한다',()=>{
  const repo=tmp(),lib=tmp(),digest='a'.repeat(64),sourcePath='assets/external/shared.zip';
  const selected=src({id:'audio-source',category:'AUDIO',sourceUrl:'https://example.com/audio',downloadUrl:'https://example.com/audio.zip'});
  const reg={assets:[],externalSources:[selected]};
  const archive={sourcePath,sourceOnly:true,licenseDeclared:'CC0',sha256:digest,bytes:9,sourceUrl:selected.downloadUrl,licenseEvidenceUrl:'https://example.com/license'};
  const manifest='assets/asset-manifest.json';
  mk(repo,{[sourcePath]:'zip bytes',[manifest]:JSON.stringify({sharedOriginalArchives:{packs:[archive]}})});
  const args={registry:reg,repoRoot:repo,libDir:lib,sourceId:selected.id,minPerFamily:{}};
  const pick=()=>plan(args).picks[0].src;
  assert.equal(pick().downloadSha256,digest);
  assert.equal(pick().mareSharedArchive.path,path.join(repo,sourcePath));
  mk(repo,{[manifest]:JSON.stringify({sharedOriginalArchives:{packs:[{...archive,sourceUrl:'https://other.example/audio.zip'}]}})});
  assert.equal(pick().mareSharedArchive,undefined);
  mk(repo,{[manifest]:JSON.stringify({sharedOriginalArchives:{packs:[archive,{...archive,sha256:'b'.repeat(64)}]}})});
  assert.equal(pick().mareSharedArchive,undefined);
});
test('부족 계산과 후보 선택: 부족한 분야만, CC0·자동허용·미리받기금지 규칙을 지키는 출처만', () => {
  const repo=tmp();mk(repo,{'a/1.obj':OBJ});
  const reg={assets:[{id:'x',license:'CC0',family:'PROP',sourceFiles:['a/1.obj']},{id:'y',license:'CC0',family:'PROP',sourceFiles:['missing.obj']},{id:'z',license:'CC-BY',family:'PROP',sourceFiles:['a/1.obj']}],
    externalSources:[src(),src({id:'paid',license:'CC-BY-4.0'}),src({id:'prefetch',prefetchAllowed:true}),src({id:'noauto',automaticAcquisitionWhenSelected:false}),src({id:'noevidence',licenseEvidenceUrl:''}),src({id:'other',category:'UI'}),src({id:'acquired-old'})]};
  const counts=countByFamily(reg,repo,null);
  assert.equal(counts.PROP,1);
  assert.deepEqual(shortages(counts,{PROP:3,UI:0}).map(s=>[s.family,s.missing]),[['PROP',2]]);
  assert.deepEqual(candidateSources(reg,'PROP').map(s=>s.id),['s1']);
  assert.deepEqual(candidateSources(reg,'PROP',new Set(['s1'])).map(s=>s.id),[]); // 이미 받은 출처는 다시 안 받는다
  const p=plan({registry:reg,repoRoot:repo,libDir:path.join(repo,'lib'),minPerFamily:{PROP:3}});
  assert.deepEqual(p.picks.map(x=>x.src.id),['s1']);
  const selected=plan({registry:reg,repoRoot:repo,libDir:path.join(repo,'lib'),sourceId:'s1',minPerFamily:{PROP:3,UI:10}});
  assert.deepEqual(selected.short,[]);assert.deepEqual(selected.picks.map(x=>x.src.id),['s1']);
  assert.equal(plan({registry:reg,repoRoot:repo,libDir:path.join(repo,'lib'),minPerFamily:{PROP:1}}).picks.length,0); // 충분하면 계획 없음
});


test('전체 지원 분야: 원화 제외, 수동 주소보다 실제 자동 주소 우선, 승인된 음향·모션·효과 해시만 보유량에 반영', () => {
  const repo=tmp(),lib=tmp();
  const reg={assets:[],externalSources:[
    src({id:'manual-motion',category:'MOTION',sourceUrl:'https://example.com/motion'}),
    src({id:'free-motion',category:'MOTION',sourceUrl:'https://example.com/motion',downloadUrl:'https://example.com/motion.zip'}),
    src({id:'card-art-pack',category:'UI'}),src({id:'other-art',category:'UI',categories:['CARD_ART']}),
    src({id:'concept',category:'CONCEPT_ART'})]};
  const p=plan({registry:reg,repoRoot:repo,libDir:lib,max:1,minPerFamily:{MOTION:1,UI:1,CONCEPT_ART:1}});
  assert.deepEqual(p.picks.map(x=>x.src.id),['free-motion']);
  const design=[{id:'fight',kind:'Motion',localAcquisition:[{sourceId:'free-motion'}]},{id:'art',kind:'Portraits',localAcquisition:[{sourceId:'card-art-pack'}]}];
  const wanted={game:'g',wanted:[{id:'fight',kind:'Motion',status:'missing'},{id:'art',kind:'Portraits',status:'missing'}]};
  assert.deepEqual(plan({registry:reg,repoRoot:repo,libDir:lib,design,wanted}).picks.map(x=>x.src.id),['free-motion']);
  wanted.wanted[0].status='registered-models-runtime-qa-pending';
  assert.equal(plan({registry:reg,repoRoot:repo,libDir:lib,design,wanted}).picks.length,0);
  assert.equal(plan({registry:reg,repoRoot:repo,libDir:lib,design:[],wanted}).picks.length,0);
  assert.throws(()=>plan({registry:reg,repoRoot:repo,libDir:lib,design,wanted:null}),/DESIGN_DEMAND_UNVERIFIED/);
  assert.throws(()=>plan({registry:reg,repoRoot:repo,libDir:lib,sourceId:'card-art-pack'}),/SOURCE_POLICY_REJECTED/);
  for(const [family,file] of [['AUDIO','hit.ogg'],['MOTION','walk.fbx'],['VFX','spark.png']]){
    mk(lib,{[family+'/provenance.json']:JSON.stringify({license:'CC0',licenseEvidenceUrl:'https://example.com/lic',family}),[family+'/'+file]:'original'});
    assert.equal(countByFamily(reg,repo,lib)[family],undefined);
    approvePack(lib,family,'tester');
    assert.equal(countByFamily(reg,repo,lib)[family],1);
  }
  assert.deepEqual(approvedLibraryParents(lib),[]);
  fs.appendFileSync(path.join(lib,'AUDIO','hit.ogg'),'changed');
  assert.equal(countByFamily(reg,repo,lib).AUDIO,undefined);
});

test('마레 명시 수요의 공식 Kenney 무료 팩만 연결하고 기존 회사 ZIP 해시를 재사용한다', () => {
  const repo=tmp(),lib=tmp();
  const archive='assets/external/fantasy.zip', sha='a'.repeat(64);
  const registry={assets:[],externalSources:[src({id:'kenney-fantasy',category:'BUILDING',sourceUrl:'https://kenney.nl/assets/fantasy',platformTargets:['ROBLOX']})]};
  mk(repo,{'assets/asset-manifest.json':JSON.stringify({sharedOriginalArchives:{packs:[{sourcePath:archive,file:'kenney_fantasy.zip',sourceOnly:true,licenseDeclared:'CC0',sha256:sha,bytes:42}]}})});
  const request={sourceId:'kenney-fantasy',officialZip:'https://kenney.nl/media/pages/assets/fantasy/abcd-123/kenney_fantasy.zip',sharedArchive:archive};
  const design=[{id:'house',kind:'Town',localAcquisition:[request]}];
  const wanted={game:'mare-essentia',wanted:[{id:'house',kind:'Town',status:'missing'}]};
  const options={registry,repoRoot:repo,libDir:lib,design,wanted};
  const p=plan(options).picks[0];
  assert.equal(p.method,'zip');assert.equal(p.src.downloadSha256,sha);assert.equal(p.src.mareSharedArchive.path,path.resolve(repo,archive));
  const selected=plan({...options,sourceId:'kenney-fantasy'});
  assert.equal(selected.picks.length,1);assert.deepEqual(selected.picks[0],p);
  assert.equal(plan({...options,sourceId:'kenney-fantasy',wanted:{...wanted,wanted:[{...wanted.wanted[0],status:'registered-models-runtime-qa-pending'}]}}).picks.length,0);
  assert.throws(()=>plan({...options,sourceId:'kenney-fantasy',wanted:null}),/DESIGN_DEMAND_UNVERIFIED/);
  assert.equal(plan({...options,wanted:{...wanted,game:'other'}}).picks.length,0);
  const bad={...request,officialZip:'https://evil.example/kenney_fantasy.zip'};
  assert.equal(plan({...options,design:[{...design[0],localAcquisition:[bad]}]}).picks.length,0);
  const blocked=plan({...options,sourceId:'kenney-fantasy',design:[{...design[0],localAcquisition:[bad]}]});
  assert.equal(blocked.picks.length,0);assert.equal(blocked.demand[0].state,'OFFICIAL_PACK_POLICY_REJECTED');
  assert.equal(plan({...options,design:[{...design[0],localAcquisition:[{...request,sharedArchive:'../bad.zip'}]}]}).picks.length,0);
});

test('마레 항구 건축 부족 지시서가 동일한 검증 공용 팩을 한 번만 선택한다',()=>{
  const repo=process.cwd(),lib=tmp();
  const registry=JSON.parse(fs.readFileSync(path.join(repo,'company-asset-library.json'),'utf8'));
  const seed=JSON.parse(fs.readFileSync(path.join(repo,'roblox-games/mare-essentia/assets-wanted.seed.json'),'utf8'));
  const ids=['port-identity-landmark','port-identity-house','port-identity-district','port-identity-plaza','port-identity-workshop'];
  const design=seed.filter(x=>ids.includes(x.id));
  assert.equal(design.length,ids.length);
  assert.ok(design.every(x=>x.localAcquisition?.some(y=>y.sourceId==='kenney-fantasy-town-kit'&&y.sharedArchive==='assets/external/simple-rpg/kenney_fantasy-town-kit_2.0.zip')));
  const wanted={game:'mare-essentia',wanted:design.map(x=>({id:x.id,kind:x.kind,status:'missing'}))};
  const planned=plan({registry,repoRoot:repo,libDir:lib,design,wanted});
  // 공용 팩은 다섯 수요가 공유하되, 공방의 별도 실제 부족 원본은 각각 한 번 선택한다.
  assert.deepEqual(planned.picks.map(p=>p.src.id).sort(),['3dassets-balance-scale','3dassets-prickly-pear','kenney-fantasy-town-kit']);
  const shared=planned.picks.filter(p=>p.src.id==='kenney-fantasy-town-kit');
  assert.equal(shared.length,1);
  assert.ok(shared[0].src.mareSharedArchive);
  for(const id of ['3dassets-balance-scale','3dassets-prickly-pear']){
    const pick=planned.picks.find(p=>p.src.id===id);
    assert.equal(pick.demandId,'port-identity-workshop');
    assert.equal(pick.method,'glb');
    assert.equal(pick.src.license,'CC0-1.0');
    assert.equal(pick.src.aiGenerated,true);
  }
  const code=fs.readFileSync(path.join(repo,'tools/devloop/assets_wanted.py'),'utf8');
  assert.ok(code.includes('EXISTING_BUILDING_ARCHIVE_BYTES_VERIFIED'));
  assert.ok(code.includes('MARE_SHARED_BUILDING_ARCHIVE_REUSE_VERIFIED'));
});
test('받는 방법 분류: GitHub만 git, downloadUrl만 zip, 나머지는 수동 inbox', () => {
  assert.equal(methodFor(src()),'git');
  assert.equal(methodFor(src({sourceUrl:'https://kenney.nl/assets/x'})),'manual');
  assert.equal(methodFor(src({sourceUrl:'https://kenney.nl/assets/x',downloadUrl:'https://cdn.example/x.zip'})),'zip');
  assert.equal(methodFor(src({sourceUrl:'https://kenney.nl/assets/x',downloadUrl:'http://insecure.example/x.zip'})),'manual');
});

test('자동 확보(git): 실제 CC0 및 원본 커밋 확인 후 연습용 원본 자동 승인, .git 제거. 라이선스 불일치는 거절·삭제', async () => {
  const remote=tmp();
  mk(remote,{'LICENSE':'CC0 1.0','m.obj':OBJ});
  const g=a=>spawnSync('git',['-c','user.name=t','-c','user.email=t@t',...a],{cwd:remote});
  g(['init','-q']);g(['add','-A']);g(['commit','-q','-m','x']);
  const lib=tmp();
  const r=await acquire(src({id:'fx',localGitPath:remote}),lib,{allowLocal:true});
  assert.equal(r.status,'ACQUIRED_AUTO_APPROVED_SOURCE_ONLY');
  assert.ok(!fs.existsSync(path.join(lib,'fx','.git')));
  const prov=JSON.parse(fs.readFileSync(path.join(lib,'fx','provenance.json'),'utf8'));
  assert.equal(prov.license,'CC0');assert.equal(prov.approved,true);assert.equal(prov.sourceId,'fx');
  assert.match(prov.sourceGitCommit,/^[a-f0-9]{40}$/);assert.equal(prov.runtimeVerified,false);
  assert.equal(readApprovals(lib).packs.fx.approvedBy,'VIBE_VERIFIED_CC0_SOURCE');
  assert.equal(approvedLibraryParents(lib).length,1);
  // 라이선스 불일치
  const bad=tmp();mk(bad,{'LICENSE':'CC0 but CC-BY Attribution required','m.obj':OBJ});
  const g2=a=>spawnSync('git',['-c','user.name=t','-c','user.email=t@t',...a],{cwd:bad});
  g2(['init','-q']);g2(['add','-A']);g2(['commit','-q','-m','x']);
  const lib2=tmp();
  assert.equal((await acquire(src({id:'bad1',localGitPath:bad}),lib2,{allowLocal:true})).status,'REJECTED_LICENSE_MISMATCH');
  assert.ok(!fs.existsSync(path.join(lib2,'bad1')));
  // 수동 출처는 받지 않고 안내만
  const m=await acquire(src({id:'man',sourceUrl:'https://kenney.nl/assets/x'}),tmp());
  assert.equal(m.status,'MANUAL_DOWNLOAD_REQUIRED');assert.match(m.hint,/_inbox/);
});

test('고정 효과음 원본만 확보하고 커밋·파일 형식·수량을 검증한다', async () => {
  const remote=tmp(),lib=tmp(),prefix='assets/kenney/impact-sounds/Audio/',licensePath='LICENSES/kenney-impact-sounds-license.txt';
  mk(remote,{[prefix+'hit.ogg']:'OggSfixture',[licensePath]:'CC0 1.0','unrelated/other.ogg':'OggSother','other.js':'never copy'});
  const g=(...a)=>spawnSync('git',['-c','user.name=t','-c','user.email=t@t',...a],{cwd:remote,encoding:'utf8'});
  assert.equal(g('init','-q').status,0);assert.equal(g('add','-A').status,0);assert.equal(g('commit','-q','-m','fixture').status,0);
  const commit=g('rev-parse','HEAD').stdout.trim();
  const pack={url:'https://github.com/o/r',commit,prefix,licensePath,count:1,bytes:11};
  const source=src({id:'kenney-impact-sounds',category:'AUDIO',sourceUrl:'https://kenney.nl/assets/impact-sounds',platformTargets:['ROBLOX'],localGitPath:remote,mareGitPack:pack});
  assert.equal((await acquire(source,lib,{allowLocal:true})).status,'ACQUIRED_AUTO_APPROVED_SOURCE_ONLY');
  const dest=path.join(lib,source.id);
  assert.deepEqual(fs.readdirSync(dest).sort(),['Audio','LICENSE.txt','provenance.json']);
  assert.equal(fs.readFileSync(path.join(dest,'Audio/hit.ogg'),'utf8'),'OggSfixture');
  const proof=JSON.parse(fs.readFileSync(path.join(dest,'provenance.json'),'utf8'));
  assert.equal(proof.sourceGitCommit,commit);assert.equal(proof.sourceGitUrl,pack.url);assert.equal(proof.runtimeVerified,false);
  assert.equal(scanLibrary(lib).packs[0].audio,1);
  const rejected=tmp();
  assert.equal((await acquire({...source,mareGitPack:{...pack,bytes:12}},rejected,{allowLocal:true})).status,'SOURCE_GIT_PACK_REJECTED');
  assert.ok(!fs.existsSync(path.join(rejected,source.id)));
  const registry={assets:[],externalSources:[source]},wanted={game:'mare-essentia',wanted:[{id:'sfx',kind:'Audio',status:'missing'}]};
  const request={sourceId:source.id,officialZip:'https://kenney.nl/media/pages/assets/impact-sounds/abcd-123/kenney_impact-sounds.zip',gitPack:{...pack,count:130}};
  const options={registry,repoRoot:tmp(),libDir:tmp(),design:[{id:'sfx',kind:'Audio',localAcquisition:[request]}],wanted};
  assert.equal(plan(options).picks[0].method,'git');
  const bad={...request,gitPack:{...request.gitPack,prefix:'../'}};
  assert.equal(plan({...options,design:[{...options.design[0],localAcquisition:[bad]}]}).demand[0].state,'GIT_PACK_EVIDENCE_REJECTED');
});

test('자동 확보(zip): 해시가 맞으면 받고, 틀리면 거절·삭제, 크기 상한 초과는 거절', async () => {
  const dir=tmp();
  assert.equal(spawnSync('python3',['-c',`import zipfile\nz=zipfile.ZipFile(${JSON.stringify(path.join(dir,'p.zip'))},'w');z.writestr('LICENSE','CC0');z.writestr('m.obj','${OBJ.replace(/\n/g,'\\n')}');z.close()`]).status,0);
  const bytes=fs.readFileSync(path.join(dir,'p.zip'));
  const sha=(await import('node:crypto')).createHash('sha256').update(bytes).digest('hex');
  let transientRequests=0,failedRequests=0,missingRequests=0;
  const pack='/media/pages/assets/furniture/',file='/kenney_furniture.zip';
  const server=http.createServer((q,s)=>{
    if(q.url===pack+'aaaa-1'+file){s.writeHead(302,{Location:'/cdn/download?id=asset'});return s.end()}
    if(q.url==='/cdn/download?id=asset'){s.writeHead(307,{Location:'/cdn/final?signature=test'});return s.end()}
    if(q.url===pack+'cccc-3'+file){s.writeHead(302,{Location:'https://example.com'+pack+'bbbb-2'+file});return s.end()}
    if(q.url===pack+'dddd-4'+file){s.writeHead(302,{Location:q.url});return s.end()}
    if(q.url===pack+'eeee-5'+file){s.writeHead(200,{'Content-Type':'text/html'});return s.end('<html>download page</html>')}
    if(q.url==='/retry.zip'&&++transientRequests<3){s.writeHead(503);return s.end('temporary')}
    if(q.url==='/fail.zip'){failedRequests++;s.writeHead(503);return s.end('temporary')}
    if(q.url==='/missing.zip'){missingRequests++;s.writeHead(404);return s.end('missing')}
    s.writeHead(200);s.end(bytes);
  });
  await new Promise(r=>server.listen(0,'127.0.0.1',r));
  const url=`http://127.0.0.1:${server.address().port}/p.zip`;
  try{
    const lib=tmp();
    const ok=await acquire(src({id:'z1',sourceUrl:'https://kenney.nl/x',downloadUrl:url,downloadSha256:sha}),lib,{allowLocal:true});
    assert.equal(ok.status,'ACQUIRED_AUTO_APPROVED_SOURCE_ONLY');assert.ok(fs.existsSync(path.join(lib,'z1','m.obj')));
    const lib2=tmp();
    assert.equal((await acquire(src({id:'z2',sourceUrl:'https://kenney.nl/x',downloadUrl:url,downloadSha256:'0'.repeat(64)}),lib2,{allowLocal:true})).status,'HASH_MISMATCH');
    assert.ok(!fs.existsSync(path.join(lib2,'z2')));
    assert.equal((await acquire(src({id:'z3',sourceUrl:'https://kenney.nl/x',downloadUrl:url}),tmp(),{allowLocal:true,maxBytes:10})).status,'DOWNLOAD_TOO_LARGE');
    const official=src({id:'official',sourceUrl:'https://kenney.nl/assets/furniture',mareOfficialPack:true,downloadUrl:new URL(pack+'aaaa-1'+file,url).href,downloadSha256:sha});
    const officialLib=tmp();
    assert.equal((await acquire(official,officialLib,{allowLocal:true})).status,'ACQUIRED_AUTO_APPROVED_SOURCE_ONLY');
    const provenance=JSON.parse(fs.readFileSync(path.join(officialLib,'official','provenance.json'),'utf8'));
    assert.equal(provenance.downloadRedirectCount,2);assert.equal(provenance.downloadFinalHost,new URL(url).host);assert.ok(!JSON.stringify(provenance).includes('signature=test'));
    for(const [id,version,error] of [['foreign','cccc-3','REDIRECT_TARGET_REJECTED'],['loop','dddd-4','REDIRECT_LIMIT'],['html','eeee-5','OFFICIAL_ZIP_RESPONSE_INVALID']]){
      const result=await acquire({...official,id,downloadUrl:new URL(pack+version+file,url).href},officialLib,{allowLocal:true});
      assert.equal(result.status,'DOWNLOAD_FAILED');assert.equal(result.attempts,1);assert.match(result.error,new RegExp(error));if(id==='foreign')assert.match(result.error,/ORIGIN$/);assert.equal(fs.existsSync(path.join(officialLib,id)),false);
    }
    const mirrorLib=tmp(),mirrorUrl=new URL('/mirror.zip',url).href;
    const mirror=await acquire({...official,id:'mirror',downloadUrl:new URL(pack+'eeee-5'+file,url).href,mareMirrorZip:mirrorUrl},mirrorLib,{allowLocal:true});
    assert.equal(mirror.status,'ACQUIRED_AUTO_APPROVED_SOURCE_ONLY');assert.equal(mirror.attempts,2);
    const mirrorProof=JSON.parse(fs.readFileSync(path.join(mirrorLib,'mirror','provenance.json'),'utf8'));
    assert.equal(mirrorProof.downloadUrl,mirrorUrl);assert.equal(mirrorProof.mirrorUsed,true);
    assert.equal((await acquire({...official,id:'mirror-bad',downloadUrl:new URL(pack+'eeee-5'+file,url).href,mareMirrorZip:mirrorUrl,downloadSha256:'0'.repeat(64)},mirrorLib,{allowLocal:true})).status,'HASH_MISMATCH');
    const retryLib=tmp(),request=src({id:'retry',sourceUrl:'https://kenney.nl/x',downloadUrl:url.replace('p.zip','retry.zip'),downloadSha256:sha});
    const retried=await acquire(request,retryLib,{allowLocal:true});
    assert.equal(retried.status,'ACQUIRED_AUTO_APPROVED_SOURCE_ONLY');assert.equal(retried.attempts,3);assert.equal(transientRequests,3);
    const failed=await acquire({...request,id:'fail',downloadUrl:url.replace('p.zip','fail.zip')},retryLib,{allowLocal:true});
    assert.equal(failed.status,'DOWNLOAD_FAILED');assert.equal(failed.attempts,3);assert.equal(failedRequests,3);
    assert.equal(fs.existsSync(path.join(retryLib,'fail')),false);
    assert.equal(fs.existsSync(path.join(retryLib,'.dl-fail.zip')),false);
    assert.ok(readApprovals(retryLib).packs.retry);assert.ok(!readApprovals(retryLib).packs.fail);
    const missing=await acquire({...request,id:'missing',downloadUrl:url.replace('p.zip','missing.zip')},retryLib,{allowLocal:true});
    assert.equal(missing.status,'DOWNLOAD_FAILED');assert.equal(missing.attempts,1);assert.equal(missingRequests,1);
  }finally{server.close()}
});

test('원본 확보 CLI는 미다운로드/출처 부족을 성공으로 표시하지 않는다',()=>{
  const dir=tmp(),lib=path.join(dir,'library'),cli=path.resolve('tools/vibe-cc0-fetch.mjs');
  mk(dir,{'company-asset-library.json':JSON.stringify({assets:[],externalSources:[src({sourceUrl:'https://kenney.nl/assets/x'})]})});
  const blocked=spawnSync(process.execPath,[cli,'--dir',lib,'--source','s1','--execute'],{cwd:dir,encoding:'utf8'});
  assert.equal(blocked.status,1);assert.match(blocked.stdout,/MANUAL_DOWNLOAD_REQUIRED/);
  assert.match(blocked.stdout,/VIBE_CC0_FETCH_SUMMARY/);assert.doesNotMatch(blocked.stdout,/VIBE_CC0_FETCH_DONE/);
  assert.match(blocked.stderr,/VIBE_CC0_FETCH_BLOCKED/);
  mk(lib,{'s1/LICENSE':'CC0','s1/m.obj':OBJ});
  const idle=spawnSync(process.execPath,[cli,'--dir',lib,'--source','s1','--execute'],{cwd:dir,encoding:'utf8'});
  assert.equal(idle.status,0);assert.match(idle.stdout,/VIBE_CC0_FETCH_NO_WORK/);assert.doesNotMatch(idle.stdout,/VIBE_CC0_FETCH_DONE/);
});

test('직접 GLB: 명시 선택, 파일 크기·해시·구조 검증, 승인 분리와 중복 방지', async () => {
  const doc={asset:{version:'2.0'},meshes:[{primitives:[{attributes:{POSITION:0}}]}],buffers:[{byteLength:12}],bufferViews:[{buffer:0,byteLength:12}],accessors:[{bufferView:0,componentType:5126,count:1,type:'VEC3'}]};
  const json=Buffer.from(JSON.stringify(doc).padEnd(Math.ceil(JSON.stringify(doc).length/4)*4,' '));
  const bytes=Buffer.alloc(28+json.length+12);bytes.write('glTF');bytes.writeUInt32LE(2,4);bytes.writeUInt32LE(bytes.length,8);
  bytes.writeUInt32LE(json.length,12);bytes.writeUInt32LE(0x4e4f534a,16);json.copy(bytes,20);bytes.writeUInt32LE(12,20+json.length);bytes.writeUInt32LE(0x004e4942,24+json.length);
  const sha=(await import('node:crypto')).createHash('sha256').update(bytes).digest('hex');
  const server=http.createServer((q,r)=>{r.writeHead(200);r.end(q.url==='/bad.glb'?Buffer.from('not a model'):bytes)});
  await new Promise(r=>server.listen(0,'127.0.0.1',r));
  const url='http://127.0.0.1:'+server.address().port;
  const selected=src({id:'hippo',category:'CREATURE',sourceUrl:'https://example.com/model',downloadUrl:url+'/model.glb',downloadSha256:sha,aiGenerated:true,creator:'test publisher',commercialUseAllowed:true,rawRedistributionAllowed:true});
  try{
    assert.equal(methodFor(selected),'manual');
    assert.equal(methodFor(selected,{allowLocal:true}),'glb');
    const lib=tmp(),registry={assets:[],externalSources:[selected]};
    assert.equal(plan({registry,repoRoot:lib,libDir:lib,sourceId:'hippo',minPerFamily:{},allowLocal:true}).picks.length,1);
    assert.equal((await acquire(selected,lib,{allowLocal:true})).status,'ACQUIRED_AUTO_APPROVED_SOURCE_ONLY');
    const prov=JSON.parse(fs.readFileSync(path.join(lib,'hippo','provenance.json'),'utf8'));
    assert.equal(prov.sourceSha256,sha);assert.equal(prov.approved,true);assert.equal(prov.runtimeVerified,false);assert.equal(prov.approvalScope,'SOURCE_MATERIAL_ONLY');
    assert.equal(prov.aiGenerated,true);assert.equal(prov.author,'test publisher');assert.equal(prov.commercialUseAllowed,true);assert.equal(prov.redistributionAllowed,true);
    assert.equal(plan({registry,repoRoot:lib,libDir:lib,sourceId:'hippo',minPerFamily:{},allowLocal:true}).picks.length,0);
    assert.equal((await acquire({...selected,id:'bad',downloadUrl:url+'/bad.glb',downloadSha256:null},lib,{allowLocal:true})).status,'INVALID_GLB');
    assert.equal((await acquire({...selected,id:'hash',downloadSha256:'0'.repeat(64)},lib,{allowLocal:true})).status,'HASH_MISMATCH');
    assert.equal((await acquire({...selected,id:'large'},lib,{allowLocal:true,maxBytes:10})).status,'DOWNLOAD_TOO_LARGE');
    assert.equal((await acquire({...selected,id:'paid',license:'CC-BY'},lib,{allowLocal:true})).status,'SOURCE_POLICY_REJECTED');
    assert.equal(readApprovals(lib).packs.hippo.approvedBy,'VIBE_VERIFIED_CC0_SOURCE');
    assert.equal(approvedLibraryParents(lib).length,1);
    const unpinned=tmp();
    const heldSource={...selected,id:'unverified',downloadSha256:null};
    const held=await acquire(heldSource,unpinned,{allowLocal:true});
    assert.equal(held.status,'ACQUIRED_SOURCE_EVIDENCE_REQUIRED');
    assert.equal(held.sourceSha256,sha);
    assert.equal(held.sourceBytes,bytes.length);
    assert.deepEqual(readApprovals(unpinned).packs,{});
    const retainedFile=path.join(unpinned,'unverified','original.glb');
    const retainedTime=fs.statSync(retainedFile).mtimeMs;
    const pinnedSource={...heldSource,downloadSha256:sha};
    const retry=plan({registry:{assets:[],externalSources:[pinnedSource]},repoRoot:unpinned,libDir:unpinned,sourceId:'unverified',minPerFamily:{},allowLocal:true});
    assert.equal(retry.picks.length,1);assert.equal(retry.picks[0].recheck,true);
    const badPin=await acquire({...pinnedSource,downloadSha256:'0'.repeat(64)},unpinned,{allowLocal:true});
    assert.equal(badPin.status,'HASH_MISMATCH');assert.deepEqual(readApprovals(unpinned).packs,{});
    assert.deepEqual(fs.readFileSync(retainedFile),bytes);
    const recovered=await acquire(pinnedSource,unpinned,{allowLocal:true});
    assert.equal(recovered.status,'ACQUIRED_AUTO_APPROVED_SOURCE_ONLY');assert.equal(recovered.attempts,0);
    assert.equal(fs.statSync(retainedFile).mtimeMs,retainedTime);
    assert.equal(readApprovals(unpinned).packs.unverified.approvedBy,'VIBE_VERIFIED_CC0_SOURCE');
    assert.equal(plan({registry:{assets:[],externalSources:[pinnedSource]},repoRoot:unpinned,libDir:unpinned,sourceId:'unverified',minPerFamily:{},allowLocal:true}).picks.length,0);
    assert.equal(scanLibrary(lib).packs.length,1);
  }finally{server.close()}
});

test('학습 상태 저장소: main 등 허용되지 않은 브랜치는 거부하고, 전용 브랜치에는 요약만 쌓고 불러온다', () => {
  for(const b of ['main','master','claude/x','vibe-gym','release'])assert.throws(()=>guardBranch(b),/BRANCH_NOT_ALLOWED/,b);
  assert.equal(guardBranch('vibe-gym-data'),'vibe-gym-data');
  const bare=tmp();spawnSync('git',['init','-q','--bare',bare]);
  const work=tmp();
  const g=(...a)=>spawnSync('git',['-c','user.name=t','-c','user.email=t@t',...a],{cwd:work,encoding:'utf8'});
  g('init','-q');fs.writeFileSync(path.join(work,'README'),'x');g('add','-A');g('commit','-q','-m','init');g('remote','add','origin',bare);
  fs.writeFileSync(path.join(work,'stats.json'),JSON.stringify({PROP:{'outline:soft':{n:2,gainSum:3,keep:1,improved:1,broken:0}}}));
  fs.writeFileSync(path.join(work,'ledger.json'),JSON.stringify({ledger:[{id:'a',parentId:'p',parentSha256:'h',family:'PROP',op:'bevel',arm:'bevel:soft',gain:1.5,keep:true,novelty:0.1,verdict:'IMPROVED',glb:'big/file.glb',glbSha256:'g'}]}));
  assert.equal(pull({stats:'pulled.json',cwd:work}).found,false);               // 아직 브랜치 없음
  const r=publish({stats:'stats.json',ledger:'ledger.json',cwd:work});
  assert.equal(r.published,true);
  const heads=spawnSync('git',['--git-dir',bare,'branch','--list'],{encoding:'utf8'}).stdout;
  assert.match(heads,/vibe-gym-data/);assert.doesNotMatch(heads,/main|master/);       // main에는 아무것도 안 올라갔다
  assert.equal(pull({stats:'pulled.json',cwd:work}).found,true);
  assert.equal(JSON.parse(fs.readFileSync(path.join(work,'pulled.json'),'utf8')).PROP['bevel:soft'].n,1);
  const files=spawnSync('git',['--git-dir',bare,'ls-tree','-r','--name-only','vibe-gym-data'],{encoding:'utf8'}).stdout.trim().split('\n');
  assert.deepEqual(files.sort(),['ledger-summary.jsonl','op-stats.json']);          // GLB·미리보기는 올리지 않는다
  assert.equal(JSON.parse(summarize([{id:'a',gain:1}]).trim()).registered,false);
  assert.equal(publish({stats:'stats.json',ledger:'ledger.json',cwd:work}).published,false); // 같은 회차는 재누적 금지
  // 같은 출판기가 실제 연습 세션을 받으면 분야별 숫자만 데이터 브랜치에 보관한다.
  const practice=path.join(work,'build','practice'),gym=path.join(practice,'gym');
  fs.mkdirSync(gym,{recursive:true});
  fs.copyFileSync(path.join(work,'ledger.json'),path.join(gym,'ledger.json'));
  fs.writeFileSync(path.join(work,'company-asset-library.json'),JSON.stringify({
    assets:[{id:'bench-a',license:'CC0',sourceSha256:'a'.repeat(64)}]
  }));
  fs.writeFileSync(path.join(practice,'session.json'),JSON.stringify({
    at:'2026-11-11T00:00:00Z',
    assetCoverage:{registryAssets:160,cataloguedAssets:180,eligible3dAssets:70},
    practiceDomains:{
      RIG:{catalogued:22,eligible3d:10,trials:3,staticMeasured:1,
        unverifiedOrFailed:2,state:'STATIC_PRACTICE_MEASURED'},
      ICON:{catalogued:8,eligible3d:0,trials:0,staticMeasured:0,
        unverifiedOrFailed:0,state:'NOT_PRACTICED'}
    },
    iconStudy:{parent:'ui-mark',sourceSha256:'f'.repeat(64),
      measured:true,legible:true,pixels64:550,contrast64:0.26,
      nativeRuntimeVerified:false,gameApplied:false},
    rigStudy:{parent:'actor-barbarian',family:'CHARACTER',sourceSha256:'c'.repeat(64),
      measured:true,rigPass:false,bones:41,meshParts:14,clipsObserved:76,
      clipNameCoverage:1,rigFailures:['ORPHAN_MESH:Icosphere','GROUND_OFFSET:-0.2943'],
      motionCurvesMeasured:false,nativeRuntimeVerified:false,gameApplied:false},
    bake:{pass:false,reason:'SOURCE_DETAIL_NOT_TRANSFERRED_TO_NORMAL_MAP',
      attempts:[{parent:'bench-a',pass:false,trianglesHigh:2000,trianglesLow:500,
        normalDeviation:0.0039,failures:['NOTHING_BAKED:0.0039']}]}
  }));
  assert.equal(publish({stats:'stats.json',ledger:'build/practice/gym/ledger.json',cwd:work}).published,true);
  // 원격 갱신 확인은 git worktree가 아닌 bare의 새 브랜치를 직접 검사한다.
  const proof=spawnSync('git',['--git-dir',bare,'show','vibe-gym-data:practice-domains.json'],{encoding:'utf8'});
  assert.equal(proof.status,0,proof.stderr);
  const record=JSON.parse(proof.stdout);
  assert.equal(record.domains.RIG.trials,3);
  assert.equal(record.domains.ICON.state,'NOT_PRACTICED');
  assert.equal(record.bake.pass,false);
  assert.equal(record.icon.latest.measured,true);
  assert.equal(record.icon.latest.legible,true);
  assert.equal(record.icon.history['ui-mark'].attempts,1);
  assert.equal(record.icon.history['ui-mark'].passed,1);
  assert.equal(record.icon.latest.nativeRuntimeVerified,false);
  assert.equal(record.rig.latest.rigPass,false);
  assert.equal(record.rig.latest.bones,41);
  assert.equal(record.rig.latest.clipNamesObserved,76);
  assert.equal(record.rig.latest.motionCurvesMeasured,false);
  assert.equal(record.rig.history['actor-barbarian'].attempts,1);
  assert.equal(record.rig.history['actor-barbarian'].failed,1);
  assert.ok(record.rig.latest.failures.includes('ORPHAN_MESH:Icosphere'));
  assert.equal(record.bake.history['bench-a'].attempts,1);
  assert.equal(record.bake.history['bench-a'].sourceSha256,null);
  assert.equal(record.bake.history['bench-a'].failures,1);
  assert.equal(record.bake.attempts[0].normalDeviation,0.0039);
  assert.equal(record.nativeRuntimeVerified,false);
  assert.equal(record.productionPromotionAllowed,false);
  assert.equal(JSON.stringify(record).includes('big/file.glb'),false);
  assert.equal(record.sessions,1);
  assert.equal(publish({stats:'stats.json',ledger:'build/practice/gym/ledger.json',cwd:work}).published,false);
  const second=JSON.parse(fs.readFileSync(path.join(practice,'session.json'),'utf8'));
  second.at='2026-11-11T00:01:00Z';
  fs.writeFileSync(path.join(practice,'session.json'),JSON.stringify(second));
  assert.equal(publish({stats:'stats.json',ledger:'build/practice/gym/ledger.json',cwd:work}).published,true);
  const next=JSON.parse(spawnSync('git',['--git-dir',bare,'show','vibe-gym-data:practice-domains.json'],{encoding:'utf8'}).stdout);
  assert.equal(next.sessions,2);
  assert.equal(next.cumulative.RIG.trials,6);
  assert.equal(next.bake.history['bench-a'].attempts,2);
  assert.equal(next.bake.history['bench-a'].failures,2);
  assert.equal(next.icon.history['ui-mark'].attempts,2);
  assert.equal(next.icon.history['ui-mark'].passed,2);
  assert.equal(next.rig.history['actor-barbarian'].attempts,2);
  assert.equal(next.rig.history['actor-barbarian'].failed,2);
  assert.equal(next.bake.history['bench-a'].sourceSha256,'a'.repeat(64));
  // 새 원본 SHA가 들어오면 이전 실패 횟수를 초기화한다.
  const third=JSON.parse(fs.readFileSync(path.join(practice,'session.json'),'utf8'));
  third.at='2026-11-11T00:02:00Z';
  third.bake.attempts[0].sourceSha256='b'.repeat(64);
  third.iconStudy.sourceSha256='e'.repeat(64);
  third.iconStudy.legible=false;
  third.iconStudy.pixels64=12;
  third.iconStudy.contrast64=0.02;
  third.rigStudy.sourceSha256='d'.repeat(64);
  third.rigStudy.curveInspectedClips=76;
  third.rigStudy.validMovingClips=30;
  third.rigStudy.movingBoneCurves=420;
  third.rigStudy.dynamicClipCoverage=0.8;
  third.rigStudy.dynamicClipPresent=['IDLE','MOVE','ATTACK','HIT'];
  third.rigStudy.motionCurvesMeasured=true;
  fs.writeFileSync(path.join(practice,'session.json'),JSON.stringify(third));
  assert.equal(publish({stats:'stats.json',ledger:'build/practice/gym/ledger.json',cwd:work}).published,true);
  const updated=JSON.parse(spawnSync('git',['--git-dir',bare,'show','vibe-gym-data:practice-domains.json'],{encoding:'utf8'}).stdout);
  assert.equal(updated.bake.history['bench-a'].sourceSha256,'b'.repeat(64));
  assert.equal(updated.bake.history['bench-a'].attempts,1);
  assert.equal(updated.bake.history['bench-a'].failures,1);
  assert.equal(updated.icon.history['ui-mark'].sourceSha256,'e'.repeat(64));
  assert.equal(updated.icon.history['ui-mark'].attempts,1);
  assert.equal(updated.icon.history['ui-mark'].passed,0);
  assert.equal(updated.icon.history['ui-mark'].rejected,1);
  assert.equal(updated.icon.latest.gameApplied,false);
  assert.equal(updated.rig.history['actor-barbarian'].sourceSha256,'d'.repeat(64));
  assert.equal(updated.rig.history['actor-barbarian'].attempts,1);
  assert.equal(updated.rig.history['actor-barbarian'].failed,1);
  assert.equal(updated.rig.history['actor-barbarian'].validMovingClips,30);
  assert.equal(updated.rig.history['actor-barbarian'].movingBoneCurves,420);
  assert.equal(updated.rig.latest.curveInspectedClips,76);
  assert.equal(updated.rig.latest.motionCurvesMeasured,true);
  assert.equal(updated.rig.latest.dynamicClipCoverage,0.8);
  assert.deepEqual(updated.rig.latest.dynamicClipPresent,['IDLE','MOVE','ATTACK','HIT']);
  assert.equal(updated.rig.latest.nativeRuntimeVerified,false);
  // 동일한 오래된 회차를 다시 보내도 최신 원격 성적과 분야 누계가 보존된다.
  fs.writeFileSync(path.join(practice,'session.json'),JSON.stringify(second));
  assert.equal(publish({stats:'stats.json',ledger:'build/practice/gym/ledger.json',cwd:work}).published,false);
  const final=JSON.parse(spawnSync('git',['--git-dir',bare,'show','vibe-gym-data:op-stats.json'],{encoding:'utf8'}).stdout);
  assert.equal(final.PROP['bevel:soft'].n,4);
  assert.equal(final.PROP['bevel:soft'].gainSum,6);
  assert.equal(updated.rig.latest.gameApplied,false);
});


test('원격 동시 저장: 최신 성적과 회차별 UI/조명 결과를 보존하고 충돌 후 한 번만 적용한다', {skip:process.platform==='win32'},()=>{
  const root=tmp(),bare=path.join(root,'remote.git'),work=path.join(root,'writer'),other=path.join(root,'other');
  fs.mkdirSync(work);
  const git=(cwd,...args)=>{
    const r=spawnSync('git',['-c','user.name=t','-c','user.email=t@t',...args],{cwd,encoding:'utf8'});
    assert.equal(r.status,0,r.stderr||r.stdout);return r.stdout;
  };
  git(root,'init','-q','--bare',bare);
  git(work,'init','-q');
  fs.writeFileSync(path.join(work,'README'),'test');
  git(work,'add','README');git(work,'commit','-qm','init');git(work,'remote','add','origin',bare);
  const batchEntry=(id,gain,at)=>({
    entry:{sessionId:id,seed:1,ledger:[{family:'PROP',arm:'bevel:soft',gain,keep:true,verdict:'IMPROVED'}]},
    session:{sessionId:id,seed:1,at,gym:{children:1},
      ui:{trials:1,learningRows:[{surface:'INVENTORY',variant:'compact',gain:1,designScore:100,fontIssues:0,bindingIssues:0,touchSpacingIssues:0,staticPass:true,issues:[]}]},
      light:{family:'PROP',best:gain,mean:gain,learningBest:[{score:gain,params:{strength:gain},roblox:{Brightness:gain}}]},
      practiceDomains:{RIG:{trials:1,staticMeasured:1,unverifiedOrFailed:0}}}
  });
  const a=batchEntry('a'.repeat(32),2,'2026-11-11T00:00:00Z');
  const b=batchEntry('b'.repeat(32),3,'2026-11-11T00:01:00Z');
  const c=batchEntry('c'.repeat(32),4,'2026-11-11T00:02:00Z');
  assert.equal(publish({stats:'stats.json',lights:'lights.json',batch:[a],cwd:work}).published,true);
  // 다른 작업자가 최초 조회 이후 원격에 새 점수를 보관하도록 실제 git 충돌을 재현한다.
  git(root,'clone','-q','-b','vibe-gym-data',bare,other);
  const otherStats=path.join(other,'op-stats.json'),prior=JSON.parse(fs.readFileSync(otherStats,'utf8'));
  prior.PROP['bevel:soft'].n+=5;prior.PROP['bevel:soft'].gainSum+=10;
  fs.writeFileSync(otherStats,JSON.stringify(prior));git(other,'add','op-stats.json');git(other,'commit','-qm','concurrent result');
  const hook=path.join(work,'.git','hooks','pre-push'),marker=path.join(root,'pushed');
  fs.writeFileSync(hook,'#!/bin/sh\nif [ ! -f '+JSON.stringify(marker)+' ]; then\n  touch '+JSON.stringify(marker)+'\n  git -C '+JSON.stringify(other)+' push --quiet --no-verify origin HEAD:refs/heads/vibe-gym-data || exit 1\nfi\n',{mode:0o755});
  // 로컬 파일의 낡은 누계는 병합 입력이 아니다. 같은 회차가 한 배치에 있어도 한 번만 반영한다.
  fs.writeFileSync(path.join(work,'stats.json'),'{}');
  const result=publish({stats:'stats.json',lights:'lights.json',batch:[b,b,c],cwd:work});
  assert.equal(result.published,true);assert.equal(result.attempts,2);assert.equal(result.sessions,2);
  const remoteFile=file=>JSON.parse(git(root,'--git-dir',bare,'show','vibe-gym-data:'+file));
  const scores=remoteFile('op-stats.json');
  assert.equal(scores.PROP['bevel:soft'].n,8);
  assert.equal(scores.PROP['bevel:soft'].gainSum,19);
  assert.equal(scores.UI['inventory_layout:compact'].n,3);
  assert.equal(remoteFile('learned-lights.json').PROP.runs,3);
  assert.equal(remoteFile('practice-domains.json').sessions,3);
  assert.equal(remoteFile('practice-domains.json').cumulative.RIG.trials,3);
  const lines=git(root,'--git-dir',bare,'show','vibe-gym-data:ledger-summary.jsonl').trim().split('\n').map(JSON.parse);
  assert.equal(lines.filter(x=>x.kind==='PRACTICE_SESSION').length,3);
  assert.equal(publish({stats:'stats.json',lights:'lights.json',batch:[b],cwd:work}).published,false);
  assert.deepEqual(remoteFile('op-stats.json'),scores);
  const head=git(root,'--git-dir',bare,'rev-parse','vibe-gym-data');
  assert.throws(()=>publish({stats:'stats.json',batch:[c],cwd:work,remote:'missing-remote'}),/ls-remote/);
  assert.equal(git(root,'--git-dir',bare,'rev-parse','vibe-gym-data'),head);
});

test('파이썬·Blender 찾기: 실행 가능한 파이썬을 찾고, 잘못된 Blender 경로는 없는 것으로 본다', () => {
  assert.equal(runPython(['-c','print(7)'],{encoding:'utf8'}).stdout.trim(),'7');
  assert.ok(pythonCmd().cmd);
  const old=process.env.VIBE2_BLENDER_BINARY;
  process.env.VIBE2_BLENDER_BINARY=path.join(os.tmpdir(),'no-such-blender-binary');
  try{assert.equal(findBlender(),null)}finally{if(old===undefined)delete process.env.VIBE2_BLENDER_BINARY;else process.env.VIBE2_BLENDER_BINARY=old}
});
