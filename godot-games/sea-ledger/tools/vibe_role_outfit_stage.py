#!/usr/bin/env python3
"""Source-role garment adapter for the existing bounded Vibe category lane.

A candidate is only a set of fabric atlas triplets on the unchanged active
human body. No full outfit approval, material routing change, placement,
new rendering engine, or game activation is implied.
"""
import ast
import hashlib
import json
import math
import re
from pathlib import Path
import vibe_native_job as native
import vibe_outfit_stage as outfit

GAME=native.GAME
KIND="role_outfit_profile"
ME="tools/vibe_role_outfit_stage.py"
PROFILE="tools/people/role_fabric_profile.py"
BAKER=outfit.RECIPE
ROUTE=outfit.ROUTE
ROLE_DIR="tools/people/ref/active_garment_bake/roles"
MAPS=("dif","nor","rou")
MAX_BYTES=2*1024*1024
HEX=re.compile(r"^[0-9a-f]{64}$")


def _profiles():
    """Read existing producer's literal profile registry without heavy imports.
    Unknown future syntax fails closed rather than evaluating untrusted code.
    """
    tree=ast.parse((GAME/PROFILE).read_text(encoding="utf-8"))
    literals={}; rows=None
    def value(node):
        if isinstance(node,ast.Name):return literals[node.id]
        return ast.literal_eval(node)
    for node in tree.body:
        if not isinstance(node,ast.Assign) or len(node.targets)!=1 or not isinstance(node.targets[0],ast.Name):
            continue
        name=node.targets[0].id
        if name=="ROLE_PROFILES":
            if not isinstance(node.value,ast.Dict):raise ValueError("unsupported role profile registry")
            rows={}
            for k,v in zip(node.value.keys,node.value.values):
                if not isinstance(v,ast.Dict):raise ValueError("unknown role profile row")
                role=value(k);row={value(a):value(b) for a,b in zip(v.keys,v.values)}
                if not re.fullmatch(r"[mf]_[a-z0-9_]{1,48}",role) or role!=row["sex"]+"_"+row["outfit"]:
                    raise ValueError("role identity mismatch")
                if role in rows or not 1<=len(row["parts"])<=12 or any(not re.fullmatch(r"[a-z0-9_]+",p) for p in row["parts"]):
                    raise ValueError("invalid role parts")
                if not all(HEX.fullmatch(row[k]) for k in ("body_sha","role_sha","receipt_sha")):
                    raise ValueError("invalid source profile hashes")
                rows[role]=row
            break
        try:literals[name]=value(node.value)
        except (ValueError,KeyError,TypeError):pass
    if not rows:raise ValueError("no explicit source-backed role profiles")
    return rows,literals


def discover(source_commit):
    """Only source-reviewed profile rows can queue, never every wardrobe route."""
    # Bind the registry bytes to source before reading it.
    outfit._committed_sources(source_commit,{PROFILE},{PROFILE})
    rows,_=_profiles()
    jobs=[]
    for role in sorted(rows):
        job={"schema":native.SCHEMA,"platform":"godot","kind":KIND,"species":"human","role":role}
        try:jobs.append({"job":job,"identity":identity(job,source_commit),"status":"QUEUED_ATTEMPT_ONLY"})
        except (ValueError,KeyError,TypeError,OSError) as e:
            jobs.append({"job":job,"status":"HOLD_ROLE_SOURCE","reason":str(e)[:240]})
    return jobs


def identity(job,source_commit):
    if (job.get("schema")!=native.SCHEMA or job.get("platform")!="godot" or job.get("kind")!=KIND
        or job.get("species")!="human" or set(job)!={"schema","platform","kind","species","role"}):
        raise ValueError("exact Godot role candidate required")
    core={ME,PROFILE,BAKER,ROUTE,"tools/vibe_outfit_stage.py"}
    initial=outfit._committed_sources(source_commit,core,core)
    rows,literals=_profiles();role=job["role"]
    row=rows[role];sex=row["sex"];body="assets/people/human_"+sex+".glb"
    ref=ROLE_DIR+"/"+role+"_reference.png";receipt=ref+".receipt.json"
    multi="samples" in row
    materials=row["parts"] if multi else dict.fromkeys(row["parts"],"wool")
    kinds=set(materials.values())
    if multi and (set(row["samples"])!=kinds or sorted(row["focus"])!=sorted(p+":"+k for p,k in materials.items())):
        raise ValueError("role source material scope mismatch")
    maps={(k,q):"assets/people/tex/fab_"+k+"_"+q+".jpg" for k in sorted(kinds) for q in MAPS}
    paths=core|{body,ref,receipt,*maps.values()}
    inputs=outfit._committed_sources(source_commit,paths,paths)
    if any(inputs[k]!=v for k,v in initial.items()):raise ValueError("role source changed during planning")
    if (inputs[body],inputs[ref],inputs[receipt],inputs[ROUTE],outfit._blob((GAME/BAKER).read_bytes()))!=(
        row["body_sha"],row["role_sha"],row["receipt_sha"],literals["HUMAN_SHA" if multi else "LEGACY_HUMAN_SHA"],literals["BAKER_BLOB"]):
        raise ValueError("unreviewed role input revision")
    hashes={k:{q:inputs[maps[k,q]] for q in MAPS} for k in kinds}
    for k in kinds:
        if hashes[k]!=(literals["MATERIAL_SHA"][k] if multi else literals["GENERIC_WOOL_SHA"]):
            raise ValueError("unreviewed fabric inputs")
    manifest=native.read_json(GAME/receipt)
    if (manifest.get("schema")!="sea-ledger-original-source-art-v1" or manifest.get("target_asset_key")!=role
        or manifest.get("source_kind")!="active_outfit_role_front_side_rear_reference"
        or manifest.get("source_sha256")!=inputs[ref] or manifest.get("source_git_blob")!=outfit._blob((GAME/ref).read_bytes())
        or manifest.get("source_bytes")!=(GAME/ref).stat().st_size or manifest.get("project_original") is not True
        or manifest.get("role_identity",{}).get("runtime_glb_git_blob")!=outfit._blob((GAME/body).read_bytes())
        or not set(row["focus"] if multi else [row["focus"]]).issubset(manifest.get("role_identity",{}).get("source_focus",[]))
        or manifest.get("production_activation") is not False):
        raise ValueError("role source receipt mismatch")
    scope={"role":role,"source_files":inputs,"parts":sorted(row["parts"]),"focus":row["focus"]}
    return {"species":"human","role":role,"sex":sex,"outfit":row["outfit"],"parts":scope["parts"],"focus":row["focus"],
        "runtime_path":"res://"+body,"runtime_sha256":inputs[body],"runtime_git_blob":outfit._blob((GAME/body).read_bytes()),
        "source_reference":ref,"source_reference_sha256":inputs[ref],"source_receipt_sha256":inputs[receipt],
        "baker_git_blob":literals["BAKER_BLOB"],"route_sha256":inputs[ROUTE],"source_files":inputs,
        "generic_map_hashes":hashes if multi else hashes["wool"],"materials":materials,
        "slot_scope_sha256":hashlib.sha256(json.dumps(scope,sort_keys=True,separators=(",",":")).encode()).hexdigest()}


def _outputs(stage,report,data):
    """Validate exact partial triplets and measured improvement; no visual pass."""
    from PIL import Image
    if (data.get("schema")!="sea-ledger-source-role-garment-profile-v1" or data.get("status")!="REVIEW_HOLD"
        or data.get("role")!=report["role"] or data.get("body_sha256")!=report["runtime_sha256"]
        or data.get("body_git_blob")!=report["runtime_git_blob"] or data.get("source_sha256")!=report["source_reference_sha256"]
        or data.get("source_receipt_sha256")!=report["source_receipt_sha256"]
        or data.get("existing_baker_git_blob")!=report["baker_git_blob"] or data.get("existing_route_sha256")!=report["route_sha256"]
        or any(data.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))
        or any(data.get(k) is not True for k in ("geometry_rig_skin_weights_uv_unchanged","other_parts_not_adopted"))):
        raise ValueError("role stage receipt mismatch")
    materials=report.get("materials",dict.fromkeys(report["parts"],"wool"))
    held=data.get("held_parts",{})
    if held!=report.get("held_parts",{}) or not set(held)<=set(report["parts"]) or set(materials)!=set(report["parts"]):
        raise ValueError("role hold scope changed")
    multi=isinstance(report["focus"],list)
    metrics=data["role_material_metrics"]
    if not multi:metrics={"wool":metrics}
    rows=data["selected_parts"]
    active=set(report["parts"])-set(held)
    if not active or sorted(r["piece"] for r in rows)!=sorted(active):
        raise ValueError("exact reviewed garment parts required")
    for kind in {materials[p] for p in active}:
        m=metrics[kind];derived=m["derived_input_sha256"]
        expected=report["generic_map_hashes"][kind] if multi else report["generic_map_hashes"]
        if (m["generic_input_sha256"]!=expected or set(derived)!=set(MAPS)
            or any(not HEX.fullmatch(x) for x in derived.values())):raise ValueError("role fabric identity mismatch")
        old,after,target=(m[k] for k in ("generic_"+kind+"_highpass_contrast","derived_"+kind+"_highpass_contrast","heldout_highpass_contrast" if multi else "heldout_rear_highpass_contrast"))
        if not all(isinstance(x,(float,int)) and math.isfinite(x) and x>=0 for x in (old,after,target)) or abs(after-target)>=abs(old-target):
            raise ValueError("no measured holdout improvement")
    result=[];names=set()
    for row in rows:
        part=row["piece"]
        kind=materials[part];derived=metrics[kind]["derived_input_sha256"]
        if kind in ("linen","leather","satin") and row.get("original_reference_sha256")!=derived["dif"]:
            raise ValueError("role reference identity mismatch")
        if (row.get("material")!=kind or row.get("sex")!=report["sex"] or row.get("variant")!=""
            or row.get("status")!="READY_NATIVE_REVIEW" or row.get("overlap_conflict_pixels")!=0
            or row.get("material_source_sha256")!=derived or type(row.get("occupied_pixels")) is not int
            or row["occupied_pixels"]<=0 or type(row.get("triangles")) is not int or row["triangles"]<=0):
            raise ValueError("unverified garment atlas")
        expected={"bake_"+part+"_"+report["sex"]+("_linen_" if kind=="linen" else "_")+q+".jpg" for q in MAPS}
        files=row["files"]
        if len(files)!=3 or {f["file"] for f in files}!=expected:raise ValueError("invalid role triplet")
        for f in files:
            name=f["file"];rel="role/role_candidate/"+name;p=native.within(stage,rel)
            if name in names or native.digest(p)!=f["sha256"] or p.stat().st_size!=f["bytes"] or not 0<f["bytes"]<=MAX_BYTES:
                raise ValueError("role candidate bytes mismatch")
            with Image.open(p) as im:
                if im.format!="JPEG" or im.size!=(512,512) or im.mode!=("L" if name.endswith("_rou.jpg") else "RGB"):raise ValueError("invalid role map")
                im.verify()
            names.add(name)
            result.append({"candidate":rel,"sha256":f["sha256"],"bytes":f["bytes"],"piece":part,
                "map":name.rsplit("_",1)[-1].split(".")[0],"material":kind})
    if (sum(x["bytes"] for x in result)>MAX_BYTES or
        {p.name for p in (stage/"role/role_candidate").iterdir()}!=names):
        raise ValueError("unexpected role candidate bundle")
    return sorted(result,key=lambda x:x["candidate"])


def manifest_records(stage,report):
    if (report.get("recipe_family")!=KIND or report.get("status")!="REVIEW_HOLD"
        or any(report.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation"))):
        raise ValueError("not a partial role review candidate")
    if report.get("stage_manifest")!="role/role_receipt.json":raise ValueError("unknown role manifest path")
    p=native.within(stage,report["stage_manifest"])
    if native.digest(p)!=report["stage_manifest_sha256"]:raise ValueError("role manifest changed")
    outputs=_outputs(stage,report,native.read_json(p))
    if outputs!=report["outputs"]:raise ValueError("role outputs mismatch")
    return [(x["candidate"],x["sha256"]) for x in outputs]+[(report["stage_manifest"],report["stage_manifest_sha256"])]


def run(job,out,report,key,timeout):
    fields=("materials","role","sex","outfit","parts","focus","runtime_path","runtime_sha256","runtime_git_blob","source_reference_sha256",
            "source_receipt_sha256","baker_git_blob","route_sha256","generic_map_hashes","slot_scope_sha256")
    report.update({k:key[k] for k in fields},recipe_family=KIND,stage_only=True)
    args=["--people",GAME/"assets/people","--reference",GAME/key["source_reference"],
        "--receipt",GAME/(key["source_reference"]+".receipt.json"),"--human-script",GAME/ROUTE,
        "--baker",GAME/BAKER,"--out",out/"role","--role",key["role"]]
    if native.call(GAME/PROFILE,args,out,timeout,report)!=0:raise ValueError("role candidate producer failed; retain original")
    p=native.within(out,"role/role_receipt.json");data=native.read_json(p)
    report["held_parts"]=data.get("held_parts",{})
    outputs=_outputs(out,report,data)
    report.update(status="REVIEW_HOLD",outputs=outputs,stage_manifest="role/role_receipt.json",
        stage_manifest_sha256=native.digest(p),reason="partial source-role fabric maps only; original fit and shared material route unchanged")
    manifest_records(out,report)
