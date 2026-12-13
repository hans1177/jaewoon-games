// 파일명: qa/vibe-cc0-chain.test.mjs
// 임포트: 기존 CC0 제작·원장 동기화 실행 경로의 권리·해시·단계별 복구 회귀 검증
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import {spawnSync} from 'node:child_process';
import {produceRegisteredCc0Asset} from '../tools/vibe2-asset-production-plan.mjs';
import {readRecoveredMareAudio} from '../tools/mare-audio-recovery-evidence.mjs';

const binary=Buffer.alloc(20);
binary.write('glTF',0,'ascii');
binary.writeUInt32LE(2,4);
binary.writeUInt32LE(binary.length,8);
binary.writeUInt32LE(12,12);
binary.writeUInt32LE(0x4e4f534a,16);
const hash=crypto.createHash('sha256').update(binary).digest('hex');
const rawPath='assets/roblox/actors/native/fixture.glb';
function fixture(changes={}){
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-cc0-chain-'));
  fs.mkdirSync(path.join(root,'assets','roblox','actors','native'),{recursive:true});
  const asset={id:'fixture-cc0-actor',title:'Approved source actor',family:'CHARACTER',
    license:'CC0-1.0',sourceUrl:'https://kenney.nl/assets/mini-characters',
    licenseEvidenceUrl:'https://kenney.nl/knowledge-base/faq',
    path:rawPath,sourceHash:hash,...changes};
  fs.writeFileSync(path.join(root,'company-asset-library.json'),
    JSON.stringify({version:1,assets:[asset],externalSources:[]}));
  return {root,source:path.join(root,rawPath),cleanup:()=>fs.rmSync(root,{recursive:true,force:true})};
}
const request=({repoRoot, fetchImpl}={})=>produceRegisteredCc0Asset({
  repoRoot,assetId:'fixture-cc0-actor',gameId:'demo',target:'web',
  role:'character',blender:'__missing_blender_for_test__',fetchImpl
});

test('CC0 QA reuses working runner tools and fails closed when installation cannot restore them',{skip:process.platform==='win32'},()=>{
  const flow=fs.readFileSync('.github/workflows/vibe-qa.yml','utf8');
  const block=flow.split('      - name: Verify CC0 source acquisition, native production and registry recovery\n')[1].split('      - name: Run integrated regression\n')[0];
  const start=block.indexOf('          if ! ffmpeg -version');
  const end=block.indexOf('          node --test qa/vibe-cc0-chain.test.mjs',start);
  assert.ok(start>=0&&end>start);
  const program=block.slice(start,end).split('\n').map(line=>line.slice(10)).join('\n');
  const fixture=[
    'installed=0',
    'probe() { [[ "$MISSING" != "$1" || ( "$installed" == 1 && "$BROKEN" == 0 ) ]]; }',
    'ffmpeg() { probe ffmpeg; }',
    'ffprobe() { probe ffprobe; }',
    'unzip() { probe unzip; }',
    'sudo() { [[ "$1" == apt-get ]] || return 99; echo "$2"; if [[ "$2" == install ]]; then [[ "$INSTALL_FAIL" == 0 ]] || return 7; installed=1; fi; }'
  ].join('\n');
  for(const [missing,broken,installFail,expected,installed] of [
    ['',0,0,0,false],['ffmpeg',0,0,0,true],['ffprobe',0,0,0,true],['unzip',0,0,0,true],
    ['ffprobe',1,0,1,true],['ffmpeg',0,1,7,true]
  ]){
    const run=spawnSync('bash',['-euc',fixture+'\n'+program+'\necho QA_READY'],{
      encoding:'utf8',env:{...process.env,MISSING:missing,BROKEN:String(broken),INSTALL_FAIL:String(installFail)}
    });
    assert.equal(run.status,expected,missing+': '+run.stderr);
    assert.equal(run.stdout.includes('update\ninstall\n'),installed);
    assert.equal(run.stdout.includes('QA_READY'),expected===0);
  }
});

test('no unpinned rights, path or source hash can pass automatic CC0 acquisition',async()=>{
  const invalid=[
    {license:'CC-BY-NC-4.0'}, {licenseEvidenceUrl:''},
    {sourceHash:''},{path:'../../private.glb'},
    {sourceUrl:'http://insecure.example/model.glb'}
  ];
  for(const change of invalid){
    const f=fixture(change);
    try{await assert.rejects(request({repoRoot:f.root}),/CC0_PRODUCTION_VERIFIED_PARENT_REQUIRED|CC0_PRODUCTION_SOURCE_PIN_REQUIRED/);}
    finally{f.cleanup();}
  }
});

test('missing pinned download URL must not synthesize a model or claim game application',async()=>{
  const f=fixture();
  try{
    await assert.rejects(request({repoRoot:f.root}),/CC0_PINNED_DOWNLOAD_URL_REQUIRED/);
    assert.equal(fs.existsSync(f.source),false);
    assert.equal(fs.existsSync(path.join(f.root,'assets/generated')),false);
  }finally{f.cleanup();}
});

test('tampered existing original remains untouched instead of auto-overwrite',async()=>{
  const f=fixture({downloadUrl:'https://opengameart.org/sites/default/files/model.glb'});
  try{
    fs.writeFileSync(f.source,Buffer.from('malicious-input'));
    await assert.rejects(request({repoRoot:f.root}),/CC0_ORIGINAL_HASH_MISMATCH_KEEP_SOURCE/);
    assert.equal(fs.readFileSync(f.source,'utf8'),'malicious-input');
  }finally{f.cleanup();}
});

test('untrusted direct acquisition host is blocked before fetch',async()=>{
  const f=fixture({downloadUrl:'https://internal.example/file.glb'});
  let called=false;
  try{
    await assert.rejects(request({repoRoot:f.root,fetchImpl:async()=>{called=true;}}),/CC0_DOWNLOAD_HOST_OR_FORMAT_BLOCKED/);
    assert.equal(called,false);
  }finally{f.cleanup();}
});

test('exact pinned CC0 bytes acquire once, then reuse source when Blender stage fails',async()=>{
  const f=fixture({downloadUrl:'https://opengameart.org/sites/default/files/fixture.glb'});
  let requests=0;
  const fetchImpl=async()=>{requests++;return {ok:true,headers:{get:()=>String(binary.length)},body:[binary]};};
  try{
    await assert.rejects(request({repoRoot:f.root,fetchImpl}),/ENOENT|missing_blender_for_test/);
    assert.equal(fs.readFileSync(f.source).equals(binary),true);
    assert.equal(requests,1);
    await assert.rejects(request({repoRoot:f.root,fetchImpl}),/ENOENT|missing_blender_for_test/);
    assert.equal(requests,1);
    assert.equal(fs.existsSync(path.join(f.root,'assets/generated/web/demo/character')),false);
  }finally{f.cleanup();}
});

test('같은 게임의 다른 CC0 자산은 기존 단일 역할 슬롯을 덮지 않고 독립 제작한다',async()=>{
  const f=fixture();
  try{
    fs.writeFileSync(f.source,binary);
    const legacy=path.join(f.root,'assets/generated/web/demo/character');
    fs.mkdirSync(legacy,{recursive:true});
    fs.writeFileSync(path.join(legacy,'asset.glb'),Buffer.from('legacy-native-model'));
    fs.writeFileSync(path.join(legacy,'evidence.json'),JSON.stringify({
      sourceMesh:{libraryParentAssetId:'other-approved-cc0',sourceSha256:'0'.repeat(64)}
    }));
    await assert.rejects(request({repoRoot:f.root}),/ENOENT|missing_blender_for_test/);
    assert.equal(fs.readFileSync(path.join(legacy,'asset.glb'),'utf8'),'legacy-native-model',
      'another approved source must retain its existing artifact');
    const slots=fs.readdirSync(path.join(f.root,'assets/generated/web/demo'));
    assert.deepEqual(slots,['character']);
    const code=fs.readFileSync(new URL('../tools/vibe2-asset-production-plan.mjs',import.meta.url),'utf8');
    assert.match(code,/recipeIdentity=JSON\.stringify\(\{sourceAssetId:id,styleFamily:style,reconstruction:recipe\}\)/);
    assert.match(code,/const slot=type\+'-'\+label\+'-'\+fingerprint/);
    assert.match(code,/const registeredId='derived-'\+platform\+'-'\+game\+'-'\+\(legacyMatches\?type:slot\)/);
  }finally{f.cleanup();}
});

test('기존 파생본 재사용 시 미리보기 해시와 실제 GLB 구조를 재검증한다',async()=>{
  const digest=bytes=>crypto.createHash('sha256').update(bytes).digest('hex');
  for(const mutation of ['preview-hash','invalid-glb']){
    const f=fixture();
    try{
      fs.writeFileSync(f.source,binary);
      const dir=path.join(f.root,'assets/generated/web/demo/character');
      fs.mkdirSync(dir,{recursive:true});
      const preview=Buffer.from('previous-preview-bytes');
      fs.writeFileSync(path.join(dir,'asset.glb'),binary);
      fs.writeFileSync(path.join(dir,'master.glb'),binary);
      fs.writeFileSync(path.join(dir,'preview.png'),preview);
      fs.writeFileSync(path.join(dir,'evidence.json'),JSON.stringify({
        sourceMesh:{libraryParentAssetId:'fixture-cc0-actor',sourceSha256:hash},
        artifactHash:digest(binary),
        previewHash:mutation==='preview-hash'?'0'.repeat(64):digest(preview),
        pbrMeshQa:{pass:true}
      }));
      fs.writeFileSync(path.join(dir,'application.json'),JSON.stringify({
        style:{sourceStyleFamily:'STYLIZED_FANTASY'},masterSha256:digest(binary)
      }));
      const registryBefore=fs.readFileSync(path.join(f.root,'company-asset-library.json'));
      const modelBefore=fs.readFileSync(path.join(dir,'asset.glb'));
      await assert.rejects(request({repoRoot:f.root}),mutation==='preview-hash'
        ?/CC0_DERIVED_OUTPUT_STALE_KEEP_FOR_REVIEW/
        :/CC0_DERIVED_GLB_STATIC_QA_FAILED/);
      assert.deepEqual(fs.readFileSync(path.join(dir,'asset.glb')),modelBefore);
      assert.deepEqual(fs.readFileSync(path.join(f.root,'company-asset-library.json')),registryBefore);
    }finally{f.cleanup();}
  }
});

test('잘못된 블렌더 신규 출력은 최종 제작 경로에 승격하지 않고 임시 파일을 정리한다',{
  skip:process.platform==='win32'
},async()=>{
  const f=fixture();
  try{
    fs.writeFileSync(f.source,binary);
    const fakeBlender=path.join(f.root,'blender-fixture.sh');
    fs.writeFileSync(fakeBlender,'#!/bin/sh\nout=""\nwhile [ "$#" -gt 0 ]; do\n'+
      '  if [ "$1" = "--output" ]; then shift; out="$1"; fi\n  shift\ndone\n'+
      'mkdir -p "$out"\nprintf "invalid glb output" > "$out/asset.glb"\n');
    fs.chmodSync(fakeBlender,0o700);
    const before=fs.readFileSync(path.join(f.root,'company-asset-library.json'));
    await assert.rejects(produceRegisteredCc0Asset({
      repoRoot:f.root,assetId:'fixture-cc0-actor',gameId:'demo',target:'web',
      role:'character',blender:fakeBlender
    }),/CC0_DERIVED_OUTPUT_(?:RECIPE_CHANGED|STALE)_KEEP_FOR_REVIEW/);
    const generated=path.join(f.root,'assets/generated/web/demo');
    assert.deepEqual(fs.readdirSync(generated),[],'invalid staged outputs must be deleted');
    assert.deepEqual(fs.readFileSync(path.join(f.root,'company-asset-library.json')),before);
  }finally{f.cleanup();}
});

test('wrong downloaded hash is rejected without leaving a source or stage',async()=>{
  const f=fixture({downloadUrl:'https://opengameart.org/sites/default/files/fixture.glb'});
  try{
    await assert.rejects(request({repoRoot:f.root,fetchImpl:async()=>({
      ok:true,headers:{get:()=>String(binary.length)},body:[Buffer.alloc(binary.length)]
    })}),/CC0_DOWNLOAD_HASH_MISMATCH/);
    assert.equal(fs.existsSync(f.source),false);
  }finally{f.cleanup();}
});

test('Blender CC0 actor/building profiles remain source-bound and registry preserves derivatives as unverified',()=>{
  const builder=fs.readFileSync(new URL('../assets/native-authoring/build-game-visual.py',import.meta.url),'utf8');
  const sync=fs.readFileSync(new URL('../tools/vibe2-asset-production-plan.mjs',import.meta.url),'utf8');
  assert.match(builder,/NATIVE_CC0_PROFILE_REQUIRES_VERIFIED_LIBRARY_SOURCE/);
  assert.match(builder,/CC0_ACTOR_RIG_AND_SKIN_REQUIRED/);
  assert.match(builder,/CC0_ACTOR_SOURCE_MOTION_REQUIRED/);
  assert.match(sync,/verifiedDerivativeFingerprints/);
  assert.match(sync,/sourceDependencyIds:/);
  assert.match(sync,/productionVerified:false,verifiedCompanyReusable:false/);
});


test('world geometry reauthoring uses bounded original CC0 topology and prepared native handoff',async()=>{
  const builder=fs.readFileSync(new URL('../assets/native-authoring/build-game-visual.py',import.meta.url),'utf8');
  const planner=fs.readFileSync(new URL('../tools/vibe2-asset-production-plan.mjs',import.meta.url),'utf8');
  assert.match(builder,/RECONSTRUCTION_WORLD_REQUIRES_STATIC_WORLD_SOURCE/);
  assert.match(builder,/body_plan=='WORLD'/);
  assert.match(builder,/VibeSourceEdgeFinish/);
  assert.match(builder,/RECONSTRUCTION_BEVEL_SOURCE_TRIANGLE_BUDGET/);
  assert.match(builder,/RECONSTRUCTION_VISUAL_CHANGE_REQUIRED/);
  assert.match(builder,/sourceGeometryActuallyChanged/);
  assert.match(builder,/actualGeometryTransforms/);
  assert.match(planner,/VERIFIED_SOURCE_MESH_RECONSTRUCTION/);
  assert.match(planner,/sourceGeometryActuallyChanged!==true/);
  assert.match(planner,/NATIVE_IMPORT_AND_RUNTIME_QA_REQUIRED/);
  assert.match(planner,/nativeApplication:Object\.freeze\(/);
  const f=fixture();
  try{
    await assert.rejects(produceRegisteredCc0Asset({
      repoRoot:f.root,assetId:'fixture-cc0-actor',gameId:'demo',
      target:'web',role:'character',
      reconstruction:{bodyPlan:'WORLD',morph:{height:1.05},detail:'EDGE_BEVEL'},
      fetchImpl:()=>{throw Error('should-not-download')}
    }),/CC0_RECONSTRUCTION_RECIPE_INVALID/);
    assert.equal(fs.existsSync(f.source),false);
    await assert.rejects(produceRegisteredCc0Asset({
      repoRoot:f.root,assetId:'fixture-cc0-actor',gameId:'demo',
      target:'web',role:'character',styleFamily:'../../private',
      fetchImpl:()=>{throw Error('should-not-download')}
    }),/CC0_STYLE_FAMILY_INVALID/);
  }finally{f.cleanup();}
});

test('CC0 mesh reconstruction keeps instance and shape key coordinates and records removed names safely',()=>{
  const builder=fs.readFileSync(new URL('../assets/native-authoring/build-game-visual.py',import.meta.url),'utf8');
  const section=builder.slice(builder.indexOf('def reconstruct_verified_source():'),builder.indexOf('if ARGS.source_model:\n    import_source_surface()'));
  assert.ok(section.length>0);
  assert.match(section,/if obj\.data\.users>1:\s+obj\.data=obj\.data\.copy\(\)/);
  assert.match(section,/shape_coords\.append\(\(key\.name,\[point\.co\.copy\(\) for point in key\.data\]\)\)/);
  assert.match(section,/for name,points in shape_coords:/);
  assert.match(section,/vertex\.co=inv @ transform\(obj\.matrix_world @ point,factor\)/);
  assert.match(section,/RECONSTRUCTION_SHAPE_KEY_TOPOLOGY_REQUIRES_REVIEW/);
  assert.match(section,/source_name=obj\.name\s+ASSET_OBJECTS\.remove\(obj\)\s+bpy\.data\.objects\.remove\(obj,do_unlink=True\)\s+removed\.append\(\{'kind':kind,'sourceMesh':source_name\}\)/);
});

test('기존 블렌더 제작기 소스는 파이썬 파서가 실제로 읽을 수 있다',()=>{
  const source=new URL('../assets/native-authoring/build-game-visual.py',import.meta.url).pathname;
  const check=spawnSync('python3',['-c',
    'import ast,sys; ast.parse(open(sys.argv[1],encoding="utf-8").read())',source],{
    encoding:'utf8',timeout:20000
  });
  assert.equal(check.status,0,'Blender source syntax invalid: '+String(check.stderr||''));
});

test('mare story/event audio uses verified CC0 parents and decodable game-specific derivatives',(t)=>{
  const root=new URL('../',import.meta.url).pathname;
  const manifest=JSON.parse(fs.readFileSync(path.join(root,'roblox-games/mare-essentia/audio/manifest.json'),'utf8'));
  const pack=JSON.parse(fs.readFileSync(path.join(root,'assets/external/simple-rpg/priority-v1/manifest.json'),'utf8'));
  const packOf=t=>pack.packs.find(x=>x.file===path.basename(t.sourceFile));
  const archiveEntries=manifest.tracks.filter(x=>x.sourceArchiveSha256);
  assert.ok(archiveEntries.length>=20);
  const cc0Count=manifest.tracks.filter(x=>x.license==='CC0-1.0').length;
  assert.ok(cc0Count>=archiveEntries.length);
  assert.equal(new Set(manifest.tracks.map(x=>x.name)).size,manifest.tracks.length);
  assert.ok(new Set(archiveEntries.map(x=>x.sourceFile+'|'+x.sourceEntry)).size>=20);
  assert.ok(archiveEntries.every(x=>packOf(x)&&x.sourceArchiveSha256===packOf(x).sha256&&packOf(x).licenseDeclared==='CC0-1.0'));
  for(const f of new Set(archiveEntries.map(x=>x.sourceFile))){
    assert.equal(crypto.createHash('sha256').update(fs.readFileSync(path.join(root,f))).digest('hex'),
      packOf({sourceFile:f}).sha256);
  }
  // FFmpeg 없는 범용 QA 러너에서도 원본 권리·바이트 검증은 생략하지 않는다.
  const pirate=manifest.tracks.find(x=>x.name==='music_pirate');
  const pirateSource=fs.readFileSync(path.join(root,pirate.sourceFile));
  const pirateBlob=crypto.createHash('sha1')
    .update(Buffer.from('blob '+pirateSource.length+'\0')).update(pirateSource).digest('hex');
  assert.equal(pirateBlob,pirate.sourceGitBlobSha1);
  assert.equal(pirateSource.subarray(0,4).toString(),'OggS');
  const listings={};
  for(const f of new Set(archiveEntries.map(x=>x.sourceFile))){
    const listing=spawnSync('unzip',['-Z','-1',path.join(root,f)],{encoding:'utf8',timeout:30000});
    assert.equal(listing.status,0,String(listing.stderr||''));
    listings[f]=listing.stdout.split(/\r?\n/);
  }
  const missing=archiveEntries.filter(track=>listings[track.sourceFile].filter(e=>e===track.sourceEntry||e.endsWith('/'+track.sourceEntry)).length!==1);
  assert.deepEqual(missing.map(x=>x.sourceEntry),[],'CC0 source entry mismatches');
  for(const track of archiveEntries){
    const original=spawnSync('unzip',['-p',path.join(root,track.sourceFile),track.sourceEntry],{maxBuffer:16*1024*1024,timeout:30000});
    assert.equal(original.status,0,'cannot unpack CC0 '+track.sourceEntry);
    const magic=original.stdout.subarray(0,4).toString();
    assert.ok(magic==='OggS'||magic==='RIFF','unexpected audio container '+track.sourceEntry);
  }
  console.log('MARE_CC0_AUDIO_SOURCE_BYTES_VALID 21');
  const encoder=spawnSync('ffmpeg',['-version'],{encoding:'utf8'});
  const inspector=spawnSync('ffprobe',['-version'],{encoding:'utf8'});
  // The generic cross-game runner checks provenance and exact source bytes above; the Vibe audio lane owns decode evidence.
  if (encoder.error?.code==='ENOENT'||inspector.error?.code==='ENOENT') {
    assert.notEqual(process.env.GITHUB_WORKFLOW,'Vibe QA','dedicated Vibe QA audio runner requires FFmpeg and FFprobe');
    assert.notEqual(process.env.AUDIO_CC0_REQUIRE_DECODE,'1','explicit decode run requires FFmpeg and FFprobe');
    t.diagnostic('AUDIO_DECODE_NOT_RUN_UNAVAILABLE_TO_GENERIC_RUNNER; source-only checks completed');
    return;
  }
  assert.notEqual(encoder.error?.code,'ENOENT','FFmpeg must be installed before claiming audio quality PASS');
  assert.notEqual(inspector.error?.code,'ENOENT','FFprobe must be installed before claiming audio quality PASS');
  assert.equal(encoder.status,0);
  assert.equal(inspector.status,0);
  const run=spawnSync(process.execPath,['tools/mare-audio-upload.mjs'],{
    cwd:root,
    env:{...process.env,AUDIO_CC0_PREFLIGHT:'1'},
    encoding:'utf8',timeout:180000,maxBuffer:1024*1024
  });
  assert.equal(run.status,0,('AUDIO_CC0_PREFLIGHT_FAILED\n'+String(run.stdout||'')+'\n'+String(run.stderr||'')).slice(-6000));
  // Roblox 기등록 원본은 복구 원장의 ID·출처·사용 승인 검증을 거친 뒤에만 재인코딩 대상에서 뺀다.
  const audioDir=path.join(root,'roblox-games/mare-essentia/audio');
  const receipts=JSON.parse(fs.readFileSync(path.join(audioDir,'uploaded.json'),'utf8'));
  const recovered=readRecoveredMareAudio(audioDir,manifest.tracks,receipts,'10775310508');
  const ownerCount=manifest.tracks.filter(x=>x.source==='OWNER_ORIGINAL_COMPOSITION').length;
  const report=run.stdout.match(/^AUDIO_CC0_PREFLIGHT_OK (\d+)\s*$/m);
  assert.equal(Number(report?.[1]),cc0Count-recovered.size+ownerCount,'decoded scope must equal the licensed manifest minus already-proven live IDs');
});

// 번호 발급만으로 사용권을 확정하지 않는다. 무료 한도 초과 시 다음 음원 발급을 중단한다.
test('Roblox audio and model registration require exact grant evidence',()=>{
 const mare=fs.readFileSync('tools/mare-audio-upload.mjs','utf8');
 const forest=fs.readFileSync('tools/fantasy-opening-audio.mjs','utf8');
 const model=fs.readFileSync('tools/baeksu-war-upload-meshes.mjs','utf8');
 assert.ok(mare.includes('rec.granted!==true||rec.grantedUniverseId!==universeId'));
 assert.ok(mare.includes('AUDIO_REGISTRATION_DEFERRED_FREE_LIMIT_OR_PERMISSION'));
 assert.ok(mare.includes('ROBLOX_HTTP_(?:429|402|403)'));
 assert.ok(forest.includes('String(receipt.universeId)!==universeId'));
 assert.ok(model.includes('String(prior.universeId)===targetUniverse'));
 for(const source of [forest,model]){
  assert.ok(source.includes('grant.successAssetIds.some('));
  assert.ok(source.includes("code==='AlreadyHasAccess'"));
 }
 const gate=forest.slice(forest.indexOf('  const granted=Array.isArray(grant.successAssetIds)'),forest.indexOf('  receipt.universeId=universeId;'));
 const evaluate=new Function('grant','receipt',gate+'return true;');
 assert.equal(evaluate({successAssetIds:[123]},{assetId:'123'}),true);
 assert.equal(evaluate({errors:[{assetId:123,code:'AlreadyHasAccess'}]},{assetId:'123'}),true);
 for(const grant of [{},{successAssetIds:[999]},{successAssetIds:[123],errors:[{assetId:123,code:'Denied'}]},{errors:[{assetId:999,code:'AlreadyHasAccess'}]}])assert.throws(()=>evaluate(grant,{assetId:'123'}),/OPENING_AUDIO_UNIVERSE_PERMISSION_REJECTED/);
 for(const file of ['tools/mare-audio-upload.mjs','tools/fantasy-opening-audio.mjs','tools/baeksu-war-upload-meshes.mjs'])assert.equal(spawnSync(process.execPath,['--check',file],{encoding:'utf8'}).status,0);
});
