import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {spawnSync} from 'node:child_process';
import crypto from 'node:crypto';
import {evaluateAudit,evaluateMotionCurves,measure,blenderAvailable} from '../tools/vibe-mesh-audit.mjs';

const good=()=>({armatures:[{name:'Rig',bones:20,roots:1}],height:2,groundOffsetRatio:0.002,triangles:9000,actions:[{name:'Idle'}],
  symmetry:[{pair:['L_Arm','R_Arm'],sizeErr:0.01,posErr:0.01,zErr:0.01}],
  meshes:[{name:'Body',orphan:false,unweightedVertices:0,maxInfluences:3,unnormalizedVertices:0,nearestGapRatio:0,primitiveLike:false}]});

test('정상 측정값은 통과하고 제품 후보가 된다', () => {
  const v=evaluateAudit(good());
  assert.deepEqual(v.failures,[]);assert.equal(v.pass,true);assert.equal(v.productionEligible,true);
});

test('뼈에 안 묶인 메쉬·가중치 누락·영향 뼈 5개 이상·정규화 안 된 가중치를 각각 잡는다', () => {
  const a=good();a.meshes.push({name:'Cape',orphan:true,unweightedVertices:12,maxInfluences:6,unnormalizedVertices:3,nearestGapRatio:0,primitiveLike:false});
  const f=evaluateAudit(a).failures.join(' ');
  for(const k of ['ORPHAN_MESH:Cape','UNWEIGHTED_VERTICES:Cape:12','TOO_MANY_INFLUENCES:Cape:6','UNNORMALIZED_WEIGHTS:Cape:3'])assert.ok(f.includes(k),k);
});

test('떠 있는 부품·바닥 뜸·비대칭·뼈 루트 2개·삼각형 초과를 잡고, 손에 든 물건은 봐준다', () => {
  const a=good();
  a.meshes.push({name:'L_Arm',orphan:false,unweightedVertices:0,maxInfluences:2,unnormalizedVertices:0,nearestGapRatio:0.08,primitiveLike:false});
  a.meshes.push({name:'Handheld_staff',orphan:false,unweightedVertices:0,maxInfluences:0,unnormalizedVertices:0,nearestGapRatio:0.5,primitiveLike:false});
  a.groundOffsetRatio=0.2;a.armatures[0].roots=2;a.triangles=200000;
  a.symmetry[0].sizeErr=0.3;
  const f=evaluateAudit(a).failures.join(' ');
  for(const k of ['FLOATING_PART:L_Arm','GROUND_OFFSET','ARMATURE_ROOTS','TRIANGLE_BUDGET','ASYMMETRIC:L_Arm/R_Arm'])assert.ok(f.includes(k),k);
  assert.ok(!f.includes('Handheld_staff'));
});

test('기본 도형으로 만든 메쉬가 많으면 고장은 아니지만 제품 에셋으로는 막는다(오너 규칙)', () => {
  const a=good();a.meshes=Array.from({length:10},(_,i)=>({name:'P'+i,orphan:false,unweightedVertices:0,maxInfluences:1,unnormalizedVertices:0,nearestGapRatio:0,primitiveLike:i<5}));
  const v=evaluateAudit(a);
  assert.equal(v.pass,true);assert.equal(v.productionEligible,false);
  assert.ok(v.productionBlockers[0].startsWith('PRIMITIVE_BUILT_MESH:5/10'));
});

test('리그 미연결 메쉬가 최저점을 끌어내리면 원인만 표시하고 품질 불합격은 유지한다', () => {
  const a=good();
  a.groundOffsetRatio=-0.2691;
  a.groundEvidence={lowestMesh:'Icosphere',lowestMeshMinZ:-0.7,
    lowestBoundMesh:'Boot',lowestBoundMeshMinZ:0.01,boundGroundOffsetRatio:0.004,
    orphanMeshesBelowBoundGround:['Icosphere']};
  a.meshes.push({name:'Icosphere',orphan:true,minZ:-0.7,nearestMesh:'Boot',
    unweightedVertices:null,maxInfluences:0,unnormalizedVertices:0,nearestGapRatio:0.06,primitiveLike:false});
  const result=evaluateAudit(a);
  assert.equal(result.pass,false);
  assert.equal(result.productionEligible,false);
  assert.ok(result.failures.includes('ORPHAN_MESH:Icosphere'));
  assert.ok(result.failures.includes('GROUND_OFFSET:-0.2691'));
  assert.equal(result.diagnostics.lowestMesh,'Icosphere');
  assert.equal(result.diagnostics.lowestBoundMesh,'Boot');
  assert.equal(result.diagnostics.boundGroundOffsetRatio,0.004);
  assert.deepEqual(result.diagnostics.orphanMeshesBelowBoundGround,['Icosphere']);
  assert.deepEqual(result.diagnostics.detachedMeshes.map(m=>m.name),['Icosphere']);
  assert.equal(result.diagnostics.separatedMeshes[0].nearestMesh,'Boot');
});

test('수리 후보 출력이 원본 또는 측정 JSON을 덮어쓰는 경로면 거부한다', () => {
  const original=path.resolve('tools/vibe_mesh_audit.py');
  assert.throws(()=>measure(original,{candidateOutput:original}),/INVALID_RIG_CANDIDATE_PATH/);
  const output=path.join(os.tmpdir(),'rig-candidate-audit.json');
  assert.throws(()=>measure(original,{out:output,candidateOutput:output}),/INVALID_RIG_CANDIDATE_PATH/);
});

test('빈 입력은 메쉬·리그 없음으로 실패한다', () => {
  const f=evaluateAudit({meshes:[],armatures:[]}).failures;
  assert.ok(f.includes('NO_MESH')&&f.includes('NO_ARMATURE'));
});

test('모션 실측은 실제 본의 움직이는 키프레임 곡선만 인정하고 이름만 있는 클립은 제외한다',()=>{
  const valid=name=>({name,frames:[0,30],curvesInspected:true,curveCount:4,
    keyframeCount:22,boneCurves:4,validBoneCurves:4,movingBoneCurves:3,invalidCurves:0});
  const result=evaluateMotionCurves([valid('Walk'),valid('Attack'),{
    ...valid('Idle'),movingBoneCurves:0
  },{name:'Fake_Attack',frames:[0,30],curvesInspected:false},
  {...valid('Broken_Run'),invalidCurves:1},{...valid('Outside'),frames:[0,0]}]);
  assert.equal(result.observedClips,6);
  assert.equal(result.inspectedClips,5);
  assert.equal(result.validMovingClips,2);
  assert.deepEqual(result.validClipNames,['Walk','Attack']);
  assert.equal(result.invalidOrUnmeasuredClips,4);
  assert.equal(result.curveMeasurementAvailable,true);
  assert.equal(result.gameplayMotionVerified,false);
  assert.equal(result.nativeRuntimeVerified,false);
  assert.equal(result.gameApplied,false);
  assert.equal(evaluateMotionCurves([{name:'Attack',frames:[0,20]}]).validMovingClips,0);
  assert.equal(evaluateMotionCurves([]).curveMeasurementAvailable,false);
});

// 실제 Blender(또는 bpy)가 있을 때만: 캐릭터 공장 → 감사까지 끝에서 끝으로 돌린다.
test('실제 Blender: 캐릭터 공장 결과가 리그 검사를 통과하고 도형 인형임이 드러난다', {skip:!blenderAvailable()&&'Blender/bpy 없음',timeout:600000}, () => {
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-hero-'));
  const env=process.env.VIBE2_BLENDER_BINARY;
  const script=path.resolve('tools/vibe_genre_character_factory.py');
  const r=env
    ?spawnSync(env,['--background','--factory-startup','--python-exit-code','1','--python',script,'--','--output-dir',dir,'--genre','fantasy'],{encoding:'utf8',maxBuffer:1<<26})
    :spawnSync('python3',['-c',`import sys,runpy;sys.argv=['x','--','--output-dir',${JSON.stringify(dir)},'--genre','fantasy'];runpy.run_path(${JSON.stringify(script)},run_name='__main__')`],{encoding:'utf8',maxBuffer:1<<26});
  assert.equal(r.status,0,String(r.stderr).slice(-400));
  const raw=measure(path.join(dir,'fantasy.blend'));
  const v=evaluateAudit(raw);
  assert.ok(raw.groundEvidence&&typeof raw.groundEvidence.lowestMesh==='string');
  assert.ok(Number.isFinite(raw.groundEvidence.boundGroundOffsetRatio));
  assert.deepEqual(v.failures,[]);
  assert.ok(v.stats.bones>=40&&v.stats.actions>=6);
  assert.equal(v.productionEligible,false); // 구·큐브로 만든 인형은 제품 에셋 후보가 아니다
});

 
// [실제 CC0 검증] GLB 원본에 존재하지 않는 Blender 본 표시용 보조 메쉬만 제외한다.
// 단 하나라도 일치하지 않으면 원본 메쉬를 무시하지 않으며, 합격 판정은 기존 검사를 쓴다.
test('실제 Blender: 원본 GLB 대조로 임포터 보조 메쉬만 제외하고 본·모션을 보존한다',
  {skip:!blenderAvailable()&&'Blender/bpy 없음',timeout:180000}, () => {
  const source=path.resolve('assets/roblox/actors/native/skeleton-minion.glb');
  assert.ok(fs.existsSync(source),'승인된 CC0 원본 모델 누락');
  const checksum=()=>crypto.createHash('sha256').update(fs.readFileSync(source)).digest('hex');
  const beforeSha=checksum();
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-rig-source-audit-'));
  const candidate=path.join(dir,'candidate.glb');
  try{
    const bytes=fs.readFileSync(source);
    const gltf=JSON.parse(bytes.subarray(20,20+bytes.readUInt32LE(12)).toString('utf8'));
    const originalNodes=(gltf.nodes||[]).filter(n=>Number.isInteger(n.mesh));
    assert.equal(originalNodes.length,9);
    assert.ok(originalNodes.every(n=>n.name!=='Icosphere'));
    const raw=measure(source,{out:path.join(dir,'source.json'),candidateOutput:candidate});
    const verdict=evaluateAudit(raw);
    const curves=evaluateMotionCurves(raw.actions||[]);
    assert.equal(raw.importHelperEvidence?.verified,true,
      JSON.stringify(raw.importHelperEvidence));
    assert.equal(raw.importHelperEvidence?.sourceMeshNodes,9);
    assert.equal(raw.importHelperEvidence?.importedMeshObjects,10);
    assert.deepEqual(raw.importHelperEvidence?.excludedImportOnlyMeshes,['Icosphere']);
    assert.equal(raw.meshes.length,9);
    assert.ok(raw.meshes.every(m=>m.name!=='Icosphere'));
    assert.equal(verdict.pass,true,JSON.stringify(verdict.failures));
    assert.ok(Math.abs(raw.groundOffsetRatio)<=0.03);
    assert.equal(verdict.stats.bones,41);
    assert.equal(curves.validMovingClips,85);
    assert.equal(curves.movingBoneCurves,8358);
    // 원본 결함이 아니므로 파생 GLB나 새 애니메이션은 생성하지 않는다.
    assert.equal(raw.candidate?.created,false);
    assert.equal(raw.candidate?.reason,'IMPORT_ONLY_HELPER_EXCLUDED_NO_SOURCE_REPAIR_NEEDED');
    assert.equal(fs.existsSync(candidate),false);
    assert.equal(checksum(),beforeSha,'원본 해시가 달라짐');
  }finally{
    fs.rmSync(dir,{recursive:true,force:true});
  }
});

// [실제 원본 시각 증거] 기존 Blender QA에서 회사 원본의 압축 해제부터 3방향 렌더까지 실행한다.
// 이미지 존재 및 해시만 검증하며 종 일치·안전·등록 승인을 주장하지 않는다.
test('실제 Blender: 회사 보관 펭귄 원본 3방향 시각 증거를 생성하고 승인하지 않는다',
  {skip:!process.env.VIBE2_BLENDER_BINARY&&'Blender 실행 파일 없음',timeout:240000},()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'mare-source-preview-'));
  const archive=path.resolve('assets/external/simple-rpg/priority-v1/penguin.tar.gz');
  const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
  const archiveSha='f3e51ff8d9c34faee5a3216105b498d3137d9435cace61767fc7a69fa8180246';
  const memberSha='8651275a052611fad45ab8a71bfb22ef9ae1ddebff26447b37db6a4a3261bcc6';
  const audit=path.join(dir,'audit.json'),frames=path.join(dir,'frames');
  try{
    assert.equal(sha(fs.readFileSync(archive)),archiveSha);
    const extract=String.raw`
import ast,io,os,re,struct,hashlib,json,zipfile,tarfile,sys
from pathlib import Path
tree=ast.parse(Path('tools/devloop/assets_wanted.py').read_text(encoding='utf8'))
names={'inspect_animal_archive','materialize_animal_review_member'}
exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in names],type_ignores=[]),'assets_wanted.py','exec'))
data=Path(sys.argv[1]).read_bytes()
members=inspect_animal_archive(data,'penguin.tar.gz','penguin')
assert len(members)==1 and members[0]['sha256']==sys.argv[3]
print(materialize_animal_review_member(data,'penguin.tar.gz','penguin',members[0],sys.argv[2]))
`;
    const unpack=spawnSync('python3',['-c',extract,archive,dir,memberSha],{encoding:'utf8',timeout:30000});
    assert.equal(unpack.status,0,unpack.stderr);
    const source=unpack.stdout.trim();
    assert.equal(sha(fs.readFileSync(source)),memberSha);
    const run=spawnSync(process.env.VIBE2_BLENDER_BINARY,
      ['--background','--factory-startup','--disable-autoexec','--python-exit-code','1','--python',
        path.resolve('tools/vibe_mesh_audit.py'),'--','--input',source,'--output',audit,'--source-preview-dir',frames],
      {encoding:'utf8',timeout:180000,cwd:dir,env:{PATH:process.env.PATH,HOME:dir,TMPDIR:dir,LANG:'C.UTF-8',LIBGL_ALWAYS_SOFTWARE:'1'},maxBuffer:1<<20});
    assert.equal(run.status,0,String(run.stderr)+'\n'+String(run.stdout).slice(-2000));
    const measured=JSON.parse(fs.readFileSync(audit,'utf8'));
    const evidence=measured.sourcePreview;
    assert.equal(evidence.sourceSha256,memberSha);
    assert.equal(evidence.visualQualityApproved,false);
    assert.equal(evidence.registrationApproved,false);
    assert.ok(measured.triangles>0);
    assert.deepEqual(evidence.frames.map(f=>f.name),['front.png','rear.png','side.png']);
    for(const frame of evidence.frames){
      const png=fs.readFileSync(path.join(frames,frame.name));
      assert.equal(png.subarray(0,8).toString('hex'),'89504e470d0a1a0a');
      assert.equal(png.readUInt32BE(16),640);
      assert.equal(png.readUInt32BE(20),640);
      assert.equal(png.length,frame.bytes);
      assert.equal(sha(png),frame.sha256);
    }
    assert.ok(new Set(evidence.frames.map(f=>f.sha256)).size>1,'distinct camera views required');
    assert.equal(sha(fs.readFileSync(source)),memberSha);
    assert.equal(sha(fs.readFileSync(archive)),archiveSha);
  }finally{fs.rmSync(dir,{recursive:true,force:true});}
});

test('Mare asset ledger executes the existing game-local reference scanner and distinguishes scan failure from zero missing references', () => {
  const script=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const prefix=script.split('# 유틸: 원본의 형식')[0];
  assert.ok(prefix.includes('registry_audit'));
  const fixture=fs.mkdtempSync(path.join(os.tmpdir(),'mare-reference-scan-'));
  try{
    const scanner=path.join(fixture,'tools','devloop','asset_check.py');
    fs.mkdirSync(path.dirname(scanner),{recursive:true});
    fs.copyFileSync('roblox-games/mare-essentia/tools/devloop/asset_check.py',scanner);
    fs.mkdirSync(path.join(fixture,'src'),{recursive:true});
    fs.writeFileSync(path.join(fixture,'assets-registered.json'),JSON.stringify({assets:{'Town/house':{assetType:'Model'}}}));
    fs.writeFileSync(path.join(fixture,'default.project.json'),JSON.stringify({tree:{ReplicatedStorage:{MareAssets:{Town:{}}}}}));
    const source=path.join(fixture,'src','scene.luau');
    const run=()=>{
      const code="__file__='tools/devloop/assets_wanted.py'\n"+prefix+
        "\nprint(json.dumps({'audit':registry_audit,'counts':list(counts.groups()) if counts else None,'missing':missing}))";
      const result=spawnSync('python3',['-c',code,fixture],{encoding:'utf8',timeout:30000});
      assert.equal(result.status,0,result.stderr);
      return JSON.parse(result.stdout.trim());
    };
    fs.writeFileSync(source,'importedModel(parent, "Town", "house")\n');
    assert.equal(run().audit.state,'STATIC_SCAN_OK');
    assert.deepEqual(run().counts,['1','1','0']);
    fs.writeFileSync(source,'importedModel(parent, "Town", "absent")\n');
    assert.equal(run().audit.state,'MISSING_REFERENCES');
    assert.deepEqual(run().missing,[['scene.luau','Town/absent']]);
    fs.writeFileSync(path.join(fixture,'assets-registered.json'),JSON.stringify({assets:{
      'Town/house':{assetType:'Model'},'Town/roof':{assetType:'Model'},
      'Town/bench':{assetType:'Model'},'CardArt/one':{assetType:'Image'},'CardArt/two':{assetType:'Image'}
    }}));
    fs.writeFileSync(path.join(fixture,'src','AssetIds.luau'),'return { ["Town/bench"] = 123 }\n');
    fs.writeFileSync(source,'importedModel(parent, "Town", "house")\nlocal a=AssetIds["Town/roof"]\nlocal b=AssetIds["CardArt/" .. name]\n-- "Town/bench"\n');
    const evidence=run().audit.referenceEvidence;
    assert.equal(evidence.literalOrPlacementReferenceCount,2);
    assert.equal(evidence.dynamicPrefixCandidateCount,2);
    assert.equal(evidence.unresolvedReferenceCount,1);
    assert.deepEqual(evidence.dynamicPrefixes,['CardArt/']);
    assert.equal(evidence.groups.Town.unresolvedReferenceCount,1);
    assert.deepEqual(evidence.unresolvedReferenceKeys,['Town/bench']);
    const registryFile=path.join(fixture,'assets-registered.json');
    const registry=JSON.parse(fs.readFileSync(registryFile,'utf8'));
    for(const key of ['Castle/tower-base','Castle/tower-roof','Castle/gate','Interior/tablecloth','Interior/bookcase','Interior/chair','Interior/unused']){
      registry.assets[key]={assetType:'Model'};
    }
    fs.writeFileSync(registryFile,JSON.stringify(registry));
    fs.writeFileSync(path.join(fixture,'default.project.json'),JSON.stringify({tree:{ReplicatedStorage:{MareAssets:{Town:{},Castle:{},Interior:{}}}}}));
    fs.writeFileSync(path.join(fixture,'src','PortScene.luau'),'stack("Castle", {"tower-base", "tower-roof"}, 10, 0, 0)\nlocal TITLE_ICONS = {\n  {"시설", "Castle", "gate"},\n}\nimportedModel(parent, "Interior", if tavern then "tablecloth" elseif school then "bookcase" else "chair", pos, 4, false)\n-- stack("Interior", {"unused"}, 5, 0, 0)\nlocal unrelated={"시설", "Interior", "unused"}\n');
    const detail=run().audit.referenceEvidence;
    assert.equal(detail.literalOrPlacementReferenceCount,8);
    assert.equal(detail.dynamicPrefixCandidateCount,2);
    assert.equal(detail.unresolvedReferenceCount,2);
    assert.deepEqual(detail.unresolvedReferenceKeys,['Interior/unused','Town/bench']);
    assert.equal(detail.groups.Castle.unresolvedReferenceCount,0);
    fs.unlinkSync(scanner);
    const failed=run();
    assert.equal(failed.audit.state,'SCAN_ERROR');
    assert.equal(failed.audit.nativeRuntimeVerified,false);
    assert.equal(failed.counts,null);
  }finally{fs.rmSync(fixture,{recursive:true,force:true});}
});


test('실제 Blender: 보관 기모노 원본·착용 데이터·색상 해시 확인 및 3방향 검수', {skip:!process.env.VIBE2_BLENDER_BINARY&&'Blender 실행 파일 없음',timeout:240000},()=>{
  const source=path.resolve('roblox-games/mare-essentia/assets/inbox-hold/People/mindfront_kimono.obj');
  const proof=JSON.parse(fs.readFileSync(source+'.license.json','utf8'));
  const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'mare-held-clothing-'));
  const before=sha(fs.readFileSync(source));
  try{
    const frames=path.join(dir,'frames'), audit=path.join(dir,'audit.json');
    const run=(extra=[])=>spawnSync(process.env.VIBE2_BLENDER_BINARY,['--background','--factory-startup','--disable-autoexec','--python-exit-code','1','--python',path.resolve('tools/vibe_mesh_audit.py'),'--','--input',source,'--output',audit,'--source-preview-dir',frames,...extra],{encoding:'utf8',timeout:180000,cwd:dir,env:{PATH:process.env.PATH,HOME:dir,TMPDIR:dir,LANG:'C.UTF-8',LIBGL_ALWAYS_SOFTWARE:'1'},maxBuffer:1<<20});
    const result=run(); assert.equal(result.status,0,result.stderr+'\\n'+result.stdout.slice(-2000));
    const m=JSON.parse(fs.readFileSync(audit,'utf8')); const e=m.sourcePreview;
    assert.equal(m.triangles,5537); assert.equal(e.sourceSha256,before);
    assert.equal(e.heldClothing.colorSha256,sha(fs.readFileSync(path.join(path.dirname(source),proof.colorImageCandidate.file))));
    assert.equal(e.heldClothing.fitSha256,sha(fs.readFileSync(source.replace(/\\.obj$/,'.mhclo'))));
    assert.equal(e.heldClothing.r15FitVerified,false); assert.equal(e.registrationApproved,false); assert.equal(e.visualQualityApproved,false);
    assert.deepEqual(e.frames.map(f=>f.name),['front.png','rear.png','side.png']);
    for(const f of e.frames) assert.equal(sha(fs.readFileSync(path.join(frames,f.name))),f.sha256);
    assert.ok(new Set(e.frames.map(f=>f.sha256)).size>1);
    const candidate=path.join(dir,'candidate.glb'); assert.notEqual(run(['--candidate-output',candidate]).status,0); assert.equal(fs.existsSync(candidate),false);
    assert.equal(sha(fs.readFileSync(source)),before);
  }finally{fs.rmSync(dir,{recursive:true,force:true});}
});
