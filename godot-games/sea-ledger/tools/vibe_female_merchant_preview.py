#!/usr/bin/env python3
"""One exact retained female merchant visual comparison. No production or rebake.
Use existing native category release transport and Xvfb renderer; the original
Human and shader sources are copied to a disposable same-camera preview."""
import argparse,base64,hashlib,json,os,re,shutil,struct,subprocess,sys,tempfile
from pathlib import Path
import numpy as np
from PIL import Image
import vibe_native_job as native
import vibe_native_source_lane as lane
import vibe_native_visual_lane as visual
GAME=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(GAME/"tools/people"))
# Import only after exact committed helper sources are available (prepare).
ME="tools/vibe_female_merchant_preview.py"
CAPTURE="tools/people/female_merchant_review_capture.gd"
TERMINAL="vibe-native-role-e3a82a21e2f0fcf07a7b068ee442cc2e8ddf607ee0a100100c3a40777cac0c21.json"
TERMINAL_SHA="3b3b172ce8c29cc13ec9805263ed3c7982b380001377f8a1f082da72a1b40738"
BODY_SHA="ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3"
BODY="assets/people/human_f.glb"
SOURCE_KEY="e3a82a21e2f0fcf07a7b068ee442cc2e8ddf607ee0a100100c3a40777cac0c21"
SCHEMA="sea-ledger-female-merchant-preview-terminal-v1"
INPUT_BLOBS={
  "scripts/human.gd": "24f0ef53c5de14d8a59eaf63a02f47060cc7c48a",
  "scripts/body_layer.gd": "133bfe5a08a2e05f0540784986087cd1adad1e5d",
  "scripts/skill_gesture.gd": "322edd69fba339e4fab68582ecc772243f08e555",
  "scripts/easy_body.gd": "ce514cdbea1abbc332105a1e3b0c51df362bb3ae",
  "scripts/motion_core.gd": "731561ae40254c42b7a461778cad2a4ed01e4993",
  "scripts/work_moves.gd": "475fd27a111ad7805dee6bd16c4bc053157d2099",
  "data/nation_attire_palette.json": "e46713e43994a76bd955ca87219c234bd87f524a",
  "assets/people/gait.json": "d3df4ff3ddba03fb2e268967e7ef4ab1e24c5336",
  "assets/people/human_f.glb": "2b7e3ff5c5d743969c423d7745b479117c9f2201",
  "assets/people/human_f.glb.import": "40b8c226e696b30c51d4844cad75053166de0192",
  "shaders/cloth.gdshader": "d824b5911d204721ecd68ebbedfa273ebfe47e80",
  "shaders/cloth_sway.gdshader": "2725978eb50cccbed302a84e8acdf7f8a0e8fb10",
  "shaders/human_skin.gdshader": "a4c6082d96d3791d760397060311893a082eca73",
  "shaders/human_hair.gdshader": "e6595579eb5a95c560c6fb6eba16a39ca609fe6e",
  "shaders/cloth_wear.gdshaderinc": "441d84595a6f5a0b86a759d7bf7e3a65af3b965a",
  "shaders/mare_character_style.gdshaderinc": "e0b10b47b1eb2aaae894b59ce6a88a0a4f29e070",
  "tools/people/garment_fit.py": "f191070ab73c128d116f6190fc1518f3faeb6acf",
  "tools/people/garment_layer_fit.py": "13cf485b79eb43f9c9cc38c0ae6123f052d6bf4d",
  "assets/people/tex/bake_coat_f_dif.jpg": "809bd1b32ad44d711f6279782fbd70f4645a6f61",
  "assets/people/tex/bake_coat_f_nor.jpg": "126763d66c432214b6f9f1d4f516a814a7a8f189",
  "assets/people/tex/bake_coat_f_rou.jpg": "3421b9938d68d12b6f8ecbf7d8ebcc4e73535d8e",
  "assets/people/tex/bake_coat_skirt_f_dif.jpg": "eb1406790a5162080f8754b6004f90cb23e4aea9",
  "assets/people/tex/bake_coat_skirt_f_nor.jpg": "cc8d939f3fb90d9b1d22d6c3b61e8d5d9dd9d776",
  "assets/people/tex/bake_coat_skirt_f_rou.jpg": "26a84bae81da2ca7b41ebe0358d7ab89b98af14b",
  "assets/people/tex/bake_doublet_f_dif.jpg": "a84b02a49d9ad44cab522157668bebb493ea13e2",
  "assets/people/tex/bake_doublet_f_nor.jpg": "4c44cf1cba916122557346d0fbbe1b1dadc34ed6",
  "assets/people/tex/bake_doublet_f_rou.jpg": "89ca59a71c15e055f2c2f9371258218326f88fab",
  "assets/people/tex/bake_doublet_in_f_dif.jpg": "20c154c74fc64c0ea07810a6f0f18dd439d04908",
  "assets/people/tex/bake_doublet_in_f_nor.jpg": "5c62db5c42f089c6c9fbedf711cd1e31b6c07fff",
  "assets/people/tex/bake_doublet_in_f_rou.jpg": "4ab8c289beadbc5c049005fae866f1d9f73f18e9",
  "assets/people/tex/beard_full.png": "689415323ce0080e70ecc66f557a427e3bc24aa1",
  "assets/people/tex/boot_tall.jpg": "074f890f886721b731847991be764a1ba649c6f8",
  "assets/people/tex/brow2_f.png": "855d6077d23534e9047545b13305061f742fe85c",
  "assets/people/tex/brow3_f.png": "6f1449046a97e5cb710c2d49ffad4a7aaab926ad",
  "assets/people/tex/brow4_f.png": "794552f20b1f219b735f1b062bc047090e1c73b2",
  "assets/people/tex/brow_f.png": "8767f1b87c43d4a8a67f46d7aa3048af5ee9b3a0",
  "assets/people/tex/eye_brown.jpg": "4f7c0e08f8921645d9ad06277555eaf0cdc36767",
  "assets/people/tex/fab_leather_dif.jpg": "5424e28b5d05f08b3fda75ba347eeb7bd78373dc",
  "assets/people/tex/fab_leather_nor.jpg": "c1b9aaff321bd139198ee111127feb6a914f8e36",
  "assets/people/tex/fab_leather_rou.jpg": "2ee1b5fa2368ffeab179f4ced76c2d198619973f",
  "assets/people/tex/fab_linen_dif.jpg": "6a3e8a90386b8e9ebe806276378527932379f733",
  "assets/people/tex/fab_linen_nor.jpg": "10fc2a6c1d36b5dd2712335f95e295893376d738",
  "assets/people/tex/fab_linen_rou.jpg": "0aa881404696f753fb54c4011b0b24b58b44b636",
  "assets/people/tex/fab_satin_dif.jpg": "02a52021835df1077a8f4c2b2db27ec47e22faef",
  "assets/people/tex/fab_satin_nor.jpg": "ae6c74f9b81c291a0fd4742ecb9cf2260a8637b3",
  "assets/people/tex/fab_satin_rou.jpg": "36437338a501d01ef1df159518f5a5bf631ea2a6",
  "assets/people/tex/fab_velvet_dif.jpg": "5d1dc886bf50b7375872388f142294a537ca22bb",
  "assets/people/tex/fab_velvet_nor.jpg": "ffa326c95d020af33070b2f825afd46ae9125251",
  "assets/people/tex/fab_velvet_rou.jpg": "d4c3b54470a733ab1d3dad1f08d469570e92fa56",
  "assets/people/tex/hair_bob01.png": "5c1e2cd6373042fd1c0f1ac74e101ea75c89a2b4",
  "assets/people/tex/hair_plain.png": "176fbc2d2da87eca426ea6d355331f275a7aa405",
  "assets/people/tex/lash_f.png": "62a25fd879326f6b57ffad015bbabdae771cee5e",
  "assets/people/tex/shoe_low.jpg": "277b5ac60f590119b4b96ceed8f2c5054e7816ac",
  "assets/people/tex/shoe_low_nor.jpg": "538325db922671c4635c468c20ccb76c347f2030",
  "assets/people/tex/skin_f_dark.jpg": "8c6ae2c9a88d36afd11bec5fc35b26bc9fa3d7b6",
  "assets/people/tex/skin_f_light.jpg": "b34aa44f827264d5bd439332d5337f16cd274407",
  "assets/people/tex/skin_f_old.jpg": "15513d331ee84015adc25e89d61dc54271914fff"
}
ASSETS={
 "position_patch":("female_merchant_position_patch.json","0aff8c974cb4ca62f9a75940e6f94056f32a597fa791bc9907a024977e94cdb9"),
 "native_pose_proof":("poses.json","006d7202cbf39697c0c46daa2ff75a290ea103489b610a00606697855bdd77b0"),
 "job_receipt":("female_merchant_stage_receipt.json","783dd398fdd8b703985388ba841983edf8ac3fe8c0b59c073d8ee1b30202956e")
}
MAP_HASHES={"cde82c9b5e4e3904f3d33eb570bba29bb719bbc6346579a01eebda7a7443d64f","fcd41b52962147e34e5aeb3a23dd3217183cf1bdb8d0594d83c69b3ef79afd48"}
MAP_NAMES={"female_merchant_review_coat_f_dif.jpg","female_merchant_review_coat_skirt_f_dif.jpg"}
FRAMES={a+"_"+b+".png" for a in ("original","candidate") for b in ("front","back","walk")}
def require(value,reason):
    if not value:raise ValueError(reason)
def sha(path):return native.digest(path)
def blob(path):
    d=path.read_bytes();return hashlib.sha1(f"blob {len(d)}\0".encode()+d).hexdigest()
def enc(value):return json.dumps(value,sort_keys=True,separators=(",",":")).encode()
def identity():
    s={"source_terminal_sha256":TERMINAL_SHA,"input_git_blobs":INPUT_BLOBS,"capture_sha256":sha(GAME/CAPTURE),"preview_sha256":sha(GAME/ME)}
    return {"scope_sha256":hashlib.sha256(enc(s)).hexdigest(),**s}
def marker(i):return "vibe-native-role-"+i["scope_sha256"]+".json"
def existing(i,assets,repo,folder):
    item=assets.get(marker(i))
    if not item:return False
    p=folder/"previous_preview.json"
    d=visual.remote_json(repo,item,p)
    require(d.get("schema")==SCHEMA and d.get("identity")==i and d.get("status") in ("ACTUAL_PREVIEW_REVIEW_HOLD","HOLD_PREVIEW") and d.get("production_activation") is False and d.get("visual_approval") is False,"exact prior merchant preview identity changed")
    require(lane.manifest_valid(d) and all(lane.matches_remote(assets.get(f["name"],{}),f) for f in d["artifacts"]),"prior merchant preview bytes changed")
    if d["status"]=="ACTUAL_PREVIEW_REVIEW_HOLD":
        require(d.get("actual_render_verified") is True and {f["source_artifact"] for f in d["artifacts"] if f["kind"]=="actual_preview_frame"}==FRAMES,"prior actual preview evidence absent")
    return True
def check_inputs(commit):
    # Exact current committed inputs, including unchanged original appearance
    # shaders and textures, not whole repository/other wardrobes.
    import vibe_outfit_stage as outfit
    paths=tuple(INPUT_BLOBS)+(ME,CAPTURE)
    actual=outfit._committed_sources(commit,paths,paths)
    require(all(blob(GAME/p)==v for p,v in INPUT_BLOBS.items()),"preview pinned runtime input changed")
    require(actual[BODY]==BODY_SHA,"preview exact female body changed")
def load_terminal(repo,assets,folder):
    item=assets.get(TERMINAL)
    require(item and item.get("digest")=="sha256:"+TERMINAL_SHA,"exact retained female terminal absent or changed")
    d=visual.remote_json(repo,item,folder/"source_terminal.json")
    require(d.get("schema")=="sea-ledger-vibe-female-merchant-candidate-v1" and d.get("identity",{}).get("recipe_scope_sha256")==SOURCE_KEY and d.get("status")=="REVIEW_HOLD" and d.get("native_pose_verified") is True and d.get("production_activation") is False and d.get("visual_approval") is False,"retained female candidate review refused")
    require(d["fit"]["changed_vertices"]==378 and d["fit"]["pose_count"]==36 and d["fit"]["samples"]==15552 and d["fit"]["new_negative_samples"]==0 and d["fit"]["new_excess_samples"]==0 and d["fit"]["hem_unchanged"] is True,"actual fit evidence changed")
    require(lane.manifest_valid(d) and len(d["artifacts"])==5 and all(lane.matches_remote(assets.get(f["name"],{}),f) for f in d["artifacts"]),"retained candidate artifact changed")
    seen=set();maps=set();map_hashes=set()
    for f in d["artifacts"]:
        kind=f["kind"];name=f["source_artifact"]
        if kind=="source_color_map":
            require(name in MAP_NAMES and f["sha256"] in MAP_HASHES,"unexpected female color map");maps.add(name);map_hashes.add(f["sha256"])
        else:
            require(kind in ASSETS and (name,f["sha256"])==ASSETS[kind] and kind not in seen,"unexpected retained candidate proof")
            seen.add(kind)
        visual.download(repo,f,assets[f["name"]],folder/name)
    require(seen==set(ASSETS) and maps==MAP_NAMES and map_hashes==MAP_HASHES,"retained proof roster changed")
    p=native.read_json(folder/"poses.json")
    require(p.get("bones")==69 and len(p.get("poses",[]))==36 and d["original_pose_sha256"]==d["candidate_pose_sha256"]==ASSETS["native_pose_proof"][1],"exact retained native pose proof changed")
    j=native.read_json(folder/"female_merchant_stage_receipt.json")
    require(all(j.get(k)==d.get(k) for k in ("schema","identity","status","fit","material","candidate_body_sha256","original_pose_sha256","candidate_pose_sha256","native_pose_verified","production_activation","visual_approval")),"retained job receipt mismatch")
    return d

def reconstruct(body,patch,target,expected):
    from garment_layer_fit import patch_position
    p=native.read_json(patch)
    require(p.get("schema")=="sea-ledger-female-merchant-position-patch-v1" and p.get("source_sha256")==BODY_SHA and p.get("candidate_sha256")==expected and p.get("mesh")=="coat_skirt" and p.get("all_other_bin_bytes_preserved") is True and sha(body)==BODY_SHA,"exact position patch scope refused")
    raw=body.read_bytes();n=struct.unpack_from("<I",raw,12)[0];binary=raw[28+n:]
    size=p["position_bytes"];off=p["byte_offset_bin"]
    data=base64.b64decode(p["after_position_base64"],validate=True)
    require(type(size) is int and type(off) is int and 0<size<=100000 and size%12==0 and 0<=off<=len(binary)-size and len(data)==size and hashlib.sha256(binary[off:off+size]).hexdigest()==p["before_sha256"],"exact compact patch bytes mismatch")
    v=np.frombuffer(data,dtype="<f4").reshape(-1,3)
    require(np.isfinite(v).all() and v.min(0).tolist()==p["min"] and v.max(0).tolist()==p["max"],"compact patch bounds changed")
    info=patch_position(body,target,"coat_skirt",v)
    require(info["position_accessor"]==p["position_accessor"] and info["byte_offset_bin"]==off and info["position_bytes"]==size and sha(target)==expected,"reconstructed exact female candidate differs")
def prepare(repo,out):
    out=lane.external(out);out.mkdir(exist_ok=False);i=identity();assets=lane.release_inventory(repo)
    if existing(i,assets,repo,out):return {"ready":False,"status":"SKIP_PERSISTED_EXACT_MERCHANT_PREVIEW"}
    commit=lane.git("rev-parse","HEAD");check_inputs(commit)
    src=out/"retained";src.mkdir();d=load_terminal(repo,assets,src)
    fixture=out/"fixture";fixture.mkdir()
    for rel in INPUT_BLOBS:
        if rel.startswith("tools/"):continue
        dest=fixture/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(GAME/rel,dest)
    for name in MAP_NAMES:shutil.copyfile(src/name,fixture/name)
    reconstruct(fixture/BODY,src/"female_merchant_position_patch.json",fixture/"candidate.glb",d["candidate_body_sha256"])
    shutil.copyfile(GAME/CAPTURE,fixture/"capture.gd")
    (fixture/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Exact female merchant review preview"\n[display]\nwindow/size/viewport_width=768\nwindow/size/viewport_height=768\nwindow/vsync/vsync_mode=0\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    lane.dump(out/"prepare.json",{"identity":i,"source_commit":commit,"candidate_sha256":d["candidate_body_sha256"],"source_body_sha256":BODY_SHA,"production_activation":False})
    return {"ready":True,"status":"EXACT_RETAINED_MERCHANT_PREVIEW_READY","candidate_sha256":d["candidate_body_sha256"]}

def retain(repo,out,result,files):
    assets=lane.release_inventory(repo);i=result["identity"]
    proof=out/"publish";proof.mkdir()
    receipt=out/"preview_receipt.json";lane.dump(receipt,result);job_sha=sha(receipt)
    records=[lane.collect_blob(proof,p,sha(p),"actual_preview_frame" if p.suffix==".png" else "capture_proof",p.name) for p in files]
    records.append(lane.collect_blob(proof,receipt,job_sha,"job_receipt",receipt.name))
    d={**result,"artifacts":records,"candidate_sha256s":[r["sha256"] for r in records if r["kind"]=="actual_preview_frame"],"job_receipt_sha256":job_sha}
    require(lane.manifest_valid(d),"review visual receipt cap")
    new=[]
    for a in records:
        if a["name"] in assets:require(lane.matches_remote(assets[a["name"]],a),"immutable preview artifact conflict")
        else:new.append(proof/a["name"])
    if new:lane.gh("release","upload",lane.TAG,*map(str,new),"--repo",repo)
    assets=lane.release_inventory(repo);require(all(lane.matches_remote(assets.get(a["name"],{}),a) for a in records),"preview artifacts not retained")
    p=proof/marker(i);lane.dump(p,d);require(p.name not in assets,"immutable preview terminal conflict")
    lane.gh("release","upload",lane.TAG,str(p),"--repo",repo)
    require(existing(i,lane.release_inventory(repo),repo,out),"preview terminal not retained")
    return {"status":result["status"],"terminal":p.name,"actual_render_verified":result["actual_render_verified"],"frames":[{"file":a["source_artifact"],"sha256":a["sha256"]} for a in records if a["kind"]=="actual_preview_frame"],**({k:result[k] for k in ("reason","render_diagnostics") if k in result})}

# Finite source-defined stage and error classes only. Never retain raw stderr,
# absolute paths, environment values, untrusted shader source, or partial frames.
PREVIEW_STOP=re.compile(r"^VIBE_PREVIEW_STOP (candidate_scene_missing|candidate_mesh_missing|candidate_mesh_layout_changed|candidate_morph_name_changed|candidate_surface_array_changed_(?:0|[1-9]|1[0-2])|source_material_maps_missing|retained_color_map_unavailable|visible_renderer_or_arguments_missing|native_skeleton_mismatch|required_visible_coat_part_hidden|frame_dimensions_mismatch|frame_save_failed|capture_receipt_open_failed)$")
PREVIEW_STAGE=re.compile(r"^VIBE_PREVIEW_STAGE (original_build|candidate_build|exact_candidate|exact_pose_capture|capture_complete)$")
ERROR_CLASSES=(("missing_resource",r"(?:Cannot open|can't open|Could not load|Failed loading|Failed to load|Resource file not found)"),("script_parse",r"(?:Parse Error|Failed to load script)"),("shader_error",r"(?:SHADER ERROR|Shader compilation failed|Shader error)"),("invalid_property",r"(?:Invalid access to property|Invalid get index|Invalid set index|Invalid assignment)"),("invalid_call",r"(?:Invalid call|Nonexistent function|Method not found)"),("invalid_argument",r"(?:Invalid argument|Invalid type)"),("null_parameter",r"Parameter .{1,30} is null"),("out_of_bounds",r"(?:out of bounds|Index .+ out of size)"),("assertion",r"(?:Assertion failed|Assertion failure)"),("duplicate_animation",r"(?:already has animation|animation .+ already exists)"),("engine_condition",r"Condition .+ is true"))
def render_diagnostics(code,stdout,stderr):
    stop=None;stage=None;classes=set()
    for line in (stdout+"\n"+stderr).splitlines():
        m=PREVIEW_STOP.fullmatch(line.strip())
        if m:stop=m.group(1)
        m=PREVIEW_STAGE.fullmatch(line.strip())
        if m:stage=m.group(1)
        if any(k in line for k in ("SCRIPT ERROR","Parse Error","ERROR:")):
            found={name for name,pattern in ERROR_CLASSES if re.search(pattern,line,re.I)}
            classes.update(found or {"unclassified_error"})
    return {"exit_code":code,"stop":stop,"last_stage":stage,"error_classes":sorted(classes)}

def capture(repo,out):
    out=lane.external(out);prepared=native.read_json(out/"prepare.json");i=identity()
    require(prepared["identity"]==i and prepared["source_commit"]==lane.git("rev-parse","HEAD"),"prepared preview identity changed")
    fixture=out/"fixture";require(sha(fixture/BODY)==BODY_SHA and sha(fixture/"candidate.glb")==prepared["candidate_sha256"],"prepared preview model changed")
    engine=Path(os.environ.get("VIBE_GODOT43_BIN","/unavailable"))
    require(engine.is_file() and sha(engine)=="6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd","official preview engine absent")
    xvfb=shutil.which("xvfb-run");require(xvfb,"existing visible renderer unavailable")
    env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")}
    env["LIBGL_ALWAYS_SOFTWARE"]="1"
    result={"schema":SCHEMA,"identity":i,"source_commit":prepared["source_commit"],"candidate_sha256":prepared["candidate_sha256"],"original_body_sha256":BODY_SHA,"production_activation":False,"visual_approval":False,"actual_render_verified":False,"status":"HOLD_PREVIEW"}
    try:
        imp=subprocess.run([str(engine),"--headless","--path",str(fixture),"--editor","--import"],env=env,capture_output=True,text=True,timeout=100)
        import_output=imp.stdout+"\n"+imp.stderr
        # Only retain the bounded parser diagnostic from exact committed fixture sources.
        # No raw environment output, absolute paths, or additional render attempt.
        if imp.returncode!=0 or "SCRIPT ERROR" in import_output:
            result["render_diagnostics"]=render_diagnostics(imp.returncode,imp.stdout,imp.stderr)
            raise ValueError(f"preview project import refused (exit={imp.returncode})")
        render=subprocess.run([xvfb,"-a","-s","-screen 0 1024x768x24",str(engine),"--path",str(fixture),"--rendering-method","gl_compatibility","--audio-driver","Dummy","--resolution","768x768","--script","res://capture.gd","--",str(out)],env=env,capture_output=True,text=True,timeout=75)
        log=out/"capture.log";log.write_text(render.stdout+"\n"+render.stderr)
        if render.returncode!=0 or any(x in render.stdout+render.stderr for x in ("SCRIPT ERROR","Parse Error","ERROR:")):
            result["render_diagnostics"]=render_diagnostics(render.returncode,render.stdout,render.stderr)
            detail=result["render_diagnostics"]
            raise ValueError("visible actual Human capture refused (exit=%d; stop=%s; stage=%s)"%(detail["exit_code"],detail["stop"],detail["last_stage"]))
        c=native.read_json(out/"capture.json");frames=[out/n for n in sorted(FRAMES)]
        require(c["schema"]=="sea-ledger-female-merchant-actual-preview-v1" and c["display"]!="headless" and bool(c["adapter"]) and c["engine"]["major"]==4 and c["engine"]["minor"]==3 and c["bones"]==69 and c["same_camera"] is True and c["actual_human_route"] is True and c["visible_trim_unchanged"] is True and {x["file"] for x in c["rows"]}==FRAMES,"actual preview capture identity refused")
        for p in frames:
            im=Image.open(p);require(im.size==(768,768) and np.asarray(im.convert("RGB")).std()>5,"empty or clipped render")
        require(all(sha(out/("original_"+view+".png"))!=sha(out/("candidate_"+view+".png")) for view in ("front","back","walk")),"original and candidate preview indistinguishable")
        result.update(status="ACTUAL_PREVIEW_REVIEW_HOLD",actual_render_verified=True,source_colored_maps_preview_only=True,visible_trim_unchanged=True,same_camera=True,actual_human_route=True,frames=[{"name":p.name,"sha256":sha(p)} for p in frames])
        retained_files=[*frames,out/"capture.json",log]
    except (ValueError,KeyError,TypeError) as e:
        # Record a deterministic evidence refusal once. Never publish partial frames.
        result["reason"]=str(e)[:160]
        retained_files=[]
    except (OSError,subprocess.SubprocessError) as e:
        return {"status":"HOLD_PREVIEW_EXECUTION","reason":type(e).__name__,"actual_render_verified":False}
    return retain(repo,out,result,retained_files)

def main():
    p=argparse.ArgumentParser();p.add_argument("mode",choices=("needs-preview","inputs","prepare","capture"));p.add_argument("--repo");p.add_argument("--out",type=Path);a=p.parse_args()
    if a.mode=="inputs":
        for n in INPUT_BLOBS:print("godot-games/sea-ledger/"+n)
        return
    require(a.repo==os.environ.get("GITHUB_REPOSITORY") and bool(os.environ.get("GH_TOKEN")),"existing preview release context required")
    if a.mode=="needs-preview":
        assets=lane.release_inventory(a.repo)
        if TERMINAL not in assets or assets[TERMINAL].get("digest")!="sha256:"+TERMINAL_SHA:sys.exit(1)
        i=identity()
        if marker(i) in assets:
            with tempfile.TemporaryDirectory(prefix="merchant-preview-prior-") as t:
                existing(i,assets,a.repo,Path(t))
            sys.exit(1)
        sys.exit(0)
    try:result=prepare(a.repo,a.out) if a.mode=="prepare" else capture(a.repo,a.out)
    except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as e:result={"ready":False,"status":"HOLD_MERCHANT_PREVIEW","reason":str(e)[:160]}
    print(json.dumps(result,sort_keys=True))
if __name__=="__main__":main()
