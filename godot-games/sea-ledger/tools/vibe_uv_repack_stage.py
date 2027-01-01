#!/usr/bin/env python3
"""Standalone exact compact garment repair adapter. Review-only, no GLB
stored in the category bundle, no change to generic/role outfit material paths.
"""
import ast
import hashlib
import json
import re
import vibe_native_job as native
import vibe_outfit_stage as outfit

GAME=native.GAME
KIND="compact_role_uv"
ROLE="f_fishwife"
PIECES={"f_fishwife":"apron","f_wife":"apron","f_caftan":"sash","m_caftan":"sash",
        "m_hunter":"jerkin_trim","m_merchant":"coat_trim","m_pirate":"sash","m_sailor":"sash","m_voyager":"jerkin_trim"}
ME="tools/vibe_uv_repack_stage.py"
PRODUCER="tools/people/garment_uv_repack.py"
ROUTE=outfit.ROUTE
REF="tools/people/ref/active_garment_bake/roles/f_fishwife_reference.png"
BODY="assets/people/human_f.glb"
HEX=re.compile(r"^[a-f0-9]{64}$")
MAX_ARTIFACT_BYTES=2*1024*1024


def _profile():
    # Read the existing producer's exact literal row before dependency setup.
    tree=ast.parse((GAME/PRODUCER).read_text(encoding="utf-8"))
    constants={}
    for node in tree.body:
        if not isinstance(node,ast.Assign) or len(node.targets)!=1 or not isinstance(node.targets[0],ast.Name):continue
        name=node.targets[0].id
        if name=="PROFILES":
            for key,value in zip(node.value.keys,node.value.values):
                if ast.literal_eval(key)==ROLE:
                    return {ast.literal_eval(k):(constants[v.id] if isinstance(v,ast.Name) else ast.literal_eval(v))
                            for k,v in zip(value.keys,value.values)}
        else:
            try:constants[name]=ast.literal_eval(node.value)
            except (ValueError,TypeError):pass
    raise ValueError("missing literal compact role profile")


def discover(source_commit):
    rows=[]
    for name in PIECES:
        job={"schema":native.SCHEMA,"platform":"godot","kind":KIND,"species":"human","role":name}
        try:rows.append({"job":job,"identity":identity(job,source_commit),"status":"QUEUED_ATTEMPT_ONLY"})
        except (ValueError,KeyError,TypeError,OSError) as e:rows.append({"job":job,"status":"HOLD_ROLE_SOURCE","reason":str(e)[:240]})
    return rows


def identity(job,source_commit):
    name=job.get("role")
    if name in PIECES and name!=ROLE:
        import vibe_role_outfit_stage as role
        if job.get("kind")!=KIND:raise ValueError("unexpected UV job")
        key=role.identity({**job,"kind":role.KIND},source_commit)
        if key["parts"]!=[PIECES[name]]:raise ValueError("role part changed")
        core={ME,PRODUCER}
        inputs={**key["source_files"],**outfit._committed_sources(source_commit,core,core)}
        scope={"role":name,"source_files":inputs}
        return {**key,"source_files":inputs,"piece":PIECES[name],"material_source_sha256":key["generic_map_hashes"],
                "slot_scope_sha256":hashlib.sha256(json.dumps(scope,sort_keys=True,separators=(",",":")).encode()).hexdigest()}
    if job!={"schema":native.SCHEMA,"platform":"godot","kind":KIND,"species":"human","role":ROLE}:
        raise ValueError("exact compact role job required")
    core={ME,PRODUCER,ROUTE,"tools/vibe_outfit_stage.py"}
    initial=outfit._committed_sources(source_commit,core,core)
    row=_profile()
    if (row.get("sex"),row.get("piece"),row.get("material"),row.get("scale"))!=("f","apron","linen",2.0):
        raise ValueError("unknown compact role route")
    maps={q:"assets/people/tex/fab_linen_"+q+".jpg" for q in ("dif","nor","rou")}
    paths=core|{BODY,REF,REF+".receipt.json",*maps.values()}
    inputs=outfit._committed_sources(source_commit,paths,paths)
    if any(inputs[k]!=v for k,v in initial.items()) or [inputs[BODY],inputs[ROUTE],inputs[REF],inputs[REF+".receipt.json"]]!=[row[k] for k in ("body","route","ref","receipt")]:
        raise ValueError("compact role source changed")
    if {q:inputs[p] for q,p in maps.items()}!=row["maps"]:raise ValueError("linen source changed")
    source=native.read_json(GAME/(REF+".receipt.json"))
    if (source.get("target_asset_key")!=ROLE or source.get("source_sha256")!=inputs[REF]
        or source.get("source_git_blob")!=outfit._blob((GAME/REF).read_bytes()) or source.get("project_original") is not True
        or source.get("role_identity",{}).get("runtime_glb_git_blob")!=outfit._blob((GAME/BODY).read_bytes())
        or "apron:linen" not in source.get("role_identity",{}).get("source_focus",[]) or source.get("production_activation") is not False):
        raise ValueError("compact role receipt mismatch")
    scope={"role":ROLE,"source_files":inputs}
    return {"species":"human","role":ROLE,"piece":"apron","runtime_path":"res://"+BODY,"runtime_sha256":inputs[BODY],
        "source_reference_sha256":inputs[REF],"source_receipt_sha256":inputs[REF+".receipt.json"],"route_sha256":inputs[ROUTE],
        "material_source_sha256":row["maps"],"source_files":inputs,
        "slot_scope_sha256":hashlib.sha256(json.dumps(scope,sort_keys=True,separators=(",",":")).encode()).hexdigest()}


def _outputs(stage,report,d):
    from PIL import Image
    from people import garment_uv_repack as uv
    name=report["role"];piece=PIECES[name];profile=uv.PROFILES[name]
    if name!=ROLE:
        m=d["role_material_metrics"];mat=profile["material"]
        old,new,target=(m[k] for k in (f"generic_{mat}_highpass_contrast",f"derived_{mat}_highpass_contrast","heldout_rear_highpass_contrast"))
        if (m["generic_input_sha256"]!=report["material_source_sha256"] or not abs(new-target)<abs(old-target)
            or set(m["derived_input_sha256"])!={"dif","nor","rou"}
            or not all(HEX.fullmatch(v) for v in m["derived_input_sha256"].values())):
            raise ValueError("unverified role weave")

    if (d.get("schema")!="sea-ledger-uv-chart-repair-v1" or d.get("status")!="REVIEW_HOLD"
        or d.get("role")!=name or d.get("piece")!=piece or d.get("body_sha256")!=report["runtime_sha256"]
        or d.get("source_sha256")!=report["source_reference_sha256"] or d.get("source_receipt_sha256")!=report["source_receipt_sha256"]
        or d.get("route_sha256")!=report["route_sha256"] or d.get("material_source_sha256")!=report["material_source_sha256"]
        or any(d.get(k) is not True for k in ("all_non_uv_glb_bytes_unchanged","indices_positions_normals_skin_morph_animation_unchanged")) or d.get("source_role_context_only") is not (name==ROLE)
        or any(d.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
        raise ValueError("compact role receipt mismatch")
    if (d["baseline"]["conflict"]<=0 or d["candidate"]["conflict"]!=0 or d["candidate"]["occupied"]<d["baseline"]["occupied"]
        or not d["charts"] or any(c["old_intra"]["conflict"]!=0 for c in d["charts"])):
        raise ValueError("UV repair measurement failed")
    item=d["compact_patch"]
    if item["file"]!="uv_patch.json" or item["raw_uv_bytes"]!=d["uv_byte_range"][1]-d["uv_byte_range"][0]:
        raise ValueError("compact patch range mismatch")
    p=native.within(stage,"role_uv/uv_patch.json")
    if native.digest(p)!=item["sha256"] or p.stat().st_size!=item["bytes"] or p.stat().st_size>65536:
        raise ValueError("compact patch bytes mismatch")
    patch=native.read_json(p);raw=(GAME/("assets/people/human_"+name[0]+".glb")).read_bytes()
    if patch.get("role")!=name:raise ValueError("wrong patch role")
    actual=uv.reconstruct(raw,patch)
    if uv.sha(actual)!=d["candidate_sha256"] or patch["uv_byte_range"]!=d["uv_byte_range"]:
        raise ValueError("reconstructed compact role mismatch")
    outputs=[{"candidate":"role_uv/uv_patch.json","sha256":item["sha256"],"bytes":item["bytes"],"artifact_kind":"uv_patch"}]
    expected={"bake_"+piece+"_"+name[0]+"_"+q+".jpg" for q in ("dif","nor","rou")}
    if len(d["files"])!=3 or {x["file"] for x in d["files"]}!=expected:raise ValueError("partial map triplet")
    for row in d["files"]:
        rel="role_uv/"+row["file"];f=native.within(stage,rel)
        if native.digest(f)!=row["sha256"] or f.stat().st_size!=row["bytes"]:raise ValueError("map bytes mismatch")
        with Image.open(f) as im:
            if im.format!="JPEG" or im.size!=(512,512) or im.mode!="RGB":raise ValueError("invalid map")
            im.verify()
        outputs.append({"candidate":rel,"sha256":row["sha256"],"bytes":row["bytes"],"artifact_kind":"material_map"})
    if (sum(x["bytes"] for x in outputs)>MAX_ARTIFACT_BYTES or
        {p.name for p in (stage/"role_uv").iterdir()}!=expected|{"uv_patch.json","uv_repair_receipt.json"}):
        raise ValueError("unexpected compact role bundle")
    return sorted(outputs,key=lambda x:x["candidate"])


def manifest_records(stage,report):
    if (report.get("recipe_family")!=KIND or report.get("status")!="REVIEW_HOLD"
        or report.get("stage_manifest")!="role_uv/uv_repair_receipt.json"
        or any(report.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
        raise ValueError("not a compact review-only bundle")
    p=native.within(stage,report["stage_manifest"])
    if native.digest(p)!=report["stage_manifest_sha256"]:raise ValueError("compact manifest bytes changed")
    outputs=_outputs(stage,report,native.read_json(p))
    if outputs!=report["outputs"]:raise ValueError("compact manifest outputs changed")
    return [(x["candidate"],x["sha256"]) for x in outputs]+[(report["stage_manifest"],report["stage_manifest_sha256"])]


def run(job,out,report,key,timeout):
    fields=("role","piece","runtime_path","runtime_sha256","source_reference_sha256","source_receipt_sha256",
        "route_sha256","material_source_sha256","slot_scope_sha256")
    report.update({k:key[k] for k in fields},recipe_family=KIND,stage_only=True)
    name=key["role"];ref=key.get("source_reference",REF)
    args=["--body",GAME/("assets/people/human_"+name[0]+".glb"),"--route",GAME/ROUTE,"--reference",GAME/ref,"--receipt",GAME/(ref+".receipt.json"),
        "--tex",GAME/"assets/people/tex","--out",out/"role_uv","--role",name,"--compact"]
    if native.call(GAME/PRODUCER,args,out,timeout,report)!=0:
        reason="REPACK_HOLD"
        log=(out/"producer.log").read_text(errors="replace")[-512:]
        for message in ("unsupported chart connectivity","intra-chart overlap; no safe repack","UV repair insufficient",
                        "no safe unrotated chart layout","no measured repair needed","degenerate original chart",
                        "UV view not independently replaceable","invalid physical chart"):
            if message in log:reason=message
        report["part_review"]=[{"piece":key["piece"],"status":reason}]
        raise ValueError("compact UV producer failed; preserve original")
    p=native.within(out,"role_uv/uv_repair_receipt.json")
    report.update(status="REVIEW_HOLD",outputs=_outputs(out,report,native.read_json(p)),
        stage_manifest="role_uv/uv_repair_receipt.json",stage_manifest_sha256=native.digest(p),
        reason="compact separate UV chart repair and fabric map transfer only")
    manifest_records(out,report)
