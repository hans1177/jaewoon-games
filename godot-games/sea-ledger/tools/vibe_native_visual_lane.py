#!/usr/bin/env python3
"""Independent visual diagnostics of already persisted native candidates.
Same source lane and Concepts release, no re-bake, no visual approval or runtime write.
"""
import argparse,hashlib,json,os,re,shutil,subprocess,sys
from pathlib import Path
import vibe_native_source_lane as lane
import vibe_native_job as native
from birds import wildduck_pose_reset_recapture as pose_reset
GAME=native.GAME
SCHEMA="sea-ledger-vibe-native-visual-terminal-v1"
PLAN="sea-ledger-vibe-native-visual-plan-v1"
VISUAL=re.compile(r"^vibe-native-visual-[0-9a-f]{64}\.json$")
SUPPORTED={"turkey","stingray","dolphin","orca","oyster","lobster","manta","wildduck"}
# Exact already-registered review candidate only; not a new production route.
WILDDUCK_SOURCE="49959b1b8e0401770e2bb0f19b1becae59e10c3f505939044397e5cd15e4b636"
WILDDUCK_CANDIDATE="a5486e649a0cb98742e346297b3e3236419c612e3a3de88d54d6e4579ef331cc"
WILDDUCK_PROOF="7000df2a697fe90b01b87309932ffd1e0480f78eb9b90985034c1c7618157ebf"
WILDDUCK_NATIVE_KEY="22d0dcc2395e29df9d0cd07008ec70a48a4d3c6643fba343a071c5f9b97534be"
WILDDUCK_JOB="69e004c7884cae5c5f9c91a631ea13e89fcbca8a6fcc1aef9a306741a7799076"
WILDDUCK_TERMINAL="f2c41873e8ee36803b68c7fb5b7de23cfba1b5b986b7a02aeba4aeb1f7b3c3a6"
MAX_VISUAL=2
MAX_VISUAL_BYTES=12*1024*1024
def sha(p):return native.digest(p)
def exact_dolphin_supplement(row):
    """Only exact linked committed creative source, not biological scan.
    Invalid/missing metadata never becomes an observed source approval.
    """
    if row["species"]!="dolphin":return None
    path=GAME/"tools/fish/references/dolphin_ventral_reference.png"
    receipt=path.with_name("dolphin_ventral_reference_receipt.json")
    if not path.exists() and not receipt.exists():return None
    try:
        source=GAME/"tools/fish/references/dolphin_reference.png"
        commit=lane.git("rev-parse","HEAD")
        def committed(p):
            if p.is_symlink() or not p.is_file():raise ValueError("uncommitted supplement path")
            blob=lane.git("hash-object","--no-filters",str(p))
            if blob!=lane.git("rev-parse",commit+":"+p.relative_to(lane.ROOT).as_posix()):raise ValueError("supplement working tree changed")
            return blob
        b=committed(path);r=committed(receipt);parent=committed(source)
        d=native.read_json(receipt)
        if (d.get("schema")!="sea-ledger-native-reference-supplement-v1" or d.get("target_asset_key")!="zoo_dolphin" or d.get("platform")!="godot"
            or d.get("source_origin")!="generated_original" or d.get("parent_source_sha256")!=row["source_sha256"] or sha(source)!=row["source_sha256"]
            or d.get("parent_source_git_blob")!=parent or d.get("source_sha256")!=sha(path) or d.get("source_git_blob")!=b or d.get("source_bytes")!=path.stat().st_size
            or d.get("view")!="ventral" or d.get("orientation")!="head_left" or d.get("reference_kind")!="creative_inferred_supplement_not_physical_scan"
            or d.get("project_original") is not True or d.get("construction_attempt") is not True or d.get("source_semantics_verified") is not False
            or d.get("visual_approval") is not False or d.get("production_activation") is not False):raise ValueError("linked creative supplement provenance mismatch")
        from PIL import Image
        with Image.open(path) as im:
            if im.format!="PNG" or im.mode!="RGB" or getattr(im,"n_frames",1)!=1 or (im.width,im.height)!=(d.get("width"),d.get("height")):
                raise ValueError("supplement PNG format/dimensions invalid")
            box=d["bbox_xyxy_halfopen"]
            if len(box)!=4 or not all(type(n)==int for n in box) or not (0<=box[0]<box[2]<=im.width and 0<=box[1]<box[3]<=im.height):raise ValueError("supplement half-open bbox invalid")
        return {"status":"LINKED_CREATIVE_REFERENCE_HOLD","source_sha256":sha(path),"receipt_sha256":sha(receipt),"source_git_blob":b,"receipt_git_blob":r,
            "bbox":box,"source_semantics_verified":False,"actual_biological_scan":False}
    except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
        return {"status":"HOLD_INVALID_SUPPLEMENT","reason":str(e)[:160]}
def key(row):
    # Preserve the original exact wildduck's already retained failed diagnosis.
    # The corrected registered revision uses a separate explicit recipe below.
    if row.get("species")=="wildduck" and row.get("key")==WILDDUCK_NATIVE_KEY and row.get("source_sha256")==WILDDUCK_SOURCE:
        return "5470772b3c22486de556234d07a4672b707fe1262cf2045049599f4974eb5d2c"
    recipe={p:sha(GAME/p) for p in ("tools/vibe_native_visual_lane.py","tools/vibe_native_render.gd")}
    # Preserve already persisted visual keys for exact reviewed unchanged species.
    if row["species"]!="wildduck":
        try:
            path=GAME/"tools/fish/vibe_visual_recipe_compat.json"
            commit=lane.git("rev-parse","HEAD")
            if path.is_symlink() or lane.git("hash-object","--no-filters",str(path))!=lane.git("rev-parse",commit+":"+path.relative_to(lane.ROOT).as_posix()):raise ValueError("visual compatibility not committed")
            d=native.read_json(path)
            if d.get("schema")=="sea-ledger-vibe-visual-compat-v1" and recipe==d["to"]:
                if row["species"] in d["unchanged_species"]:recipe=d["from"]
                elif row["species"]=="dolphin":recipe=d["dolphin_from"]
        except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError):pass
    identity={"native_key":row["key"],"source_sha256":row["source_sha256"],"engine_sha256":lane.TARGET43,"recipe":recipe}
    if row["species"]=="dolphin":identity["ventral_supplement"]=exact_dolphin_supplement(row)
    return hashlib.sha256(json.dumps(identity,sort_keys=True,separators=(",",":")).encode()).hexdigest()
def download(repo,asset,item,dest):
    if not lane.matches_remote(item,asset):raise ValueError("remote exact artifact size/digest/state mismatch")
    raw=lane.gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(item["id"]))
    if len(raw)!=asset["bytes"] or hashlib.sha256(raw).hexdigest()!=asset["sha256"]:raise ValueError("downloaded candidate bytes mismatch")
    with dest.open("xb") as f:f.write(raw)
def remote_json(repo,item,dest):
    if not item or item.get("state")!="uploaded" or not 0<int(item["size"])<=16384:raise ValueError("invalid remote terminal")
    digest=item.get("digest","")
    if not digest.startswith("sha256:"):raise ValueError("remote terminal lacks digest")
    asset={"sha256":digest[7:],"bytes":item["size"]}
    download(repo,asset,item,dest)
    return native.read_json(dest)
def valid(row,doc):
    if (doc.get("schema")!=SCHEMA or doc.get("visual_key")!=key(row) or doc.get("native_key")!=row["key"]
        or doc.get("source_sha256")!=row["source_sha256"] or doc.get("species")!=row["species"]
        or doc.get("production_activation") is not False or doc.get("visual_approval") is not False
        or doc.get("status") not in ("RENDER_DIAGNOSTICS_HOLD","HOLD_RENDER_EXECUTION")):return False
    if not lane.HEX.fullmatch(doc.get("candidate_sha256","")):return False
    if row["species"]=="wildduck" and (row["key"]!=WILDDUCK_NATIVE_KEY or row["source_sha256"]!=WILDDUCK_SOURCE or doc.get("candidate_sha256")!=WILDDUCK_CANDIDATE or doc.get("native_job_receipt_sha256")!=WILDDUCK_JOB):return False
    rows=doc.get("artifacts",[])
    if not isinstance(rows,list) or not 0<len(rows)<=(12 if row["species"]=="dolphin" else 11):return False
    names=set();total=0
    for f in rows:
        m=lane.BLOB.fullmatch(f["name"])
        if not m or m.group(1)!=f["sha256"] or f["name"] in names or not 0<f["bytes"]<=lane.MAX_BLOB:return False
        names.add(f["name"]);total+=f["bytes"]
    return total<=MAX_VISUAL_BYTES
def pick_candidate(job,terminal):
    chosen=None
    contact=job.get("native_contact_repair") or {}
    if contact.get("status")=="NATIVE43_TECHNICAL_MOTION_PASS":
        chosen=next((x for x in contact.get("outputs",[]) if x.get("lod")=="pc"),None)
    if chosen is None:chosen=next((x for x in job.get("outputs",[]) if x.get("lod")=="pc" and str(x.get("candidate","")).endswith(".glb")),None)
    if not chosen or chosen["sha256"] not in terminal["candidate_sha256s"]:raise ValueError("exact PC candidate missing")
    a=next((x for x in terminal["artifacts"] if x["sha256"]==chosen["sha256"] and x["name"].endswith(".glb")),None)
    if not a:raise ValueError("exact candidate GLB artifact missing")
    return a
def source_panels(species,job,producer):
    if species=="turkey":
        panels=job.get("source_panels",[])
        if len(panels)==3:return {k:x["bbox"] for k,x in zip(("side","front","dorsal"),panels)}
    if species in ("dolphin","orca"):
        p=producer.get("panel_bounds",[])
        if len(p)==3:return {k:[b[0],b[1],b[2]+1,b[3]+1] for k,b in zip(("side","dorsal","front"),p)}
    if species=="stingray":
        p=producer.get("panel_bounds",{})
        if set(p)=={"side","dorsal","front"}:return {k:[b[0],b[1],b[2]+1,b[3]+1] for k,b in p.items()}
    if species=="lobster":
        p=job.get("source_panels") or {}
        if set(p)=={"dorsal","side","front"}:return p
    if species=="manta":
        p=producer.get("panel_bounds",[])
        if len(p)==3:return {k:[b[0],b[1],b[2]+1,b[3]+1] for k,b in zip(("dorsal","side","front"),p)}
    if species=="oyster":
        d=producer.get("dorsal_bounds");s=producer.get("side_bounds")
        if len(d or [])==4 and len(s or [])==4:
            # Existing bivalve producer measured these bounds in exact crops.
            return {"dorsal":[d[0],d[1],d[2]+1,d[3]+1],"side":[s[0]+465,s[1]+198,s[2]+466,s[3]+199]}
    return {}
def prepare_registered_wildduck(out,repo,assets,jobs,decisions):
    """Recover exact retained bytes from existing native terminal, not a rebuild.
    Registered candidates are excluded from the native source plan by design.
    """
    try:
        commit=lane.git("rev-parse","HEAD")
        def committed(rel,expected=None,blob=None):
            p=GAME/rel
            actual=lane.git("hash-object","--no-filters",str(p))
            if p.is_symlink() or not p.is_file() or actual!=lane.git("rev-parse",commit+":"+p.relative_to(lane.ROOT).as_posix()) or (blob and actual!=blob) or (expected and sha(p)!=expected):
                raise ValueError("wildduck exact committed input mismatch")
            return p
        registry=native.read_json(committed("data/native_knowledge_models.json"))
        r=registry.get("models",{}).get("zoo_wildduck",{})
        if registry.get("schema")!="sea-ledger-native-knowledge-model-registry-v1" or any(r.get(k)!=v for k,v in {"asset":"zoo_wildduck_review","route":"asset_only","status":"ASSET_REGISTERED_REVIEW_HOLD","candidate_sha256":WILDDUCK_CANDIDATE,"source_sha256":WILDDUCK_SOURCE,"registration_proof_sha256":WILDDUCK_PROOF,"canonical_bird_slot":{"card_id":None,"life_species":"wildduck"}}.items()) or any(r.get(k) is not False for k in ("production_activation","visual_approval")):
            raise ValueError("wildduck exact inactive registered identity unavailable")
        proof=native.read_json(committed("tools/registration_evidence/zoo_wildduck_"+WILDDUCK_PROOF+".json",WILDDUCK_PROOF,"d5235c73b71fc2c501b1836c744360451605795f"))
        d=proof.get("decision",{})
        native_proof=proof.get("runtime_proof",{})
        if proof.get("schema")!="sea-ledger-native-knowledge-registration-v1" or native_proof.get("candidate_sha256")!=WILDDUCK_CANDIDATE or native_proof.get("engine_sha256")!=lane.TARGET43 or native_proof.get("actual_godot_load") is not True or native_proof.get("asset_review_inactive") is not True or native_proof.get("actual_consumer_route") is not False:raise ValueError("wildduck prior exact native load/inactive proof mismatch")
        if proof.get("production_activation") is not False or any(d.get(k)!=v for k,v in {"route":"asset_only","status":"ASSET_TECHNICAL_IMPORT_CANDIDATE_READY","id":"zoo_wildduck","candidate_sha256":WILDDUCK_CANDIDATE,"source_sha256":WILDDUCK_SOURCE,"native_key":WILDDUCK_NATIVE_KEY,"native_job_receipt_sha256":WILDDUCK_JOB,"native_terminal_sha256":WILDDUCK_TERMINAL}.items()) or any(d.get(k) is not False for k in ("visual_approval","production_activation")):
            raise ValueError("wildduck exact registration proof mismatch")
        row={"species":"wildduck","key":WILDDUCK_NATIVE_KEY,"source_sha256":WILDDUCK_SOURCE,"terminal_name":"vibe-native-v2-"+WILDDUCK_NATIVE_KEY+".json"}
        visual="vibe-native-visual-"+key(row)+".json"
        if visual in assets:
            v=remote_json(repo,assets[visual],out/visual)
            if not valid(row,v) or any(not lane.matches_remote(assets.get(f["name"],{}),f) for f in v["artifacts"]):raise ValueError("wildduck immutable visual receipt mismatch")
            decisions.append({"species":"wildduck","status":"SKIP_PERSISTED_EXACT_VISUAL"})
            return
        source=committed("tools/birds/references/wildduck_reference.png",WILDDUCK_SOURCE,"d30b3964c7915865320c3aff3423130c9582640d")
        receipt=native.read_json(committed("tools/birds/references/wildduck_reference.receipt.json",blob="9f0cbdb1bec785e8834e72c9df48d049330ebf73"))
        if receipt.get("reference_sha256")!=WILDDUCK_SOURCE or receipt.get("species")!="wildduck" or receipt.get("reference_git_blob")!="d30b3964c7915865320c3aff3423130c9582640d" or receipt.get("canonical_mapping",{}).get("runtime_key")!="wildduck" or receipt.get("canonical_mapping",{}).get("source_subject")!="Anas platyrhynchos adult male" or any(receipt.get(k) is not False for k in ("visual_approval","production_activation")):
            raise ValueError("wildduck exact source receipt mismatch")
        panels={x["view"]:x["bbox"] for x in receipt["layout"]["panels"]}
        if panels!={"side":[30,170,832,829],"front":[1047,22,1283,462],"dorsal":[785,485,1521,999]}:raise ValueError("wildduck source bounds changed")
        folder=out/"wildduck";folder.mkdir()
        terminal=remote_json(repo,assets[row["terminal_name"]],folder/"terminal.json")
        if sha(folder/"terminal.json")!=WILDDUCK_TERMINAL or not lane.terminal_valid(row,folder/"terminal.json") or terminal.get("status")!="REVIEW_HOLD" or terminal.get("job_receipt_sha256")!=WILDDUCK_JOB:
            raise ValueError("wildduck exact native terminal missing")
        jasset=next(x for x in terminal["artifacts"] if x["sha256"]==WILDDUCK_JOB and x["name"].endswith(".json"))
        download(repo,jasset,assets[jasset["name"]],folder/"job_receipt.json")
        report=native.read_json(folder/"job_receipt.json")
        if report.get("reference_sha256")!=WILDDUCK_SOURCE or any(report.get(k) is not False for k in ("visual_approval","production_activation")):raise ValueError("wildduck exact job receipt mismatch")
        model=pick_candidate(report,terminal)
        if model["sha256"]!=WILDDUCK_CANDIDATE:raise ValueError("wildduck exact registered PC candidate changed")
        download(repo,model,assets[model["name"]],folder/"candidate.glb")
        shutil.copyfile(source,folder/"source.png")
        if sha(folder/"source.png")!=WILDDUCK_SOURCE:raise ValueError("wildduck source copy changed")
        jobs.append({"row":row,"visual_key":key(row),"visual_name":visual,"folder":"wildduck","candidate_sha256":WILDDUCK_CANDIDATE,
            "native_job_receipt_sha256":WILDDUCK_JOB,"source_panels":panels,"ventral_supplement":None})
        decisions.append({"species":"wildduck","status":"REGISTERED_EXACT_CAPTURE_PENDING"})
    except (ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError) as e:
        decisions.append({"species":"wildduck","status":"HOLD_REGISTERED_VISUAL_INTAKE","reason":str(e)[:220]})

def prepare(plan_path,out,repo):
    doc=lane.plan_read(plan_path);out=lane.external(out);out.mkdir(exist_ok=False)
    assets=lane.release_inventory(repo);jobs=[];decisions=[]
    if not pose_reset.prepare(sys.modules[__name__],out,repo,assets,jobs,decisions):
        prepare_registered_wildduck(out,repo,assets,jobs,decisions)
    for row in doc["rows"]:
        if row["species"] not in SUPPORTED or row["species"]=="wildduck":continue
        visual="vibe-native-visual-"+key(row)+".json"
        if visual in assets:
            try:
                d=remote_json(repo,assets[visual],out/visual)
                if not valid(row,d) or any(not lane.matches_remote(assets.get(f["name"],{}),f) for f in d["artifacts"]):raise ValueError("invalid immutable visual result")
                decisions.append({"species":row["species"],"status":"SKIP_PERSISTED_EXACT_VISUAL"})
            except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError):decisions.append({"species":row["species"],"status":"HOLD_INVALID_VISUAL_RECEIPT"})
            continue
        if len(jobs)>=MAX_VISUAL:continue
        item=assets.get(row["terminal_name"])
        if not item:continue
        folder=out/row["species"];folder.mkdir()
        try:
            terminal=remote_json(repo,item,folder/"terminal.json")
            if not lane.terminal_valid(row,folder/"terminal.json") or terminal["status"]!="REVIEW_HOLD":raise ValueError("no exact persistent candidate")
            jasset=next(x for x in terminal["artifacts"] if x["sha256"]==terminal["job_receipt_sha256"] and x["name"].endswith(".json"))
            download(repo,jasset,assets[jasset["name"]],folder/"job_receipt.json")
            report=native.read_json(folder/"job_receipt.json")
            if report.get("reference_sha256")!=row["source_sha256"] or report.get("production_activation") is not False or report.get("visual_approval") is not False:raise ValueError("exact native job receipt mismatch")
            model=pick_candidate(report,terminal)
            download(repo,model,assets[model["name"]],folder/"candidate.glb")
            producer={}
            p=next((a for a in terminal["artifacts"] if a.get("source_artifact","").endswith("/pc/receipt.json")),None)
            if p:
                download(repo,p,assets[p["name"]],folder/"pc_receipt.json")
                producer=native.read_json(folder/"pc_receipt.json")
                if producer.get("source_sha256",producer.get("source_reference_sha256"))!=row["source_sha256"]:raise ValueError("producer source mismatch")
            source_job=plan_path.parent/row["job"];source=native.validate_reference(native.read_json(source_job),source_job)
            shutil.copyfile(source,folder/"source.png")
            if sha(folder/"source.png")!=row["source_sha256"]:raise ValueError("source bytes changed")
            supplement=exact_dolphin_supplement(row)
            if supplement and supplement.get("status")=="LINKED_CREATIVE_REFERENCE_HOLD":
                shutil.copyfile(GAME/"tools/fish/references/dolphin_ventral_reference.png",folder/"ventral_source.png")
                if sha(folder/"ventral_source.png")!=supplement["source_sha256"]:raise ValueError("supplement source changed")
            jobs.append({"row":row,"visual_key":key(row),"visual_name":visual,"folder":folder.name,"candidate_sha256":model["sha256"],
                         "native_job_receipt_sha256":terminal["job_receipt_sha256"],"source_panels":source_panels(row["species"],report,producer),"ventral_supplement":supplement})
        except (ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError) as e:
            decisions.append({"species":row["species"],"status":"HOLD_VISUAL_INTAKE","reason":str(e)[:220]})
    plan={"schema":PLAN,"source_commit":doc["source_commit"],"jobs":jobs,"decisions":decisions}
    lane.dump(out/"visual_plan.json",plan)
    return {"pending":len(jobs),"decisions":decisions}
def read_plan(path):
    d=native.read_json(path)
    if d.get("schema")!=PLAN or d.get("source_commit")!=lane.git("rev-parse","HEAD") or len(d.get("jobs",[]))>MAX_VISUAL:raise ValueError("visual source plan mismatch")
    for j in d["jobs"]:
        if j.get("recipe_family")==pose_reset.RECIPE:
            if not pose_reset.validate_job(sys.modules[__name__],j):raise ValueError("exact recapture recipe identity mismatch")
            continue
        r=j["row"]
        if r["species"] not in SUPPORTED or j["folder"]!=r["species"] or j["visual_key"]!=key(r) or j["visual_name"]!="vibe-native-visual-"+key(r)+".json" or j.get("ventral_supplement")!=exact_dolphin_supplement(r):
            raise ValueError("visual recipe identity mismatch")
    return d
def binary_mask(image):
    import numpy as np
    from scipy import ndimage
    a=np.asarray(image.convert("RGB"),dtype=np.int16)
    border=np.concatenate((a[:2].reshape(-1,3),a[-2:].reshape(-1,3),a[:,:2].reshape(-1,3),a[:,-2:].reshape(-1,3)))
    bg=np.median(border,axis=0)
    return ndimage.binary_fill_holes(ndimage.binary_closing(np.max(abs(a-bg),axis=2)>32,iterations=1))
def normalize(mask):
    import numpy as np
    from PIL import Image
    y,x=np.nonzero(mask)
    if len(x)<64:raise ValueError("silhouette absent")
    box=[int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1)]
    crop=mask[box[1]:box[3],box[0]:box[2]]
    h,w=crop.shape;s=224/max(h,w)
    im=Image.fromarray(crop.astype("uint8")*255).resize((max(1,round(w*s)),max(1,round(h*s))),Image.Resampling.NEAREST)
    a=np.zeros((256,256),bool);v=np.asarray(im)>127;yy=(256-v.shape[0])//2;xx=(256-v.shape[1])//2;a[yy:yy+v.shape[0],xx:xx+v.shape[1]]=v
    return a,box
def compare(source,mask,box):
    import numpy as np
    from scipy import ndimage
    from PIL import Image
    if len(box)!=4 or not (0<=box[0]<box[2]<=source.width and 0<=box[1]<box[3]<=source.height):raise ValueError("unobserved source projection")
    # Exact crop has tight bounds. Expand within panel to get actual neutral
    # source border; never stretch independently or rotate/mirror to fake match.
    x0,y0,x1,y1=box
    crop=source.crop((max(0,x0-4),max(0,y0-4),min(source.width,x1+4),min(source.height,y1+4)))
    a,ab=normalize(binary_mask(crop));b,bb=normalize(mask)
    inter=int(np.count_nonzero(a&b));union=int(np.count_nonzero(a|b))
    labs,n=ndimage.label(mask);counts=np.bincount(labs.ravel());counts[0]=0
    return {"iou":inter/max(1,union),"source_bbox_in_crop":ab,"render_bbox":bb,"source_area_norm":int(a.sum()),"render_area_norm":int(b.sum()),
            "render_major_components":int(np.count_nonzero(counts>mask.sum()*.015)),
            "aspect_difference":abs((ab[2]-ab[0])/max(1,ab[3]-ab[1])-(bb[2]-bb[0])/max(1,bb[3]-bb[1])),
            "alignment":"uniform scale + center only; no flip/rotation/anisotropic scaling; diagnostic, not acceptance"}
def render_one(j,root,out,exe):
    from PIL import Image
    import numpy as np
    folder=root/j["folder"];row=j["row"];model=folder/"candidate.glb";source=folder/"source.png"
    if sha(model)!=j["candidate_sha256"] or sha(source)!=row["source_sha256"] or sha(folder/"job_receipt.json")!=j["native_job_receipt_sha256"]:raise ValueError("visual exact source/candidate changed")
    work=folder/"render";work.mkdir(exist_ok=False)
    (work/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated candidate render"\n[display]\nwindow/size/viewport_width=512\nwindow/size/viewport_height=512\nwindow/vsync/vsync_mode=0\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    shutil.copyfile(GAME/"tools/vibe_native_render.gd",work/"capture.gd")
    env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")};env["LIBGL_ALWAYS_SOFTWARE"]="1"
    xvfb=shutil.which("xvfb-run")
    if not xvfb:raise RuntimeError("existing hosted Xvfb renderer unavailable; no terminal visual result")
    args=[xvfb,"-a","-s","-screen 0 1024x768x24",str(exe),"--path",str(work),"--rendering-method","gl_compatibility","--audio-driver","Dummy","--resolution","512x512","--script","res://capture.gd","--",str(model),str(work),row["species"]]
    try:r=subprocess.run(args,capture_output=True,text=True,timeout=90,env=env)
    except subprocess.TimeoutExpired:raise RuntimeError("native render timeout; transient retry on existing lane")
    log=work/"capture.log";log.write_text(r.stdout+"\n"+r.stderr)
    if "xvfb-run: error" in log.read_text():raise RuntimeError("host renderer unavailable; no permanent marker")
    reasons=[];metrics={};hidden={};artifacts=[];captured=False
    raw=log.read_text();lines=raw.splitlines();environmental=[];unexpected=[]
    for i,line in enumerate(lines):
        if "WARNING:" not in line and "ERROR:" not in line:continue
        if line=="WARNING: Could not set V-Sync mode, as changing V-Sync mode is not supported by the graphics driver." and i+1<len(lines) and lines[i+1].strip()=="at: set_use_vsync (platform/linuxbsd/x11/gl_manager_x11.cpp:360)":environmental.append(line)
        else:unexpected.append(line)
    try:
        names=["side","front","dorsal","ventral","iso","motion"] if row["species"]=="dolphin" else ["side","front","dorsal","iso","motion"]
        if row["species"]=="wildduck":names.append("motion_phase_b")
        if r.returncode==0 and (work/"capture.json").is_file() and not unexpected:
            rec=native.read_json(work/"capture.json")
            if (rec.get("schema")!="sea-ledger-native-render-v1" or rec.get("engine")!="4.3-stable (official)" or rec.get("engine_hash")!="77dcf97d82cbfe4e4615475fa52ca03da645dbd8" or rec.get("display")=="headless"
                or not rec.get("adapter") or [x.get("name") for x in rec.get("rows",[])]!=names
                or rec.get("production_activation") is not False or rec.get("visual_approval") is not False):raise ValueError("native renderer receipt mismatch")
            if row["species"] in ("dolphin","lobster"):
                dorsal=rec["rows"][2]
                if dorsal.get("direction")!=[0,1,0] or dorsal.get("up")!=[-1,0,0]:raise ValueError("source-aligned dorsal camera receipt mismatch")
            if row["species"]=="dolphin":
                ventral=rec["rows"][3]
                if ventral.get("direction")!=[0,-1,0] or ventral.get("up")!=[1,0,0]:raise ValueError("source-aligned ventral camera receipt mismatch")
            exact_source=Image.open(source).convert("RGB")
            for name in names:
                photo=work/(name+".png")
                with Image.open(photo) as im:
                    a=np.asarray(im.convert("RGB"))
                    if im.size!=(512,512) or a.std()<3:raise ValueError("empty or wrong-resolution actual native frame")
                artifacts.append(lane.collect_blob(out,photo,sha(photo),"native_color_frame",name))
                if name in ("side","front","dorsal","ventral"):
                    p=work/(name+"_mask.png")
                    with Image.open(p) as im:
                        a=np.asarray(im.convert("RGB"))
                        if im.size!=(512,512):raise ValueError("wrong mask dimensions")
                        mask=a.min(axis=2)>200
                    if not 500<mask.sum()<512*512*.85:raise ValueError("empty/invalid actual native mask")
                    if mask[:2].any() or mask[-2:].any() or mask[:,:2].any() or mask[:,-2:].any():reasons.append("RENDER_CLIPPED_"+name.upper())
                    artifacts.append(lane.collect_blob(out,p,sha(p),"native_mask",name))
                    if name=="ventral":
                        from scipy import ndimage
                        _,bb=normalize(mask);labs,_=ndimage.label(mask);counts=np.bincount(labs.ravel());counts[0]=0
                        hidden={"native_mask_bbox":bb,"native_mask_area":int(mask.sum()),"major_components":int(np.count_nonzero(counts>mask.sum()*.015)),
                            "source_observed_biological_scan":False,"source_kind":"inferred_game_geometry","anatomical_hidden_surface_verified":False}
                        supplement=j.get("ventral_supplement")
                        if supplement and supplement.get("status")=="LINKED_CREATIVE_REFERENCE_HOLD":
                            path=folder/"ventral_source.png"
                            if sha(path)!=supplement["source_sha256"]:raise ValueError("creative reference supplement changed")
                            with Image.open(path) as im:metrics[name]=compare(im.convert("RGB"),mask,supplement["bbox"])
                            metrics[name]["source_projection"]="linked_creative_inferred_supplement"
                            metrics[name]["source_semantics_verified"]=False
                            hidden["creative_reference"]=supplement
                            reasons.append("VENTRAL_CREATIVE_SOURCE_SEMANTICS_NOT_VERIFIED")
                        else:reasons.append("VENTRAL_CREATIVE_REFERENCE_ABSENT_OR_INVALID")
                        if hidden["major_components"]!=1:reasons.append("RENDER_FRAGMENTED_OUTLINE_VENTRAL")
                        continue
                    box=j["source_panels"].get(name)
                    if box is None:reasons.append("SOURCE_VIEW_UNOBSERVED_"+name.upper());continue
                    try:
                        metrics[name]=compare(exact_source,mask,box)
                        # Diagnostic reason, not calibrated accept/reject.
                        if row["species"]=="lobster" and name in ("side","front"):
                            # Exact lobster sheet is elevated three-quarter artwork, not
                            # true orthographic side/front. Keep actual measured geometry
                            # and images but do not turn a projection mismatch into repair.
                            metrics[name]["source_projection"]="oblique_concept_vs_orthographic_native"
                            metrics[name]["comparable_for_repair"]=False
                            reasons.append("SOURCE_PROJECTION_NOT_COMPARABLE_"+name.upper())
                        elif metrics[name]["iou"]<.65:reasons.append("SOURCE_RENDER_SILHOUETTE_MISMATCH_"+name.upper())
                        if metrics[name]["render_major_components"]!=1:reasons.append("RENDER_FRAGMENTED_OUTLINE_"+name.upper())
                    except ValueError:reasons.append("SOURCE_MASK_UNRESOLVED_"+name.upper())
            if row["species"]=="wildduck":
                # Same camera and two distinct authored flap phases; a still
                # or substituted clip is not evidence of movement.
                a,b=rec["rows"][-2:]
                if a.get("clip")!="Fly_Flap" or b.get("clip")!="Fly_Flap" or a.get("phase")!=0.35 or b.get("phase")!=0.85 or a.get("direction")!=b.get("direction") or a.get("up")!=b.get("up") or a.get("camera_size")!=b.get("camera_size") or sha(work/"motion.png")==sha(work/"motion_phase_b.png"):
                    raise ValueError("wildduck actual distinct flight phase evidence missing")
            captured=True
            artifacts.append(lane.collect_blob(out,work/"capture.json",sha(work/"capture.json"),"native_render_receipt","capture"))
        else:reasons.append("NATIVE_RENDER_EXECUTION_ERROR")
    except (ValueError,OSError,KeyError,TypeError) as e:
        captured=False;reasons.append("NATIVE_RENDER_DIAGNOSTIC_ERROR: "+str(e)[:160])
    topo=native.actual_glb(model)["topology"]
    if any(topo[k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")):reasons.append("REST_TOPOLOGY_REPAIR_REQUIRED")
    reasons.extend(["INDEPENDENT_VISUAL_THRESHOLDS_NOT_CALIBRATED","TRUE_VENTRAL_OR_HIDDEN_SURFACE_UNVERIFIED","MONO_VIEW_MASKS_DO_NOT_PROVE_SEAM_SELF_INTERSECTION_OR_GROUND_CONTACT"])
    artifacts.append(lane.collect_blob(out,log,sha(log),"native_renderer_log","capture.log"))
    doc={"schema":SCHEMA,"visual_key":j["visual_key"],"native_key":row["key"],"source_sha256":row["source_sha256"],"species":row["species"],
         "candidate_sha256":j["candidate_sha256"],"native_job_receipt_sha256":j["native_job_receipt_sha256"],"status":"RENDER_DIAGNOSTICS_HOLD" if captured else "HOLD_RENDER_EXECUTION",
         "native_renderer_capture":captured,"source_projection_diagnostics":metrics,**({"hidden_surface_diagnostics":hidden} if row["species"]=="dolphin" else {}),"rest_topology":topo,"repair_reasons":reasons,"environmental_renderer_warnings":environmental,
         "native_render_verified":captured,"visual_approval":False,"production_activation":False,"artifacts":list({x["name"]:x for x in artifacts}.values())}
    # Candidate-bearing report remains HOLD even when actual render captures
    # cleanly; no threshold is calibrated for independent anatomical approval.
    if not valid(row,doc):raise ValueError("visual terminal identity/cap mismatch")
    lane.dump(out/j["visual_name"],doc)
    return {"species":row["species"],"status":doc["status"],"repair_reasons":reasons}
def render(plan_path,out):
    d=read_plan(plan_path);out=lane.external(out);out.mkdir(exist_ok=False)
    exe=native.turkey_target43()
    if not exe:raise RuntimeError("exact Godot 4.3 renderer unavailable")
    results=[]
    for j in d["jobs"]:
        try:
            results.append(pose_reset.render(sys.modules[__name__],j,plan_path.parent,out,exe) if j.get("recipe_family")==pose_reset.RECIPE else render_one(j,plan_path.parent,out,exe))
        except (ValueError,OSError,RuntimeError,KeyError,subprocess.SubprocessError) as e:results.append({"species":j["row"]["species"],"status":"HOLD_VISUAL_RETRY","reason":str(e)[:220]})
    return {"results":results}
def upload(plan_path,out,repo):
    d=read_plan(plan_path);by={j["visual_name"]:j for j in d["jobs"]};assets=lane.release_inventory(repo);uploaded=[]
    for p in sorted(out.glob("vibe-native-visual-*.json")):
        j=by.get(p.name);doc=native.read_json(p)
        exact_reset=bool(j and j.get("recipe_family")==pose_reset.RECIPE)
        if j is None or not (pose_reset.valid(sys.modules[__name__],j,doc) if exact_reset else valid(j["row"],doc)):raise ValueError("invalid visual upload")
        pending=[]
        for f in doc["artifacts"]:
            blob=out/f["name"]
            if blob.is_symlink() or not blob.is_file() or blob.stat().st_size!=f["bytes"] or sha(blob)!=f["sha256"]:raise ValueError("visual artifact bytes changed")
            if f["name"] in assets:
                if not lane.matches_remote(assets[f["name"]],f):raise ValueError("immutable visual artifact conflict")
            else:pending.append(blob)
        if pending:
            if exact_reset:lane._release_upload(repo,pending)
            else:lane.gh("release","upload",lane.TAG,*map(str,pending),"--repo",repo)
            assets=lane.release_inventory(repo)
            if any(not lane.matches_remote(assets.get(f["name"],{}),f) for f in doc["artifacts"]):raise ValueError("visual candidate upload not verified")
        if p.name not in assets:
            if exact_reset:lane._release_upload(repo,[p])
            else:lane.gh("release","upload",lane.TAG,str(p),"--repo",repo)
            assets=lane.release_inventory(repo)
        if not lane.matches_remote(assets.get(p.name,{}),{"bytes":p.stat().st_size,"sha256":sha(p)}):raise ValueError("visual terminal not verified")
        uploaded.append(p.name)
    return {"uploaded":uploaded}
def main():
    p=argparse.ArgumentParser();sub=p.add_subparsers(dest="mode",required=True)
    for mode in ("prepare","render","upload"):
        q=sub.add_parser(mode);q.add_argument("--plan",type=Path,required=True);q.add_argument("--out",type=Path,required=True)
        if mode!="render":q.add_argument("--repo",required=True)
    a=p.parse_args()
    result=prepare(a.plan,a.out,a.repo) if a.mode=="prepare" else render(a.plan,a.out) if a.mode=="render" else upload(a.plan,a.out,a.repo)
    print(json.dumps(result,ensure_ascii=False,sort_keys=True))
if __name__=="__main__":main()
