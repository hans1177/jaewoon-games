// [드롭박스 전체 자동 인입] 기존 등록 워크플로 안에서만 돌고, 256색·형식 검사를 거쳐 기존 등록기로 넘긴다.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
const wf = fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml', 'utf8');
const py = fs.readFileSync('tools/devloop/dropbox_inbox.py', 'utf8');
test('기존 등록 워크플로의 한 단계로 연결', () => {
  assert.match(wf, /name: Import all Dropbox inbox assets \(auto-checked\)/);
  assert.match(wf, /python3 tools\/devloop\/dropbox_inbox\.py/);
  assert.match(wf, /github\.event_name == 'schedule' \|\| github\.event_name == 'repository_dispatch'/, '기존 정기·알림 인입 유지');
  // 일반 수동 등록 최초 요청만 정식 인입에 포함한다. 재실행·특수 등록·게시 실행은 기존 범위 유지.
  const normal = "(github.event_name == 'workflow_dispatch' && github.ref == 'refs/heads/main' && github.run_attempt == 1 && inputs.studio_regrant != true && inputs.studio_reregister != true && inputs.register_v5 != true && inputs.upgrade_cargo_quality != true && inputs.animal_preview != true && inputs.publish_after_register != true)";
  for (const step of ['Create scoped Dropbox intake app token', 'Import all Dropbox inbox assets (auto-checked)']) {
    const at = wf.indexOf('name: ' + step);
    assert.ok(at >= 0);
    const guard = wf.slice(at).match(/^name:[^\n]*\n(?:[^\n]*\n)*?        if: ([^\n]+)/)?.[1];
    assert.ok(guard?.includes(normal), step);
    assert.ok(guard?.includes("(github.event_name == 'workflow_dispatch' && inputs.scheduled_recovery == true)"), step);
  }
  assert.match(wf, /gh workflow run owner-mare-essentia-assets\.yml --repo "\$repo" --ref main/);
  assert.match(wf, /git push -q origin "HEAD:refs\/heads\/\$branch"/, '후보 브랜치로만 push');
  assert.doesNotMatch(wf, /git push -q origin HEAD:main/, 'main 직접 push 금지');
  assert.ok(!fs.existsSync('.github/workflows/mare-dropbox-inbox.yml'), '새 워크플로 금지');
});
test('자동 검사 규칙', () => {
  assert.match(py, /from asset_color_check import color_problem/, '256색 금지');
  assert.match(py, /ROOT_FOLDER = "\/Vibe2Transfer\/inbox"/);
  assert.match(py, /\(png\|jpg\|jpeg\|glb\)\$/, 'FBX(LFS) 제외');
  assert.match(py, /register_asset\.py/, '기존 정본 등록기 사용');
  assert.ok(!/print\([^)]*DROPBOX_(APP|REFRESH)/.test(py), '비밀값 출력 금지');
});

test('지시서 소형 UI 6종은 실제 투명 RGBA 규격만 허용하고 팔레트·감색은 막는다', () => {
  // The test uses the real format/color gates with a deterministic image decoder boundary.
  const code=String.raw`
import io,struct,sys,types
from pathlib import Path
sys.path.insert(0,str(Path("tools/devloop").resolve()))
import dropbox_inbox as scan
images={}
class Raster:
    def __init__(self,w,h,mode,alpha,ncolors):
        self.size,self.mode,self.alpha,self.ncolors=(w,h),mode,alpha,ncolors
    def __enter__(self): return self
    def __exit__(self,*exc): pass
    def getchannel(self,key):
        assert key=="A"
        return types.SimpleNamespace(getextrema=lambda:self.alpha)
    def convert(self,mode):
        assert mode=="RGB"
        return self
    def getcolors(self,maxcolors):
        assert maxcolors==256
        return self.ncolors
def open_image(stream):
    assert isinstance(stream, io.BytesIO), "inspect the submitted bytes without a shared scratch path"
    return images[stream.read()]
sys.modules["PIL"]=types.SimpleNamespace(Image=types.SimpleNamespace(open=open_image))
def raster(w,h,depth=8,kind=6,mode="RGBA",alpha=(0,255),ncolors=None):
    data=b"\x89PNG\r\n\x1a\n"+b"\x00\x00\x00\rIHDR"+struct.pack(">IIBBBBB",w,h,depth,kind,0,0,0)
    data+=bytes([len(images)])+b"fixture pixels"
    images[data]=Raster(w,h,mode,alpha,ncolors)
    return data
slots={
    **{name:(256,96) for name in ("ui_frame_tab_on","ui_frame_tab_off","ui_button_gold","ui_button_green","ui_button_grey")},
    "ui_haggle_needle":(64,256),
}
for name,(w,h) in slots.items():
    fn=name+".png"
    raw=raster(w,h)
    assert scan.check_image("CardArt",fn,raw)==((fn,raw),None),fn
    assert scan.check_image("CardArt",fn,raster(w,h+1))[1].startswith("UI 크기"),fn
    assert scan.check_image("CardArt",fn,raster(w,h,alpha=(255,255)))[1].startswith("소형 UI"),fn
    assert scan.check_image("CardArt",fn,raster(w,h,depth=16))[1].startswith("소형 UI"),fn
    assert scan.check_image("CardArt",fn,raster(w,h,kind=2,mode="RGB"))[1].startswith("소형 UI"),fn
    assert "256색 팔레트" in scan.check_image("CardArt",fn,raster(w,h,kind=3,mode="P"))[1],fn
    assert "실제 색이 256개 이하" in scan.check_image("CardArt",fn,raster(w,h,ncolors=[(w*h,(1,2,3))]))[1],fn
assert scan.check_image("CardArt","ui_unlisted.png",raster(256,96))[1].startswith("크기")
assert scan.check_image("Goods","ui_button_gold.png",raster(256,96))[1].startswith("크기")
assert scan.check_image("Goods","too_wide.png",raster(4097,128))[1].startswith("크기")
print("MARE_UI_RASTER_RULES=6")
`;
  const result=spawnSync('python3',['-c',code],{encoding:'utf8',timeout:10000});
  assert.equal(result.status,0,result.stderr);
  assert.match(result.stdout,/MARE_UI_RASTER_RULES=6/);
});
test('일반 인입 후보 검사 완료 이벤트는 정확한 SHA 및 필수 검사 3종을 확인한다', () => {
  assert.ok(wf.includes("branches: ['mare-dropbox-card-*', 'mare-dropbox-inbox-*']"));
  assert.ok(wf.includes('(.head.ref | test("^mare-dropbox-inbox-[0-9]+$"))'));
  assert.ok(wf.includes('.head.repo.full_name == $repo'));
  assert.ok(wf.includes('.head.sha == $event_head'));
  assert.ok(wf.includes('.head_sha == $sha and .app.slug == "github-actions"'));
  assert.ok(wf.includes('group_by(.name)'));
  assert.ok(wf.includes('length == 3 and all(.[]; .pass)'));
  assert.ok(wf.includes('if [[ "$GITHUB_EVENT_NAME" == workflow_run ]]; then exit 0; fi'));
});

test('승인된 카드 원본만 하나 선택하고 기존 ID에 다른 원본을 덮어쓰지 않는다',()=>{
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.ok(uploader.includes('actual === approved'));
  assert.ok(uploader.includes('CARD_APPROVED_SOURCE_NOT_FOUND'));
  assert.ok(uploader.includes('item !== selected'));
  assert.ok(uploader.includes("item.kind === 'CardArt' && !regionalCardArt && (approvedImages[id] ||"));
  assert.ok(uploader.includes('MODEL_ORIGINAL_REVIEW_REQUIRED'));
  assert.ok(uploader.includes('MARE_ASSET_REPLACEMENT_ROLLBACK=OLD_IDS_PRESERVED'));
  // 승인 원화 전체 복구기의 실제 파일명 규칙 및 기존 번호 보호를 검증한다.
  const recoveryStart=wf.indexOf("id: card_recovery");
  const recoveryEnd=wf.indexOf("PYRECOVERY\n",recoveryStart);
  assert.ok(recoveryStart>=0 && recoveryEnd>recoveryStart);
  const recovery=wf.slice(recoveryStart,recoveryEnd);
  assert.ok(recovery.includes("for card,digest in doc.get('approved',{}).items():"));
  const rule=recovery.match(/re\.fullmatch\(r'([^']+)',card\)/);
  assert.ok(rule);
  const exact=new RegExp('^(?:'+rule[1]+')$');
  for(const name of ['event_title_ship','event_title_parchment','history_open','history_map','history_record']) assert.ok(exact.test('CardArt/'+name),name);
  for(const name of ['CardArt/../history_open','Other/history_open','CardArt/history_open.png']) assert.ok(!exact.test(name),name);
  assert.ok(recovery.includes("name in sealed or card in doc.get('modelOriginals',{})"));
  assert.ok(recovery.includes("old.get('sourceSha256')==digest and old.get('usePermissionGranted') is True"));
  assert.ok(recovery.includes("not old.get('sourceSha256') and old.get('usePermissionGranted') is True"));
  assert.ok(recovery.includes("source.is_symlink()"));
  assert.ok(recovery.includes("hashlib.sha256(raw).hexdigest()!=digest"));
});

test('재질은 기존 실제 업로더의 CC0 출처 및 해시 조건을 먼저 검증한다', () => {
  const register = fs.readFileSync('tools/devloop/register_asset.py', 'utf8');
  const start = register.indexOf('if not why and kind == "Materials":');
  assert.ok(start >= 0);
  const guard = register.slice(start, register.indexOf('if not why and h in blocked', start));
  assert.ok(guard.includes('m.get("license") != "CC0-1.0"'));
  assert.ok(guard.includes('CC0_MATERIAL_SOURCE_METADATA_REQUIRED'));
  assert.ok(guard.includes('m["sourceSha256"] != h'));
  assert.ok(guard.includes('CC0_MATERIAL_SOURCE_HASH_MISMATCH'));
  assert.ok(start < register.indexOf('shutil.move(src, dst)'));
});

test('기존 실패가 있으면 승인된 카드배틀 화면 교체의 반복 업로드를 보류한다', () => {
  const uploader = fs.readFileSync('tools/mare-essentia-upload-assets.mjs', 'utf8');
  const orderStart = uploader.indexOf('const existingBattleUi = new Set(');
  const orderEnd = uploader.indexOf('// [원본 보호]', orderStart);
  assert.ok(orderStart >= 0 && orderEnd > orderStart);
  const ui = {kind:'CardArt', ext:'.png', name:'ui_button_ink'};
  const newUi = {kind:'CardArt', ext:'.png', name:'ui_new'};
  const card = {kind:'CardArt', ext:'.png', name:'af_28'};
  const plan = [ui, newUi, card];
  const registry = {assets:{'CardArt/ui_button_ink':{assetId:'123'}}};
  new Function('plan','registry',uploader.slice(orderStart,orderEnd))(plan,registry);
  assert.deepEqual(plan,[newUi,card,ui]);
  const guardStart = uploader.indexOf('if (battleUiArt && failures.length)');
  const guardEnd = uploader.indexOf('previousTypeAssets.set(id, {...old});',guardStart);
  assert.ok(guardStart >= 0 && guardEnd > guardStart);
  const guard = uploader.slice(guardStart,guardEnd);
  const mayUpload = new Function('battleUiArt','failures','id','console',
    guard + 'return true;');
  const logger = {log(){}};
  assert.notEqual(mayUpload(true,['CardArt/af_28: MODEL_ORIGINAL_REVIEW_REQUIRED'],'CardArt/ui_button_ink',logger),true);
  assert.equal(mayUpload(true,[],'CardArt/ui_button_ink',logger),true);
  assert.equal(mayUpload(false,['other failure'],'CardArt/history_open',logger),true);
  assert.ok(uploader.includes('MARE_ASSET_REPLACEMENT_ROLLBACK=OLD_IDS_PRESERVED'));
});

 test('백과사전 전용 PNG 원본 보존 및 문양 검수 대기', () => {
  const uploader = fs.readFileSync('tools/mare-essentia-upload-assets.mjs', 'utf8');
  for (const [name, size] of Object.entries({bg_book:'1600, 1000',tab_sheet:'1024, 1024',map_world:'2048, 1024',scale_people:'512, 512'})) {
    assert.ok(py.includes('"ency_' + name + '": (' + size + ')'));
  }
  const start = py.indexOf('if encyclopedia_size is not None:');
  const end = py.indexOf('# 메뉴/흥정 제작 지시서', start);
  const guard = py.slice(start, end);
  assert.ok(start >= 0 && end > start);
  assert.ok(guard.includes('return (fn, raw), None'));
  assert.ok(guard.includes('im.mode != "RGBA"'));
  assert.ok(guard.includes('for index in range(16):'));
  assert.ok(guard.includes('256 - bounds[3]) < 21'));
  assert.ok(end < py.indexOf('im.convert("RGB").save(buf, "JPEG"'));
  const review = py.slice(py.indexOf('if kind == "CardArt" and fn == "ency_tab_sheet.png":'), py.indexOf('# 대륙 원화는 기존 시각 검수'));
  assert.ok(review.includes('approved_doc.get("approved", {}).get(card) != digest'));
  assert.ok(review.includes('status="pending_review"'));
  assert.ok(review.includes('continue'));
  // 현재 등록기는 정확한 승인 이름을 직접 구성한다.
  const namesStart=uploader.indexOf('const approvedCardNames = new Set();');
  const namesEnd=uploader.indexOf('// [기존 원본 등록기]',namesStart);
  assert.ok(namesStart>=0 && namesEnd>namesStart);
  const collect=new Function('cardApprovalDocument',uploader.slice(namesStart,namesEnd)+'return approvedCardNames;');
  const ids=['ency_bg_book','ency_tab_sheet','ency_map_world','ency_scale_people'];
  const approved=Object.fromEntries(ids.map(id=>['CardArt/'+id,'a'.repeat(64)]));
  const names=collect({approved:{...approved,'Goods/ency_unapproved':'b'.repeat(64)}});
  for(const id of ids) assert.ok(names.has(id+'.png'),id);
  assert.ok(!names.has('ency_unapproved.png'));
  assert.equal(collect({approved:{}}).size,0);
  assert.ok(uploader.includes("!approvedCardNames.has(f)"));
  assert.ok(uploader.includes('actual === approved'));
});


test('기존 카드 후보 등록 통로가 신규 검수 원본과 고정 드롭박스 경로만 허용한다',()=>{
  assert.ok(wf.includes("first_registration = (not ui and card not in registry and card not in doc['approved']"));
  assert.ok(wf.includes("and 'replacesSha256' not in review"));
  assert.ok(wf.includes("target.with_suffix('.jpg').exists()"));
  assert.ok(wf.includes("inbox_path = '/Vibe2Transfer/inbox/CardArt/'+name+'.png'"));
  assert.ok(wf.includes("source_path != original_path and (ui or source_path != inbox_path)"));
  assert.ok(wf.includes("CARD_DROPBOX_NEW_SOURCE_CONFLICT"));
  assert.ok(wf.includes("CARD_DROPBOX_REPLACEMENT_STALE"));
  assert.ok(wf.includes("first_registration = card not in registry"));
  assert.ok(wf.includes("len(raw)!=candidate['bytes']"));
  assert.ok(wf.includes("CARD_DROPBOX_PR_ORIGINAL_MISMATCH"));
});

test('주민 수염 6종은 기존 원본 증빙 검사에서 실제 내장 재질과 삼각면을 검증한다',()=>{
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  for(const pin of ['MODEL_BEARD_SOURCE_HASH','MODEL_BEARD_GLB_BINARY','MODEL_BEARD_TEXTURE_RANGE','MODEL_BEARD_BUDGET_OR_TEXTURE','triangles <= 6000','im.verify()','proof.get("reviewedSha256") != digest','status="pending_model_proof"','handle.write(raw_proof)']) assert.ok(py.includes(pin),pin);
  assert.ok(uploader.includes('triangles > beardLimit'));
  assert.ok(uploader.includes('sourceLicense.r15FitQa !== \'PASS\''));
});

test('드롭박스 원본 증빙 부족은 해당 모델만 보류하고 정상 등록 계획은 계속한다',()=>{
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=uploader.indexOf('const proofMessage = String(error.message);');
  const end=uploader.indexOf('continue;',start)+9;
  assert.ok(start>=0&&end>start);
  const execute=new Function('rows','console',
    'const planFailures=[],plan=[]; for(const row of rows){const {kind,name,f,sourceLicense,portOriginalModel,characterFinish,derivedVegetation,stagedLondon}=row; try{if(row.error)throw new Error(row.error);}catch(error){'+uploader.slice(start,end)+'} plan.push(kind+"/"+name);}return {planFailures,plan};');
  const logs=[];
  const logger={error:(...args)=>logs.push(args)};
  const make=(kind,name,code,extra={})=>({kind,name,f:name+'.glb',portOriginalModel:kind==='Town',characterFinish:kind==='People',derivedVegetation:false,stagedLondon:false,
    sourceLicense:{license:'PROJECT_ORIGINAL_ART',author:'hans1177 (owner)',source:'dropbox:/Vibe2Transfer/inbox/'+kind+'/'+name+'.glb',sha256:'a'.repeat(64)},
    error:code?code+':'+name+'.glb':null,...extra});
  const town=make('Town','wafrica_house_1','ORIGINAL_MODEL_SOURCE_METADATA_INVALID');
  const people=make('People','acc_china_guanmao','R15_CHARACTER_PBR_PROOF_REQUIRED');
  const valid=make('Town','verified',null);
  const result=execute([town,people,valid],logger);
  assert.equal(result.planFailures.length,2);
  assert.deepEqual(result.plan,['Town/verified']);
  assert.ok(logs.every(row=>row[0]==='MARE_DROPBOX_MODEL_REVIEW_REQUIRED'));
  for(const row of [
    {...town,error:'PORT_ORIGINAL_GLB_OR_HASH_MISMATCH:'+town.f},
    {...people,error:'R15_PROJECT_APPEARANCE_PROOF_INVALID:'+people.f},
    {...town,error:'HTTP 403'},
    {...town,error:'EACCES'},
    {...town,sourceLicense:null},
    {...town,sourceLicense:{...town.sourceLicense,sourceSha256:'b'.repeat(64)}},
    {...town,sourceLicense:{...town.sourceLicense,source:'https://unknown.example/model'}},
    {...people,sourceLicense:{...people.sourceLicense,sha256:'bad'}}
  ])assert.throws(()=>execute([row,valid],logger));
  assert.equal(execute([{...town,derivedVegetation:true,sourceLicense:null},valid],logger).planFailures.length,1);
  assert.equal(execute([{...town,stagedLondon:true,sourceLicense:null},valid],logger).planFailures.length,1);
  assert.ok(uploader.includes('const failures = [...planFailures];'));
  assert.ok(uploader.includes('MARE_ASSET_REPLACEMENT_ROLLBACK=OLD_IDS_PRESERVED'));
  assert.ok(uploader.includes('REGISTRATION_INCOMPLETE'));
});

test('드롭박스 모델 증빙은 짝지어 보존하고 실제 검수 대기 원본은 승격하지 않는다',()=>{
  for(const pin of ['proof_entries','prev.get("proof_hash") == proof_hash','check_model_proof(kind, fn, data, raw_proof)','proof.get("bytes", proof.get("sourceSizeBytes")) != len(data)','proof["sourceGitBlobSha1"] != blob_sha(data)','status="pending_model_proof"','handle.write(raw_proof)','MODEL_RESIDENT_REVIEW_REQUIRED','MODEL_TRUSTED_REVIEW_REQUIRED']) assert.ok(py.includes(pin),pin);
  assert.ok(py.indexOf('MODEL_PARENT_HASH') < py.indexOf('same_provenance = reviewed == proof'));
  assert.ok(py.includes('and not checked_proof.get("reviewedSha256")'));
  assert.ok(py.includes('with open(target, "xb") as handle:'));
  assert.ok(py.includes('DROPBOX_SCENERY_SOURCE_REVIEW_STAGED'));
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.ok(uploader.includes("const residentFitPending = characterFinish"));
  assert.ok(uploader.includes("residentProof.r15FitQa !== 'FAILED'"));
  assert.ok(uploader.includes("residentProof.nativeVisualQa !== 'FAILED'"));
  assert.ok(uploader.includes("sourceLicense.r15FitQa !== 'PASS'"));
  assert.ok(!uploader.includes("SKIP_PENDING_UNVERIFIED_RESIDENT_MODEL"));
});


test('시각만 달라진 인입 보고서와 채움 현황판은 다시 쓰지 않는다', () => {
  const script = String.raw`
import ast, os, tempfile
from pathlib import Path
for source, path_var, rows_var in [("dropbox_inbox.py", "report", "lines"), ("auto_placement_status.py", "BOARD", "md")]:
    tree = ast.parse(Path("tools/devloop", source).read_text(encoding="utf-8"))
    main = next(n for n in tree.body if isinstance(n, ast.FunctionDef) and n.name == "main")
    index = next(i for i,n in enumerate(main.body) if isinstance(n, ast.Assign) and isinstance(n.targets[0], ast.Name) and n.targets[0].id == "previous")
    block = compile(ast.Module(body=main.body[index:index+3], type_ignores=[]), source, "exec")
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory, "report.md")
        rows = ["# 현황", "", "갱신: 새 시각", "", "검수 대기"]
        ns = {"os":os, path_var:str(path), rows_var:rows}
        exec(block, ns)
        assert path.read_text(encoding="utf-8") == "\n".join(rows)+"\n"
        previous = [*rows]; previous[2] = "갱신: 기존 시각"
        path.write_text("\n".join(previous)+"\n", encoding="utf-8")
        original = path.read_bytes()
        exec(block, ns)
        assert path.read_bytes() == original
        rows[-1] = "검수 결과 변경"
        exec(block, ns)
        assert path.read_text(encoding="utf-8") == "\n".join(rows)+"\n"
print("UNCHANGED_REPORT_FIXTURES=6")
`;
  const result = spawnSync('python3', ['-c', script], {encoding:'utf8',timeout:15000});
  assert.equal(result.status, 0, result.stderr);
  assert.match(result.stdout, /UNCHANGED_REPORT_FIXTURES=6/);
});


test('주민 드롭박스 원본 해시와 실제 내장 재질을 검증한 뒤 착용 미확인 상태로 등록 가능', async()=>{
  const crypto=await import('node:crypto'),path=await import('node:path');
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=uploader.indexOf('      const residentIntake = characterFinish');
  const end=uploader.indexOf('      // [오너 자체 외형]',start);
  assert.ok(start>=0&&end>start);
  const AsyncFunction=Object.getPrototypeOf(async function(){}).constructor;
  const check=new AsyncFunction('sourceLicense','bytesInput','f','blockedHashes','crypto','path',
    'const ROOT="",dir="people",kind="People",name=f.slice(0,-4),sourceFileName=f,compressedGlb=false,characterFinish=true;'+
    'const fs={readFile:async()=>bytesInput},planFailures=[],residentRepairHolds=new Map(),logs=[],console={log:(...a)=>logs.push(a),error:(...a)=>logs.push(a),warn:(...a)=>logs.push(a)};'+
    'for(const once of [0]){'+uploader.slice(start,end)+'return {entered:false,planFailures,residentRepairHolds:[...residentRepairHolds.values()],logs};}return {entered:true,planFailures,residentRepairHolds:[...residentRepairHolds.values()],logs};');
  const load=name=>{
    const f=name+'.glb',file='roblox-games/mare-essentia/assets/people/'+f;
    return {f,bytes:fs.readFileSync(file),proof:JSON.parse(fs.readFileSync(file+'.license.json','utf8'))};
  };
  for(const name of ['outfit_korea_vest_female','hair_seasia_male','acc_china_guanmao']){
    const {f,bytes,proof}=load(name);
    const result=await check(proof,bytes,f,new Set(),crypto,path);
    assert.equal(result.entered,false,name);
    assert.equal(result.planFailures.length,0,name);
    const verified=result.logs.find(row=>row[0]==='MARE_RESIDENT_EMBEDDED_PBR_VERIFIED');
    assert.ok(verified,name);
    const report=JSON.parse(verified[2]);
    assert.equal(report.registrationStatus,'ELIGIBLE_WEAR_FIT_UNVERIFIED');
    for(const key of ['pbrColorMap','pbrNormalMap','pbrRoughnessMetallicMap'])
      assert.ok(report[key].length&&report[key].every(h=>/^[a-f0-9]{64}$/.test(h)));
    await assert.rejects(()=>check(proof,bytes,f,new Set([report.sourceSha256]),crypto,path),/SOURCE_HASH_INVALID/);
    const wrong=Buffer.from(bytes);wrong[wrong.length-1]^=1;
    await assert.rejects(()=>check(proof,wrong,f,new Set(),crypto,path),/SOURCE_HASH_INVALID/);
  }
  // 전체 보류 원본: 재질 정상, 실제 누락, 원본 오류를 구분한다.
  const safety=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8')).livingMotionVisualQualityContract.assetAdaptation.contentSafety;
  assert.equal(safety.enabled,true);
  const blocked=new Set(safety.blockedAssets.flatMap(row=>row.sha256||[]));
  const dir='roblox-games/mare-essentia/assets/people/';
  const summary={verified:[],missing:[],invalid:[]};
  const pending=fs.readdirSync(dir).filter(file=>/^(?:outfit_|hair_|acc_).*\.glb$/.test(file)).sort().filter(file=>{
    const proof=JSON.parse(fs.readFileSync(dir+file+'.license.json','utf8'));
    const original=proof.dropboxOriginalProof||proof;
    return original.source==='owner-directed-original-resident-appearance'
      && original.reviewStatus==='HOLD_PENDING_VISUAL_AND_R15_QA';
  });
  assert.ok(pending.length>0,'실제 주민 보류 원본 필요');
  for(const file of pending){
    const {f,bytes,proof}=load(file.slice(0,-4));
    try {
      const report=await check(proof,bytes,f,blocked,crypto,path);
      const verified=report.logs.find(row=>row[0]==='MARE_RESIDENT_EMBEDDED_PBR_VERIFIED');
      assert.equal(report.entered,!verified,f);
      if(verified){
        assert.equal(report.planFailures.length,0,f);
        const evidence=JSON.parse(verified[2]);
        assert.equal(evidence.registrationStatus,'ELIGIBLE_WEAR_FIT_UNVERIFIED');
        assert.equal(evidence.sourceSha256,crypto.createHash('sha256').update(bytes).digest('hex'));
        for(const key of ['pbrColorMap','pbrNormalMap','pbrRoughnessMetallicMap'])
          assert.ok(evidence[key].length&&evidence[key].every(h=>/^[a-f0-9]{64}$/.test(h)),f);
        summary.verified.push(f);
      } else {
        assert.equal(report.planFailures.length,0,f);
        assert.equal(report.residentRepairHolds.length,1,f);
        const reason=report.residentRepairHolds[0];
        if (reason.includes('R15_PROJECT_APPEARANCE_BUDGET_OR_TEXTURE_INVALID:')) {
          assert.match(reason,/triangles=\d+:limit=\d+$/);
          const [,actual,limit]=reason.match(/triangles=(\d+):limit=(\d+)$/);
          assert.ok(Number(actual)>Number(limit),f);
          assert.ok(report.logs.some(row=>row[0]==='MARE_RESIDENT_GEOMETRY_REPAIR_REQUIRED'),f);
          summary.invalid.push({file:f,reason});
        } else {
          assert.match(reason,/R15_CHARACTER_PBR_ACTUAL_MISSING:/);
          summary.missing.push({file:f,reason});
        }
      }
    } catch(error) {
      if(!/^R15_PROJECT_APPEARANCE_(?:SOURCE_HASH_INVALID|GLB_INVALID|GEOMETRY_INVALID|BUDGET_OR_TEXTURE_INVALID):/.test(error.message))throw error;
      summary.invalid.push({file:f,reason:error.message});
    }
  }
  assert.equal(summary.verified.length+summary.missing.length+summary.invalid.length,pending.length);
  console.log('MARE_RESIDENT_BATCH_MATERIAL_EVIDENCE='+JSON.stringify({total:pending.length,...summary,visualFitQa:'UNVERIFIED',registered:false}));
  // 실제 초과 원본은 등록하지 않고 다른 모델의 검증을 계속한다.
  const italy=load('outfit_italy_vest_female');
  const italyProof=italy.proof.dropboxOriginalProof||italy.proof;
  if (italyProof.triangles>10000 && italyProof.reviewStatus==='HOLD_PENDING_VISUAL_AND_R15_QA') {
    const result=await check(italy.proof,italy.bytes,italy.f,blocked,crypto,path);
    assert.equal(result.entered,true);
    assert.equal(result.residentRepairHolds.length,1);
    assert.match(result.residentRepairHolds[0],/triangles=\d+:limit=10000$/);
    assert.ok(!result.logs.some(row=>row[0]==='MARE_RESIDENT_EMBEDDED_PBR_VERIFIED'));
  }
  const {f,bytes,proof}=load('hair_seasia_male');
  const changed=Buffer.from(bytes);
  const at=changed.indexOf(Buffer.from('"normalTexture"'));
  assert.ok(at>20);
  Buffer.from('"unusedTexture"').copy(changed,at);
  const digest=crypto.createHash('sha256').update(changed).digest('hex');
  const blob=crypto.createHash('sha1').update('blob '+changed.length+'\0').update(changed).digest('hex');
  const nested=proof.dropboxOriginalProof||proof;
  const evidence={...nested,sourceSha256:digest,sourceGitBlobSha1:blob};
  const wrapper={license:'PROJECT_ORIGINAL_ART',author:'hans1177 (owner)',source:'dropbox:/Vibe2Transfer/inbox/People/'+f,sha256:digest,dropboxOriginalProof:evidence};
  const missing=await check(wrapper,changed,f,new Set(),crypto,path);
  assert.equal(missing.entered,true);
  assert.equal(missing.residentRepairHolds.length,1);
  assert.match(missing.residentRepairHolds[0],/ACTUAL_MISSING:.*normal/);
  assert.ok(!missing.logs.some(row=>row[0]==='MARE_RESIDENT_EMBEDDED_PBR_VERIFIED'));
  const approved={...evidence,reviewStatus:'APPROVED',registrationStatus:'APPROVED_SOURCE_VISUAL_FIT'};
  assert.equal((await check(approved,changed,f,new Set(),crypto,path)).entered,false);
});


test('주민 제작 증빙 동기화는 착용 대기 원본도 정기 등록으로 전달하고 비공개 번호를 보존한다',async()=>{
  const crypto=await import('node:crypto'),path=await import('node:path');
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=uploader.indexOf('const sceneIntakePending = new Set();');
  const end=uploader.indexOf("console.log('MARE_SCENE_INTAKE_PENDING'",start);
  assert.ok(start>=0&&end>start);
  const AsyncFunction=Object.getPrototypeOf(async function(){}).constructor;
  const select=new AsyncFunction('inboxLedger','privateResidentRows','animalRegistry','fs','path','crypto','ROOT','blockedHashes','blockedPaths','blockedIds',
    uploader.slice(start,end)+'return [...sceneIntakePending];');
  const root='roblox-games/mare-essentia',filename='outfit_korea_vest_male.glb',id='People/'+filename.slice(0,-4);
  const remote='/Vibe2Transfer/inbox/People/'+filename;
  const file=root+'/assets/people/'+filename;
  const bytes=fs.readFileSync(file);
  const digest=crypto.createHash('sha256').update(bytes).digest('hex');
  const blob=crypto.createHash('sha1').update('blob '+bytes.length+'\0').update(bytes).digest('hex');
  // 합성 승인 증빙은 선택기의 단위 테스트에서만 사용한다. 실제 원본 증빙은 변경하지 않는다.
  const proof={license:'PROJECT_ORIGINAL_ART',source:'owner-directed-original-resident-appearance',author:'fixture',
    projectOriginal:true,ownerDirective:'2026-11-30',tool:'fixture',date:'2026-12-01',
    sourceSha256:digest,reviewedSha256:digest,sourceGitBlobSha1:blob,bytes:bytes.length,
    visualQualityApproved:true,historicalFitVerified:true,r15FitQa:'PASS',
    registrationStatus:'APPROVED_SOURCE_VISUAL_FIT',pbrVersion:5,
    pbrColorMap:[digest],pbrNormalMap:[digest],pbrRoughnessMetallicMap:[digest]};
  const outer={license:'PROJECT_ORIGINAL_ART',author:'hans1177 (owner)',source:'dropbox:'+remote,
    sha256:digest,dropboxOriginalProof:proof};
  const ledger={files:{[remote]:{status:'pending_model_proof',kind:'People',file:filename,sha256:digest}}};
  const run=(metadata=outer,privateRows={},registry={},raw=bytes,blocked=new Set())=>{
    const fakeFs={lstat:async p=>({isFile:()=>true,size:p===file?raw.length:Buffer.byteLength(JSON.stringify(metadata))}),
      realpath:async p=>path.resolve(p),readFile:async p=>p===file?raw:JSON.stringify(metadata)};
    return select(ledger,privateRows,registry,fakeFs,path,crypto,root,blocked,new Set(),new Set());
  };
  assert.deepEqual(await run(),[id]);
  assert.deepEqual(await run(proof),[id]);
  const waiting={...proof,reviewedSha256:undefined,visualQualityApproved:false,historicalFitVerified:false,
    r15FitQa:'UNVERIFIED',registrationStatus:'HOLD_VISUAL_FIT_QA',reviewStatus:'HOLD_PENDING_VISUAL_AND_R15_QA'};
  assert.deepEqual(await run({...outer,dropboxOriginalProof:waiting}),[id]);
  assert.deepEqual(await run({...outer,dropboxOriginalProof:{...waiting,r15FitQa:'FAILED'}}),[]);
  assert.deepEqual(await run({...outer,dropboxOriginalProof:{...waiting,registrationStatus:'BLOCKED'}}),[]);
  assert.deepEqual(await run({...outer,sha256:'a'.repeat(64)}),[]);
  assert.deepEqual(await run({...outer,dropboxOriginalProof:{...proof,sourceGitBlobSha1:'a'.repeat(40)}}),[]);
  assert.deepEqual(await run(outer,{[id]:{assetId:'123',activeBinding:false}}),[]);
  assert.deepEqual(await run(outer,{}, {[id]:{assetId:'123',assetType:'Model',sourceSha256:digest,usePermissionGranted:true}}),[]);
  const changed=Buffer.from(bytes);changed[changed.length-1]^=1;
  assert.deepEqual(await run(outer,{}, {},changed),[]);
  assert.deepEqual(await run(outer,{}, {},bytes,new Set([digest])),[]);
  const syncStart=uploader.indexOf("if (residentIntake && residentProof?.registrationStatus === 'APPROVED_SOURCE_VISUAL_FIT')");
  const syncEnd=uploader.indexOf('// [오너 자체 외형]',syncStart);
  assert.ok(syncStart>=0&&syncEnd>syncStart);
  const sync=new Function('residentIntake','residentProof','sourceLicense','f',uploader.slice(syncStart,syncEnd)+'return sourceLicense;');
  assert.equal(sync(true,proof,outer,filename),proof);
  assert.throws(()=>sync(true,proof,{...outer,sha256:'b'.repeat(64)},filename),/SOURCE_HASH_INVALID/);
  assert.equal(sync(true,{...proof,registrationStatus:'HOLD_VISUAL_FIT_QA'},outer,filename),outer);
  assert.match(uploader,/characterFinish && Object\.hasOwn\(privateResidentRows,kind\+'\/'\+name\)/);
});

test('항구 지시서의 정확한 슬롯은 기존 등록기와 정기 등록·권한 확인·자동 배치에서 함께 처리한다',()=>{
  const registrar=fs.readFileSync('tools/devloop/register_asset.py','utf8');
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const csv=fs.readFileSync('roblox-games/mare-essentia/docs/port_asset_prompts.csv','utf8');
  const names=new Set(csv.split(/\r?\n/).map(line=>/^([a-z0-9_]+),[^,\r\n]+,([a-z0-9_]+),/.exec(line))
    .filter(row=>row && row[2].startsWith(row[1]+'_')).map(row=>row[2]));
  const docs='roblox-games/mare-essentia/docs/ports';
  for(const file of fs.readdirSync(docs)){
    if(!/^[a-z0-9_]+\.md$/.test(file)) continue;
    const port=file.slice(0,-3);
    for(const row of fs.readFileSync(docs+'/'+file,'utf8').matchAll(/^#### `([a-z0-9_]+)`/gm)){
      if(row[1].startsWith(port+'_') && /^(?:(?:trade|tavern|harbor|yard|scholar|battle|diplomacy|bank|guild)_[123]|palace|bld_[a-z0-9_]+|house_(?:worker|artisan|merchant|mansion|villa))$/.test(row[1].slice(port.length+1))) names.add(row[1]);
    }
  }
  assert.ok(!names.has('amsterdam_workers'));
  for(const id of ['amsterdam_palace','amsterdam_trade_3','amsterdam_harbor_3','amsterdam_yard_3','amsterdam_bank_1','amsterdam_guild_1','london_palace','busan_palace']) assert.ok(names.has(id),id);
  assert.ok(!names.has('amsterdam_unknown_test'));
  assert.ok(registrar.includes('fn not in port_names'));
  assert.ok(registrar.includes('scoped_derived = scoped_london or scoped_busan or scoped_vegetation or scoped_port'));
  assert.ok(wf.includes('--kind=Town --port-assets --allow-partial'));
  assert.ok(wf.includes("if: ${{ inputs.studio_regrant != true }}"));
  assert.ok(wf.includes("path.stem in port_names"));
  assert.ok(wf.includes("inbox.stem in port_names"));
  assert.ok(wf.includes("row.get('sourceSha256') != proof['sha256']"));
  assert.ok(uploader.includes("portAssetNames.has(name) && ext === '.glb'"));
  assert.ok(uploader.includes("portAssetNames.has(k.slice(5))"));
  assert.ok(uploader.includes("v.usePermissionGranted === true"));
});

test('기존 드롭박스 인입기는 본판 제작물만 전송하고 원본과 증빙을 덮어쓰지 않는다',()=>{
  for(const pin of ['files/upload','"mode": "add"','"autorename": False','DROPBOX_UPLOAD_RECEIPT_MISMATCH',
    'export_produced_models(src, entries, registry)','origin/main','check_model_proof(kind, fn, data, raw, transfer_only=True)',
    'payloads = [(path + ".license.json", raw), (path, data)]','DROPBOX_EXPORT_REMOTE_CONFLICT',
    'if not local and not dry:']) assert.ok(py.includes(pin),pin);
  assert.ok(wf.includes('python3 tools/devloop/dropbox_inbox.py'));
  assert.ok(py.includes('DROPBOX_WRITE_SCOPE_REQUIRED'));
  assert.ok(py.includes('DROPBOX_ACCESS_TOKEN_REAUTH_REQUIRED'));
  assert.ok(py.includes('missing = [(p,b) for p,b in payloads if p.lower() not in remote]'));
  assert.ok(!py.includes('if (path[:-4] + ".license.json").lower() in remote: continue'));
});

test('인입기는 전송한 모델과 실제 인입 경로 밖 파일을 다시 읽지 않는다',()=>{
  const code=String.raw`
import json,struct,sys,tempfile,types
from pathlib import Path
sys.path.insert(0,str(Path("tools/devloop").resolve()))
import dropbox_inbox as scan
prefix=scan.ROOT_FOLDER
mirrored=prefix.upper()+"/Terrain/exported.glb"
outside="/"+("x"*(len(prefix)-1))+"/Terrain/outside.glb"
incoming=prefix+"/Terrain/incoming.glb"
body=b'{"asset":{"version":"2.0"}}'
body+=b" "*((-len(body))%4)
raw=struct.pack("<4sIII4s",b"glTF",2,20+len(body),len(body),b"JSON")+body
entries=[{"path_display":p,"size":len(raw),"content_hash":scan.dropbox_hash(raw)} for p in (mirrored,outside,incoming)]
calls=[]
class Client:
    def list(self):
        calls.append("list")
        return entries
    def download(self,key,limit):
        calls.append(key)
        return raw
    def move(self,*args): raise AssertionError("nothing was approved for move")
def export(src,listed,registry):
    assert isinstance(src,Client) and listed==entries and registry=={}
    calls.append("export")
    return {mirrored.lower()}
with tempfile.TemporaryDirectory() as tmp:
    root=Path(tmp)
    game=root/"game"; (game/"docs/assets").mkdir(parents=True)
    (game/"assets-registered.json").write_text('{"assets":{}}')
    (game/"docs/encyclopedia_articles_needed.csv").write_text("card_id,field\n")
    approved=root/"approved.json"; approved.write_text("{}")
    state=root/"state.json"
    scan.GAME=str(game); scan.REPO=str(root); scan.STATE=str(state); scan.APPROVED=str(approved)
    scan.Dropbox=Client; scan.repo_hashes=lambda:{}; scan.export_produced_models=export
    sys.modules["glb_tool"]=types.SimpleNamespace(np=None)  # Existing optional mesh inspector is not part of this routing test.
    sys.argv=["dropbox_inbox.py"]
    scan.main()
    assert calls==["list","export","list",incoming],calls
    ledger=json.loads(state.read_text())["files"]
    assert set(ledger)=={incoming},ledger
    assert ledger[incoming]["status"]=="pending_model_proof",ledger
print("MARE_MIRROR_INTAKE_PARITY_PASS")
`;
  const result=spawnSync('python3',['-c',code],{encoding:'utf8',timeout:10000});
  assert.equal(result.status,0,result.stderr);
  assert.match(result.stdout,/MARE_MIRROR_INTAKE_PARITY_PASS/);
});

test('문화권 공용 건축은 정본의 22개 문화권과 8개 슬롯만 자동 송신 대상으로 인식한다',()=>{
  const start=py.indexOf('    slots = set()',py.indexOf('def export_produced_models('));
  const end=py.indexOf('    pairs = {}',start);
  assert.ok(start>=0 && end>start);
  const code=[
    'import os, csv, re',
    'GAME = "roblox-games/mare-essentia"',
    py.slice(start,end).split('\n').map(line=>line.slice(4)).join('\n'),
    'assert len(cultures) == 22 and len(town_slots) == 8',
    'assert all("iberia_" + slot in slots for slot in town_slots)',
    'assert "iberia_landmark_full" not in {c+"_"+s for c in cultures for s in town_slots}',
    'assert "unknown_house_1" not in slots',
    'assert "london_house_1" in slots',
  ].join('\n');
  const result=spawnSync('python3',['-c',code],{encoding:'utf8'});
  assert.equal(result.status,0,result.stderr || String(result.error || ''));
  assert.ok(py.includes('if folder == "inbox-hold" and (kind != "Town" or fn[:-4] not in slots): continue'));
});

test('검수 대기 경관은 전송만 허용하며 기존 실제 등록 검수는 유지한다',()=>{
  const start=py.indexOf('if transfer_only and scenery:');
  const end=py.indexOf('if os.path.realpath(trusted)',start);
  assert.ok(start>py.indexOf('raise ValueError("MODEL_PARENT_HASH")') && end>start);
  assert.ok(py.slice(start,end).includes('return proof, None'));
  assert.ok(py.includes('checked_proof, reason = check_model_proof(kind, fn, data, raw_proof)'));
  assert.ok(py.includes('reviewed.get("visualQualityApproved") is not True'));
  assert.ok(py.includes('reviewed.get("historicalFitVerified") is not True'));
});


test('공용 건축의 실제 보류 원본도 기존 장면 후보 장부의 대상이다',()=>{
  const wanted=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const begin=wanted.indexOf('        culture_brief =',wanted.indexOf('def render_animal_review_candidates('));
  const end=wanted.indexOf('        groups = {}',begin);
  assert.ok(begin>=0 && end>begin);
  const code=[
    'import os,re',
    'root="roblox-games/mare-essentia"',
    'ports=os.path.join(root,"docs","ports")',
    wanted.slice(begin,end).split('\n').map(line=>line.slice(8)).join('\n'),
    'assert len(culture_names)==176',
    'assert len([name for name in culture_names if name.startswith("iberia_")])==8',
    'assert "iberia_landmark_full" not in culture_names and "unknown_house_1" not in culture_names',
  ].join('\n');
  const result=spawnSync('python3',['-c',code],{encoding:'utf8'});
  assert.equal(result.status,0,result.stderr);
  assert.ok(wanted.includes('common = name in culture_names'));
  assert.ok(wanted.includes('brief_path = culture_brief if common else'));
  assert.ok(wanted.includes('"requiredSubjectDetailsMissing": proof.get("requiredSubjectDetailsMissing") is True'));
  assert.ok(wanted.includes('not (row.get("derivedPortModel") is True and row.get("requiredSubjectDetailsMissing") is True)'));
});

test('공용 건축 등록 범위는 기존 두 정본과 승인 증빙만 따른다',async()=>{
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const registrar=fs.readFileSync('tools/devloop/register_asset.py','utf8');
  const start=uploader.indexOf('const commonCultureRoster =');
  const end=uploader.indexOf('if (!portAssetNames.size)',start);
  assert.ok(start>=0&&end>start);
  const AsyncFunction=Object.getPrototypeOf(async function(){}).constructor;
  const run=new AsyncFunction('ROOT','fs','portAssetNames',uploader.slice(start,end)+'return commonTownNames;');
  const names=new Set(['london_house_1']);
  const common=await run('roblox-games/mare-essentia',fs.promises,names);
  assert.equal(common.size,176);
  assert.equal([...common].filter(n=>n.startsWith('iberia_')).length,8);
  assert.ok(!common.has('iberia_landmark_full')&&!common.has('unknown_house_1'));
  assert.ok(names.has('london_house_1')&&names.has('iberia_bld_well'));
  assert.ok(registrar.includes('port_names.update(common_names)'));
  assert.ok(registrar.includes('receipt.get("targetAssetKey") != "Town/" + fn[:-4]'));
  assert.ok(wf.includes("port_names.update(culture + '_' + slot for culture in cultures for slot in town_slots)"));
  assert.ok(py.includes('or not brief_has_target'));
  assert.ok(uploader.includes('commonTownNames.has(row.name)'));
  assert.ok(uploader.includes('!briefHasTarget'));
});

test('직접 제작 항구 모델은 기존 장면 검수의 정확한 승인 증빙으로만 승격한다',()=>{
  const wanted=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.ok(wanted.includes('check_model_proof("Town", fn, data, raw, transfer_only=True)'));
  assert.ok(wanted.includes('sourceProofSha256'));
  assert.ok(wanted.includes('portBriefSha256'));
  assert.ok(uploader.includes('if(derivedPort&&!useLocal)'));
  assert.ok(wf.includes('uses: ./.github/actions/prepare-ollama'));
  assert.ok(wf.includes("model: 'qwen3-vl:2b-instruct'"));
  assert.ok(wf.includes('MARE_DERIVED_PORT_VISION_MODEL: ${{ steps.port_vision_ready.outputs.model }}'));
  assert.ok(uploader.includes('const useLocal=derivedPort?(portConfigured||localConfigured):localConfigured;'));
  assert.ok(uploader.includes("review.state==='SOURCE_VISUAL_OBSERVED_ONLY'&&value.visualQuality===true&&value.historicalFit===true"));
  assert.ok(py.includes('local_bytes != data'));
  assert.ok(py.includes('json.loads(local_raw) != proof'));
  assert.ok(py.includes('hashlib.sha256(brief_bytes).hexdigest() != approval["portBriefSha256"]'));
  assert.ok(py.includes('previous_proof is not None'));
  assert.ok(uploader.includes('(!alreadyRegistered&&approved.length!==1)'));
});

test('Mare derived port refreshes only the latest committed matching receipt', async () => {
  const { default: path } = await import('node:path');
  const { default: crypto } = await import('node:crypto');
  const { isDeepStrictEqual } = await import('node:util');
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const from=uploader.indexOf("    if(kind==='Town'&&!compressedGlb&&ext==='.glb'){");
  const until=uploader.indexOf("    if (kind === 'Cargo'",from);
  assert.ok(from>=0&&until>from);
  const AsyncFunction=Object.getPrototypeOf(async function(){}).constructor;
  const execute=new AsyncFunction('fs','path','crypto','execFileSync','isDeepStrictEqual','contentSafety','blockedPaths','blockedHashes','blockedIds','animalRegistry','console','ROOT','name','sourceFileName',
    "let sourceLicense=null; const kind='Town',dir='town',compressedGlb=false,ext='.glb'; for(let i=0;i<1;i++){"+uploader.slice(from,until)+"} return sourceLicense;");
  const ROOT='roblox-games/mare-essentia',name='fixture_trade_1',sourceFileName=name+'.glb';
  const source=path.join(ROOT,'assets','town',sourceFileName),held=path.join(ROOT,'assets','inbox-hold','Town',sourceFileName);
  const portBriefPath=ROOT+'/docs/ports/fixture.md',key='Town/'+name;
  const sha=value=>crypto.createHash('sha256').update(value).digest('hex');
  const model=Buffer.from('fixture geometry'),digest=sha(model);
  const original={license:'CC0-1.0',commercialUseAllowed:true,derived:true,author:'fixture',source:'https://example.test/model',originalFiles:[{repositoryPath:'parent.glb'}],modification:'fixture',sha256:digest,bytes:model.length};
  const raw=Buffer.from(JSON.stringify(original)),brief=Buffer.from('#### '+String.fromCharCode(96)+name+String.fromCharCode(96)+' — fixture');
  const current={reviewScope:'SOURCE_REGISTRATION_ONLY',method:'VIBE_AGENT_VISUAL_REVIEW',reviewer:'vibe',provider:'local:fixture',derivedPortModel:true,targetAssetKey:key,sourceSha256:digest,sourceRevision:'a'.repeat(40),sourceProofSha256:sha(raw),portBriefPath,portBriefSha256:sha(brief),responseSha256:'b'.repeat(64),frameSha256:['c','d','e'].map(v=>v.repeat(64)),subjectMatch:true,contentSafe:true,silhouetteClear:true,visualQuality:true,historicalFit:true,registrationApproved:true,nativeRuntimeVerified:false,uncertain:false};
  const stale={...current,sourceRevision:'f'.repeat(40)};
  const candidate={...original,sourceSha256:digest,sourceSizeBytes:model.length,sourceGitBlobSha1:crypto.createHash('sha1').update('blob '+model.length+'\0').update(model).digest('hex'),sourcePage:original.source,reviewedSha256:digest,visualQualityApproved:true,historicalFitVerified:true,sourceVisualContentReview:stale};
  const row={derivedPortModel:true,sourceSha256:digest,targets:[key],sourceProvenanceVerified:true,regionalAdaptationRequired:false,source:held,sourceProofSha256:sha(raw),portBriefPath,portBriefSha256:sha(brief),sourceVisualContentReview:current,sourceVisualObservation:{...current,state:'SOURCE_VISUAL_OBSERVED_ONLY',sourceMemberSha256:digest}};
  async function run(change=()=>{}){
    const data=new Map([[source,model],[source+'.license.json',Buffer.from(JSON.stringify(candidate))],[held,model],[held+'.license.json',raw],[portBriefPath,brief]]);
    const committed=new Map(data), rows=[structuredClone(row)],registry={},blocked=new Set(),writes=[];
    change({data,committed,rows,registry,blocked});
    const fakeFs={readFile:async(file,encoding)=>{if(!data.has(file))throw Error('missing');return encoding?data.get(file).toString(encoding):data.get(file);},realpath:async file=>path.resolve(file),writeFile:async(file,value)=>{writes.push(file);data.set(file,Buffer.from(value));}};
    const git=(_cmd,args)=>args[1]==='HEAD:'+ROOT+'/assets-wanted.json'?JSON.stringify({animalSourcePractice:{sceneCandidates:rows}}):committed.get(args[1].slice(5));
    const result=await execute(fakeFs,path,crypto,git,isDeepStrictEqual,{autonomousVibeReview:{enabled:true}},new Set(),blocked,new Set(),registry,{log(){}},ROOT,name,sourceFileName);
    return {result,writes,data};
  }
  const ok=await run();
  assert.deepEqual(ok.result?.sourceVisualContentReview,current);
  assert.deepEqual(ok.writes,[source+'.license.json']);
  assert.deepEqual(ok.data.get(source),model);
  for(const [label,change] of [
    ['duplicate',x=>x.rows.push(structuredClone(row))],
    ['failed review',x=>x.rows[0].sourceVisualContentReview.visualQuality=false],
    ['observation mismatch',x=>x.rows[0].sourceVisualObservation.responseSha256='0'.repeat(64)],
    ['changed brief',x=>x.data.set(portBriefPath,Buffer.from('changed'))],
    ['changed source',x=>x.data.set(held,Buffer.from('changed'))],
    ['uncommitted proof',x=>x.committed.set(held+'.license.json',Buffer.from('changed'))],
    ['changed metadata',x=>x.data.set(source+'.license.json',Buffer.from(JSON.stringify({...candidate,author:'changed'})))],
    ['incomplete candidate',x=>x.data.set(source+'.license.json',Buffer.from(JSON.stringify({...candidate,requiredSubjectDetailsMissing:true})))],
    ['incomplete held source despite matching old receipt',x=>{
      const heldRaw=Buffer.from(JSON.stringify({...original,requiredSubjectDetailsMissing:true}));
      x.data.set(held+'.license.json',heldRaw);x.committed.set(held+'.license.json',heldRaw);
      x.rows[0].sourceVisualContentReview=stale;
    }],
    ['blocked hash',x=>x.blocked.add(digest)],
    ['other registered hash',x=>x.registry[key]={assetId:'123',sourceSha256:'0'.repeat(64)}],
  ]){
    const failed=await run(change);assert.equal(failed.result,null,label);assert.deepEqual(failed.writes,[],label);
  }
});


test('필수 외형 누락 항구 모델은 전송만 허용하고 시각 승인 및 등록을 보류한다',()=>{
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=uploader.indexOf('          if(sceneProof.requiredSubjectDetailsMissing===true){');
  const end=uploader.indexOf('          const briefBytes=',start);
  assert.ok(start>=0&&end>start);
  const run=new Function('sceneProof','review','row','console',
    'for(const once of [0]){'+uploader.slice(start,end)+'return true;}return false;');
  const review={},row={name:'fixture',sourceVisualContentReview:{registrationApproved:true}};
  assert.equal(run({requiredSubjectDetailsMissing:true},review,row,{log(){}}),false);
  assert.equal(review.state,'VISUAL_IDENTITY_REPAIR_REQUIRED');
  assert.equal(review.failureReason,'REQUIRED_SUBJECT_DETAILS_MISSING');
  assert.equal(row.sourceVisualContentReview,undefined);
  assert.equal(run({}, {}, {name:'complete'}, {log(){}}),true);
  const script=String.raw`
import ast
from pathlib import Path
source=Path("tools/devloop/dropbox_inbox.py").read_text(encoding="utf-8")
tree=ast.parse(source)
func=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="check_model_proof")
outer=next(n for n in func.body if isinstance(n,ast.Try))
index=next(i for i,n in enumerate(outer.body) if isinstance(n,ast.If) and ast.unparse(n.test)=="transfer_only and scenery")
gate=outer.body[index:index+2]
assert len(gate)==2 and isinstance(gate[1],ast.If)
wrapper=ast.parse("def check(transfer_only, scenery, proof):\n    pass\n")
wrapper.body[0].body=gate+[ast.Return(value=ast.Constant(None))]
ns={}
exec(compile(ast.fix_missing_locations(wrapper),"<subject-hold>","exec"),ns)
proof={"requiredSubjectDetailsMissing":True}
assert ns["check"](True,True,proof)==(proof,None)
assert ns["check"](False,True,proof)==(proof,"MODEL_REQUIRED_SUBJECT_DETAILS_MISSING")
assert ns["check"](False,True,{}) is None
assert ns["check"](False,False,proof) is None
`;
  const result=spawnSync('python3',['-c',script],{encoding:'utf8',timeout:15000});
  assert.equal(result.status,0,result.stderr);
});

test('등록기 타임아웃은 개별 재검사로 보내고 전체 입고 차단 사유를 집계한다', () => {
  assert.ok(py.includes('timeout=180'));
  assert.ok(py.includes('except (OSError, subprocess.TimeoutExpired)'));
  assert.ok(py.includes('status="recheck", reason=registrar_error'));
  assert.ok(py.includes('for rec in state["files"].values():'));
  assert.ok(py.includes('sorted(groups.items())'));
});


test('마레 등록 장부와 실제 슬롯 참조를 별도로 분류한다', () => {
  const audit = fs.readFileSync('roblox-games/mare-essentia/tools/devloop/asset_check.py', 'utf8');
  for (const state of ['REPAIR_REGISTRATION_OR_RIGHTS', 'SYNC_GAME_ID', 'STATIC_REFERENCE_FOUND', 'RESOLVE_DYNAMIC_SLOT', 'FIND_EXISTING_SLOT_OR_KEEP_LIBRARY_ONLY']) assert.ok(audit.includes(state));
  assert.ok(audit.includes('if row.get("usePermissionGranted") is not True'));
  assert.ok(audit.includes('elif game_ids.get(key) != str(row["assetId"])'));
  assert.ok(audit.includes('"state": "STATIC_ONLY"'));
});

test('approved card intake opens PR under the already scoped intake app', () => {
  const workflow = fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml', 'utf8');
  const block = workflow.split('      - name: Open reviewed Dropbox candidate PR')[1];
  const create = block.slice(0, block.indexOf('          [[ "$pr" =~'));
  assert.ok(create.includes('if [[ -z "$MARE_INBOX_APP_TOKEN" ]]'));
  assert.ok(create.includes('GH_TOKEN="$MARE_INBOX_APP_TOKEN" gh pr create'));
  assert.ok(block.includes('gh pr merge "$pr" --repo "$GITHUB_REPOSITORY" --squash --match-head-commit "$head"'));
});

test('오너 승인 해전 근경은 정확한 프로젝트 원본 증빙으로 기존 등록기에 전달한다', () => {
 const s=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
 const b=s.split('// Owner-approved project originals: exact near-sea keys only.')[1].split("if (kind === 'Materials'")[0];
 assert.match(b,/OWNER_APPROVED_REGISTRATION/);
 for (const key of ['baltic','biscay','arabian','malacca']) assert.ok(b.includes("'sea_"+key+"_near.glb'"));
 assert.match(b,/sourceSha256 !== digest/);
 assert.match(b,/sourceGitBlobSha1 !== blob/);
 assert.match(b,/blockedHashes\.has\(digest\)/);
});


test('Mare small original naval batch uses the existing registration validation and budget',()=>{
  const body=fs.readFileSync(new URL('../tools/mare-essentia-upload-assets.mjs',import.meta.url),'utf8');
  const guard=body.slice(body.indexOf('Owner-approved project originals:'),body.indexOf('CC0_MATERIAL_SOURCE_METADATA_REQUIRED:'));
  for (const name of ["sea_caribbean_near.glb","sea_japan_sea_near.glb","sea_malabar_near.glb","sea_north_atlantic_america_near.glb","sea_pacific_south_america_near.glb"]) assert.ok(guard.includes("'"+name+"'"));
  for (const rule of ['triangles > 2500','sourceLicense.sourceSha256 !== digest','sourceLicense.sourceGitBlobSha1 !== blob','blockedHashes.has(digest)']) assert.ok(guard.includes(rule));
});
