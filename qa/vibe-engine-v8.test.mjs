// [바이브 엔진 v8] 렌더링·리깅·메쉬 제작 돕기 (2026-11-29 오너: "렌더링이나 리깅 메쉬 등등 제작에 도움되는 엔진 코드 … 모두 적용")
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
const rd = (p) => fs.readFileSync(p, 'utf8');
const tool = rd('tools/devloop/glb_tool.py');
const hasNumpy = spawnSync('python3', ['-c', 'import numpy']).status === 0;

test('메쉬: 입고 검사·고장 찾기·자동 손질·휴대폰판·색 빠짐', () => {
  for (const k of ['def inspect(', 'def mesh_faults(', '"floatingBits"', '"flippedEdges"', 'def fix(', 'def mobile(', '색 없는 흰 재질', '하얗게 빠짐']) assert.ok(tool.includes(k), k);
  // 게임 코드 안 건드림, 원점 고침은 감싸는 뿌리 노드(메쉬 점은 그대로)
  assert.match(tool, /"name": "MareRoot"/);
});

test('리깅: 뼈 이름 변환·리그 검사·애니 검사·발 미끄럼·관절 꺾임', () => {
  for (const k of ['def rename_bones(', 'R15_MAP', 'ANIMAL_MAP', '"unbound"', '"over4"', 'windupShort', 'peak < 0.45', '"sliding"', '"reversed"']) assert.ok(tool.includes(k), k);
  assert.match(tool, /originalName/); // 원래 이름 기록
});

test('렌더링: 미리보기·움짤·60스터드·전후 비교 / 정리: 무게표·입고 보고', () => {
  const pv = rd('tools/devloop/glb_preview.py');
  for (const k of ['def sheet(', 'def gifs(', 'def far(', 'def compare(']) assert.ok(pv.includes(k), k);
  assert.match(rd('tools/devloop/glb_render.mjs'), /60 \* 0\.28/);
  assert.match(tool, /def budget\(/);
  const inbox = rd('tools/devloop/dropbox_inbox.py');
  assert.match(inbox, /glb_tool\.inspect\(t\.name, kind\)/);
  assert.match(inbox, /검사기 자체 오류로 오너 업로드를 막지 않는다/);
});

test('실제 모델로 검사(numpy 있을 때)', { skip: !hasNumpy }, () => {
  const r = spawnSync('python3', ['tools/devloop/glb_tool.py', 'inspect', 'roblox-games/mare-essentia/assets/animals/cat.glb', '--json']);
  const rep = JSON.parse(r.stdout.toString());
  assert.equal(rep.kind, 'Animals');
  assert.ok(rep.tris > 100);
  assert.ok(rep.anims.some((a) => a.name === 'walk'));
});


test('정밀 가공: 승인 강철 원본 실제 UV·PBR·형상 보존, 미검증 등록 차단', { skip: !hasNumpy || spawnSync('python3', ['-c', 'import PIL']).status !== 0 }, () => {
  const game = 'roblox-games/mare-essentia';
  const original = game + '/assets/people/cc0_metal_armor.glb';
  const dir = fs.mkdtempSync(game + '/assets/inbox-hold/refine-test-');
  const out = dir + '/test.glb';
  const run = (...args) => spawnSync('python3', ['tools/devloop/glb_tool.py', ...args], {encoding:'utf8'});
  try {
    const r = run('refine', original, '-o', out, '--game', game, '--materials', '0:steel');
    assert.equal(r.status, 0, r.stderr + r.stdout);
    const proof = JSON.parse(r.stdout);
    assert.equal(proof.triangles, 584);
    assert.equal(proof.uvAddedPrimitives, 1);
    assert.equal(proof.registrationStatus, 'HOLD_VISUAL_FIT_QA');
    assert.equal(proof.materials[0].maps, 3);
    const bytes = fs.readFileSync(out);
    const gltf = JSON.parse(bytes.subarray(20,20+bytes.readUInt32LE(12)).toString());
    assert.equal(gltf.images.length, 3);
    assert.ok(gltf.meshes[0].primitives[0].attributes.TEXCOORD_0 >= 0);
    assert.notEqual(run('refine', original, '-o', out, '--materials', '0:steel').status, 0);
    assert.notEqual(run('refine', original, '-o', original, '--materials', '0:steel').status, 0);
    assert.notEqual(run('refine', original, '-o', dir+'/bad.glb', '--materials', '0:unknown').status, 0);
    assert.match(rd('tools/devloop/register_asset.py'), /MODEL_REFINEMENT_VISUAL_FIT_REVIEW_REQUIRED/);
  } finally { fs.rmSync(dir, {recursive:true,force:true}); }
});

test('후보 자동 제작: 같은 가공 바이트의 12각도 렌더 중복 제거', () => {
 const script=[
  'import ast,hashlib,json,os,shutil,subprocess,sys,tempfile,types',
  'from pathlib import Path',
  'tree=ast.parse(Path("tools/devloop/glb_preview.py").read_text(encoding="utf-8"))',
  'ns={"Path":Path,"hashlib":hashlib,"json":json,"tempfile":tempfile,"shutil":shutil,"subprocess":subprocess,"QUALITY_VIEWS":",".join(str(i) for i in range(12))}',
  'exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in ("improve","quality_result")],type_ignores=[]),"preview","exec"),ns)',
  'class Shot:',
  '    def __enter__(self): return self',
  '    def __exit__(self,*args): pass',
  '    def convert(self,mode): return self',
  'sys.modules["PIL"]=types.SimpleNamespace(Image=types.SimpleNamespace(open=lambda p:Shot()))',
  'sha=lambda data:hashlib.sha256(data).hexdigest()',
  'with tempfile.TemporaryDirectory() as temp:',
  '    game=Path(temp); hold=game/"assets/inbox-hold"; hold.mkdir(parents=True); src=game/"source.glb"; src.write_bytes(b"original"); out=hold/"candidate.glb"',
  '    variants=iter([b"same",b"same",b"distinct"]); renders=[]',
  '    def refine(src,candidate,*args,**kwargs):',
  '        data=next(variants); candidate.write_bytes(data); return {"originalFiles":[{"sha256":sha(src.read_bytes())}],"sourceSha256":sha(data)}',
  '    def render(path,dest,*args):',
  '        renders.append(path); return {"views":[str(Path(dest)/("view_"+str(i)+".png")) for i in range(12)]}',
  '    sys.modules["glb_tool"]=types.SimpleNamespace(approved_original=lambda src,game:(src.read_bytes(),{"sha256":sha(src.read_bytes())},None),refine=refine)',
  '    ns.update(render=render,quality_view=lambda a,b:{"safe":True,"gain":-1,"silhouetteIoU":1.0})',
  '    report=ns["improve"](src,out,game,{"0":"steel"},rounds=3)',
  '    assert len(renders)==3 and len(report["attempts"])==3,report',
  '    assert report["attempts"][1]["duplicateCandidateSha256"]==sha(b"same"),report',
  '    assert "candidateSha256" not in report["attempts"][1] and report["decision"]=="KEEP_ORIGINAL",report',
  '    assert src.read_bytes()==b"original" and not out.exists()'
 ].join('\n');
 const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:10000});
 assert.equal(r.status,0,r.stderr+r.stdout);
});

test('정밀 가공 소재 9종 및 전후 12각도 비교 연결', () => {
  for (const k of ['steel','brass','wood','leather','fabric','skin','stone','fur','scale']) assert.ok(tool.includes('"'+k+'": ('));
  assert.match(tool, /def refine\(/);
  assert.match(rd('tools/devloop/glb_preview.py'), /len\(ra\.get\("views", \[\]\)\) != 12/);
});


test('형태 보정: 기존 정점 이동 제한·경계 보존·면 방향 및 개선 점수', {skip: !hasNumpy}, () => {
  const r = spawnSync('python3',['-c', 
    'import sys; sys.path.insert(0,"tools/devloop"); import glb_tool as g; import numpy as n\n'+
    'p=n.array([[x,y,0.03 if x==2 and y==2 else 0.] for y in range(5) for x in range(5)],float)\n'+
    'p[:,2]+=0.04*(p[:,0]+p[:,1]); t=n.array([[a,a+1,a+5] if k==0 else [a+1,a+6,a+5] for y in range(4) for x in range(4) for a in [y*5+x] for k in range(2)])\n'+
    'norm=n.tile([0.,0.,1.],(25,1)); q,m,r=g.smooth_surface(p,norm,t,.2,3)\n'+
    'assert r["movedVertices"]>0 and r["energyAfter"]<r["energyBefore"],r\n'+
    'assert r["maxRelativeDisplacement"]<=.00500001,r\n'+
    'edge=[i for i in range(25) if i//5 in (0,4) or i%5 in (0,4)]; assert n.array_equal(q[edge],p[edge]); assert n.array_equal(m[edge],norm[edge])\n'+
    'assert n.isfinite(q).all() and n.isfinite(m).all(); print(r)'], {encoding:'utf8'});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('모바일 경량화: 연결된 점만 병합·UV 경계·스킨 보호·원본 덮어쓰기 차단', {skip: !hasNumpy}, () => {
  const r = spawnSync('python3',['-c',
    'import sys,tempfile,pathlib,json,struct; sys.path.insert(0,"tools/devloop"); import glb_tool as g; import numpy as n\n'+
    'j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}; raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4); b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)\n'+
    'N=101; p=n.array([[x/(N-1),y/(N-1),0.] for y in range(N) for x in range(N)],float); norm=n.tile([0.,0.,1.],(len(p),1)); t=n.array([[a,a+1,a+N] if k==0 else [a+1,a+N+1,a+N] for y in range(N-1) for x in range(N-1) for a in [y*N+x] for k in range(2)])\n'+
    'uv=p[:,:2]*.1; attrs={"POSITION":b.add_accessor(p,5126,"VEC3",34962,True),"NORMAL":b.add_accessor(norm,5126,"VEC3",34962),"TEXCOORD_0":b.add_accessor(uv,5126,"VEC2",34962)}; b.j["meshes"][0]["primitives"]=[{"attributes":attrs,"indices":b.add_accessor(t.reshape(-1),5123,"SCALAR",34963)}]\n'+
    'with tempfile.TemporaryDirectory() as d:\n'+
    ' a=pathlib.Path(d)/"src.glb"; o=pathlib.Path(d)/"out.glb"; a.write_bytes(b.to_bytes()); original=a.read_bytes(); notes=g.mobile(a,o,.65); q=g.Glb.load(o); v,f,_=g.mesh_world_geometry(q,g.Scene(q)); print(notes,len(f)); assert a.read_bytes()==original; assert 0<len(f)<len(t); assert n.allclose(v.min(0),[0,0,0]) and n.allclose(v.max(0),[1,1,0]); assert g.mesh_faults(v,f)["pieces"]==1; assert g.mesh_faults(v,f)["flippedEdges"]==0\n'+
    ' try: g.mobile(a,a,.5); assert False\n'+
    ' except ValueError: pass\n'], {encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('무손실 정리: 미사용 접근자·뷰 제거, 공유 메시·스킨·애니·희소·이미지 바이트 유지', {skip: !hasNumpy}, () => {
  const r = spawnSync('python3',['-c',
    'import sys,json,struct; sys.path.insert(0,"tools/devloop"); import glb_tool as g; import numpy as n\n'+
    'j={"asset":{"version":"2.0"},"buffers":[{"byteLength":0}]}; raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4); b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)\n'+
    'unused=b.add_accessor(n.zeros((100,3)),5126,"VEC3"); pos=b.add_accessor(n.array([[0,0,0],[1,0,0],[0,1,0]]),5126,"VEC3"); idx=b.add_accessor(n.array([0,1,2]),5123,"SCALAR"); ib=b.add_accessor(n.eye(4).reshape(1,16),5126,"MAT4"); times=b.add_accessor(n.array([0.,1.]),5126,"SCALAR"); vals=b.add_accessor(n.ones((2,3)),5126,"VEC3"); si=b.add_view(bytes([0])); sv=b.add_view(struct.pack("<fff",1,2,3)); b.j["accessors"][pos]["sparse"]={"count":1,"indices":{"bufferView":si,"componentType":5121},"values":{"bufferView":sv}}; image=b.add_view(b"test-image-byte-proof")\n'+
    'b.j.update({"meshes":[{"primitives":[{"attributes":{"POSITION":pos},"indices":idx},{"attributes":{"POSITION":pos},"indices":idx}]}],"skins":[{"inverseBindMatrices":ib,"joints":[0]}],"animations":[{"samplers":[{"input":times,"output":vals}],"channels":[]}],"images":[{"bufferView":image,"mimeType":"image/png"}]}); old=b.to_bytes(); evidence=[b.view_bytes(i) for i in range(1,len(b.j["bufferViews"]))]; assert b.compact(); new=b.to_bytes(); assert len(new)<len(old); assert len(b.j["accessors"])==5; assert b.j["meshes"][0]["primitives"][0]["attributes"]==b.j["meshes"][0]["primitives"][1]["attributes"]; assert [b.view_bytes(i) for i in range(len(b.j["bufferViews"]))]==evidence; assert b.j["skins"][0]["inverseBindMatrices"]==2; assert b.j["animations"][0]["samplers"][0]=={"input":3,"output":4}; assert b.j["accessors"][0]["sparse"]["indices"]["bufferView"]==5; assert b.view_bytes(b.j["images"][0]["bufferView"])==b"test-image-byte-proof"; b.j["extensionsUsed"]=["EXT_meshopt_compression"]; old=b.to_bytes(); assert not b.compact(); assert old==b.to_bytes()'], {encoding:'utf8'});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('시각 수치 반복: 물체만 비교·암전/잘림/실루엣 손실 방지·12각도 선택', {skip: !hasNumpy || spawnSync('python3',['-c','import PIL']).status!==0}, () => {
  const r=spawnSync('python3',['-c',
    'import sys; sys.path.insert(0,"tools/devloop"); import glb_preview as g; import numpy as n; from PIL import Image\n'+
    'a=n.zeros((96,96,4),dtype=n.uint8); a[12:84,12:84,:3]=128; a[12:84,12:84,3]=255; b=a.copy(); yy,xx=n.indices((72,72)); b[12:84,12:84,:3]=(128+12*n.sin(xx*.8)+8*n.sin(yy*.7)).astype(n.uint8)[:,:,None]\n'+
    'view=lambda x,y:g.quality_view(Image.fromarray(x),Image.fromarray(y)); row=view(a,b); assert row["safe"] and row["gain"]>0,row; assert g.quality_result([row]*12)["eligible"]\n'+
    'dark=b.copy(); dark[12:84,12:84,:3]=0; assert not view(a,dark)["safe"]; cut=b.copy(); cut[12:84,12:36,3]=0; assert not view(a,cut)["safe"]; assert not g.quality_result([row]*11+[view(a,dark)])["eligible"]; assert not g.quality_result([view(a,a)]*12)["eligible"]\n'+
    'clip=b.copy(); clip[0,0,3]=255\n'+
    'try: view(a,clip); assert False\n'+
    'except ValueError: pass\n'+
    'try: g.quality_result([row]*11); assert False\n'+
    'except ValueError: pass\n'],{encoding:'utf8'});
  assert.equal(r.status,0,r.stderr+r.stdout);
  assert.match(rd('tools/devloop/glb_render.mjs'), /--quality/);
  assert.match(rd('tools/devloop/glb_preview.py'), /glb_tool\.refine\(src, candidate/);
  assert.match(rd('tools/devloop/glb_preview.py'), /KEEP_ORIGINAL/);
});


test('시각 비교: 비정상 점수 및 실루엣 손실은 선택 후보가 될 수 없다',()=>{
 const script=[
  'import sys; sys.path.insert(0,"tools/devloop"); import glb_preview as g',
  'good={"safe":True,"gain":1.0,"silhouetteIoU":0.99}',
  'assert g.quality_result([good]*12)["eligible"] is True',
  'assert g.quality_result([good]*11+[dict(good,silhouetteIoU=0.96)])["eligible"] is False',
  'assert g.quality_result([good]*11+[dict(good,gain=-3.01)])["eligible"] is False',
  'for invalid in [dict(good,gain=float("nan")),dict(good,gain=float("inf")),dict(good,gain=True),dict(good,safe="true"),dict(good,silhouetteIoU=1.1),dict(good,silhouetteIoU=float("nan"))]:',
  '    try: g.quality_result([good]*11+[invalid])',
  '    except ValueError: continue',
  '    raise AssertionError(invalid)',
  'print("QUALITY_EVIDENCE_FIXTURES=9")'
 ].join('\n');
 const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:10000});
 assert.equal(r.status,0,r.stderr+r.stdout);
 assert.match(r.stdout,/QUALITY_EVIDENCE_FIXTURES=9/);
});

test('선택 후보 검토 증빙: 전후 12각도 이미지·검토판·미승인 양식과 해시 유지', {skip: !hasNumpy || spawnSync('python3',['-c','import PIL']).status!==0}, () => {
  const r=spawnSync('python3',['-c',
    'import sys,tempfile,pathlib,hashlib; sys.path.insert(0,"tools/devloop"); import glb_preview as g; from PIL import Image\n'+
    'a=Image.new("RGBA",(32,32),(120,80,50,255)); b=Image.new("RGBA",(32,32),(130,90,60,255))\n'+
    'with tempfile.TemporaryDirectory() as d:\n'+
    ' p=pathlib.Path(d)/"review"; e=g.write_quality_review(p,[a]*12,[b]*12,"a"*64,"b"*64); assert len(e["views"])==12 and e["nativeVisualQa"]=="UNVERIFIED"; assert all(hashlib.sha256((p/v["file"]).read_bytes()).hexdigest()==v["sha256"] for v in e["views"]); assert hashlib.sha256((p/"review_sheet.png").read_bytes()).hexdigest()==e["sheetSha256"]; text=(p/"REVIEW.md").read_text(); assert text.count("| compare_")==12 and "✅" not in text; assert len(list(p.glob("compare_*.png")))==12\n'+
    ' try: g.write_quality_review(p,[a]*12,[b]*12,"a"*64,"b"*64); assert False\n'+
    ' except FileExistsError: pass\n'],{encoding:'utf8'});
  assert.equal(r.status,0,r.stderr+r.stdout);
  assert.match(rd('tools/devloop/glb_preview.py'), /from studio_report import review_sheet/);
  assert.match(rd('tools/devloop/register_asset.py'), /MODEL_REFINEMENT_VISUAL_FIT_REVIEW_REQUIRED/);
});


test('강화 모델 사진 검토: 개별 답과 증빙 해시 요구, 일괄 승인 및 변조 거부', {skip: !hasNumpy || spawnSync('python3',['-c','import PIL']).status!==0}, () => {
  const r=spawnSync('python3',['-c',
    'import sys,tempfile,pathlib,hashlib,json; sys.path.insert(0,"tools/devloop"); import glb_preview as g,review_answer as a; from PIL import Image\n'+
    'with tempfile.TemporaryDirectory() as d:\n'+
    ' p=pathlib.Path(d)/"model.glb"; p.write_bytes(b"fixture"); h=hashlib.sha256(p.read_bytes()).hexdigest(); s="a"*64; folder=pathlib.Path(str(p)+".review"); im=Image.new("RGBA",(32,32),(120,80,50,255)); e=g.write_quality_review(folder,[im]*12,[im]*12,s,h); e["folder"]=folder.name\n'+
    ' report={"decision":"NUMERIC_CANDIDATE_ONLY","selected":h,"sourceSha256":s,"reviewEvidence":e}; proof={"sourceSha256":h,"originalFiles":[{"sha256":s}],"visualComparison":{"candidateSha256":h,"sourceSha256":s,"status":"NUMERIC_CANDIDATE_ONLY","reviewEvidence":e}}\n'+
    ' pathlib.Path(str(p)+".quality.json").write_text(json.dumps(report)); pathlib.Path(str(p)+".license.json").write_text(json.dumps(proof)); args=[str(folder)]; answers=sum([["--answer","compare_"+v["view"]+"=예"] for v in e["views"]],[]); before=(folder/"REVIEW.md").read_bytes()\n'+
    ' assert a.main(args+["--all-yes"])==1; assert a.main(args+answers[:-2])==1; assert (folder/"REVIEW.md").read_bytes()==before; assert a.main(args+answers)==0; assert (folder/"REVIEW.md").read_text().count("✅ 예")==12\n'+
    ' approved=(folder/"REVIEW.md").read_bytes(); assert a.main(args+["--check-approved"])==0; assert (folder/"REVIEW.md").read_bytes()==approved; assert a.main(args+["--check-approved","--all-yes"])==1\n'+
    ' (folder/"REVIEW.md").write_bytes(before); assert a.main(args+["--check-approved"])==1; (folder/"REVIEW.md").write_bytes(approved.replace("✅ 예".encode(),"❌ 아니오".encode(),1)); assert a.main(args+["--check-approved"])==1; (folder/"REVIEW.md").write_bytes(approved)\n'+
    ' photo=folder/e["views"][0]["file"]; photo.write_bytes(b"tampered"); assert a.main(args+answers)==1; assert a.main(args+["--check-approved"])==1; assert (folder/"REVIEW.md").read_bytes()==approved\n'],{encoding:'utf8'});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('강화 자산 등록 전 기존 등록기: 범위 외 후보와 증빙 없는 후보 거부, 원본 불변', {skip: !hasNumpy}, () => {
  const r=spawnSync('python3',['-c',
    'import sys,tempfile,pathlib,subprocess; root=pathlib.Path.cwd(); script=root/"tools/devloop/register_asset.py"\n'+
    'with tempfile.TemporaryDirectory(dir=root) as d:\n'+
    ' game=pathlib.Path(d); hold=game/"assets/inbox-hold"; hold.mkdir(parents=True); candidate=hold/"candidate.glb"; candidate.write_bytes(b"unverified"); outside=game/"original.glb"; outside.write_bytes(b"original")\n'+
    ' run=lambda p: subprocess.run([sys.executable,str(script),str(game),"--refined-private-check",str(p)],capture_output=True,text=True)\n'+
    ' x=run(outside); assert x.returncode!=0 and "REFINED_PRIVATE_HOLD_PATH_REQUIRED" in x.stderr,x.stderr; x=run(candidate); assert x.returncode!=0 and "PREFLIGHT=REJECTED" in x.stderr,x.stderr; assert candidate.read_bytes()==b"unverified" and outside.read_bytes()==b"original"\n'+
    ' link=hold/"linked.glb"; link.symlink_to(outside); x=run(link); assert x.returncode!=0 and "REFINED_PRIVATE_HOLD_PATH_REQUIRED" in x.stderr,x.stderr\n'],{encoding:'utf8'});
  assert.equal(r.status,0,r.stderr+r.stdout);
  const registrar=rd('tools/devloop/register_asset.py');
  assert.match(registrar,/quality_result\(attempt\["views"\]\)/);
  assert.match(registrar,/review\(\[str\(p\) \+ "\.review", "--check-approved"\]\)/);
  assert.match(registrar,/REGISTRATION=UNVERIFIED; NATIVE_QA=UNVERIFIED/);
});


test('강화 등록기: 실제 GLB와 승인 원본, 개별 답 증빙이 맞을 때만 읽기 전용 통과', {skip: !hasNumpy || spawnSync('python3',['-c','import PIL']).status!==0}, () => {
  const r=spawnSync('python3',['-c',
    'import sys,tempfile,pathlib,subprocess,hashlib,json,struct; sys.path.insert(0,"tools/devloop"); import glb_tool as g,glb_preview as v,review_answer as a; import numpy as n; from PIL import Image; root=pathlib.Path.cwd(); script=root/"tools/devloop/register_asset.py"\n'+
    'j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}; raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4); b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw); pos=b.add_accessor(n.array([[0.,0.,0.],[1.,0.,0.],[0.,1.,0.]]),5126,"VEC3",34962,True); idx=b.add_accessor(n.array([0,1,2]),5123,"SCALAR",34963); b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":pos},"indices":idx}]; original=b.to_bytes(); b.j["asset"]["generator"]="candidate fixture"; candidate=b.to_bytes(); sha=lambda data:hashlib.sha256(data).hexdigest(); s,h=sha(original),sha(candidate)\n'+
    'with tempfile.TemporaryDirectory(dir=root) as d:\n'+
    ' game=pathlib.Path(d); hold=game/"assets/inbox-hold"; hold.mkdir(parents=True); naval=game/"assets/naval"; naval.mkdir(); parent=naval/"galleon-v5.glb"; parent.write_bytes(original); p=hold/"candidate.glb"; p.write_bytes(candidate); rel=str(parent.relative_to(root)); pp={"license":"PROJECT_ORIGINAL_ART","author":"fixture","source":"original fixture","sourceSha256":s,"shipBlueprintId":"galleon","variant":"full"}; pathlib.Path(str(parent)+".license.json").write_text(json.dumps(pp)); reg={"assets":{"Naval/galleon-v5":{**pp,"source":rel,"assetType":"Model","assetId":"1","usePermissionGranted":True}}}; (game/"assets-registered.json").write_text(json.dumps(reg)); proof={**pp,"sourceSha256":h,"derived":True,"triangles":1,"originalFiles":[{"repositoryPath":rel,"assetKey":"Naval/galleon-v5","license":pp["license"],"sha256":s,"gitBlobSha1":hashlib.sha1(("blob %d"+chr(0)).encode()%len(original)+original).hexdigest()}]}\n'+
    ' im=n.zeros((96,96,4),dtype=n.uint8); im[12:84,12:84,:3]=128; im[12:84,12:84,3]=255; after=im.copy(); yy,xx=n.indices((72,72)); after[12:84,12:84,:3]=(128+12*n.sin(xx*.8)+8*n.sin(yy*.7)).astype(n.uint8)[:,:,None]; A,B=Image.fromarray(im),Image.fromarray(after); angles=v.QUALITY_VIEWS.split(","); rows=[{"view":k,**v.quality_view(A,B)} for k in angles]; score=v.quality_result(rows); assert score["eligible"]; folder=pathlib.Path(str(p)+".review"); e=v.write_quality_review(folder,[A]*12,[B]*12,s,h); e["folder"]=folder.name; report={"sourceSha256":s,"selected":h,"decision":"NUMERIC_CANDIDATE_ONLY","reviewEvidence":e,"attempts":[{"candidateSha256":h,"views":rows,**score}]}; proof["visualComparison"]={"sourceSha256":s,"candidateSha256":h,"status":"NUMERIC_CANDIDATE_ONLY","reviewEvidence":e,**score}; pathlib.Path(str(p)+".quality.json").write_text(json.dumps(report)); pathlib.Path(str(p)+".license.json").write_text(json.dumps(proof)); run=lambda:subprocess.run([sys.executable,str(script),str(game),"--refined-private-check",str(p)],capture_output=True,text=True)\n'+
    ' x=run(); assert x.returncode!=0 and "MODEL_REFINEMENT_VISUAL_FIT_REVIEW_REQUIRED" in x.stderr,x.stderr+x.stdout; assert a.main([str(folder)]+sum([["--answer","compare_"+k+"=예"] for k in angles],[]))==0; x=run(); assert x.returncode==0 and "REGISTRATION=UNVERIFIED" in x.stdout,x.stderr+x.stdout; assert parent.read_bytes()==original and p.read_bytes()==candidate and json.loads((game/"assets-registered.json").read_text())==reg; (naval/"duplicate.glb").write_bytes(candidate); x=run(); assert x.returncode!=0 and "REFINED_PRIVATE_DUPLICATE_SOURCE" in x.stderr,x.stderr+x.stdout; (naval/"duplicate.glb").unlink()\n'+
    ' from unittest.mock import patch; built=game/"built.glb"; built.write_bytes(candidate); pathlib.Path(str(built)+".license.json").write_text(json.dumps({"variant":"full","shipBlueprintId":"galleon","parentAsset":parent.name,"parentSha256":s,"approvedReferenceSha256":s,"referenceComparisonVerified":True,"derived":True,"sourceSha256":h,"license":"PROJECT_ORIGINAL_ART","triangles":1,"source":"producer fixture"})); staged=hold/"refit.glb"\n'+
    ' def fixture_render(model,dest,*flags):\n'+
    '  paths=[pathlib.Path(dest)/("view_"+k+".png") for k in angles]; [((A if pathlib.Path(model)==parent else B).save(q)) for q in paths]; return {"views":[str(q) for q in paths]}\n'+
    ' with patch.object(v,"render",fixture_render): assert v.compare(parent,built,staged,True,game)==str(staged)\n'+
    ' trials=[]; strengths=(.45,.65,.85,1.0)\n'+
    ' for i,strength in enumerate(strengths):\n'+
    '  model=game/("trial%d.glb"%i); obj=g.Glb(candidate); obj.j["asset"]["generator"]="surface trial %d"%i; model.write_bytes(obj.to_bytes()); meta=json.loads(pathlib.Path(str(built)+".license.json").read_text()); meta.update({"sourceSha256":sha(model.read_bytes()),"surfaceStrength":strength,"cannon":"basic","plating":0}); pathlib.Path(str(model)+".license.json").write_text(json.dumps(meta)); trials.append(model)\n'+
    ' def trial_render(model,dest,*flags):\n'+
    '  paths=[pathlib.Path(dest)/("view_"+k+".png") for k in angles]; img=B if pathlib.Path(model)==trials[1] else A; [img.save(q) for q in paths]; return {"views":[str(q) for q in paths]}\n'+
    ' winner=hold/"refit-best.glb"\n'+
    ' with patch.object(v,"render",side_effect=trial_render) as shots: assert v.compare(parent,trials[0],winner,True,game,trials[1:])==str(winner); assert shots.call_count==5\n'+
    ' result=json.loads(pathlib.Path(str(winner)+".quality.json").read_text()); assert len(result["attempts"])==4 and result["selected"]==sha(trials[1].read_bytes()) and winner.read_bytes()==trials[1].read_bytes(); assert json.loads(pathlib.Path(str(winner)+".license.json").read_text())["surfaceStrength"]==.65; assert parent.read_bytes()==original\n'+
    ' try: v.compare(parent,trials[0],hold/"partial.glb",True,game,trials[1:3]); assert False\n'+
    ' except ValueError: pass\n'+
    ' rejected=hold/"refit-rejected.glb"\n'+
    ' def unchanged_render(model,dest,*flags):\n'+
    '  paths=[pathlib.Path(dest)/("view_"+k+".png") for k in angles]; [A.save(q) for q in paths]; return {"views":[str(q) for q in paths]}\n'+
    ' with patch.object(v,"render",unchanged_render): assert v.compare(parent,built,rejected,True,game) is None\n'+
    ' diag=pathlib.Path(str(rejected)+".diagnostic"); rr=json.loads(pathlib.Path(str(rejected)+".quality.json").read_text()); de=rr["diagnosticEvidence"]; assert rr["selected"] is None and rr["decision"]=="KEEP_ORIGINAL" and rr["rejectionReasons"]["meanGainBelowMinimum"] is True; assert de["scope"]=="REJECTED_CANDIDATE_DIAGNOSTIC_ONLY" and len(de["views"])==12 and all(sha((diag/q["file"]).read_bytes())==q["sha256"] for q in de["views"]); assert sha((diag/"review_sheet.png").read_bytes())==de["sheetSha256"] and not (diag/"REVIEW.md").exists(); assert (diag/"DIAGNOSTIC.txt").is_file() and not rejected.exists() and not pathlib.Path(str(rejected)+".license.json").exists() and not pathlib.Path(str(rejected)+".review").exists()\n'+
    " def repair_build(command,env,check,timeout):\n"+
    "  trial=pathlib.Path(env[\"MARE_V5_BUILD_DIR\"])/\"models\"/\"galleon-refit-basic-p0.glb\"; trial.parent.mkdir(parents=True); obj=g.Glb(candidate); obj.j[\"asset\"][\"generator\"]=\"repair fixture \"+command[command.index(\"--repair-round\")+1]; trial.write_bytes(obj.to_bytes()); meta=json.loads(pathlib.Path(str(trials[0])+\".license.json\").read_text()); meta.update({\"sourceSha256\":sha(trial.read_bytes()),\"surfaceStrength\":float(command[command.index(\"--surface-strength\")+1]),\"repairRound\":int(command[command.index(\"--repair-round\")+1]),\"repairCauses\":sorted(command[i+1] for i,c in enumerate(command) if c==\"--repair-cause\")}); pathlib.Path(str(trial)+\".license.json\").write_text(json.dumps(meta))\n"+
    " def repair_render(model,dest,*flags):\n"+
    "  paths=[pathlib.Path(dest)/(\"view_\"+k+\".png\") for k in angles]; img=B if \"repair-build-\" in str(model) else A; [img.save(q) for q in paths]; return {\"views\":[str(q) for q in paths]}\n"+
    " with patch.dict(v.os.environ,{\"MARE_REFIT_MATERIAL_CANDIDATES\":str(game)}), patch.object(v,\"render\",side_effect=repair_render) as shots, patch.object(v.subprocess,\"run\",side_effect=repair_build) as builds:\n"+
    "  fixed=hold/\"auto-fixed.glb\"; assert v.compare(parent,trials[0],fixed,True,game,trials[1:],3)==str(fixed); assert shots.call_count==6 and builds.call_count==1; r=json.loads(pathlib.Path(str(fixed)+\".quality.json\").read_text()); assert r[\"repairStop\"]==\"QUALIFIED\" and len(r[\"attempts\"])==5 and r[\"repairHistory\"][0][\"causes\"]==[\"LOW_MEAN_GAIN\"] and r[\"repairHistory\"][0][\"improved\"] is True; assert r[\"selected\"]==sha(fixed.read_bytes()) and r[\"nativeVisualQa\"]==\"UNVERIFIED\"\n"+
    " with patch.dict(v.os.environ,{\"MARE_REFIT_MATERIAL_CANDIDATES\":str(game)}), patch.object(v,\"render\",side_effect=unchanged_render) as shots, patch.object(v.subprocess,\"run\",side_effect=repair_build) as builds:\n"+
    "  failed=hold/\"auto-stalled.glb\"; assert v.compare(parent,trials[0],failed,True,game,trials[1:],3) is None; assert shots.call_count==6 and builds.call_count==1; r=json.loads(pathlib.Path(str(failed)+\".quality.json\").read_text()); assert r[\"repairStop\"]==\"NO_IMPROVEMENT\" and r[\"repairHistory\"][0][\"improved\"] is False and not failed.exists()\n"+
    " with patch.object(v,\"render\",side_effect=trial_render) as shots, patch.object(v.subprocess,\"run\") as builds:\n"+
    "  passed=hold/\"auto-initial.glb\"; assert v.compare(parent,trials[0],passed,True,game,trials[1:],3)==str(passed); assert builds.call_count==0 and shots.call_count==5; assert json.loads(pathlib.Path(str(passed)+\".quality.json\").read_text())[\"repairStop\"]==\"QUALIFIED\"\n"+
    ' sf=pathlib.Path(str(staged)+".review"); before=(sf/"REVIEW.md").read_bytes(); assert "✅" not in before.decode(); assert a.main([str(sf),"--check-evidence"])==0; assert a.main([str(sf),"--check-evidence","--all-yes"])==1; assert a.main([str(sf),"--check-approved"])==1; assert (sf/"REVIEW.md").read_bytes()==before; assert a.main([str(sf)]+sum([["--answer","compare_"+k+"=예"] for k in angles],[]))==0; x=subprocess.run([sys.executable,str(script),str(game),"--refined-private-check",str(staged)],capture_output=True,text=True); assert x.returncode==0,x.stderr+x.stdout; assert built.read_bytes()==candidate and parent.read_bytes()==original\n'],{encoding:'utf8'});
  assert.equal(r.status,0,r.stderr+r.stdout);
});

test('강화 선박 재가공: 기존 후보 비교 안에서 제한 반복, 승인 우회 금지', () => {
  const preview=rd('tools/devloop/glb_preview.py'); const producer=rd('tools/mare-essentia-ship-v5.py'); const workflow=rd('.github/workflows/devloop-gates.yml');
  assert.match(preview,/0 <= repair_rounds <= 3/);
  assert.match(preview,/repair_stop = 'QUALIFIED'/);
  assert.match(preview,/repair_stop = 'NO_IMPROVEMENT'/);
  assert.match(preview,/repair_stop='DUPLICATE_CANDIDATE'/);
  assert.match(preview,/item=verify_candidate\(model\)/);
  assert.match(producer,/self\.shape_strength=1\.-\.16\*repair_round/);
  assert.match(workflow,/repair_rounds = 3 if len\(labels\)==4 and os\.environ\['REVIEW_RUN'\]==os\.environ\['GITHUB_RUN_ID'\] else 0/);
  assert.match(workflow,/registrationEligible'\] = False/);
});

test('강화 자산 실제 시각 검수: 무료 로컬 사진별 답만 허용', () => {
  const source=rd('tools/mare-essentia-upload-assets.mjs');
  const mode=source.split('const refinedReviewArg =')[1].split('// [동물 원본 시각 관찰]')[0];
  assert.ok(mode.includes("check('--check-evidence')"));
  assert.ok(mode.includes('for (const row of evidence.views)'));
  assert.ok(mode.includes('images:[bytes.toString(\'base64\')]'));
  assert.ok(mode.includes('result.uncertain===false'));
  assert.ok(mode.includes("hash(bytes)!==row.sha256"));
  assert.ok(mode.includes("flag:'wx'"));
  assert.doesNotMatch(mode,/askChain|buildProviders|--all-yes|https:\/\/apis\.roblox\.com/);
  assert.equal(spawnSync('node',['--check','tools/mare-essentia-upload-assets.mjs'],{encoding:'utf8'}).status,0);
});


test('주민 실제 선택 구성 합산: 몸체와 반복 착용물 합계 40000 초과 및 누락 차단', {skip: !hasNumpy}, () => {
  const model = 'roblox-games/mare-essentia/assets/people/cc0_metal_armor.glb';
  const run = (...args) => spawnSync('python3', ['tools/devloop/glb_tool.py', ...args], {encoding:'utf8', timeout:120000});
  const count = JSON.parse(run('inspect',model,'--json').stdout).tris;
  assert.ok(count > 0 && count <= 3000);
  const safe = Math.floor(40000/count);
  const good = run('budget','--resident', ...Array(safe).fill(model));
  assert.equal(good.status,0,good.stderr);
  assert.ok(good.stdout.includes(String(safe*count)+'/40000'));
  assert.match(good.stdout,/권장 제작량 30000 초과/);
  const recommended = Math.floor(30000/count);
  const preferred = run('budget','--resident', ...Array(recommended).fill(model));
  assert.equal(preferred.status,0,preferred.stderr);
  assert.doesNotMatch(preferred.stdout,/권장 제작량 30000 초과/);
  const over = run('budget','--resident', ...Array(safe+1).fill(model));
  assert.equal(over.status,1,over.stdout);
  assert.ok(over.stderr.includes(String((safe+1)*count)+'/40000'));
  assert.equal(run('budget','--resident',model).status,1);
  assert.equal(run('budget','--resident',model,'missing.glb').status,1);
  assert.equal(run('budget',model).status,0);
});

test('기존 주민 기본 착용표 전체 예산은 반복 슬롯을 포함하고 실제 착용 승인과 분리한다', {skip: !hasNumpy}, () => {
  const result = spawnSync('python3', ['tools/devloop/glb_tool.py','budget','--resident-profiles','roblox-games/mare-essentia'], {encoding:'utf8',timeout:120000,maxBuffer:4*1024*1024});
  assert.equal(result.status,0,result.stderr || result.error?.message);
  const report=JSON.parse(result.stdout);
  assert.equal(report.budget,40000);
  assert.equal(report.recommendedBudget,30000);
  assert.equal(report.runtimeVerified,false);
  assert.equal(report.scope,'DEFAULT_POSE_PROFILE_BASELINE_NOT_RUNTIME');
  assert.equal(report.fullResidentBudgetVerified,false);
  assert.equal(report.baseRigTriangles,null);
  const inventory=report.candidateSourceInventory;
  assert.ok(inventory.length>27);
  assert.equal(new Set(inventory.map(p=>p.asset)).size,inventory.length);
  const sourceByName=new Map(inventory.map(p=>[p.asset,p]));
  for(const name of ['head_f','head_m','male_peasant_arms','hair_braided_crown','hair_swahili_male','hair_hanse_male']) {
    assert.ok(sourceByName.has(name),name);
  }
  for(const item of inventory) {
    if(item.triangles===null) assert.ok(item.reason,item.asset);
    else { assert.ok(Number.isInteger(item.triangles)&&item.triangles>0); assert.equal(item.reason,null); }
  }
  const guard=report.profiles.find(p=>p.profile==='citizen_guard_male');
  assert.ok(guard);
  assert.equal(guard.slots,guard.parts.length+guard.unknown.length);
  const slots=[...guard.parts,...guard.unknown].map(p=>p.asset);
  assert.equal(slots.filter(x=>x==='outfit_boot').length,2);
  assert.equal(slots.filter(x=>x==='outfit_cuff').length,2);
  assert.ok(slots.includes('acc_feather_hat'));
  for(const profile of report.profiles) {
    assert.equal(profile.knownTriangles,profile.parts.reduce((sum,p)=>sum+p.triangles,0));
    assert.equal(profile.knownRecommendedExceeded,profile.knownTriangles>report.recommendedBudget);
    assert.equal(profile.slots,profile.parts.length+profile.unknown.length);
    for(const part of profile.parts) assert.equal(sourceByName.get(part.asset).triangles,part.triangles);
    for(const part of profile.unknown) assert.equal(sourceByName.get(part.asset).reason,part.reason);
    if(profile.knownTriangles>report.budget) assert.equal(profile.state,'STATIC_BASELINE_OVER_BUDGET');
    else if(profile.unknown.length) assert.equal(profile.state,'INCOMPLETE_SOURCE_EVIDENCE');
    else assert.equal(profile.state,'STATIC_BASELINE_WITHIN_BUDGET');
  }
});

test('모바일 비용: 동일 메시 인스턴스 합산 및 미측정 텍스처 표시', {skip: !hasNumpy}, () => {
 const r=spawnSync('python3',['-c',[
  'import sys,tempfile,pathlib,json,struct; sys.path.insert(0,"tools/devloop"); import glb_tool as g; import numpy as n',
  'j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0,1]}],"nodes":[{"mesh":0},{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}],"images":[{"uri":"external.png"}]}',
  'raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4); b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)',
  'p=b.add_accessor(n.array([[0,0,0],[1,0,0],[0,1,0]],float),5126,"VEC3",34962,True); b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":p}}]',
  'with tempfile.TemporaryDirectory() as d:',
  '    a=pathlib.Path(d)/"test.glb"; a.write_bytes(b.to_bytes()); rep=g.inspect(a,"Animals"); m=rep["mobileEstimate"]',
  '    assert rep["tris"]==2 and m["trianglePrimitiveInstances"]==2,rep',
  '    assert m["triangleBudget"]==3000 and m["triangleBudgetConfirmed"] is True,m',
  '    assert m["unmeasuredTextureCount"]==1 and m["textureEstimateComplete"] is False,m',
  '    assert m["runtimeVerified"] is False and any("메모리 미측정" in x for x in rep["warn"]),rep',
  '    assert "실제 기기 검증 아님" in g.show(rep)'
 ].join('\n')],{encoding:'utf8',timeout:10000});
 assert.equal(r.status,0,r.stderr+r.stdout);
});

test('품질 개선 방향: 원본을 쓰지 않고 원점 및 재질 검수 후보를 산출', {skip: !hasNumpy}, () => {
 const r=spawnSync('python3',['-c',[
  'import sys,tempfile,pathlib,json,struct; sys.path.insert(0,"tools/devloop"); import glb_tool as g; import numpy as n',
  'j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"materials":[{}],"buffers":[{"byteLength":0}]}',
  'raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4); b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)',
  'p=b.add_accessor(n.array([[10,0,0],[11,0,0],[10,1,0]],float),5126,"VEC3",34962,True); b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":p},"material":0}]',
  'with tempfile.TemporaryDirectory() as d:',
  '    a=pathlib.Path(d)/"test.glb"; a.write_bytes(b.to_bytes()); before=a.read_bytes(); rep=g.inspect(str(a),"Animals"); plan=rep["improvementPlan"]',
  '    actions={x["action"] for x in plan["actions"]}; assert "FIX_ORIGIN_CANDIDATE" in actions and "REVIEW_ORIGINAL_MATERIAL" in actions,plan',
  '    assert "MOBILE_STATIC_CANDIDATE" not in actions and plan["sourceWrite"] is False and plan["runtimeVerified"] is False,plan',
  '    assert plan["requiresExistingVisualFitReview"] is True and a.read_bytes()==before'
 ].join('\n')],{encoding:'utf8',timeout:10000});
 assert.equal(r.status,0,r.stderr+r.stdout);
});


test('선박 후보: 전 함종 좌우 외판과 선수·선미의 법선 방향, 기존 정점·삼각형 수 보존', {skip: !hasNumpy}, () => {
 const script=[
  'import ast,math,json,sys; from pathlib import Path; import numpy as np',
  'tree=ast.parse(Path("tools/mare-essentia-ship-v5.py").read_text(encoding="utf-8"))',
  'cls=next(n for n in tree.body if isinstance(n,ast.ClassDef) and n.name=="Builder")',
  'cls.body=[n for n in cls.body if isinstance(n,ast.FunctionDef) and n.name in ("width","hull_cross","hull")]',
  'ns={"np":np,"math":math,"json":json}',
  'defs=[n for n in tree.body if isinstance(n,ast.Assign) and any(isinstance(k,ast.Name) and k.id in ("OLD","STYLES") for k in n.targets)]',
  'exec(compile(ast.Module(body=defs+[cls],type_ignores=[]),"hull","exec"),ns)',
  'class Stop(Exception): pass',
  'count=0',
  'for e in ns["OLD"]:',
  ' for mobile in (False,True):',
  '  captured=[]',
  '  for refit in (None,("basic",0)):',
  '   b=ns["Builder"](); b.id=e["id"]; b.form=ns["STYLES"][b.id][0]; b.L,b.B,b.H=[e["targetStuds"][k] for k in ("length","beam","height")]; b.deck_y=b.B*.11; b.refit=refit; b.mobile=mobile',
  '   parts=[]',
  '   def add(v,f,mat): parts.append((np.asarray(v),np.asarray(f)))',
  '   def stop(*args): raise Stop()',
  '   b.add=add; b.path=stop',
  '   try: b.hull()',
  '   except Stop: pass',
  '   assert len(parts)==7',
  '   captured.append(parts)',
  '  original,candidate=captured',
  '  for i,(v,f) in enumerate(candidate):',
  '   tri=v[f]; normal=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])',
  '   if i<5: assert np.all(normal[:,2]*np.sign(tri[:,:,2].mean(1))>0),(e["id"],mobile,i)',
  '   else: assert np.all(normal[:,0]*(-1 if i==5 else 1)>0),(e["id"],mobile,i)',
  '   ov,of=original[i]',
  '   if i>=5:',
  '    assert np.array_equal(v,ov) and np.array_equal(np.sort(f,axis=1),np.sort(of,axis=1))',
  '   else:',
  '    slices=2 if mobile else 4; stride=2*(slices+1)',
  '    endpoints=v.reshape(-1,stride,3)[:,[0,slices,slices+1,2*slices+1],:].reshape(-1,3)',
  '    assert np.allclose(endpoints,ov,rtol=0,atol=1e-10),(e["id"],mobile,i)',
  '    assert len(f)==len(of)*slices and np.isfinite(v).all()',
  '    if b.form in ("flat","turtle","war","reed"):',
  '     for side in (0,1):',
  '      strip=v.reshape(-1,stride,3)[:,side*(slices+1):(side+1)*(slices+1),:]',
  '      for step in range(slices+1): assert np.allclose(strip[:,step,:],strip[:,0,:]*(1-step/slices)+strip[:,-1,:]*(step/slices),rtol=0,atol=1e-10)',
  '  count+=1',
  'assert count==72; print("HULL_NORMAL_FIXTURES=72")'
 ].join('\n');
 const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:30000});
 assert.equal(r.status,0,r.stderr+r.stdout);
 assert.match(r.stdout,/HULL_NORMAL_FIXTURES=72/);
});

test('자체 헤어 6개 모발 색상·비금속 재질과 장식 7곳 보완 및 원본 보존', {skip: !hasNumpy || spawnSync('python3',['-c','import PIL']).status !== 0}, () => {
 const game='roblox-games/mare-essentia';
 const names=['hair_china_female','hair_china_male','hair_korea_female','hair_colonial_female','hair_nordic_female','hair_nordic_male'];
 const parent=game+'/assets/inbox-hold/People'; fs.mkdirSync(parent,{recursive:true});
 const dir=fs.mkdtempSync(parent+'/trim-test-'); let count=0;
 try{
  for(const name of names){
   const src=game+'/assets/people/'+name+'.glb',out=dir+'/'+name+'.glb',original=fs.readFileSync(src);
   const args=['tools/devloop/glb_tool.py','refine',src,'-o',out,'--game',game,'--resident-trim'];
   const r=spawnSync('python3',args,{encoding:'utf8',timeout:60000});
   assert.equal(r.status,0,r.stderr+r.stdout);
   const proof=JSON.parse(r.stdout);
   assert.equal(proof.registrationStatus,'HOLD_VISUAL_FIT_QA');
   assert.equal(proof.visualQualityApproved,false);
   assert.equal(proof.r15FitQa,'UNVERIFIED');
   assert.ok(proof.originalGeometryAndTextureBytesPreserved);
   const glbJson=buf=>JSON.parse(buf.subarray(20,20+buf.readUInt32LE(12)).toString('utf8'));
   const before=glbJson(original), after=glbJson(fs.readFileSync(out));
   assert.ok(proof.hairFiberMaterials.length>0);
   for(const row of proof.hairFiberMaterials){
    const old=before.materials[row.material], next=after.materials[row.material];
    assert.match(old.name,/^hair_fiber_/);
    assert.deepEqual(old.pbrMetallicRoughness.baseColorFactor,row.beforeColorFactor);
    assert.deepEqual(next.pbrMetallicRoughness.baseColorFactor,row.afterColorFactor);
    assert.ok(row.afterColorFactor.slice(0,3).every(v=>v>0&&v<1));
    assert.equal(next.pbrMetallicRoughness.metallicFactor,0);
    assert.deepEqual(next.pbrMetallicRoughness.baseColorTexture,old.pbrMetallicRoughness.baseColorTexture);
    if(name==='hair_korea_female'){
     assert.deepEqual(row.beforeNormalTexture,old.normalTexture);
     assert.deepEqual(row.afterColorFactor,[0.65,0.60,0.54,1.0]);
     assert.deepEqual(row.afterNormalTexture,{...old.normalTexture,scale:2.5});
     assert.deepEqual(next.normalTexture,row.afterNormalTexture);
    }else{
     assert.deepEqual(next.normalTexture,old.normalTexture);
     assert.equal(row.afterNormalTexture,undefined);
    }
   }
   assert.deepEqual(after.meshes,before.meshes);
   assert.deepEqual(after.nodes,before.nodes);
   // 실제 GLB 내부의 소재별 PNG 픽셀을 검증한다. 이름이나 선언만으로 통과하지 않는다.
   const pixelCheck=spawnSync('python3',['-c',`
import io,json,struct,sys
import numpy as np
from PIL import Image
raw=open(sys.argv[1],'rb').read()
size=struct.unpack_from('<I',raw,12)[0]
scene=json.loads(raw[20:20+size])
binary=raw[28+size:]
def pixels(tex):
    image=scene['images'][scene['textures'][tex['index']]['source']]
    view=scene['bufferViews'][image['bufferView']]
    offset=view.get('byteOffset',0)
    return np.asarray(Image.open(io.BytesIO(binary[offset:offset+view['byteLength']])).convert('RGB'))
for row in json.load(open(sys.argv[1]+'.license.json'))['materials']:
    mat=scene['materials'][row['material']]
    normal=pixels(mat['normalTexture'])
    rough=pixels(mat['pbrMetallicRoughness']['metallicRoughnessTexture'])
    assert normal.shape==rough.shape==(512,512,3)
    assert max(int(np.ptp(normal[:,:,0])),int(np.ptp(normal[:,:,1])))>=3
    assert int(np.ptp(rough[:,:,1]))>=1
    assert np.all(rough[:,:,2]==0)
print('MARE_RESIDENT_TRIM_PIXELS_VERIFIED')
`,out],{encoding:'utf8',timeout:20000});
   assert.equal(pixelCheck.status,0,pixelCheck.stderr+pixelCheck.stdout);
   assert.match(pixelCheck.stdout,/MARE_RESIDENT_TRIM_PIXELS_VERIFIED/);
   for(const channel of ['pbrColorMap','pbrNormalMap','pbrRoughnessMetallicMap']){
    assert.ok(proof[channel].length>0);
    assert.ok(proof[channel].every(h=>/^[a-f0-9]{64}$/.test(h)));
   }
   assert.deepEqual(fs.readFileSync(src),original);
   assert.ok(fs.existsSync(out+'.license.json'));
   count+=proof.materials.length;
   assert.notEqual(spawnSync('python3',args,{encoding:'utf8'}).status,0);
  }
  assert.equal(count,7);
 }finally{fs.rmSync(dir,{recursive:true,force:true});}
});


test('이탈리아 주민 의상은 경량화와 원색 보존 풀컬러 재질 보완을 함께 검증한다', {skip: !hasNumpy || spawnSync('python3',['-c','import PIL']).status !== 0}, () => {
 const game='roblox-games/mare-essentia';
 const parent=game+'/assets/inbox-hold/People'; fs.mkdirSync(parent,{recursive:true});
 const dir=fs.mkdtempSync(parent+'/budget-test-');
 try {
  for(const [name,before,after] of [['outfit_italy_vest_female',14640,8564],['outfit_italy_vest_male',16020,9944]]) {
   const src=game+'/assets/people/'+name+'.glb',out=dir+'/'+name+'.glb',original=fs.readFileSync(src);
   const args=['tools/devloop/glb_tool.py','refine',src,'-o',out,'--game',game,'--resident-budget'];
   const r=spawnSync('python3',args,{encoding:'utf8',timeout:60000});
   assert.equal(r.status,0,r.stderr+r.stdout);
   const proof=JSON.parse(r.stdout);
   assert.equal(proof.parentTriangles,before);
   assert.equal(proof.triangles,after);
   assert.equal(proof.geometryChanges.length,8);
   assert.ok(proof.geometryChanges.every(x=>x.after<x.before && x.maxSourceUnitDeviation<=0.025));
   assert.equal(proof.geometryChanges.reduce((sum,x)=>sum+x.preservedBoundaryTriangles,0),276);
   assert.ok(proof.geometryChanges.every(x=>x.preservedBoundaryTriangles===(x.mesh.startsWith('embroidered_edge')?0:46)));
   assert.equal(proof.originalTextureBytesPreserved,false);
   assert.equal(proof.originalSourcePreserved,true);
   assert.equal(proof.geometryAndUvPreservedDuringMaterialRepair,true);
   assert.equal(proof.materialChanges.length,name.endsWith('_female')?3:4);
   for(const m of proof.materialChanges){
    assert.ok(m.colors>256 && m.meanColorDelta<=2 && m.maxColorDelta<=16);
    assert.ok(m.roughnessRange>0 && m.metallicPreserved===true && m.resolution===512);
   }
   assert.equal(proof.attachmentNodesPreserved,true);
   for(const channel of ['pbrColorMap','pbrNormalMap','pbrRoughnessMetallicMap']){
    assert.ok(proof[channel].length>0);
    assert.ok(proof[channel].every(h=>/^[a-f0-9]{64}$/.test(h)));
   }
   assert.equal(proof.registrationStatus,'HOLD_VISUAL_FIT_QA');
   assert.equal(proof.visualQualityApproved,false);
   assert.equal(proof.r15FitQa,'UNVERIFIED');
   const check=spawnSync('python3',['tools/devloop/glb_tool.py','inspect',out,'--kind','People','--json'],{encoding:'utf8',timeout:60000});
   assert.equal(check.status,0,check.stderr+check.stdout);
   assert.equal(JSON.parse(check.stdout).tris,after);
   assert.deepEqual(fs.readFileSync(src),original);
   assert.ok(fs.existsSync(out+'.license.json'));
   // 미검수 후보는 기존 사전검사에서 차단된다. 중앙정책 또는 사진 승인을 위조하지 않는다.
   fs.writeFileSync(out+'.quality.json',JSON.stringify({selected:proof.sourceSha256}));
   fs.writeFileSync(out+'.license.json',JSON.stringify({...proof,originalFiles:[{assetKey:'People/'+name,repositoryPath:src,license:proof.license,sha256:proof.parentSourceSha256,gitBlobSha1:proof.parentSourceGitBlobSha1}]}));
   const privateCheck=spawnSync('python3',['tools/devloop/register_asset.py',game,'--refined-private-check',out],{encoding:'utf8',timeout:60000});
   assert.notEqual(privateCheck.status,0,privateCheck.stdout+privateCheck.stderr);
   const policy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
   const rule=policy.assetProductionParallelContract.companyGraphicsLibrary24h.promotionRules.refinedModelPrivateRegistration.residentOriginalTrial;
   if(rule?.authorized!==true) assert.match(privateCheck.stderr,/RESIDENT_PRIVATE_POLICY_NOT_AUTHORIZED/);
   assert.deepEqual(fs.readFileSync(src),original);
   assert.notEqual(spawnSync('python3',args,{encoding:'utf8'}).status,0);
  }
 } finally {fs.rmSync(dir,{recursive:true,force:true});}
});

test('이탈리아 주민 복장 단품은 폐지된 8천 기준으로 경량화하지 않는다', {skip: !hasNumpy}, () => {
 for(const name of ['outfit_italy_vest_male','outfit_italy_vest_female']) {
  const r=spawnSync('python3',['tools/devloop/glb_tool.py','inspect','roblox-games/mare-essentia/assets/people/'+name+'.glb','--kind','People','--json'],{encoding:'utf8',timeout:60000});
  assert.equal(r.status,0,r.stderr+r.stdout);
  const report=JSON.parse(r.stdout);
  assert.ok(report.tris>8000 && report.tris<30000);
  assert.equal(report.mobileEstimate.triangleBudget,30000);
  assert.equal(report.mobileEstimate.triangleBudgetConfirmed,false);
  assert.ok(!report.improvementPlan.actions.some(x=>x.action==='MOBILE_STATIC_CANDIDATE'));
 }
});

test('reviewed resident artifact intake uses existing candidate and registrar without active binding',()=>{
  const flow=rd('.github/workflows/owner-mare-essentia-assets.yml');
  const s=flow.split('# [주민 검수 실물 연결]')[1].split('# 자동 채우기 현황판')[0];
  assert.match(s,/SOURCE_RUN/);
  assert.match(s,/SOURCE_PR/);
  assert.match(s,/REVIEWED_HASH_MISMATCH/);
  assert.match(s,/INDIVIDUAL_REVIEW/);
  assert.match(s,/--refined-private-check/);
  assert.match(s,/git status --porcelain -- roblox-games\/mare-essentia\/assets\/inbox-hold\/People/);
  assert.ok(!s.includes('--all-yes')&&!s.includes('assets-registered.json')&&!s.includes('--refined-register'));
  const r=JSON.parse(rd('roblox-games/mare-essentia/assets/inbox-hold/People/resident-trial-review.json'));
  assert.equal(r.scope,'LOCAL_SOURCE_RENDER_ONLY');
  assert.equal(r.nativeRuntimeVerified,false);
  const rule=JSON.parse(rd('company-learning/platform-release-roadmap.json')).assetProductionParallelContract.companyGraphicsLibrary24h.promotionRules.refinedModelPrivateRegistration.residentOriginalTrial;
  const validName=/^(?:outfit|hair|acc)_[a-z0-9_]+$/;
  const candidateNames=r.candidates.map(x=>x.name);
  assert.ok(candidateNames.length>0);
  assert.equal(new Set(candidateNames).size,candidateNames.length);
  assert.ok(candidateNames.every(name=>validName.test(name)&&rule.allowedAssetKeys.includes('People/'+name)));
  assert.match(flow,/for k in resident_rule\.get\('allowedAssetKeys'/);
  assert.match(flow,/issubset\(set\(rule\['allowedAssetKeys'\]\)\)/);
  assert.match(rd('tools/devloop/register_asset.py'),/not in resident_rule\.get\("allowedAssetKeys", \[\]\)/);
  assert.match(rd('tools/mare-essentia-upload-assets.mjs'),/MODEL_REFINEMENT_UNIFIED_PREFLIGHT/);
  assert.match(rd('tools/devloop/glb_preview.py'),/PROJECT_ORIGINAL_ART/);
  for (const name of ['hair_future_female','outfit_future_vest','acc_future_cap']) assert.ok(validName.test(name));
  for (const name of ['../acc_a','weapon_sword','People/hair_a']) assert.ok(!validName.test(name));
  assert.match(rd('tools/devloop/register_asset.py'),/geometry=p\.stem\.startswith\("outfit_"\)/);
  assert.match(rd('tools/devloop/glb_preview.py'),/originalGeometryAndTextureBytesPreserved/);
  for(const row of r.candidates){
    assert.equal(Object.keys(row.answers).length,12);
    assert.ok(Object.values(row.answers).every(a=>a[0]==='예'&&a[1]));
    for(const k of ['sha256','qualitySha256','licenseSha256','sheetSha256'])assert.match(row[k],/^[a-f0-9]{64}$/);
  }
});


test('승인 원본 리그 UV 보완: 이음 정점 관절·정수 가중치·동작·삼각형 보존', {skip: !hasNumpy || spawnSync('python3',['-c','import PIL']).status!==0}, () => {
  const script = `import sys, tempfile, pathlib, json, struct, hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0,1]}],"nodes":[{"mesh":0,"skin":0},{"name":"Root","children":[2]},{"name":"Body1","translation":[0,1,0]}],"meshes":[{"primitives":[]}],"skins":[{"joints":[1,2]}],"materials":[{"pbrMetallicRoughness":{"baseColorFactor":[.4,.5,.6,1]}}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
p=n.array([[0,0,0],[1,0,0],[0,1,0],[0,0,1]],float)
a={"POSITION":b.add_accessor(p,5126,"VEC3",34962,True),"NORMAL":b.add_accessor(n.tile([0.,0.,1.],(4,1)),5126,"VEC3",34962),"JOINTS_0":b.add_accessor(n.tile([0,1,0,0],(4,1)),5121,"VEC4",34962),"WEIGHTS_0":b.add_accessor(n.array([[255,0,0,0],[128,127,0,0],[64,191,0,0],[0,255,0,0]]),5121,"VEC4",34962)}
b.j["accessors"][a["WEIGHTS_0"]]["normalized"]=True
idx=n.array([0,1,2,0,2,3])
b.j["meshes"][0]["primitives"]=[{"attributes":a,"indices":b.add_accessor(idx,5123,"SCALAR",34963),"material":0}]
times=b.add_accessor(n.array([0.,1.]),5126,"SCALAR",minmax=True)
vals=b.add_accessor(n.array([[0.,1.,0.],[0.,1.2,0.]]),5126,"VEC3")
b.j["animations"]=[{"name":"Idle","samplers":[{"input":times,"output":vals}],"channels":[{"sampler":0,"target":{"node":2,"path":"translation"}}]}]
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/Monsters/out.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 proof={"author":"synthetic test only","source":"https://example.invalid/test"}
 original={"sha256":hashlib.sha256(raw).hexdigest()}
 with patch.object(g,"approved_original",return_value=(raw,original,proof)):
  result=g.refine(src,out,root,{0:"scale"},size=128)
 assert src.read_bytes()==raw and result["skinUvPreservedPrimitives"]==1 and result["nativeVisualQa"]=="UNVERIFIED",result
 q=g.Glb.load(out); pr=q.j["meshes"][0]["primitives"][0]; a2=pr["attributes"]; ix=q.accessor(pr["indices"]).astype(int)
 assert "TEXCOORD_0" in a2 and len(q.accessor(a2["POSITION"]))>len(p)
 for k in a:
  assert n.array_equal(q.accessor(a2[k])[ix],b.accessor(a[k])[idx]),k
 assert q.j["accessors"][a2["WEIGHTS_0"]]["normalized"] is True
 for k in ("nodes","skins","animations","scenes"):
  assert q.j[k]==b.j[k],k
 assert q.bin.startswith(b.bin)
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('범용 리그 제작: 명시 관절·다중 가중치·역바인딩·원본 보존', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
p=n.array([[0,0,0],[1,0,0],[.5,.2,0],[.5,0,.2]],float)
a={"POSITION":b.add_accessor(p,5126,"VEC3",34962,True)}
b.j["meshes"][0]["primitives"]=[{"attributes":a,"indices":b.add_accessor(n.array([0,2,3,1,3,2]),5123,"SCALAR",34963)}]
spec={"joints":[{"name":"Root","parent":None,"position":[0,0,0]},{"name":"Mid","parent":"Root","position":[.5,0,0]},{"name":"End","parent":"Mid","position":[1,0,0]}]}
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/Monsters/rig.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 proof={"author":"synthetic test only","source":"https://example.invalid/test"}
 original={"sha256":hashlib.sha256(raw).hexdigest()}
 with patch.object(g,"approved_original",return_value=(raw,original,proof)):
  result=g.rig(src,out,root,spec)
  relative={"joints":[{"name":"Root","parent":None,"relativePosition":[0,0,0]},{"name":"Mid","parent":"Root","relativePosition":[.5,0,0]},{"name":"End","parent":"Mid","relativePosition":[1,0,0]}],"motions":[{"name":"Idle","duration":1,"loop":True,"tracks":{"Mid":{"axis":[0,0,1],"keys":[[0,0],[.5,60],[1,0]],"limitDegrees":70}}}]}
  relative["motions"].append({"name":"Combo","loop":True,"sequence":[{"clip":"Idle"},{"clip":"Idle","speed":2,"blendSeconds":.2}]})
  relative["motions"].extend([{"name":"Wave","duration":1,"loop":True,"generators":[{"joints":["Mid","End"],"axis":[0,0,1],"amplitudeDegrees":35,"phaseStepCycles":.25,"taper":.5}]},{"name":"Pulse","duration":1,"generators":[{"joints":["Mid"],"axis":[0,0,1],"mode":"pulse","amplitudeDegrees":45}]}])
  animated=out.with_name("animated.glb")
  report=g.rig(src,animated,root,relative)
  qa=report["rigAuthoring"]["motions"][0]
  assert qa["maxVertexDisplacement"]>.05 and qa["maxEdgeStretchRatio"]>=1 and qa["runtimeVerified"] is False,qa
  ag=g.Glb.load(animated); anim=ag.j["animations"][0]
  assert anim["name"]=="Idle" and anim["channels"][0]["target"]["path"]=="rotation"
  combo=ag.j["animations"][1]; comboqa=report["rigAuthoring"]["motions"][1]
  assert combo["name"]=="Combo" and abs(comboqa["duration"]-1.3)<1e-6 and len(comboqa["sequence"])==2
  sampler=combo["samplers"][0]; cv=ag.accessor(sampler["output"]); ct=ag.accessor(sampler["input"])
  assert abs(ct[-1]-1.3)<1e-6 and n.allclose(n.linalg.norm(cv,axis=1),1)
  assert n.allclose(cv[0],cv[-1]) and n.min(n.sum(cv[1:]*cv[:-1],axis=1))>.9
  assert all(ch["target"]["node"]!=ag.j["skins"][0]["joints"][0] for ch in combo["channels"])
  assert comboqa["maxVertexDisplacement"]>.05 and comboqa["runtimeVerified"] is False
  wave=ag.j["animations"][2]; pulse=ag.j["animations"][3]
  assert wave["name"]=="Wave" and len(wave["channels"])==2
  w0,w1=[ag.accessor(s["output"]) for s in wave["samplers"]]
  assert n.allclose(w0[0],w0[-1]) and n.allclose(w1[0],w1[-1])
  assert abs(w0[0,2])<1e-6 and abs(w1[0,2])>.1
  assert n.max(n.abs(w1[:,2]))<n.max(n.abs(w0[:,2]))
  pv=ag.accessor(pulse["samplers"][0]["output"])
  assert n.allclose(pv[0],[0,0,0,1]) and n.allclose(pv[-1],pv[0]) and n.max(n.abs(pv[:,2]))>.1
  assert report["rigAuthoring"]["motions"][2]["maxVertexDisplacement"]>.05
  assert report["rigAuthoring"]["motions"][2]["generatedTracks"]["End"]["phase"]==.25
  vals=ag.accessor(anim["samplers"][0]["output"]); assert n.allclose(n.linalg.norm(vals,axis=1),1)
  assert n.allclose(vals[0],vals[-1]) and not n.allclose(vals[0],vals[len(vals)//2])
  assert ag.j["accessors"][ag.j["meshes"][0]["primitives"][0]["attributes"]["JOINTS_0"]]["componentType"]==5121
  relative["motions"][0]["tracks"]["Mid"]["limitDegrees"]=20
  try: g.rig(src,out.with_name("invalid-motion.glb"),root,relative); assert False
  except ValueError: pass
  assert not out.with_name("invalid-motion.glb").exists()
  try: g.rig(src,src,root,spec); assert False
  except ValueError: pass
  try: g.rig(src,out.with_name("bad.glb"),root,{"joints":[spec["joints"][0],{"name":"Bad","parent":"Unknown","position":[.2,0,0]}]}); assert False
  except ValueError: pass
 assert src.read_bytes()==raw and result["productionVerified"] is False and result["rigAuthoring"]["multiWeightedVertices"]>0
 q=g.Glb.load(out); at=q.j["meshes"][0]["primitives"][0]["attributes"]
 assert at["POSITION"]==a["POSITION"] and q.bin.startswith(b.bin)
 w=q.accessor(at["WEIGHTS_0"]); ids=q.accessor(at["JOINTS_0"]).astype(int)
 assert n.allclose(w.sum(1),1) and n.all(ids<3) and (w[2]>.005).sum()>1
 sc=g.Scene(q); world=sc.world(); skin=q.j["skins"][0]
 ib=q.accessor(skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
 assert all(n.allclose(world[node]@ib[i],n.eye(4)) for i,node in enumerate(skin["joints"]))
 posed=sc.world({skin["joints"][1]:{"rotation":[0,0,.70710678,.70710678]}})
 v=n.r_[p[2],1.]; moved=sum(w[2,i]*(posed[skin["joints"][ids[2,i]]]@ib[ids[2,i]]@v) for i in range(4))
 assert n.linalg.norm(moved[:3]-p[2])>.05
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 외형 단면 맞춤 및 접촉 IK: 실제 관절 위치·목표 오차 감소·루트 보호', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
p=n.array([[0,0,0],[1,0,0],[.5,.1,-.1],[.5,.1,.1],[.5,.3,.1],[.5,.3,-.1]],float)
tri=n.array([[end,2+i,2+(i+1)%4] for end in (0,1) for i in range(4)])
b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":b.add_accessor(p,5126,"VEC3",34962,True)},"indices":b.add_accessor(tri.reshape(-1),5123,"SCALAR",34963)}]
spec={"joints":[{"name":"Root","parent":None,"position":[0,0,0]},{"name":"Upper","parent":"Root","position":[.2,.1,0]},{"name":"Lower","parent":"Upper","relativePosition":[.5,.3,.5],"fit":{"axis":"X","band":.08,"radius":.3}},{"name":"Tip","parent":"Lower","position":[.8,.1,0]}],"motions":[{"name":"Contact","duration":1,"tracks":{"Tip":{"axis":[0,0,1],"keys":[[0,0],[.5,30],[1,0]]}},"contacts":[{"chain":["Upper","Lower","Tip"],"target":[.55,.32,0],"window":[0,1],"limitDegrees":100}]}]}
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/rig.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 with patch.object(g,"approved_original",return_value=(raw,{"sha256":hashlib.sha256(raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  r=g.rig(src,out,root,spec)
  fit=r["rigAuthoring"]["fittedLandmarks"][0]
  assert fit["samples"]==4 and fit["offset"]>.05,fit
  assert n.allclose(r["rigAuthoring"]["meshLocalPositions"][2],[.5,.2,0])
  e=r["rigAuthoring"]["motions"][0]["contactCorrection"][0]
  assert e["meanErrorAfter"]<e["meanErrorBefore"]*.75,e
  q=g.Glb.load(out); sc=g.Scene(q); anim=q.j["animations"][0]; nodes=q.j["skins"][0]["joints"]
  pose=sc.world(sc.sample(anim,.5)); assert n.linalg.norm(pose[nodes[-1]][:3,3]-[.55,.32,0])<.08
  assert all(c["target"]["node"]!=nodes[0] and c["target"]["path"]=="rotation" for c in anim["channels"])
  assert src.read_bytes()==raw and r["productionVerified"] is False
  spec["motions"][0]["contacts"][0]["chain"]=["Root","Lower","Tip"]
  try: g.rig(src,out.with_name("bad.glb"),root,spec); assert False
  except ValueError: pass
  assert not out.with_name("bad.glb").exists()
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 국소 조형: 연속 변형·법선·UV·원본 보존 및 과도한 변형 거부', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
p=n.array([[x/4,y/4,0.] for y in range(5) for x in range(5)])
normal=n.tile([0.,0.,1.],(len(p),1)); uv=p[:,:2]
tri=n.array([[k,k+1,k+5] if z==0 else [k+1,k+6,k+5] for y in range(4) for x in range(4) for k in [y*5+x] for z in (0,1)])
attrs={"POSITION":b.add_accessor(p,5126,"VEC3",34962,True),"NORMAL":b.add_accessor(normal,5126,"VEC3",34962),"TEXCOORD_0":b.add_accessor(uv,5126,"VEC2",34962)}
b.j["meshes"][0]["primitives"]=[{"attributes":attrs,"indices":b.add_accessor(tri.reshape(-1),5123,"SCALAR",34963)}]
controls=[{"center":[.5,.5,.5],"delta":[0,0,.035],"radius":.3}]
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/sculpt.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 with patch.object(g,"approved_original",return_value=(raw,{"sha256":hashlib.sha256(raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  r=g.refine(src,out,root,{},sculpt=controls)
  q=g.Glb.load(out); at=q.j["meshes"][0]["primitives"][0]["attributes"]
  v=q.accessor(at["POSITION"]); nm=q.accessor(at["NORMAL"])
  assert v[12,2]>.04 and n.array_equal(v[[0,4,20,24]],p[[0,4,20,24]])
  assert n.allclose(n.linalg.norm(nm,axis=1),1) and not n.allclose(nm,normal)
  assert at["TEXCOORD_0"]==attrs["TEXCOORD_0"] and q.bin.startswith(b.bin)
  assert r["shapeRefinement"][0]["minFaceDirectionCosine"]>.65 and r["nativeVisualQa"]=="UNVERIFIED"
  assert src.read_bytes()==raw
  dense=out.with_name("dense.glb")
  report=g.refine(src,dense,root,{},subdivide=2)
  dg=g.Glb.load(dense); dp=dg.j["meshes"][0]["primitives"][0]; da=dp["attributes"]
  dv=dg.accessor(da["POSITION"]); du=dg.accessor(da["TEXCOORD_0"]); df=dg.accessor(dp["indices"]).astype(int).reshape(-1,3)
  assert len(df)==16*len(tri) and len(dv)==289 and len(report["subdivision"])==2
  assert n.array_equal(dv[:len(p)],p) and n.allclose(du,dv[:,:2])
  assert n.allclose(dv[:,2],0) and report["maxWorldDisplacement"]<1e-6
  faults=g.mesh_faults(dv,df); assert faults["pieces"]==1 and not faults["nonManifold"] and not faults["flippedEdges"]
  detailed=out.with_name("detailed.glb")
  dr=g.refine(src,detailed,root,{},sculpt=controls,subdivide=1)
  assert dr["triangles"]==4*len(tri) and dr["shapeRefinement"][0]["movedVertices"]>r["shapeRefinement"][0]["movedVertices"]
  try: g.refine(src,out.with_name("bad-level.glb"),root,{},subdivide=3); assert False
  except ValueError: pass
  assert not out.with_name("bad-level.glb").exists()
  try: g.refine(src,out.with_name("bad.glb"),root,{},sculpt=[{"center":[.5,.5,.5],"delta":[0,0,.2],"radius":.3}]); assert False
  except ValueError: pass
  assert not out.with_name("bad.glb").exists()
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 재질 확장: 기존 텍스처 불변, 비어 있는 노멀만 추가', {skip: !hasNumpy || spawnSync('python3',['-c','import PIL']).status!==0}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib,io
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from PIL import Image
from unittest.mock import patch
for role in ("ceramic","bone","bark","sand","ice"):
 maps,m=g.surface_maps(role,256,.7,42)
 assert len(maps)==3 and .001<=m["normalDetail"]<=.18 and .005<=m["baseContrast"]<=.14,(role,m)
 assert all(Image.open(io.BytesIO(x)).size==(256,256) for x in maps)
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"materials":[{"pbrMetallicRoughness":{"baseColorFactor":[.7,.5,.3,1],"metallicFactor":.15,"roughnessFactor":.8,"baseColorTexture":{"index":0}}}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
pos=n.array([[0,0,0],[1,0,0],[0,1,0]],float)
attrs={"POSITION":b.add_accessor(pos,5126,"VEC3",34962,True),"NORMAL":b.add_accessor(n.tile([0.,0.,1.],(3,1)),5126,"VEC3",34962),"TEXCOORD_0":b.add_accessor(pos[:,:2],5126,"VEC2",34962)}
b.j["meshes"][0]["primitives"]=[{"attributes":attrs,"indices":b.add_accessor(n.array([0,1,2]),5123,"SCALAR",34963),"material":0}]
png=io.BytesIO(); Image.new("RGB",(16,16),(120,80,30)).save(png,"PNG")
b.j["images"]=[{"bufferView":b.add_view(png.getvalue()),"mimeType":"image/png"}]
b.j["textures"]=[{"source":0}]
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/material.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 with patch.object(g,"approved_original",return_value=(raw,{"sha256":hashlib.sha256(raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  try: g.refine(src,out,root,{0:"bark"}); assert False
  except ValueError: pass
  r=g.refine(src,out,root,{0:"bark"},preserve_textures=True)
 q=g.Glb.load(out)
 assert q.j["materials"][0]["pbrMetallicRoughness"]==b.j["materials"][0]["pbrMetallicRoughness"]
 assert len(q.j["images"])==2 and q.j["images"][0]==b.j["images"][0]
 assert q.view_bytes(q.j["images"][0]["bufferView"])==png.getvalue()
 assert q.j["materials"][0]["normalTexture"]["index"]==1 and r["materials"][0]["maps"]==1
 assert q.bin.startswith(b.bin) and src.read_bytes()==raw and r["nativeVisualQa"]=="UNVERIFIED"
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 표면 거리 리깅: 분리 표면 가중치 누출 방지와 UV 이음 동일 가중치', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
pos=n.array([[0,0,0],[1,0,0],[0,.2,0],[1,.2,0],[0,0,0],[0,0,.02],[1,0,.02],[0,.2,.02],[1,.2,.02]],float)
tri=n.array([0,1,2,4,1,3,5,6,7,7,6,8])
attrs={"POSITION":b.add_accessor(pos,5126,"VEC3",34962,True)}
b.j["meshes"][0]["primitives"]=[{"attributes":attrs,"indices":b.add_accessor(tri,5123,"SCALAR",34963)}]
spec={"weightMode":"surface","joints":[{"name":"Root","parent":None,"position":[0,0,0]},{"name":"A","parent":"Root","position":[1,0,0]},{"name":"B","parent":"Root","position":[0,0,.02]},{"name":"C","parent":"B","position":[1,0,.02]}]}
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/surface.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 with patch.object(g,"approved_original",return_value=(raw,{"sha256":hashlib.sha256(raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  r=g.rig(src,out,root,spec)
  q=g.Glb.load(out); a=q.j["meshes"][0]["primitives"][0]["attributes"]
  ids=q.accessor(a["JOINTS_0"]).astype(int); w=q.accessor(a["WEIGHTS_0"])
  assert n.allclose(w.sum(1),1)
  assert n.all(ids[:5][w[:5]>0]<2) and n.all(ids[5:][w[5:]>0]>=2)
  assert n.array_equal(ids[0],ids[4]) and n.array_equal(w[0],w[4])
  assert r["rigAuthoring"]["surfaceBinding"]["unreachableJointVertexPairs"]==16
  assert r["rigAuthoring"]["method"]=="SURFACE_GEODESIC_LANDMARKS"
  assert src.read_bytes()==raw and q.bin.startswith(b.bin)
  spec["joints"]=spec["joints"][:2]
  try: g.rig(src,out.with_name("bad.glb"),root,spec); assert False
  except ValueError: pass
  assert not out.with_name("bad.glb").exists()
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 자동 사슬: 원본 단면 분석·관절 추론·실제 모션 생성', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
pos=n.array([[x,y,z] for x in range(5) for y,z in [(-.2,-.2),(.2,-.2),(.2,.2),(-.2,.2)]],float)
tri=[]
for i in range(4):
 for k in range(4):
  a=i*4+k; c=i*4+(k+1)%4
  tri.extend([[a,c,c+4],[a,c+4,a+4]])
tri.extend([[0,2,1],[0,3,2],[16,17,18],[16,18,19]])
attrs={"POSITION":b.add_accessor(pos,5126,"VEC3",34962,True)}
b.j["meshes"][0]["primitives"]=[{"attributes":attrs,"indices":b.add_accessor(n.array(tri).reshape(-1),5123,"SCALAR",34963)}]
spec={"autoChain":{"count":4,"direction":[-1,0,0]},"motions":[{"name":"Wave","duration":1,"loop":True,"generators":[{"joints":["Joint01","Joint02","Joint03"],"axis":[0,0,1],"amplitudeDegrees":25}]}]}
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/auto.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 with patch.object(g,"approved_original",return_value=(raw,{"sha256":hashlib.sha256(raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  r=g.rig(src,out,root,spec)
  author=r["rigAuthoring"]; points=n.array(author["meshLocalPositions"]); ai=author["automaticChain"]
  assert ai["axisVarianceRatio"]>2.5 and len(ai["sections"])==4
  assert n.all(n.diff(points[:,0])<0) and n.allclose(points[:,1:],0,atol=1e-6)
  assert author["joints"]==["Root","Joint01","Joint02","Joint03"] and author["parents"]==[-1,0,1,2]
  assert author["motions"][0]["maxVertexDisplacement"]>.05
  q=g.Glb.load(out)
  assert len(q.j["skins"][0]["joints"])==4 and len(q.j["animations"][0]["channels"])==3
  assert q.bin.startswith(b.bin) and src.read_bytes()==raw and r["productionVerified"] is False
  spec["autoChain"]["direction"]=[0,1,0]
  try: g.rig(src,out.with_name("bad-axis.glb"),root,spec); assert False
  except ValueError: pass
  assert not out.with_name("bad-axis.glb").exists()
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 분기 자동 리깅: 실제 연결 거리대와 가지 부모 구조', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
# 합성 QA용 T형 표면 격자. 실제 게임 자산 등록과 무관하다.
cells=[(x,y) for y in range(16) for x in range(-2,2)]+[(x,y) for y in range(16,20) for x in range(-12,12)]
lookup={}; vertices=[]; tris=[]
for x,y in cells:
 ids=[]
 for k in ((x,y),(x+1,y),(x+1,y+1),(x,y+1)):
  if k not in lookup:
   lookup[k]=len(vertices); vertices.append([k[0]*.25,k[1]*.25,0])
  ids.append(lookup[k])
 tris.extend([[ids[0],ids[1],ids[2]],[ids[0],ids[2],ids[3]]])
pos=n.array(vertices,float)
b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":b.add_accessor(pos,5126,"VEC3",34962,True)},"indices":b.add_accessor(n.array(tris).reshape(-1),5123,"SCALAR",34963)}]
spec={"autoBranches":{"rootRelativePosition":[.5,0,0],"levels":6}}
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/branch.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 with patch.object(g,"approved_original",return_value=(raw,{"sha256":hashlib.sha256(raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  r=g.rig(src,out,root,spec)
  a=r["rigAuthoring"]; branch=a["automaticBranches"]; parents=a["parents"]
  assert branch["branchJoints"]>=1 and len(parents)<=50
  assert parents[0]==-1 and all(0<=p<i for i,p in enumerate(parents) if i)
  assert any(parents.count(i)>1 for i in range(len(parents)))
  q=g.Glb.load(out); at=q.j["meshes"][0]["primitives"][0]["attributes"]
  assert len(q.j["skins"][0]["joints"])==len(parents)
  assert n.allclose(q.accessor(at["WEIGHTS_0"]).sum(1),1)
  assert src.read_bytes()==raw and q.bin.startswith(b.bin) and r["productionVerified"] is False
  # 같은 실제 연결 표면에서 루트 좌표를 주지 않고 전신 중심과 가지 추론.
  automatic={"autoBranches":{"levels":6}}
  auto=g.rig(src,out.with_name("auto-body.glb"),root,automatic)
  body=auto["rigAuthoring"]; info=body["automaticBranches"]
  assert info["rootInference"]["method"]=="AREA_CENTROID_GEODESIC_LANDMARK_CORE"
  assert 2<=len(info["rootInference"]["landmarkVertices"])<=4
  assert 1<=info["rootInference"]["validCandidates"]<=16
  assert len(info["appendages"])>=2 and info["semanticRecognition"] is False
  # T형 표면은 X 반사 대칭이며 두께 없는 Z축을 대칭 후보로 오인하지 않는다.
  anatomy=info["anatomyCandidates"]
  assert anatomy["symmetryPlane"]["normalAxis"]=="X"
  assert anatomy["symmetryPlane"]["p90Error"]<1e-8
  assert anatomy["semanticVerified"] is False and anatomy["frontBackKnown"] is False
  assert all(e["side"] in ("POSITIVE","NEGATIVE","MIDLINE") for e in info["appendages"])
  assert all(e["candidateRole"] in ("UNKNOWN","LOWER_LIMB_CANDIDATE","LATERAL_LIMB_CANDIDATE","PAIRED_APPENDAGE","HEAD_REGION_CANDIDATE","AXIAL_EXTENSION_CANDIDATE","WING_LIKE_CANDIDATE","TAIL_LIKE_CANDIDATE","TENTACLE_LIKE_CANDIDATE") for e in info["appendages"])
  assert info["surfaceParts"]==1 and info["virtualSeams"]==[]
  for e in info["appendages"]:
   shape=e["shapeEvidence"]
   assert shape["shape"] in ("UNKNOWN","FLAT_BROAD","SLENDER_TAPERED","SLENDER_CHAIN")
   assert 0<=shape["straightness"]<=1.000001
   if shape["shape"]!="UNKNOWN":
    assert shape["sectionSamples"]>=2 and 0<=shape["sectionFlatness"]<=1.000001
    assert shape["slenderness"]>0 and shape["tipToBaseWidth"]>0
  assert len({tip for pair in anatomy["pairs"] for tip in pair["tips"]})==2*len(anatomy["pairs"])
  # 명시 루트 경로 역시 기존 리그 이름을 유지하고 표면 대칭을 기록한다.
  assert branch["anatomyCandidates"]["symmetryPlane"]["normalAxis"]=="X"
  assert branch["anatomyCandidates"]["semanticVerified"] is False
  assert all(e["tip"] in body["joints"] and e["attachment"] in body["joints"] and e["relativeLength"]>0 for e in info["appendages"])
  assert all(e["role"]=="UNCLASSIFIED" for e in info["appendages"])
  points=n.array(body["meshLocalPositions"])
  assert n.all(points>=pos.min(0)-1e-8) and n.all(points<=pos.max(0)+1e-8)
  assert body["parents"][0]==-1 and all(0<=p<i for i,p in enumerate(body["parents"]) if i)
  ab=g.Glb.load(out.with_name("auto-body.glb"))
  aa=ab.j["meshes"][0]["primitives"][0]["attributes"]
  assert n.allclose(ab.accessor(aa["WEIGHTS_0"]).sum(1),1)
  assert ab.bin.startswith(b.bin) and src.read_bytes()==raw and auto["productionVerified"] is False
  # 실제 연결 삼각형을 두 표면으로 분리하고 좁은 틈만 남긴다.
  # 합성 fixture로 원본의 면과 정점은 그대로 유지되는지 확인한다.
  split=pos.tolist(); extra={}
  faces_split=n.array(tris).copy()
  for f in faces_split:
   if n.min(pos[f,1])>=2:
    for k in range(3):
     v=int(f[k])
     if pos[v,1]==2:
      if v not in extra:
       extra[v]=len(split); split.append((pos[v]+[0,.005,0]).tolist())
      f[k]=extra[v]
  split=n.asarray(split,float)
  split_g=g.Glb(raw)
  split_g.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":split_g.add_accessor(split,5126,"VEC3",34962,True)},"indices":split_g.add_accessor(faces_split.reshape(-1),5123,"SCALAR",34963)}]
  split_raw=split_g.to_bytes()
  split_src=root/"split.glb"; split_src.write_bytes(split_raw)
  with patch.object(g,"approved_original",return_value=(split_raw,{"sha256":hashlib.sha256(split_raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
   # 연결 거부 경로는 유지하고, 허용한 좁은 접합은 표면 거리장에 반영한다.
   try: g.rig(split_src,out.with_name("split-denied.glb"),root,{"autoBranches":{"levels":6,"joinNearbyParts":False}}); assert False
   except ValueError: pass
   assert not out.with_name("split-denied.glb").exists()
   joined=g.rig(split_src,out.with_name("split-joined.glb"),root,{"autoBranches":{"levels":6,"joinNearbyParts":True}})
   ja=joined["rigAuthoring"]; ji=ja["automaticBranches"]
   assert ji["surfaceParts"]==2 and len(ji["virtualSeams"])==1
   assert min(ji["virtualSeams"][0]["contactSamples"])>=2
   assert ja["surfaceBinding"]["virtualSeamCount"]==1
   jg=g.Glb.load(out.with_name("split-joined.glb")); jp=jg.j["meshes"][0]["primitives"][0]
   assert n.array_equal(jg.accessor(jp["attributes"]["POSITION"]),split.astype(n.float32))
   assert n.array_equal(jg.accessor(jp["indices"]).astype(int),faces_split.reshape(-1))
   assert n.allclose(jg.accessor(jp["attributes"]["WEIGHTS_0"]).sum(1),1)
   assert split_src.read_bytes()==split_raw and joined["productionVerified"] is False
  # 두 고유 메시 노드의 같은 좌표계 표면을 하나의 스킨으로 연결.
  multi=g.Glb(raw)
  multi.j["nodes"]=[{"mesh":0},{"mesh":1}]
  multi.j["scenes"][0]["nodes"]=[0,1]
  multi.j["meshes"]=[]
  tf=n.asarray(tris)
  upper=n.min(pos[tf,1],axis=1)>=2
  for mask in (~upper,upper):
   indices=tf[mask].reshape(-1)
   used,remap=n.unique(indices,return_inverse=True)
   multi.j["meshes"].append({"primitives":[{"attributes":{"POSITION":multi.add_accessor(pos[used],5126,"VEC3",34962,True)},"indices":multi.add_accessor(remap,5123,"SCALAR",34963)}]})
  multi_raw=multi.to_bytes()
  multi_src=root/"multi.glb"; multi_src.write_bytes(multi_raw)
  with patch.object(g,"approved_original",return_value=(multi_raw,{"sha256":hashlib.sha256(multi_raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
   m=g.rig(multi_src,out.with_name("multi.glb"),root,{"autoBranches":{"levels":6}})
   mg=g.Glb.load(out.with_name("multi.glb"))
   assert len(mg.j["meshes"])==2 and len(mg.j["skins"])==1
   assert mg.j["nodes"][0]["skin"]==mg.j["nodes"][1]["skin"]==0
   assert mg.j["skins"][0]["skeleton"] in mg.j["scenes"][0]["nodes"]
   assert m["rigAuthoring"]["meshBinding"]["meshNodes"]==[0,1]
   for old_mesh,new_mesh in zip(multi.j["meshes"],mg.j["meshes"]):
    oa=old_mesh["primitives"][0]["attributes"]; na=new_mesh["primitives"][0]["attributes"]
    assert oa["POSITION"]==na["POSITION"]
    assert n.allclose(mg.accessor(na["WEIGHTS_0"]).sum(1),1)
   assert mg.bin.startswith(multi.bin) and multi_src.read_bytes()==multi_raw and m["productionVerified"] is False
  # 서로 다른 로컬 위치·회전·비균일 스케일을 유지하고 월드 기본 자세에서 공유 골격 연결.
  transformed=g.Glb(multi_raw)
  node=transformed.j["nodes"][1]
  node.update({"translation":[1,2,0],"rotation":[0,0,1,0],"scale":[2,.5,1]})
  matrix=g.node_local(node)
  attrs=transformed.j["meshes"][1]["primitives"][0]["attributes"]
  before_pos=transformed.accessor(attrs["POSITION"])
  local=(n.c_[before_pos,n.ones(len(before_pos))]@n.linalg.inv(matrix).T)[:,:3]
  attrs["POSITION"]=transformed.add_accessor(local,5126,"VEC3",34962,True)
  traw=transformed.to_bytes(); tsrc=root/"transformed.glb"; tsrc.write_bytes(traw)
  with patch.object(g,"approved_original",return_value=(traw,{"sha256":hashlib.sha256(traw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
   result=g.rig(tsrc,out.with_name("transformed.glb"),root,{"autoBranches":{"levels":6}})
   tg=g.Glb.load(out.with_name("transformed.glb")); binding=result["rigAuthoring"]["meshBinding"]
   assert binding["coordinateSystem"]=="WORLD_REST_BIND" and binding["skinCount"]==2
   assert tg.j["skins"][0]["joints"]==tg.j["skins"][1]["joints"]
   assert tg.j["nodes"][1]["translation"]==node["translation"] and tg.j["nodes"][1]["rotation"]==node["rotation"] and tg.j["nodes"][1]["scale"]==node["scale"]
   tw=g.Scene(tg).world()
   for nid in (0,1):
    skin=tg.j["skins"][tg.j["nodes"][nid]["skin"]]
    ibm=tg.accessor(skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
    assert all(n.allclose(tw[jid]@ibm[k],tw[nid],atol=1e-6) for k,jid in enumerate(skin["joints"]))
   va,fa,_=g.mesh_world_geometry(transformed,g.Scene(transformed)); vb,fb,_=g.mesh_world_geometry(tg,g.Scene(tg))
   assert n.array_equal(va,vb) and n.array_equal(fa,fb)
   assert tg.bin.startswith(transformed.bin) and tsrc.read_bytes()==traw and result["productionVerified"] is False
  spec["autoBranches"]["rootRelativePosition"]=[2,0,0]
  try: g.rig(src,out.with_name("bad.glb"),root,spec); assert False
  except ValueError: pass
  assert not out.with_name("bad.glb").exists()
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 모션 충돌 보정: 지정 구체 간격 유지와 실제 메시 중심 변화', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
pos=n.array([[0,0,0],[1,0,0],[2,0,0],[1,.2,0],[2,.2,0],[0,.2,0]],float)
tri=n.array([0,1,3,0,3,5,1,2,4,1,4,3])
b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":b.add_accessor(pos,5126,"VEC3",34962,True)},"indices":b.add_accessor(tri,5123,"SCALAR",34963)}]
spec={"joints":[{"name":"Root","parent":None,"position":[0,0,0]},{"name":"Mid","parent":"Root","position":[1,0,0]},{"name":"End","parent":"Mid","position":[2,0,0]}],"motions":[{"name":"Fold","duration":1,"loop":True,"tracks":{"Mid":{"axis":[0,0,1],"keys":[[0,0],[.5,165],[1,0]],"limitDegrees":170}},"collisionPairs":[{"joints":["Root","End"],"radii":[.16,.16]}]}]}
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/fold.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 with patch.object(g,"approved_original",return_value=(raw,{"sha256":hashlib.sha256(raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  r=g.rig(src,out,root,spec)
  qa=r["rigAuthoring"]["motions"][0]; collision=qa["collisionCorrection"]
  assert collision["correctedFrames"]>0 and collision["maxDepthBefore"]>.1
  assert collision["maxDepthAfter"]<1e-5 and collision["runtimeVerified"] is False
  assert qa["surfaceCenter"]["maxDisplacement"]>0 and qa["surfaceCenter"]["physicalMassVerified"] is False
  q=g.Glb.load(out); sc=g.Scene(q); anim=q.j["animations"][0]; joints=q.j["skins"][0]["joints"]
  for t in n.linspace(0,1,61):
   pose=sc.world(sc.sample(anim,float(t)))
   assert n.linalg.norm(pose[joints[0]][:3,3]-pose[joints[2]][:3,3])>=.32*n.linalg.norm(n.ptp(pos,axis=0))-1e-5
  assert src.read_bytes()==raw and r["productionVerified"] is False
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 보조 모션: 감쇠 스프링·관성 지연·반복 자세 연속성', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
p=n.array([[0,0,0],[1,0,0],[2,0,0],[1,.2,0],[2,.2,0],[0,.2,0]],float)
b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":b.add_accessor(p,5126,"VEC3",34962,True)},"indices":b.add_accessor(n.array([0,1,3,0,3,5,1,2,4,1,4,3]),5123,"SCALAR",34963)}]
spec={"joints":[{"name":"Root","parent":None,"position":[0,0,0]},{"name":"Mid","parent":"Root","position":[1,0,0]},{"name":"End","parent":"Mid","position":[2,0,0]}],"motions":[{"name":"Spring","duration":1,"loop":True,"tracks":{"Mid":{"axis":[0,0,1],"keys":[[0,0],[.5,60],[1,0]]}},"secondaryMotion":[{"driver":"Mid","joint":"End","axis":[0,0,1],"frequency":1.5,"damping":.7,"gain":.8,"limitDegrees":35}]}]}
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/spring.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 with patch.object(g,"approved_original",return_value=(raw,{"sha256":hashlib.sha256(raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  r=g.rig(src,out,root,spec)
  qa=r["rigAuthoring"]["motions"][0]["secondaryMotion"][0]
  assert 0<qa["peakDegrees"]<=35.00001 and qa["meanLagDegrees"]>1
  q=g.Glb.load(out); anim=q.j["animations"][0]; joints=q.j["skins"][0]["joints"]
  ch=next(c for c in anim["channels"] if c["target"]["node"]==joints[2])
  vals=q.accessor(anim["samplers"][ch["sampler"]]["output"])
  assert n.allclose(vals[0],vals[-1]) and n.allclose(n.linalg.norm(vals,axis=1),1)
  assert n.ptp(vals[:,2])>.05 and src.read_bytes()==raw
  assert all(c["target"]["node"]!=joints[0] for c in anim["channels"])
  secondary=spec["motions"][0]["secondaryMotion"][0]
  secondary.update({"gravityStrength":.45,"inertiaStrength":.2,"restDirection":[0,1,0]})
  physics=out.with_name("physics.glb")
  pr=g.rig(src,physics,root,spec)
  ev=pr["rigAuthoring"]["motions"][0]["secondaryMotion"][0]
  assert ev["peakGravityBiasDegrees"]>1 and ev["peakInertiaBiasDegrees"]>1
  pg=g.Glb.load(physics); pa=pg.j["animations"][0]; pc=next(c for c in pa["channels"] if c["target"]["node"]==joints[2])
  pv=pg.accessor(pa["samplers"][pc["sampler"]]["output"])
  assert n.allclose(pv[0],pv[-1]) and n.allclose(n.linalg.norm(pv,axis=1),1) and not n.allclose(vals,pv)
  assert ev["peakDegrees"]<=35.00001
  secondary["gravityStrength"]=3
  try: g.rig(src,out.with_name("bad-gravity.glb"),root,spec); assert False
  except ValueError: pass
  assert not out.with_name("bad-gravity.glb").exists()
  secondary["gravityStrength"]=.45
  spec["motions"][0]["secondaryMotion"][0]["frequency"]=100
  try: g.rig(src,out.with_name("bad.glb"),root,spec); assert False
  except ValueError: pass
  assert not out.with_name("bad.glb").exists()
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 관절 사슬 물리: 외력·고정점·길이 보존 및 실제 회전 키 제작', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
p=n.array([[x,y,0.] for x in range(5) for y in (-.15,.15)],float)
tri=n.array([[2*i,2*i+2,2*i+1,2*i+1,2*i+2,2*i+3] for i in range(4)]).reshape(-1)
b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":b.add_accessor(p,5126,"VEC3",34962,True)},"indices":b.add_accessor(tri,5123,"SCALAR",34963)}]
names=["Root","Driver","A","B","C"]
spec={"joints":[{"name":name,"parent":names[i-1] if i else None,"position":[i,0,0]} for i,name in enumerate(names)],"motions":[{"name":"Strand","duration":1,"tracks":{"Driver":{"axis":[0,0,1],"keys":[[0,0],[.5,25],[1,0]]}},"strandPhysics":[{"chain":["A","B","C"],"gravity":[0,-1,0],"wind":[0,0,.7],"limitDegrees":60}]}]}
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; out=root/"assets/inbox-hold/strand.glb"
 raw=b.to_bytes(); src.write_bytes(raw)
 with patch.object(g,"approved_original",return_value=(raw,{"sha256":hashlib.sha256(raw).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  r=g.rig(src,out,root,spec)
  e=r["rigAuthoring"]["motions"][0]["strandPhysics"][0]
  assert e["maxLengthError"]<1e-6 and 0<e["maxRotationDegrees"]<=60.00001 and e["runtimeVerified"] is False
  q=g.Glb.load(out); anim=q.j["animations"][0]; ids=q.j["skins"][0]["joints"]; sc=g.Scene(q)
  assert set(c["target"]["node"] for c in anim["channels"])==set(ids[1:4])
  for t in n.linspace(0,1,31):
   w=sc.world(sc.sample(anim,float(t)))
   assert all(abs(n.linalg.norm(w[a][:3,3]-w[b][:3,3])-1)<1e-5 for a,b in zip(ids[2:],ids[3:]))
  w=sc.world(sc.sample(anim,.75))
  assert abs(w[ids[-1]][2,3])>1e-4
  assert src.read_bytes()==raw and r["productionVerified"] is False
  spec["motions"][0]["strandPhysics"][0]["chain"]=["A","C","B"]
  try: g.rig(src,out.with_name("bad.glb"),root,spec); assert False
  except ValueError: pass
  assert not out.with_name("bad.glb").exists()
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 모션 재사용: 승인 원본의 기본 회전 제거·관절축 변환·출처 보존', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib,math
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
p=n.array([[x,y,0.] for x in range(4) for y in (-.15,.15)],float)
tri=n.array([[2*i,2*i+2,2*i+1,2*i+1,2*i+2,2*i+3] for i in range(3)]).reshape(-1)
b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":b.add_accessor(p,5126,"VEC3",34962,True)},"indices":b.add_accessor(tri,5123,"SCALAR",34963)}]
original=b.to_bytes()
donor=g.Glb(original)
def quat(deg): return [0.,0.,math.sin(math.radians(deg)/2),math.cos(math.radians(deg)/2)]
donor.j["nodes"].extend([{"name":"OldRoot","children":[2]},{"name":"OldJoint","translation":[1,0,0],"rotation":quat(30)}])
donor.j["skins"]=[{"joints":[1,2]}]
t=donor.add_accessor(n.array([0.,.5,1.]),5126,"SCALAR",minmax=True)
q=donor.add_accessor(n.array([quat(30),quat(90),quat(30)]),5126,"VEC4")
donor.j["animations"]=[{"name":"OldSwing","samplers":[{"input":t,"output":q,"interpolation":"LINEAR"}],"channels":[{"sampler":0,"target":{"node":2,"path":"rotation"}}]}]
donor_bytes=donor.to_bytes()
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d); src=root/"src.glb"; ds=root/"donor.glb"; out=root/"assets/inbox-hold/reuse.glb"
 src.write_bytes(original); ds.write_bytes(donor_bytes)
 def approved(path,game):
  data=pathlib.Path(path).read_bytes()
  return data,{"sha256":hashlib.sha256(data).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"}
 names=["Root","NewJoint","Tip"]
 spec={"joints":[{"name":name,"parent":names[i-1] if i else None,"position":[i,0,0]} for i,name in enumerate(names)],"motions":[{"name":"Reuse","loop":True,"retarget":{"source":str(ds),"clip":"OldSwing","speed":2,"mapping":{"NewJoint":{"joint":"OldJoint","basis":[0.,math.sqrt(.5),0.,math.sqrt(.5)],"limitDegrees":40}}}}]}
 with patch.object(g,"approved_original",side_effect=approved):
  r=g.rig(src,out,root,spec)
  qg=g.Glb.load(out); sc=g.Scene(qg); anim=qg.j["animations"][0]; ids=qg.j["skins"][0]["joints"]
  assert len(anim["channels"])==1 and anim["channels"][0]["target"]["node"]==ids[1]
  start=sc.sample(anim,0)[ids[1]]["rotation"]; peak=sc.sample(anim,.25)[ids[1]]["rotation"]
  assert n.allclose(n.abs(start),[0,0,0,1],atol=1e-6)
  assert n.allclose(n.abs(peak),[math.sin(math.radians(20)),0,0,math.cos(math.radians(20))],atol=1e-5)
  assert abs(sc.duration(anim)-.5)<1e-6 and len(r["originalFiles"])==2
  assert r["rigAuthoring"]["motions"][0]["retarget"]["translationCopied"] is False
  assert src.read_bytes()==original and ds.read_bytes()==donor_bytes and r["productionVerified"] is False
  # 원본 이름이 달라도 같은 관절 트리에서 자동 대응.
  donor.j["nodes"][2]["children"]=[3]
  donor.j["nodes"].append({"name":"OldTip","translation":[math.cos(math.radians(30)),-math.sin(math.radians(30)),0.]})
  donor.j["skins"][0]["joints"].append(3)
  ds.write_bytes(donor.to_bytes())
  del spec["motions"][0]["retarget"]["mapping"]
  automatic=out.with_name("auto-reuse.glb")
  ar=g.rig(src,automatic,root,spec)
  auto=ar["rigAuthoring"]["motions"][0]["retarget"]
  assert auto["automaticMapping"]["matchedJoints"]==3
  assert auto["mapping"]["NewJoint"]["joint"]=="OldJoint"
  ag=g.Glb.load(automatic); ac=g.Scene(ag)
  peak=ac.sample(ag.j["animations"][0],.25)[ids[1]]["rotation"]
  assert n.allclose(n.abs(peak),[0,0,.5,math.sqrt(.75)],atol=1e-5)
  # 관절 개수가 다른 동일 가지를 자동 대응하고 각 회전을 길이 비례 분배.
  dense={"joints":[{"name":"Root","parent":None,"position":[0,0,0]},
                    {"name":"A","parent":"Root","position":[.5,0,0]},
                    {"name":"B","parent":"A","position":[1,0,0]},
                    {"name":"Tip","parent":"B","position":[2,0,0]}],
         "motions":spec["motions"]}
  expanded=out.with_name("expanded.glb")
  er=g.rig(src,expanded,root,dense)
  ea=er["rigAuthoring"]["motions"][0]["retarget"]
  assert ea["automaticMapping"]["method"]=="BRANCH_CHAIN_ARCLENGTH_MATCH"
  assert ea["automaticMapping"]["sourceJoints"]==3 and ea["automaticMapping"]["targetJoints"]==4
  assert set(ea["mapping"])=={"A","B"}
  assert all(abs(ea["mapping"][k]["components"][0]["weight"]-.5)<1e-6 for k in ("A","B"))
  eg=g.Glb.load(expanded); es=g.Scene(eg); ei=eg.j["skins"][0]["joints"]
  ev=es.sample(eg.j["animations"][0],.25)
  for node in ei[1:3]:
   assert n.allclose(n.abs(ev[node]["rotation"]),[0,0,math.sin(math.radians(15)),math.cos(math.radians(15))],atol=1e-5)
  assert len(eg.j["animations"][0]["channels"])==2 and all(c["target"]["node"]!=ei[0] for c in eg.j["animations"][0]["channels"])
  assert er["productionVerified"] is False and src.read_bytes()==original
  # 기존 재사용 회전에 공격/접촉 목표를 합성하고 창 밖 자세와 루트는 유지.
  contact_spec={"joints":dense["joints"],"motions":[dict(spec["motions"][0],contacts=[{"chain":["A","B","Tip"],"target":[1.6,.3,0],"window":[.2,.8],"limitDegrees":100,"preserveMotion":True}])]}
  cr=g.rig(src,out.with_name("reuse-contact.glb"),root,contact_spec)
  ce=cr["rigAuthoring"]["motions"][0]["contactCorrection"][0]
  assert ce["preservedBaseMotion"] and ce["meanErrorAfter"]<ce["meanErrorBefore"],ce
  cg=g.Glb.load(out.with_name("reuse-contact.glb")); cs=g.Scene(cg); ca=cg.j["animations"][0]; ci=cg.j["skins"][0]["joints"]
  assert len(ca["channels"])==len({ch["target"]["node"] for ch in ca["channels"]})==2
  for tt in (0,.05,.45,.5):
   for k in (1,2):
    assert abs(n.dot(cs.sample(ca,tt)[ci[k]]["rotation"],es.sample(eg.j["animations"][0],tt)[ei[k]]["rotation"]))>.99999
  # 수직형 사슬의 저속·저고도 구간 자동 접지 후보 추론.
  vertical=g.Glb(original)
  va=vertical.j["meshes"][0]["primitives"][0]["attributes"]
  va["POSITION"]=vertical.add_accessor(p[:,[1,0,2]],5126,"VEC3",34962,True)
  vr=vertical.to_bytes(); vs=root/"vertical.glb"; vs.write_bytes(vr)
  plateau=g.Glb(donor.to_bytes())
  pt=plateau.add_accessor(n.array([0.,.35,.65,1.]),5126,"SCALAR",minmax=True)
  pq=plateau.add_accessor(n.array([quat(30),quat(30),quat(90),quat(30)]),5126,"VEC4")
  plateau.j["animations"][0]["samplers"][0].update({"input":pt,"output":pq})
  ds.write_bytes(plateau.to_bytes())
  vertical_spec={"joints":[{"name":"Root","parent":None,"position":[0,3,0]},{"name":"Hip","parent":"Root","position":[0,2.5,0]},{"name":"Knee","parent":"Hip","position":[0,1.25,0]},{"name":"Foot","parent":"Knee","position":[0,0,0]}],"motions":[{"name":"Plant","loop":True,"autoGroundContact":True,"retarget":{"source":str(ds),"clip":"OldSwing","mapping":{"Hip":"OldJoint"}}}]}
  planted=g.rig(vs,out.with_name("planted.glb"),root,vertical_spec)
  pe=planted["rigAuthoring"]["motions"][0]
  assert pe["automaticGroundContact"]["selectedCount"]==1 and pe["automaticGroundContact"]["footSurfaceVerified"] is False
  assert pe["contactCorrection"][0]["automaticGround"] and pe["contactCorrection"][0]["chain"]==["Hip","Knee","Foot"]
  pg=g.Glb.load(out.with_name("planted.glb")); pi=pg.j["skins"][0]["joints"]
  assert all(ch["target"]["node"]!=pi[0] for ch in pg.j["animations"][0]["channels"])
  ds.write_bytes(donor.to_bytes())
  # 기존 제작 엔진처럼 단위 변환 메시 노드 아래 골격이 있는 원본도 자동 재사용.
  donor.j["nodes"][0]["children"]=[1]
  ds.write_bytes(donor.to_bytes())
  attached=g.rig(src,out.with_name("attached-donor.glb"),root,spec)
  assert attached["rigAuthoring"]["motions"][0]["retarget"]["mapping"]["NewJoint"]["joint"]=="OldJoint"
  del donor.j["nodes"][0]["children"]
  # 다른 분기 구조: 원본 회전 전체를 보존하고 대상의 추가 가지는 기본 로컬 자세 유지.
  spec["motions"][0]["retarget"]["adaptBranches"]=True
  extra={"joints":spec["joints"]+[{"name":"Extra","parent":"Root","position":[0,.12,0]}],"motions":spec["motions"]}
  ex=g.rig(src,out.with_name("extra-branch.glb"),root,extra)
  exa=ex["rigAuthoring"]["motions"][0]["retarget"]["automaticMapping"]
  assert exa["method"]=="ACTIVE_BRANCH_ADAPTATION"
  assert exa["unmappedTargetJoints"]==["Extra"] and exa["sourceAnimatedRotationCoverage"]==1
  exg=g.Glb.load(out.with_name("extra-branch.glb")); exids=exg.j["skins"][0]["joints"]
  assert all(ch["target"]["node"]!=exids[3] for ch in exg.j["animations"][0]["channels"])
  # 원본의 미동작 추가 가지는 생략 가능하지만 그 가지의 동작은 생략 금지.
  donor.j["nodes"][1]["children"].append(4)
  donor.j["nodes"].append({"name":"StaticSide","translation":[0,1,0]})
  donor.j["skins"][0]["joints"].append(4)
  ds.write_bytes(donor.to_bytes())
  subset=g.rig(src,out.with_name("static-branch.glb"),root,spec)
  sub=subset["rigAuthoring"]["motions"][0]["retarget"]["automaticMapping"]
  assert sub["unmappedSourceJoints"]==["StaticSide"] and sub["sourceAnimatedRotationCoverage"]==1
  donor.j["animations"][0]["channels"].append({"sampler":0,"target":{"node":4,"path":"rotation"}})
  ds.write_bytes(donor.to_bytes())
  try: g.rig(src,out.with_name("lost-active.glb"),root,spec); assert False
  except ValueError: pass
  assert not out.with_name("lost-active.glb").exists()
  donor.j["animations"][0]["channels"].pop()
  donor.j["skins"][0]["joints"].pop()
  donor.j["nodes"][1]["children"].pop()
  donor.j["nodes"].pop()
  del spec["motions"][0]["retarget"]["adaptBranches"]
  # 같은 수의 관절이라도 계층이 다르면 임의 대응 금지.
  donor.j["nodes"][1]["children"]=[2,3]
  del donor.j["nodes"][2]["children"]
  ds.write_bytes(donor.to_bytes())
  try: g.rig(src,out.with_name("bad-tree.glb"),root,spec); assert False
  except ValueError: pass
  assert not out.with_name("bad-tree.glb").exists()
  spec["motions"][0]["retarget"]["mapping"]={"Root":"OldJoint"}
  try: g.rig(src,out.with_name("bad.glb"),root,spec); assert False
  except ValueError: pass
  assert not out.with_name("bad.glb").exists()
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 다족 보행 제작: 실제 다리 궤적·위상·반복 자세 및 루트 보존', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d)
 for count in (2,4,6,8):
  j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
  raw=json.dumps(j).encode(); raw+=b" "*((-len(raw))%4)
  b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
  joints=[{"name":"Root","parent":None,"position":[0,1.65,0]}]
  for side in (-1,1):
   for rank in range(count//2):
    z=(rank-(count//2-1)/2)*.65
    tag=("L" if side<0 else "R")+str(rank)
    for name,parent,y,dz in (("Hip","Root",1.4,0),("Knee","Hip"+tag,.7,.28),("Foot","Knee"+tag,0,0)):
     joints.append({"name":name+tag,"parent":parent,"position":[side*.55,y,z+dz]})
  pos=[];tri=[]
  for row in joints:
   x,y,z=row["position"]; k=len(pos)
   pos.extend([[x-.06,y,z],[x+.06,y,z],[x,y+.07,z+.04]])
   tri.extend([k,k+1,k+2])
  b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":b.add_accessor(n.array(pos),5126,"VEC3",34962,True)},"indices":b.add_accessor(n.array(tri),5123,"SCALAR",34963)}]
  source=b.to_bytes(); src=root/("gait"+str(count)+".glb"); src.write_bytes(source)
  out=root/"assets/inbox-hold"/("walk"+str(count)+".glb")
  spec={"joints":joints,"motions":[{"name":"Walk","duration":.8,"loop":True,"gait":{"strideRatio":.12,"liftRatio":.08}}]}
  with patch.object(g,"approved_original",return_value=(source,{"sha256":hashlib.sha256(source).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
   result=g.rig(src,out,root,spec)
  e=result["rigAuthoring"]["motions"][0]
  gait=e["proceduralGait"]
  assert gait["legCount"]==count and gait["inPlace"] and not gait["groundCollisionVerified"]
  assert len(e["contactCorrection"])==count
  assert set(row["phase"] for row in gait["legs"])=={0,.5}
  assert all(row["meanErrorAfter"]<row["meanErrorBefore"]*.45+1e-8 for row in e["contactCorrection"])
  q=g.Glb.load(out); scene=g.Scene(q); anim=q.j["animations"][0]; ids=q.j["skins"][0]["joints"]
  assert len(anim["channels"])==count*2 and all(ch["target"]["node"]!=ids[0] and ch["target"]["path"]=="rotation" for ch in anim["channels"])
  start=scene.sample(anim,0); finish=scene.sample(anim,.8)
  assert all(abs(n.dot(start[node]["rotation"],finish[node]["rotation"]))>.99999 for node in start)
  assert e["maxVertexDisplacement"]>0 and not result["productionVerified"] and src.read_bytes()==source
  if count in (2,4):
   for mode in ("run","sprint","turn"):
    options={"mode":mode}
    if mode=="turn":options["turnDegrees"]=25
    spec["motions"][0]["gait"]=options
    target=out.with_name(mode+str(count)+".glb")
    with patch.object(g,"approved_original",return_value=(source,{"sha256":hashlib.sha256(source).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
     mr=g.rig(src,target,root,spec)
    me=mr["rigAuthoring"]["motions"][0]
    mg=me["proceduralGait"]
    assert mg["mode"]==mode and mg["legCount"]==count and mg["inPlace"]
    if mode=="turn":
     assert mg["requestedTurnDegrees"]==25 and all(0<row["turnArcDegrees"]<=25.00001 for row in mg["legs"])
     assert mg["minStanceLegs"]>0
    else:
     assert mg["aerialPhaseFraction"]>0 and mg["stanceRatio"]<.5
     if mode=="sprint" and count==4:assert mg["pattern"]=="bound"
    assert all(row["meanErrorAfter"]<row["meanErrorBefore"]*.45+1e-8 for row in me["contactCorrection"])
    model=g.Glb.load(target); sc0=g.Scene(model); anim0=model.j["animations"][0]; ids0=model.j["skins"][0]["joints"]
    assert len(anim0["channels"])==count*2 and all(ch["target"]["node"]!=ids0[0] for ch in anim0["channels"])
    a0=sc0.sample(anim0,0); a1=sc0.sample(anim0,.8)
    assert all(abs(n.dot(a0[node]["rotation"],a1[node]["rotation"]))>.99999 for node in a0)
    assert src.read_bytes()==source and not mr["productionVerified"]
  if count in (2,4):
   for mode in ("jump","land","dodge","brake"):
    options={"mode":mode}
    if mode=="dodge":options["dodgeSide"]=-1
    spec["motions"][0]["loop"]=False
    spec["motions"][0]["gait"]=options
    target=out.with_name(mode+str(count)+".glb")
    with patch.object(g,"approved_original",return_value=(source,{"sha256":hashlib.sha256(source).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
     result=g.rig(src,target,root,spec)
    e=result["rigAuthoring"]["motions"][0]
    evidence=e["proceduralGait"]
    assert evidence["mode"]==mode and not evidence["loop"] and evidence["poseOnly"]
    assert evidence["legCount"]==count and evidence["inPlace"] and not evidence["groundCollisionVerified"]
    if mode=="dodge":assert evidence["dodgeSide"]==-1
    if mode in ("jump","land"):assert evidence["pattern"]=="synchronous" and evidence["aerialPhaseFraction"]>0
    assert all(row["meanErrorAfter"]<row["meanErrorBefore"]*.45+1e-8 for row in e["contactCorrection"])
    model=g.Glb.load(target); sc0=g.Scene(model); anim0=model.j["animations"][0]; ids0=model.j["skins"][0]["joints"]
    assert len(anim0["channels"])==count*2 and all(ch["target"]["node"]!=ids0[0] for ch in anim0["channels"])
    finish=sc0.sample(anim0,.8)
    assert all(abs(finish[node]["rotation"][3])>.99999 for node in finish)
    if mode=="land":
     start=sc0.sample(anim0,0)
     assert any(abs(start[node]["rotation"][3])<.999 for node in start)
    assert src.read_bytes()==source and not result["productionVerified"]
   spec["motions"][0]["loop"]=True
   spec["motions"][0]["gait"]={"mode":"jump"}
   with patch.object(g,"approved_original",return_value=(source,{"sha256":hashlib.sha256(source).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
    try:g.rig(src,out.with_name("bad-jump"+str(count)+".glb"),root,spec);assert False
    except ValueError:pass
   assert not out.with_name("bad-jump"+str(count)+".glb").exists()
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});


test('공용 전투 자세 제작: 연타·패링·반격 및 사지 분리', {skip: !hasNumpy}, () => {
  const script = `import sys,tempfile,pathlib,json,struct,hashlib
sys.path.insert(0,"tools/devloop")
import glb_tool as g
import numpy as n
from unittest.mock import patch
j={"asset":{"version":"2.0"},"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":[]}],"buffers":[{"byteLength":0}]}
raw=json.dumps(j).encode();raw+=b" "*((-len(raw))%4)
b=g.Glb(b"glTF"+struct.pack("<II",2,20+len(raw))+struct.pack("<II",len(raw),0x4e4f534a)+raw)
joints=[{"name":"Root","parent":None,"position":[0,1.65,0]}]
for side,tag in ((-1,"L"),(1,"R")):
 for name,parent,x,y,z in (("Hip","Root",.55,1.4,0),("Knee","Hip"+tag,.55,.7,.28),("Foot","Knee"+tag,.55,0,0),("Shoulder","Root",.45,1.85,0),("Elbow","Shoulder"+tag,.78,1.85,.25),("Hand","Elbow"+tag,1.11,1.85,0)):
  joints.append({"name":name+tag,"parent":parent,"position":[side*x,y,z]})
pos=[];tri=[]
for row in joints:
 x,y,z=row["position"];k=len(pos)
 pos.extend([[x-.045,y,z],[x+.045,y,z],[x,y+.055,z+.03]])
 tri.extend([k,k+1,k+2])
b.j["meshes"][0]["primitives"]=[{"attributes":{"POSITION":b.add_accessor(n.array(pos),5126,"VEC3",34962,True)},"indices":b.add_accessor(n.array(tri),5123,"SCALAR",34963)}]
source=b.to_bytes()
with tempfile.TemporaryDirectory() as d:
 root=pathlib.Path(d);src=root/"source.glb";src.write_bytes(source)
 for mode in ("strike","combo","parry","counter","moving","sword","heavy","claw","hitReact","stagger"):
  profile=mode if mode in ("sword","heavy","claw") else "unarmed"
  combat={"mode":"counter" if mode=="moving" else "strike" if profile!="unarmed" else mode,"profile":profile}
  if mode=="sword":combat["visualMarker"]={"joint":"HandR","offset":[0,0,.25]}
  clip={"name":"Action","duration":1.5,"loop":False,"combat":combat}
  if mode=="moving":clip["gait"]={"mode":"dodge"}
  spec={"joints":joints,"motions":[clip]}
  out=root/"assets/inbox-hold"/(mode+".glb")
  with patch.object(g,"approved_original",return_value=(source,{"sha256":hashlib.sha256(source).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
   result=g.rig(src,out,root,spec)
  e=result["rigAuthoring"]["motions"][0]; evidence=e["proceduralCombat"]
  assert len(evidence["chains"])==2 and evidence["hits"]==(3 if mode=="combo" else 1)
  assert not evidence["weaponGeometryVerified"] and not evidence["damageAuthority"]
  assert len(evidence["poseEvents"])==(3 if mode=="combo" else 2)
  assert evidence["profile"]==profile
  assert all(row["terminalPathLength"]>0 and row["terminalPeakSpeed"]>0 for row in evidence["chains"])
  if mode in ("hitReact","stagger"):assert all(row["kind"]=="RECOIL_POSE" for row in evidence["poseEvents"])
  if mode=="heavy":assert all(abs(row["phase"]-.58)<1e-6 for row in evidence["poseEvents"])
  if mode=="sword":
   marker=evidence["visualMarker"]
   assert marker["joint"]=="HandR" and marker["pathLength"]>0 and marker["peakSpeed"]>0 and not marker["collisionVerified"]
  assert all(row["meanErrorAfter"]<row["meanErrorBefore"]*.45+1e-8 for row in e["contactCorrection"])
  q=g.Glb.load(out);sc=g.Scene(q);anim=q.j["animations"][0];ids=q.j["skins"][0]["joints"]
  assert len(anim["channels"])==(8 if mode=="moving" else 4)
  assert all(ch["target"]["node"]!=ids[0] and ch["target"]["path"]=="rotation" for ch in anim["channels"])
  finish=sc.sample(anim,1.5)
  assert all(abs(finish[node]["rotation"][3])>.99999 for node in finish)
  assert src.read_bytes()==source and not result["productionVerified"]
  # 기존 몸통 없는 골격은 유지하고, 몸통 관절이 존재하는 체형에서만 연동을 제작.
 torso=[{"name":"Root","parent":None,"position":[0,1.65,0]},{"name":"Waist","parent":"Root","position":[0,1.75,0]},{"name":"Chest","parent":"Waist","position":[0,1.85,0]}]
 torso.extend(dict(row,parent="Chest") if row["name"].startswith("Shoulder") else dict(row) for row in joints[1:])
 clip={"name":"BodyCounter","duration":1.5,"loop":False,"combat":{"mode":"counter","profile":"heavy","bodyMotion":True},"gait":{"mode":"dodge"}}
 spec={"joints":torso,"motions":[clip]}
 target=root/"assets/inbox-hold/body.glb"
 with patch.object(g,"approved_original",return_value=(source,{"sha256":hashlib.sha256(source).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  result=g.rig(src,target,root,spec)
 e=result["rigAuthoring"]["motions"][0];body=e["proceduralCombat"]["bodyMotion"]
 assert body["joints"]==["Waist","Chest"] and body["lowerBodyAncestorsExcluded"] and not body["physicalMassVerified"]
 assert all(row["meanErrorAfter"]<row["meanErrorBefore"]*.45+1e-8 for row in e["contactCorrection"])
 q=g.Glb.load(target);sc=g.Scene(q);anim=q.j["animations"][0];ids=q.j["skins"][0]["joints"]
 assert len(anim["channels"])==10 and all(ch["target"]["node"]!=ids[0] for ch in anim["channels"])
 peak=sc.sample(anim,.96)
 assert all(abs(peak[ids[i]]["rotation"][3])<.9999 for i in (1,2))
 assert all(abs(v["rotation"][3])>.99999 for v in sc.sample(anim,1.5).values())
 assert src.read_bytes()==source and not result["productionVerified"]
 for mode in ("wuxia","airStrike","spinStrike","knockdownGetup"):
  clip={"name":"AdvancedAction","duration":1.5,"loop":False,"combat":{"mode":mode,"profile":"sword"}}
  spec={"joints":torso,"motions":[clip]}
  out=root/"assets/inbox-hold"/(mode+".glb")
  with patch.object(g,"approved_original",return_value=(source,{"sha256":hashlib.sha256(source).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
   result=g.rig(src,out,root,spec)
  e=result["rigAuthoring"]["motions"][0];combat=e["proceduralCombat"]
  assert combat["mode"]==mode and combat["bodyMotion"]["joints"]==["Waist","Chest"]
  assert not combat["damageAuthority"] and not combat["runtimeVerified"] and not combat["rootMotionGenerated"]
  assert not combat["physicalFallVerified"] and not combat["fullBodySpinGenerated"]
  assert all(row["terminalPathLength"]>0 for row in combat["chains"])
  assert all(row["meanErrorAfter"]<row["meanErrorBefore"]*.45+1e-8 for row in e["contactCorrection"])
  q=g.Glb.load(out);sc=g.Scene(q);anim=q.j["animations"][0];ids=q.j["skins"][0]["joints"]
  assert all(ch["target"]["node"]!=ids[0] and ch["target"]["path"]=="rotation" for ch in anim["channels"])
  assert all(abs(v["rotation"][3])>.99999 for v in sc.sample(anim,1.5).values())
  if mode=="wuxia":
   assert combat["hits"]==3 and len(combat["poseEvents"])==3
   assert combat["poseEvents"][0]["chain"]!=combat["poseEvents"][1]["chain"]
   middle=sc.sample(anim,.5)
   assert any(abs(middle[node]["rotation"][3])<.999 for node in middle)
  elif mode=="airStrike":
   assert e["proceduralGait"]["mode"]=="jump" and e["proceduralGait"]["aerialPhaseFraction"]>0
   assert all(abs(row["phase"]-.62)<1e-6 for row in combat["poseEvents"])
  elif mode=="spinStrike":
   assert combat["bodyMotion"]["yawLimitDegrees"]==80
   pose=sc.sample(anim,.87)
   assert abs(pose[ids[2]]["rotation"][3])<.95
  else:
   assert e["proceduralGait"]["mode"]=="knockdownGetup"
   assert {row["kind"] for row in combat["poseEvents"]}=={"BRACE_POSE","RECOVERY_POSE"}
   assert combat["bodyMotion"]["pitchLimitDegrees"]==78
  assert src.read_bytes()==source and not result["productionVerified"]
 spec={"joints":joints,"motions":[{"name":"BodyCounter","duration":1.5,"loop":False,"combat":{"mode":"counter","profile":"heavy","bodyMotion":True},"gait":{"mode":"dodge"}}]}
 spec["joints"]=joints
 with patch.object(g,"approved_original",return_value=(source,{"sha256":hashlib.sha256(source).hexdigest()},{"author":"fixture","source":"https://example.invalid/test"})):
  try:g.rig(src,target.with_name("bad-body.glb"),root,spec);assert False
  except ValueError:pass
 assert not target.with_name("bad-body.glb").exists()
`;
  const r=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:120000});
  assert.equal(r.status,0,r.stderr+r.stdout);
});
