// [자동 채우기·자동 수정] 보정표·문화권 대체·겹침 피하기·지역색·현황판 도구가 연결돼 있다 (2026-11-28).
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
const root = 'roblox-games/mare-essentia';
const sh = `${root}/src/ReplicatedStorage/Shared`;
const ov = fs.readFileSync(`${sh}/PlacementOverrides.luau`, 'utf8');
const port = fs.readFileSync(`${sh}/PortScene.luau`, 'utf8');
const field = fs.readFileSync(`${sh}/FieldScene.luau`, 'utf8');
test('보정표: AUTO 구역·제외·폰 숨김·겹침·지역색', () => {
  assert.match(ov, /-- AUTO:BEGIN[\s\S]*-- AUTO:END/);
  for (const f of ['get', 'apply', 'avoidOverlap', 'regionTint']) assert.match(ov, new RegExp(`function PlacementOverrides\\.${f}\\(`));
});
test('항구·지상 배치가 보정표를 따른다', () => {
  assert.match(port, /ov\.disabled or \(ov\.mobileHide and/);
  assert.match(field, /ov\.disabled or \(ov\.mobileHide and/);
  assert.match(field, /PlacementOverridesMod\.apply\(m, ov\)/);
});
test('문화권 공통 대체: 대표 경관은 제외', () => {
  const fn = port.split('function PortScene.cultureSlot')[1].split('\nend')[0];
  assert.match(fn, /"landmark"/);
  assert.match(fn, /tostring\(currentKey\) \.\. "_" \.\. slot/);
  for (const s of ['_bld_well', '_street_lamp', '_bld_market_stalls', '_plaza_center', '_workshop_', '_stall_']) {
    assert.match(port, new RegExp(`cultureSlot\\(info\\.portId \\.\\. "${s}`), s);
  }
});
test('항구 실측 수요는 문화권 대체도 없을 때만 기존 수급기로 전달한다', () => {
  const fn = port.split('function PortScene.cultureSlot')[1].split('\nend')[0];
  assert.match(fn, /if AssetIds\["Town\/" \.\. alt\] then return alt end/);
  assert.match(fn, /if RunService:IsStudio\(\) then sceneMissingTownSlots\[name\] = true end/);
  assert.match(port, /table\.clear\(sceneMissingTownSlots\)/);
  assert.match(port, /print\("\[QA\] ASSET_SOURCE_DEMAND Town\/" \.\. name\)/);
  assert.match(fs.readFileSync('tools/company-development-roblox-studio-local-play.mjs', 'utf8'), /ASSET_SOURCE_DEMAND \(\?:Town\|Naval\|Terrain\|Monsters\)/);
});
test('도구·점검 스크립트', () => {
  assert.ok(fs.existsSync('tools/devloop/auto_placement_status.py'));
  assert.ok(fs.existsSync('tools/devloop/placement_autofix.py'));
  const steps = JSON.parse(fs.readFileSync(`${root}/tools/devloop/studio-scripts/asset-autocheck.json`, 'utf8'));
  assert.ok(steps.filter(s => s.type === 'luau' && s.ctx === 'Server').length >= 10);
});

test('스튜디오 실측 누락 경관만 기존 제작 순환에서 우선한다', () => {
  const script = String.raw`
import ast, os, re, tempfile
source = open("tools/devloop/assets_wanted.py", encoding="utf-8").read()
tree = ast.parse(source)
fn = next(node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == "studio_missing_asset_sources")
exec(compile(ast.Module(body=[fn], type_ignores=[]), "<studio-priority>", "exec"))
def row(port, level, asset, ctx="Client"):
    return {"ctx":ctx, "out":f"[QA] PORT_ASSET_IMPORT_OBSERVED port={port} level={level} unique=3 sceneryExpected=nil sceneryFailed=0 missingLandmark={asset}"}
targets = {"london_landmark_full":"Town", "lisbon_landmark_base":"Town", "goa_landmark_full":"Town", "rome_landmark_full":"Town"}
report = {"sourceRevision":"a"*40, "log":[row("london",4,"london_landmark_full"), row("london",5,"london_landmark_full"),
    row("lisbon",2,"lisbon_landmark_base"), row("goa",4,"goa_landmark_full"), row("rome",2,"rome_landmark_full"),
    row("other",4,"other_landmark_full"), row("rome",4,"rome_landmark_full","Tool")]}
with tempfile.TemporaryDirectory() as root:
    os.makedirs(os.path.join(root,"assets","town"))
    open(os.path.join(root,"assets","town","goa_landmark_full.glb"),"wb").close()
    assert studio_missing_asset_sources(report, {"Town/lisbon_landmark_base":{}}, targets, root) == {"london_landmark_full"}
    assert studio_missing_asset_sources({"sourceRevision":"invalid","log":report["log"]}, {}, targets, root) == set()
    assert studio_missing_asset_sources({"sourceRevision":"b"*40,"log":[],"errors":["SHIP_ASSET_ID_MISSING:london"]}, {}, targets, root) == set()
    targets.update({"london_house_1":"Town", "london_house_2":"Town", "london_house_3":"Town", "sea_arabian_far":"Naval", "field_goa":"Terrain", "kraken":"Monsters", "siren":"Monsters", "sea_arabian_near":"Naval"})
    observed = {"sourceRevision":"a"*40,"log":[], "assetDemandObservations":[
        "[QA] ASSET_SOURCE_DEMAND Naval/sea_arabian_far", "[QA] ASSET_SOURCE_DEMAND Terrain/field_goa",
        "[QA] ASSET_SOURCE_DEMAND Monsters/kraken", "[QA] ASSET_SOURCE_DEMAND Monsters/kraken",
        "[QA] ASSET_SOURCE_DEMAND Monsters/siren", "[QA] ASSET_SOURCE_DEMAND Naval/sea_arabian_near",
        "[QA] ASSET_SOURCE_DEMAND Terrain/kraken", "[QA] ASSET_SOURCE_DEMAND Monsters/not_planned",
        "[QA] ASSET_SOURCE_DEMAND Town/london_house_1", "[QA] ASSET_SOURCE_DEMAND Town/london_house_1",
        "[QA] ASSET_SOURCE_DEMAND Town/london_house_2", "[QA] ASSET_SOURCE_DEMAND Town/london_house_3",
        "[QA] ASSET_SOURCE_DEMAND Town/not_planned", "[QA] ASSET_SOURCE_DEMAND Monsters/../bad"]}
    os.makedirs(os.path.join(root,"assets","inbox-hold","Naval"))
    open(os.path.join(root,"assets","inbox-hold","Naval","gobkit-free-sea_arabian_near.glb"),"wb").close()
    open(os.path.join(root,"assets","town","london_house_3.glb"),"wb").close()
    assert studio_missing_asset_sources(observed, {"Monsters/siren":{}, "Town/london_house_2":{}}, targets, root) == {"sea_arabian_far","field_goa","kraken","london_house_1"}

`;
  const result = spawnSync('python3', ['-c', script], { encoding: 'utf8' });
  assert.equal(result.status, 0, result.error?.message || result.stderr);
  const source = fs.readFileSync('tools/devloop/assets_wanted.py', 'utf8');
  assert.match(source, /urgent = next\(\(row for row in batch if row\[1\] and row\[2\] in studio_priority\)/);
  assert.match(source, /picks = \(primary \+ extra\)\[:remaining\]/);
  const workflow = fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml', 'utf8');
  assert.match(workflow, /\.head_branch == "main" and \.head_sha == \$sha and \.status == "completed"/);
  assert.match(workflow, /--studio-report=\$studio_dir\/report\.json/);
});


test('무료 모션 원본은 고정 원본만 확보하고 실패 회차를 순환한다', () => {
  const script = String.raw`
import ast, hashlib, json, struct
source = open("tools/devloop/assets_wanted.py", encoding="utf-8").read()
tree = ast.parse(source)
names = {"mesh2motion_motion_sources", "mesh2motion_motion_proof"}
funcs = [node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name in names]
exec(compile(ast.Module(body=funcs, type_ignores=[]), "<motion-source>", "exec"))
catalog = mesh2motion_motion_sources()
assert len(catalog) == 182 and len({v[0] for v in catalog.values()}) == 182
assert sum(k.startswith("human/zombie-") for k in catalog) == 9
assert all(k in catalog for k in ("human/zombie-rise", "human/zombie-scratch", "human/levitate-idle", "human/weapon-block", "fox/shake-off", "spider/death-2"))
assert all("human/"+clip in catalog for clip in ("consume", "sleeping", "sitting-enter", "sitting-exit", "sitting-writing", "greeting", "idle-listening", "open-door", "shovel-dig", "mount-idle", "walk-injured"))
assert {k.split("/")[0] for k in catalog} >= {"human", "bird", "horse", "fox", "dragon", "kaiju", "shark", "snake", "spider"}
assert sum(k.startswith(("kaiju/", "shark/", "snake/", "spider/")) for k in catalog) == 23
assert all("dagger-stab" not in k and "farm-watering" not in k for k in catalog)
assert all(len(sha)==40 and 0<size<5000000 for sha,size in catalog.values())
keys=list(catalog)
for i in range(len(keys)):
    rotated=keys[i:]+keys[:i]
    assert len(set(rotated))==len(keys) and rotated[0]==keys[i]
# 검증기만 분리하여 실제 GLB 구조의 최소 시험 자료를 검증한다.
doc={"nodes":[{}],"accessors":[{},{}],"animations":[{"name":"TEST","channels":[{"target":{"node":0,"path":"rotation"},"sampler":0}],"samplers":[{"input":0,"output":1}]}],"buffers":[{"byteLength":4}]}
def glb(doc):
    payload=json.dumps(doc).encode()
    payload+=b" "*(-len(payload)%4)
    chunks=struct.pack("<II",len(payload),0x4e4f534a)+payload+struct.pack("<II",4,0x004e4942)+b"\0"*4
    return struct.pack("<4sII",b"glTF",2,len(chunks)+12)+chunks
def verify(doc):
    data=glb(doc)
    globals()["mesh2motion_motion_sources"]=lambda: {"human/test":(hashlib.sha1(("blob %d\0"%len(data)).encode()+data).hexdigest(),len(data))}
    return mesh2motion_motion_proof(data,"human/test")
proof=verify(doc)
assert proof["sourceAnimationChannels"]==1 and proof["registrationApproved"] is False and proof["actualRobloxRuntimeVerified"] is False
doc["animations"][0]["channels"][0]["target"]["node"]=1
try:
    verify(doc)
except ValueError:
    pass
else:
    raise AssertionError("invalid joint accepted")
`;
  const result = spawnSync('python3', ['-c', script], { encoding: 'utf8' });
  assert.equal(result.status, 0, result.error?.message || result.stderr);
  const source = fs.readFileSync('tools/devloop/assets_wanted.py', 'utf8');
  assert.match(source, /motion_sources\[cursor:\] \+ motion_sources\[:cursor\]/);
  assert.match(source, /report\["downloadAttempts"\] < 3/);
  const workflow = fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml', 'utf8');
  assert.match(workflow, /expected=mesh2motion_motion_proof/);
  assert.match(workflow, /proof!=expected/);
});

test('필요 자산 현황판은 공용 재사용·원본 대기·권한 대기와 고유 수급을 분리한다', () => {
  const script = String.raw`
import csv, hashlib, json, os, runpy, tempfile
ns = runpy.run_path("tools/devloop/auto_placement_status.py")
main = ns["main"]
with tempfile.TemporaryDirectory() as root:
    g = main.__globals__
    g.update(GAME=root, CSV=os.path.join(root,"slots.csv"), SEED=os.path.join(root,"seed.json"),
             BOARD=os.path.join(root,"board.md"), UNUSED=os.path.join(root,"unused.md"))
    def row(scene, group, name):
        return dict(scene=scene, owner=name, group=group, name=name, file=group+"/"+name+".glb",
                    purpose="test", required="필수", status="없음")
    rows = [row("항구","Town","a_bld_well"), row("항구","Town","b_bld_well"),
            row("항구","Town","a_bld_mill"), row("항구","Town","b_bld_mill"),
            row("항구","Town","a_bld_market_stalls"), row("항구","Town","london_bld_market_stalls"),
            row("항구","Town","a_landmark_full"), row("항구","Town","b_landmark_full"),
            row("해전","Naval","sea_test_far"), row("항해","Naval","voyage_test_far"),
            row("백과 실물","Animals","am_bald_eagle"), row("백과 실물","Animals","am_anaconda")]
    with open(g["CSV"],"w",encoding="utf-8",newline="") as f:
        w=csv.DictWriter(f,fieldnames=rows[0].keys()); w.writeheader(); w.writerows(rows)
    ready=dict(assetId="123",assetType="Model",usePermissionGranted=True)
    denied=dict(assetId="124",assetType="Model",usePermissionGranted=False)
    model_bytes=b"test fixture for an already registered original"
    digest=hashlib.sha256(model_bytes).hexdigest()
    animal=dict(ready, license="CC0-1.0", sourceSha256=digest)
    os.makedirs(os.path.join(root,"assets","animals"))
    for name, card, proof_digest in (("discovery_bald_eagle","am_bald_eagle",digest),
                                    ("discovery_anaconda","am_anaconda","0"*64)):
        path=os.path.join(root,"assets","animals",name+".glb")
        with open(path,"wb") as f: f.write(model_bytes)
        with open(path+".license.json","w") as f:
            json.dump({"license":"CC0-1.0","sourceSha256":proof_digest,"discoveryCardId":card},f)
    with open(os.path.join(root,"assets-registered.json"),"w") as f:
        json.dump({"assets":{"Town/village-well":ready,"Town/stall-red":ready,
                            "Town/stall-green":ready,"Town/b_landmark_full":denied,
                            "Animals/discovery_bald_eagle":animal,
                            "Animals/discovery_anaconda":animal}},f)
    os.makedirs(os.path.join(root,"assets","inbox-hold","Town"))
    open(os.path.join(root,"assets","inbox-hold","Town","a_landmark_full.glb"),"wb").close()
    main()
    board=open(g["BOARD"],encoding="utf-8").read()
    seed=json.load(open(g["SEED"],encoding="utf-8"))
    keys={x["inboxPath"] for x in seed}
    assert keys=={"assets/inbox/Town/village-mill.glb","assets/inbox/Town/london_bld_market_stalls.glb",
                  "assets/inbox/Naval/sea_test_far.glb","assets/inbox/Animals/am_anaconda.glb"}, keys
    assert "| 항구 | 8 | 0 | 3 | 1 | 1 | 3 |" in board, board
    assert "| 백과 실물 | 2 | 0 | 0 | 0 | 1 | 1 |" in board, board
    assert "| 원본 필요 | 4 |" in board
    assert "| 원본 있음·등록 대기 | 1 |" in board
    assert "| 권한·등록정보 확인 | 2 |" in board
    main()
    assert open(g["BOARD"],encoding="utf-8").read()==board
`;
  const result = spawnSync('python3', ['-c', script], { encoding: 'utf8' });
  assert.equal(result.status, 0, result.error?.message || result.stderr);
});


test('항구별 부족 원본은 한 항구부터 묶고 다른 장면 할당량을 보존한다', () => {
  const script = String.raw`
import csv, json, os, runpy, tempfile
main = runpy.run_path("tools/devloop/auto_placement_status.py")["main"]
with tempfile.TemporaryDirectory() as root:
    g = main.__globals__
    g.update(GAME=root, CSV=os.path.join(root,"slots.csv"), SEED=os.path.join(root,"seed.json"),
             BOARD=os.path.join(root,"board.md"), UNUSED=os.path.join(root,"unused.md"))
    rows=[]
    def add(scene, owner, group, name):
        rows.append(dict(scene=scene,owner=owner,group=group,name=name,file=group+"/"+name+".glb",
                         purpose="test",required="필수",status="없음"))
    for port in ("london","lisbon"):
        for suffix in ("landmark_full","landmark_base","house_1","house_2","house_3"):
            add("항구",port,"Town",port+"_"+suffix)
    for i in range(3): add("해전","sea","Naval","sea_"+str(i)+"_far")
    for i in range(2): add("백과 실물","animal","Animals","animal_"+str(i))
    add("지상 탐험","field","Terrain","field_test")
    with open(g["CSV"],"w",encoding="utf-8",newline="") as f:
        w=csv.DictWriter(f,fieldnames=rows[0].keys()); w.writeheader(); w.writerows(rows)
    ready=dict(assetId="123",assetType="Model",usePermissionGranted=True)
    with open(os.path.join(root,"assets-registered.json"),"w") as f:
        json.dump({"assets":{"Town/lisbon_house_3":ready}},f)
    main()
    seed=json.load(open(g["SEED"],encoding="utf-8"))
    assert len(seed)==10
    assert all(x["inboxPath"].startswith("assets/inbox/Town/lisbon_") for x in seed[:4]), seed
    assert [sum(x["kind"]==kind for x in seed) for kind in ("Town","Naval","Animals","Terrain")]==[4,3,2,1]
    assert all("lisbon_house_3" not in x["id"] for x in seed)
    board=open(g["BOARD"],encoding="utf-8").read()
    assert "| lisbon | 5 | 1 | 0 | 0 | 0 | 4 |" in board
    assert "| london | 5 | 0 | 0 | 0 | 0 | 5 |" in board
`;
  const result = spawnSync('python3', ['-c', script], { encoding: 'utf8' });
  assert.equal(result.status, 0, result.error?.message || result.stderr);
});


test('문화권 공용 후보는 동일 역할과 상품만 묶고 전용 원본 및 역사 예외는 보존한다', () => {
  const script = String.raw`
import os, runpy, tempfile
ns=runpy.run_path("tools/devloop/auto_placement_status.py")
choose=ns["port_supply_targets"]
with tempfile.TemporaryDirectory() as root:
    cultures={"lisbon":"iberia","porto":"iberia","goa":"malabar","rhodes":"med","famagusta":"italy"}
    def row(port, suffix):
        return dict(scene="항구",group="Town",owner=port+" 이름",name=port+"_"+suffix)
    assert choose(root,row("lisbon","house_1"),{},cultures)==["Town/iberia_house_1"]
    assert choose(root,row("porto","house_1"),{},cultures)==["Town/iberia_house_1"]
    assert choose(root,row("goa","house_1"),{},cultures)==["Town/malabar_house_1"]
    assert choose(root,row("lisbon","stall_sugar"),{},cultures)==["Town/iberia_stall_sugar"]
    assert choose(root,row("porto","workshop_sugar"),{},cultures)==["Town/iberia_workshop_sugar"]
    assert choose(root,row("porto","stall_salt"),{},cultures)==["Town/iberia_stall_salt"]
    assert choose(root,row("lisbon","landmark_full"),{},cultures)==["Town/lisbon_landmark_full"]
    assert choose(root,row("lisbon","bld_market_stalls"),{"Town/iberia_bld_market_stalls":{}},cultures)==["Town/lisbon_bld_market_stalls"]
    assert choose(root,row("rhodes","house_1"),{},cultures)==["Town/rhodes_house_1"]
    assert choose(root,row("famagusta","house_1"),{},cultures)==["Town/famagusta_house_1"]
    assert choose(root,row("porto","house_1"),{"Town/porto_house_1":{}},cultures)==["Town/porto_house_1"]
    d=os.path.join(root,"assets","inbox-hold","Town")
    os.makedirs(d)
    open(os.path.join(d,"gobkit-free-lisbon_stall_sugar.glb"),"wb").close()
    assert choose(root,row("lisbon","stall_sugar"),{},cultures)==["Town/lisbon_stall_sugar"]
    assert ns["source_present"](root,"Town/lisbon_stall_sugar")
    assert choose(root,row("porto","bld_well"),{"Town/iberia_bld_well":{}},cultures)==["Town/iberia_bld_well"]
`;
  const result = spawnSync('python3', ['-c', script], { encoding: 'utf8' });
  assert.equal(result.status, 0, result.error?.message || result.stderr);
});
