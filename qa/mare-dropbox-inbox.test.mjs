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
  assert.match(wf, /github\.event_name == 'schedule' \|\| github\.event_name == 'repository_dispatch'/, '수동 재실행에서는 다시 돌지 않음');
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

test('지시서 소형 UI 6종만 정확한 규격을 허용한다', () => {
  for (const name of ['ui_frame_tab_on','ui_frame_tab_off','ui_button_gold','ui_button_green','ui_button_grey']) {
    assert.ok(py.includes('"' + name + '.png": (256, 96)'), name);
  }
  assert.ok(py.includes('"ui_haggle_needle.png": (64, 256)'));
  assert.match(py, /if \(w, h\) != ui_size:/);
  assert.match(py, /raw\[24:26\] != b"\\x08\\x06"/);
  assert.match(py, /im\.getchannel\("A"\)\.getextrema\(\)\[0\] != 0/);
  assert.match(py, /elif max\(w, h\) > 4096 or min\(w, h\) < 128:/);
  assert.match(py, /why = color_problem\(tmp\)/);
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
  // 기존 원화 전체 복구기로 확장된 뒤에도 동일 카드의 승인 해시와 기존 번호 보호를 검증한다.
  const recovery=wf.slice(wf.indexOf("id: card_recovery"),wf.indexOf("PYRECOVERY\n",wf.indexOf("print('CARD_UI_APPROVED_REGISTRATION_RECOVERY'")));
  assert.ok(recovery.includes("for card,digest in doc.get('approved',{}).items():"));
  const rule=recovery.match(/re\.fullmatch\(r'([^']+)',card\)/);
  assert.ok(rule);
  const exact=new RegExp('^(?:'+rule[1]+')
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
    'for (const once of [0]) {' + guard + 'return true;} return false;');
  const logger = {log(){}};
  assert.equal(mayUpload(true,['CardArt/af_28: MODEL_ORIGINAL_REVIEW_REQUIRED'],'CardArt/ui_button_ink',logger),false);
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
  // 승인된 정확한 이름을 직접 구성하는 현재 등록기에서 백과사전 4종과 미승인 원본을 구별한다.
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
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=uploader.indexOf("if (sourceLicense.registrationStatus === 'HOLD_VISUAL_FIT_QA'");
  const end=uploader.indexOf('if (compressedGlb || sourceLicense.projectOriginal',start);
  assert.ok(start>=0&&end>start);
  const pending=new Function('sourceLicense','compressedGlb','digest','blob','bytes','blockedHashes','console','f',
    'for(const once of [0]){'+uploader.slice(start,end)+'return false;}return true;');
  const proof={registrationStatus:'HOLD_VISUAL_FIT_QA',reviewStatus:'HOLD_PENDING_VISUAL_AND_R15_QA',projectOriginal:true,sourceSha256:'a',sourceGitBlobSha1:'b',bytes:10};
  const check=(row,blocked=new Set())=>pending(row,false,'a','b',{length:10},blocked,{log(){}},'cap.glb');
  assert.equal(check(proof),true);
  assert.equal(check({...proof,sourceSha256:'wrong'}),false);
  assert.equal(check({...proof,sourceGitBlobSha1:'wrong'}),false);
  assert.equal(check(proof,new Set(['a'])),false);
  assert.equal(check({...proof,registrationStatus:'APPROVED_SOURCE_VISUAL_FIT'}),false);
  assert.ok(uploader.includes("sourceLicense.r15FitQa !== 'PASS'"));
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


test('주민 드롭박스 실제 내장 재질과 원본 해시를 검증하고 시각 승인 전에는 등록하지 않는다', async()=>{
  const crypto=await import('node:crypto'),path=await import('node:path');
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=uploader.indexOf('      const residentIntake = characterFinish');
  const end=uploader.indexOf('      // [오너 자체 외형]',start);
  assert.ok(start>=0&&end>start);
  const AsyncFunction=Object.getPrototypeOf(async function(){}).constructor;
  const check=new AsyncFunction('sourceLicense','bytesInput','f','blockedHashes','crypto','path',
    'const ROOT="",dir="people",kind="People",name=f.slice(0,-4),sourceFileName=f,compressedGlb=false,characterFinish=true;'+
    'const fs={readFile:async()=>bytesInput},planFailures=[],logs=[],console={log:(...a)=>logs.push(a),error:(...a)=>logs.push(a)};'+
    'for(const once of [0]){'+uploader.slice(start,end)+'return {entered:false,planFailures,logs};}return {entered:true,planFailures,logs};');
  const load=name=>{
    const f=name+'.glb',file='roblox-games/mare-essentia/assets/people/'+f;
    return {f,bytes:fs.readFileSync(file),proof:JSON.parse(fs.readFileSync(file+'.license.json','utf8'))};
  };
  for(const name of ['outfit_korea_vest_female','hair_seasia_male','acc_china_guanmao']){
    const {f,bytes,proof}=load(name);
    const result=await check(proof,bytes,f,new Set(),crypto,path);
    assert.equal(result.entered,true,name);
    assert.equal(result.planFailures.length,0,name);
    const verified=result.logs.find(row=>row[0]==='MARE_RESIDENT_EMBEDDED_PBR_VERIFIED');
    assert.ok(verified,name);
    const report=JSON.parse(verified[2]);
    assert.equal(report.registrationStatus,'HOLD_VISUAL_FIT_QA');
    for(const key of ['pbrColorMap','pbrNormalMap','pbrRoughnessMetallicMap'])
      assert.ok(report[key].length&&report[key].every(h=>/^[a-f0-9]{64}$/.test(h)));
    await assert.rejects(()=>check(proof,bytes,f,new Set([report.sourceSha256]),crypto,path),/SOURCE_HASH_INVALID/);
    const wrong=Buffer.from(bytes);wrong[wrong.length-1]^=1;
    await assert.rejects(()=>check(proof,wrong,f,new Set(),crypto,path),/SOURCE_HASH_INVALID/);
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
  assert.equal(missing.planFailures.length,1);
  assert.match(missing.planFailures[0],/ACTUAL_MISSING:.*normal/);
  assert.ok(!missing.logs.some(row=>row[0]==='MARE_RESIDENT_EMBEDDED_PBR_VERIFIED'));
  const approved={...evidence,reviewStatus:'APPROVED',registrationStatus:'APPROVED_SOURCE_VISUAL_FIT'};
  assert.equal((await check(approved,changed,f,new Set(),crypto,path)).entered,false);
});
);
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
    'for (const once of [0]) {' + guard + 'return true;} return false;');
  const logger = {log(){}};
  assert.equal(mayUpload(true,['CardArt/af_28: MODEL_ORIGINAL_REVIEW_REQUIRED'],'CardArt/ui_button_ink',logger),false);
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
  assert.ok(uploader.includes('ency_(?:bg_book|tab_sheet|map_world|scale_people)'));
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
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=uploader.indexOf("if (sourceLicense.registrationStatus === 'HOLD_VISUAL_FIT_QA'");
  const end=uploader.indexOf('if (compressedGlb || sourceLicense.projectOriginal',start);
  assert.ok(start>=0&&end>start);
  const pending=new Function('sourceLicense','compressedGlb','digest','blob','bytes','blockedHashes','console','f',
    'for(const once of [0]){'+uploader.slice(start,end)+'return false;}return true;');
  const proof={registrationStatus:'HOLD_VISUAL_FIT_QA',reviewStatus:'HOLD_PENDING_VISUAL_AND_R15_QA',projectOriginal:true,sourceSha256:'a',sourceGitBlobSha1:'b',bytes:10};
  const check=(row,blocked=new Set())=>pending(row,false,'a','b',{length:10},blocked,{log(){}},'cap.glb');
  assert.equal(check(proof),true);
  assert.equal(check({...proof,sourceSha256:'wrong'}),false);
  assert.equal(check({...proof,sourceGitBlobSha1:'wrong'}),false);
  assert.equal(check(proof,new Set(['a'])),false);
  assert.equal(check({...proof,registrationStatus:'APPROVED_SOURCE_VISUAL_FIT'}),false);
  assert.ok(uploader.includes("sourceLicense.r15FitQa !== 'PASS'"));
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


test('주민 드롭박스 실제 내장 재질과 원본 해시를 검증하고 시각 승인 전에는 등록하지 않는다', async()=>{
  const crypto=await import('node:crypto'),path=await import('node:path');
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=uploader.indexOf('      const residentIntake = characterFinish');
  const end=uploader.indexOf('      // [오너 자체 외형]',start);
  assert.ok(start>=0&&end>start);
  const AsyncFunction=Object.getPrototypeOf(async function(){}).constructor;
  const check=new AsyncFunction('sourceLicense','bytesInput','f','blockedHashes','crypto','path',
    'const ROOT="",dir="people",kind="People",name=f.slice(0,-4),sourceFileName=f,compressedGlb=false,characterFinish=true;'+
    'const fs={readFile:async()=>bytesInput},planFailures=[],logs=[],console={log:(...a)=>logs.push(a),error:(...a)=>logs.push(a)};'+
    'for(const once of [0]){'+uploader.slice(start,end)+'return {entered:false,planFailures,logs};}return {entered:true,planFailures,logs};');
  const load=name=>{
    const f=name+'.glb',file='roblox-games/mare-essentia/assets/people/'+f;
    return {f,bytes:fs.readFileSync(file),proof:JSON.parse(fs.readFileSync(file+'.license.json','utf8'))};
  };
  for(const name of ['outfit_korea_vest_female','hair_seasia_male','acc_china_guanmao']){
    const {f,bytes,proof}=load(name);
    const result=await check(proof,bytes,f,new Set(),crypto,path);
    assert.equal(result.entered,true,name);
    assert.equal(result.planFailures.length,0,name);
    const verified=result.logs.find(row=>row[0]==='MARE_RESIDENT_EMBEDDED_PBR_VERIFIED');
    assert.ok(verified,name);
    const report=JSON.parse(verified[2]);
    assert.equal(report.registrationStatus,'HOLD_VISUAL_FIT_QA');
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
      assert.equal(report.entered,true,f);
      const verified=report.logs.find(row=>row[0]==='MARE_RESIDENT_EMBEDDED_PBR_VERIFIED');
      if(verified){
        assert.equal(report.planFailures.length,0,f);
        const evidence=JSON.parse(verified[2]);
        assert.equal(evidence.registrationStatus,'HOLD_VISUAL_FIT_QA');
        assert.equal(evidence.sourceSha256,crypto.createHash('sha256').update(bytes).digest('hex'));
        for(const key of ['pbrColorMap','pbrNormalMap','pbrRoughnessMetallicMap'])
          assert.ok(evidence[key].length&&evidence[key].every(h=>/^[a-f0-9]{64}$/.test(h)),f);
        summary.verified.push(f);
      } else {
        assert.equal(report.planFailures.length,1,f);
        assert.match(report.planFailures[0],/R15_CHARACTER_PBR_ACTUAL_MISSING:/);
        summary.missing.push({file:f,reason:report.planFailures[0]});
      }
    } catch(error) {
      if(!/^R15_PROJECT_APPEARANCE_(?:SOURCE_HASH_INVALID|GLB_INVALID|GEOMETRY_INVALID|BUDGET_OR_TEXTURE_INVALID):/.test(error.message))throw error;
      summary.invalid.push({file:f,reason:error.message});
    }
  }
  assert.equal(summary.verified.length+summary.missing.length+summary.invalid.length,pending.length);
  console.log('MARE_RESIDENT_BATCH_MATERIAL_EVIDENCE='+JSON.stringify({total:pending.length,...summary,visualFitQa:'UNVERIFIED',registered:false}));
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
  assert.equal(missing.planFailures.length,1);
  assert.match(missing.planFailures[0],/ACTUAL_MISSING:.*normal/);
  assert.ok(!missing.logs.some(row=>row[0]==='MARE_RESIDENT_EMBEDDED_PBR_VERIFIED'));
  const approved={...evidence,reviewStatus:'APPROVED',registrationStatus:'APPROVED_SOURCE_VISUAL_FIT'};
  assert.equal((await check(approved,changed,f,new Set(),crypto,path)).entered,false);
});
