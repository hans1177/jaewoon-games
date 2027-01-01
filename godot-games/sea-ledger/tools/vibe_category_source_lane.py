#!/usr/bin/env python3
"""One bounded category candidate inside the existing native_source job.
Species receipts and game registration are deliberately not shared. Initial
supported live category: exact existing project-original gum_arabic profile.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time
import sys

import vibe_goods_queue as goods_queue
import vibe_native_batch as batch
import vibe_native_job as native
import vibe_native_source_lane as lane

SCHEMA = "sea-ledger-vibe-category-terminal-v1"
NAME = re.compile(r"^vibe-native-category-[0-9a-f]{64}\.json$")
CAP = 8 * 1024 * 1024
STATIC_GOODS={"goods_feather_profile":("feathers","feather","source_feather_depth_proof"),"goods_vanilla_bundle_profile":("vanilla","vanilla-bundle","source_vanilla_bundle_contact_proof"),"goods_clove_cluster_profile":("cloves","clove","source_clove_cluster_depth_proof"),"goods_specimen_tray_profile":("nitrate","specimen-tray","source_specimen_tray_open_support_proof"),"goods_jewelry_relief_profile":("p_jewelry","jewelry-relief","source_jewelry_aperture_proof")}
JEWELRY_KIND="goods_jewelry_relief_profile"


STATIC_HOLD_REASONS={
    "exact observed repeat manifest mismatch":"STATIC_EXACT_MANIFEST_MISMATCH",
    "actual source stage manifest identity mismatch":"STATIC_EXACT_MANIFEST_MISMATCH",
    "exact jewelry maker refused input":"STATIC_PRODUCER_REFUSED",
    "exact specimen_tray maker refused input":"STATIC_PRODUCER_REFUSED",
    "actual host jewelry topology/budget proof refused":"STATIC_EXACT_CANDIDATE_REFUSED",
    "actual source fit below proven source quality":"STATIC_SOURCE_CONTACT_PROOF_MISMATCH",
    "actual source apertures or connection proximity below proven quality":"STATIC_SOURCE_CONTACT_PROOF_MISMATCH",
    "exact static vanilla_bundle candidate refused":"STATIC_EXACT_CANDIDATE_REFUSED",
    "exact static feather candidate refused":"STATIC_EXACT_CANDIDATE_REFUSED",
    "exact static clove_cluster candidate refused":"STATIC_EXACT_CANDIDATE_REFUSED",
    "source pod separation or rope contact proof changed":"STATIC_SOURCE_CONTACT_PROOF_MISMATCH",
    "source overlap correction proof changed":"STATIC_SOURCE_DEPTH_PROOF_MISMATCH",
    "exact vanilla_bundle maker refused input":"STATIC_PRODUCER_REFUSED",
    "exact feather maker refused input":"STATIC_PRODUCER_REFUSED",
    "exact clove_cluster maker refused input":"STATIC_PRODUCER_REFUSED",
    "exact existing native dependencies":"STATIC_DEPENDENCIES_CHANGED",
    "source changed during stage":"STATIC_SOURCE_CHANGED",
}
STATIC_HOLD_CODES=frozenset(STATIC_HOLD_REASONS.values())|{"STATIC_OTHER_PRODUCER_HOLD","STATIC_UNVERIFIED_REPORT","STATIC_ARTIFACT_HASH_REFUSED","STATIC_STAGE_PROOF_SCHEMA_REFUSED","STATIC_ARTIFACT_CHECK_EXCEPTION","STATIC_DIRECT_ROUTE_PROOF_MISSING"}

def terminal_name(row):
    return "vibe-native-category-" + (row["slot_scope_sha256"] if row.get("kind") in STATIC_GOODS else row["key"]) + ".json"


def valid(row, record):
    kind=row.get("kind","goods_profile")
    good=row.get("good",row.get("species","gum_arabic"))
    allowed=(kind=="goods_profile" and good=="gum_arabic") or (kind=="goods_container_profile" and good=="whale_oil") or (kind in STATIC_GOODS and good==STATIC_GOODS[kind][0])
    if (not allowed or record.get("schema")!=SCHEMA or record.get("kind")!=kind
        or record.get("good")!=good or record.get("status") not in ("REVIEW_HOLD","HOLD")
        or any(record.get(k)!=row.get(k) for k in ("runtime_sha256","runtime_path","slot_scope_sha256"))
        or (kind not in STATIC_GOODS and record.get("key")!=row.get("key")) or not re.fullmatch(r"[0-9a-f]{64}",record.get("key",""))
        or any(record.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))):
        return False
    files=record.get("artifacts",[])
    if record.get("status")=="HOLD":
        return (kind in STATIC_GOODS and record.get("reason_code") in STATIC_HOLD_CODES
            and record.get("verified_candidate") is False
            and all(k not in record for k in ("candidate_sha256","mobile_candidate_sha256","static_import_proof_sha256"))
            and all(record.get(k)==row.get(k) and re.fullmatch(r"[0-9a-f]{64}",record.get(k,"")) for k in ("source_reference_sha256","source_receipt_sha256","target_43_sha256"))
            and record.get("target_43_sha256")==lane.TARGET43
            and len(files)==1 and files[0].get("kind")=="job_receipt"
            and re.fullmatch(r"[0-9a-f]{64}",record.get("job_receipt_sha256","")) and files[0].get("sha256")==record["job_receipt_sha256"]
            and re.fullmatch(r"[0-9a-f]{64}",record.get("job_sha256",""))
            and lane.manifest_valid({**record,"candidate_sha256s":[]}) and 0<files[0]["bytes"]<=65536)
    required=["candidate","job_receipt","profile_receipt"]
    hashes=[record.get("candidate_sha256")]
    if kind in ("goods_container_profile",*STATIC_GOODS):
        if (record.get("geometry_unchanged") is not False or any(record.get(k)!=row.get(k) for k in ("source_reference_sha256","source_receipt_sha256"))
            or not all(re.fullmatch(r"[0-9a-f]{64}",record.get(k,"")) for k in ("candidate_sha256","mobile_candidate_sha256","source_reference_sha256","source_receipt_sha256"))):
            return False
        required=["candidate","candidate_mobile","job_receipt","profile_receipt"]
        hashes.append(record["mobile_candidate_sha256"])
        if hashes[0]==hashes[1]:return False
        if kind in STATIC_GOODS:
            if record.get("target_43_sha256")!=row.get("target_43_sha256") or record.get("target_43_sha256")!=lane.TARGET43 or not re.fullmatch(r"[0-9a-f]{64}",record.get("static_import_proof_sha256","")):return False
            required=sorted(required+["static_import_receipt","native_import_pc","native_import_mobile"])
            if kind==JEWELRY_KIND:
                required=sorted(required+["native_direct_route"])
                if record.get("legacy_fallback_alias")!="gem-medium" or not re.fullmatch(r"[0-9a-f]{64}",record.get("native_direct_route_sha256","")) or not any(f.get("kind")=="native_direct_route" and f.get("sha256")==record["native_direct_route_sha256"] for f in files):return False
            if not any(f.get("kind")=="static_import_receipt" and f.get("sha256")==record["static_import_proof_sha256"] for f in files):return False
    return (len(files)==len(required) and sorted(f.get("kind","") for f in files)==required
        and (kind not in ("goods_container_profile",*STATIC_GOODS) or all(any(f["kind"]==k and f["sha256"]==h for f in files) for k,h in zip(("candidate","candidate_mobile"),hashes)))
        and lane.manifest_valid({**record,"candidate_sha256s":hashes}) and sum(f["bytes"] for f in files)<=CAP)


def check_prior(row, assets, repo):
    name = terminal_name(row)
    item = assets.get(name)
    if not item:
        return None
    try:
        if item.get("state") != "uploaded" or not 0 < item["size"] <= 16384:
            raise ValueError("invalid category terminal metadata")
        raw = lane.gh("api", "--header", "Accept: application/octet-stream",
                      "repos/" + repo + "/releases/assets/" + str(item["id"]))
        if len(raw) != item["size"] or "sha256:" + hashlib.sha256(raw).hexdigest() != item["digest"]:
            raise ValueError("category terminal bytes changed")
        doc = json.loads(raw)
        if not valid(row, doc) or any(not lane.matches_remote(assets.get(f["name"], {}), f)
                                      for f in doc["artifacts"]):
            raise ValueError("category terminal/proof mismatch")
        if doc.get("status")=="HOLD":return {"status":"SKIP_PERSISTED_EXACT_CATEGORY_HOLD","terminal":name,"reason_code":doc["reason_code"]}
        return {"status": "SKIP_PERSISTED_EXACT_CATEGORY", "terminal": name}
    except (ValueError, OSError, TypeError, KeyError, subprocess.SubprocessError) as e:
        return {"status": "HOLD_INVALID_CATEGORY_TERMINAL", "reason": str(e)[:200]}


def retain_static_hold(row,event,stage,report,discovery_dir,out,repo,assets,commit,verification_code):
    """Retain only an exact observed job receipt, never unverified model bytes."""
    jobpath=discovery_dir/("goods_"+row["good"]+".json")
    if (row["kind"] not in STATIC_GOODS or report.get("source_commit")!=commit
        or report.get("job_sha256")!=native.digest(jobpath)
        or report.get("status") not in ("HOLD","REVIEW_HOLD")
        or any(report.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
        return {"status":"HOLD_UNBOUND_CATEGORY_FAILURE_NO_RETENTION"}
    src=batch.resolved_file(stage,Path(event["job_receipt"]).name)
    if not 0<src.stat().st_size<=65536 or native.digest(src)!=event["job_receipt_sha256"]:
        return {"status":"HOLD_UNBOUND_CATEGORY_FAILURE_NO_RETENTION"}
    reason=report.get("reason");code=(STATIC_HOLD_REASONS.get(reason,"STATIC_OTHER_PRODUCER_HOLD") if isinstance(reason,str) else "STATIC_OTHER_PRODUCER_HOLD") if report["status"]=="HOLD" else verification_code
    proof=out/"publish-hold";proof.mkdir()
    artifact=lane.collect_blob(proof,src,event["job_receipt_sha256"],"job_receipt",src.name)
    record={"schema":SCHEMA,"kind":row["kind"],"good":row["good"],"key":row["key"],
        **{k:row[k] for k in ("runtime_sha256","runtime_path","slot_scope_sha256","source_reference_sha256","source_receipt_sha256","target_43_sha256")},
        "source_commit":commit,"status":"HOLD","verified_candidate":False,"reason_code":code,
        "job_sha256":report["job_sha256"],"job_receipt_sha256":event["job_receipt_sha256"],"artifacts":[artifact],
        "visual_approval":False,"native_render_verified":False,"production_activation":False}
    if not valid(row,record):raise ValueError("invalid exact static category HOLD receipt")
    prior=assets.get(artifact["name"])
    if prior:
        if not lane.matches_remote(prior,artifact):raise ValueError("immutable category HOLD job receipt conflict")
    else:lane.gh("release","upload",lane.TAG,str(proof/artifact["name"]),"--repo",repo)
    assets=lane.release_inventory(repo)
    if not lane.matches_remote(assets.get(artifact["name"],{}),artifact):raise ValueError("exact static category HOLD job receipt upload not verified")
    marker=proof/terminal_name(row)
    if marker.name in assets:raise ValueError("unexpected immutable category terminal")
    lane.dump(marker,record);lane.gh("release","upload",lane.TAG,str(marker),"--repo",repo)
    prior=check_prior(row,lane.release_inventory(repo),repo)
    if (prior or {}).get("status")!="SKIP_PERSISTED_EXACT_CATEGORY_HOLD":raise ValueError("exact static category HOLD terminal upload not verified")
    print("Static category exact HOLD: "+json.dumps({"good":row["good"],"reason_code":code,"terminal":marker.name}),file=sys.stderr)
    return {"status":"CATEGORY_EXACT_HOLD_PERSISTED","terminal":marker.name,"reason_code":code}


ROLE_SCHEMA="sea-ledger-vibe-role-texture-terminal-v1"
ROLE_NAME=re.compile(r"^vibe-native-role-[0-9a-f]{64}\\.json$")
ROLE_FIELDS=("role","runtime_sha256","runtime_path","slot_scope_sha256","source_reference_sha256","source_receipt_sha256","parts")
UV_SCHEMA="sea-ledger-vibe-compact-role-uv-terminal-v1"
UV_FIELDS=("role","runtime_sha256","runtime_path","slot_scope_sha256","source_reference_sha256","source_receipt_sha256","piece","route_sha256","material_source_sha256")
def role_terminal_name(identity):return ("vibe-native-uv-" if identity.get("_kind")=="compact_role_uv" else "vibe-native-role-")+identity["slot_scope_sha256"]+".json"

def role_valid(identity,record):
    if identity.get("_kind")=="compact_role_uv":return compact_uv_valid(identity,record)
    try:
        if (record.get("schema")!=ROLE_SCHEMA or record.get("kind")!="role_outfit_profile"
            or record.get("status") not in ("REVIEW_HOLD","HOLD") or record.get("stage_only") is not True
            or any(record.get(k)!=identity.get(k) for k in ROLE_FIELDS)
            or any(record.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation"))):return False
        maps=record["maps"];files=record["artifacts"]
        if record["status"]=="HOLD":
            return (maps==[] and len(files)==1 and files[0]["kind"]=="job_receipt" and files[0]["sha256"]==record["job_receipt_sha256"] and type(record.get("producer_exit")) is int and record["producer_exit"]!=0 and lane.manifest_valid({**record,"candidate_sha256s":[]}))
        expected={(piece,q) for piece in identity["parts"] for q in ("dif","nor","rou")}
        if len(maps)!=len(expected) or {(m["piece"],m["map"]) for m in maps}!=expected:return False
        material=identity["focus"].split(":")[1]
        suffix="_linen_" if material=="linen" else "_"
        if any(m["candidate"]!="role/role_candidate/bake_"+m["piece"]+"_"+identity["sex"]+suffix+m["map"]+".jpg" or m.get("material")!=material or not 0<m["bytes"]<=2*1024*1024 for m in maps):return False
        byhash={f["sha256"]:f for f in files if f["kind"]=="role_texture"}
        if set(byhash)!={m["sha256"] for m in maps} or any(byhash[m["sha256"]]["bytes"]!=m["bytes"] or not byhash[m["sha256"]]["name"].endswith(".jpg") for m in maps):return False
        proof=[f for f in files if f["kind"]!="role_texture"]
        if len(proof)!=2 or sorted(f["kind"] for f in proof)!=["job_receipt","profile_receipt"]:return False
        if not any(f["kind"]=="profile_receipt" and f["sha256"]==record["profile_receipt_sha256"] for f in proof):return False
        if not any(f["kind"]=="job_receipt" and f["sha256"]==record["job_receipt_sha256"] for f in proof):return False
        return lane.manifest_valid({**record,"candidate_sha256s":[m["sha256"] for m in maps]}) and sum(f["bytes"] for f in files)<=CAP
    except (ValueError,TypeError,KeyError):return False

def compact_uv_valid(identity,record):
    from vibe_uv_repack_stage import PIECES
    name=identity.get("role")
    if name not in PIECES:return False
    try:
        if (record.get("schema")!=UV_SCHEMA or record.get("kind")!="compact_role_uv" or record.get("status") not in ("REVIEW_HOLD","HOLD")
            or record.get("stage_only") is not True or identity.get("piece")!=PIECES[name]
            or any(record.get(k)!=identity.get(k) for k in UV_FIELDS) or any(record.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation"))):return False
        maps=record["maps"];files=record["artifacts"]
        if record["status"]=="HOLD":
            return (maps==[] and len(files)==1 and files[0]["kind"]=="job_receipt" and files[0]["sha256"]==record["job_receipt_sha256"]
                and type(record.get("producer_exit")) is int and record["producer_exit"]!=0 and lane.manifest_valid({**record,"candidate_sha256s":[]}))
        expected={"role_uv/uv_patch.json":"uv_patch",**{"role_uv/bake_"+PIECES[name]+"_"+name[0]+"_"+q+".jpg":"material_map" for q in ("dif","nor","rou")}}
        if len(maps)!=4 or {m["candidate"]:m["artifact_kind"] for m in maps}!=expected:return False
        if any(type(m["bytes"]) is not int or not 0<m["bytes"]<=(65536 if m["artifact_kind"]=="uv_patch" else 2*1024*1024) for m in maps):return False
        if sum(m["bytes"] for m in maps)>2*1024*1024:return False
        out=[f for f in files if f["kind"] in ("uv_patch","role_texture")]
        byhash={f["sha256"]:f for f in out}
        if (set(byhash)!={m["sha256"] for m in maps} or any(byhash[m["sha256"]]["bytes"]!=m["bytes"] or byhash[m["sha256"]]["kind"]!=("uv_patch" if m["artifact_kind"]=="uv_patch" else "role_texture")
            or not byhash[m["sha256"]]["name"].endswith(".json" if m["artifact_kind"]=="uv_patch" else ".jpg") for m in maps)):return False
        proof=[f for f in files if f["kind"] not in ("uv_patch","role_texture")]
        if len(proof)!=2 or sorted(f["kind"] for f in proof)!=["job_receipt","profile_receipt"]:return False
        if not any(f["kind"]=="profile_receipt" and f["sha256"]==record["profile_receipt_sha256"] for f in proof):return False
        if not any(f["kind"]=="job_receipt" and f["sha256"]==record["job_receipt_sha256"] for f in proof):return False
        return lane.manifest_valid({**record,"candidate_sha256s":[m["sha256"] for m in maps]}) and sum(f["bytes"] for f in files)<=CAP
    except (ValueError,TypeError,KeyError):return False

def role_prior(identity,assets,repo):
    name=role_terminal_name(identity);item=assets.get(name)
    if not item:return None
    try:
        if item.get("state")!="uploaded" or not 0<item["size"]<=16384:raise ValueError("role terminal metadata")
        raw=lane.gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(item["id"]))
        if len(raw)!=item["size"] or "sha256:"+hashlib.sha256(raw).hexdigest()!=item["digest"]:raise ValueError("role terminal bytes changed")
        d=json.loads(raw)
        if not role_valid(identity,d) or any(not lane.matches_remote(assets.get(f["name"],{}),f) for f in d["artifacts"]):raise ValueError("role terminal/proof mismatch")
        return {"status":"SKIP_PERSISTED_EXACT_ROLE" if d["status"]=="REVIEW_HOLD" else "SKIP_PERSISTED_EXACT_ROLE_HOLD","terminal":name}
    except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as e:
        return {"status":"HOLD_INVALID_ROLE_TERMINAL","reason":str(e)[:180]}

# The exact reviewed concept-only Human revision changes dockhand, merchant and
# voyager, not these farmer/fishwife source routes. This bridge is deliberately
# retained-only: no new producer attempt, no producer pin change, no activation.
_ROLE_RETAINED_ROUTE_OLD="39415e03b451027614459e929738d8613a67de7df67e49f03a316abb4c320db8"
_ROLE_RETAINED_ROUTE_CONCEPT="a0dae22c9bdd12cb648299eb0b98115692715be10d98245d0d23f3c962934129"
# Exact animation-only handoff/skill revision; appearance and material logic unchanged.
# This literal is admitted ONLY to the retained identity lookup below.
_ROLE_RETAINED_ROUTE_MOTION="012baa8af2b77c454ed69cc9bda1696aa74bedf5d21564f10d9acfdca8899ad1"
_ROLE_RETAINED_CORE_BLOBS={
    "tools/vibe_role_outfit_stage.py":"6d052bec1708210094fc35716a868b3cb9ada013",
    "tools/vibe_uv_repack_stage.py":"85a9bd394e788577f1b83f6bda0e0e5c054ee2cc",
    "tools/vibe_outfit_stage.py":"0e5171a551fa28424af3b2e4160a57a757abc4aa",
    "tools/people/role_fabric_profile.py":"e78388416afa17344c6566ff855d2cc06f68b511",
    "tools/people/garment_uv_repack.py":"850e833f8739557d7c0d2196012270aa55d1b3c0",
    "tools/people/active_garment_female_sailor.py":"1e2ca9903adaef09aa10d9c87adde5945d14b7b0",
}

def retained_role_identity(job,commit):
    """Recover the immutable historical key for exactly three retained rows.
    Verify every scoped file against current committed bytes, all prior pins
    and the specifically reviewed concept-only route. Never enroll a job.
    """
    import vibe_outfit_stage as outfit
    import vibe_role_outfit_stage as role
    import vibe_uv_repack_stage as uv
    kind=job.get("kind"); name=job.get("role")
    if job!={"schema":native.SCHEMA,"platform":"godot","kind":kind,"species":"human","role":name}:
        return None
    if kind==role.KIND and name in ("m_farmer","f_fishwife"):
        core={role.ME,role.PROFILE,role.BAKER,role.ROUTE,"tools/vibe_outfit_stage.py"}
        adapter=role
    elif kind==uv.KIND and name=="f_fishwife":
        core={uv.ME,uv.PRODUCER,uv.ROUTE,"tools/vibe_outfit_stage.py"}
        adapter=uv
    else:return None
    # Do not parse changed or uncommitted code or use a broad route whitelist.
    initial=outfit._committed_sources(commit,core,core)
    if initial[adapter.ROUTE] not in (_ROLE_RETAINED_ROUTE_CONCEPT,_ROLE_RETAINED_ROUTE_MOTION):return None
    if any(outfit._blob((native.GAME/p).read_bytes())!=_ROLE_RETAINED_CORE_BLOBS[p] for p in core if p!=adapter.ROUTE):
        return None
    if kind==role.KIND:
        rows,pins=role._profiles(); row=rows[name]; sex=row["sex"]
        body="assets/people/human_"+sex+".glb"
        ref=role.ROLE_DIR+"/"+name+"_reference.png"
        maps={q:"assets/people/tex/fab_wool_"+q+".jpg" for q in role.MAPS}
        if pins["HUMAN_SHA"]!=_ROLE_RETAINED_ROUTE_OLD:return None
        expected={body:row["body_sha"],ref:row["role_sha"],ref+".receipt.json":row["receipt_sha"],
                  **{p:pins["GENERIC_WOOL_SHA"][q] for q,p in maps.items()}}
        parts=sorted(row["parts"])
    else:
        row=uv._profile(); sex="f"; body=uv.BODY; ref=uv.REF
        maps={q:"assets/people/tex/fab_linen_"+q+".jpg" for q in ("dif","nor","rou")}
        if row["route"]!=_ROLE_RETAINED_ROUTE_OLD:return None
        expected={body:row["body"],ref:row["ref"],ref+".receipt.json":row["receipt"],
                  **{p:row["maps"][q] for q,p in maps.items()}}
    paths=core|set(expected)
    inputs=outfit._committed_sources(commit,paths,paths)
    if any(inputs[p]!=v for p,v in initial.items()) or any(inputs[p]!=v for p,v in expected.items()):return None
    # The previous full-route digest is used solely for historical lookup,
    # not for current source validation or a new producer receipt.
    old={**inputs,adapter.ROUTE:_ROLE_RETAINED_ROUTE_OLD}
    # Historical wool lookup only. Current code was verified above.
    if kind==role.KIND:
        old.update({
            "tools/vibe_role_outfit_stage.py":"e9e36d97bf79206515e81e603ad78a4e428ce34353169c2f597fecffb92df341",
            "tools/people/role_fabric_profile.py":"d696d5a459bd45dce6030a3a030b70b40ebec623136d98c3a681f4bcbc905f88",
        })
    else:
        old.update({"tools/vibe_uv_repack_stage.py":"d87582d2aaa0187eefea529d763e49769a07dc067ee1f18d7ca97c51ebb14a49",
                    "tools/people/garment_uv_repack.py":"cc1c68f609f43aae6a8ef6f81e5756d2dc2e3272c9b7f8a7720a79894bb8779a"})
    scope={"role":name,"source_files":old}
    if kind==role.KIND:scope.update(parts=parts,focus=row["focus"])
    identity={"role":name,"sex":sex,"runtime_path":"res://"+body,"runtime_sha256":inputs[body],
              "source_reference_sha256":inputs[ref],"source_receipt_sha256":inputs[ref+".receipt.json"],"_kind":kind,
              "slot_scope_sha256":hashlib.sha256(json.dumps(scope,sort_keys=True,separators=(",",":")).encode()).hexdigest()}
    if kind==role.KIND:identity.update(parts=parts,focus=row["focus"])
    else:identity.update(piece="apron",route_sha256=_ROLE_RETAINED_ROUTE_OLD,material_source_sha256=row["maps"])
    return identity

def retained_role_before_sari(identity):
    """Only exact prior profile registry and unchanged nine role rows can reuse old terminals.
    Current identity is already committed-source verified by discovery.
    Never use this identity for producer attempts or approval.
    """
    if identity.get("_kind")!="role_outfit_profile" or identity.get("role") not in (
            "f_caftan","f_wife","m_caftan","m_hunter","m_merchant","m_pirate","m_sailor","m_soldier","m_voyager"):
        return None
    path="tools/people/role_fabric_profile.py"
    sources=identity.get("source_files",{})
    if sources.get(path)!="bd2785d178318ee6ef0baa6198be2168e72137a93cff247fd633c7378fabdc76":
        return None
    # Only the exact insertion of f_sari changed profile bytes, not existing rows.
    historical={**sources,path:"3a95cd662d511bead28df3c7bd69667850605eb41f8b5f9a239d738f1ddd1878"}
    scope={"role":identity["role"],"source_files":historical,"parts":identity["parts"],"focus":identity["focus"]}
    return {**identity,"source_files":historical,
            "slot_scope_sha256":hashlib.sha256(json.dumps(scope,sort_keys=True,separators=(",",":")).encode()).hexdigest()}

def retain_roles(out,repo,commit,goods_result):
    # The existing category lane only reaches this when trade goods have
    # no pending attempt. No GLB candidate or game registrar route here.
    import vibe_role_outfit_stage as role
    import vibe_uv_repack_stage as uv
    adapters={role.KIND:role,uv.KIND:uv}
    secrets={k:os.environ.pop(k) for k in ("GH_TOKEN","GITHUB_TOKEN") if k in os.environ}
    try:rows=role.discover(commit)+uv.discover(commit)
    finally:os.environ.update(secrets)
    decisions=[];pending=[]
    assets=lane.release_inventory(repo)
    for item in rows:
        name=item["job"]["role"];kind=item["job"]["kind"];row={"role":name,"kind":kind}
        if item["status"]!="QUEUED_ATTEMPT_ONLY":
            if item["status"]=="HOLD_ROLE_SOURCE" and item.get("reason") in ("unreviewed role input revision","compact role source changed"):
                try:
                    # Source verification only, as in the discovery step.
                    key_secrets={k:os.environ.pop(k) for k in ("GH_TOKEN","GITHUB_TOKEN") if k in os.environ}
                    try: retained=retained_role_identity(item["job"],commit)
                    finally:os.environ.update(key_secrets)
                    prior=role_prior(retained,assets,repo) if retained else None
                    if prior:
                        decisions.append({**row,**prior,"retained_route_revision":_ROLE_RETAINED_ROUTE_CONCEPT,"retained_only":True})
                        continue
                except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError):
                    pass
            decisions.append({**row,"status":item["status"],"reason":item.get("reason","")});continue
        identity={**item["identity"],"_kind":kind};prior=role_prior(identity,assets,repo)
        if prior:decisions.append({**row,**prior});continue
        historical=retained_role_before_sari(identity)
        historical_prior=role_prior(historical,assets,repo) if historical else None
        if historical_prior:
            decisions.append({**row,**historical_prior,"retained_profile_revision":"before_sari","retained_only":True})
            continue
        if len(pending)>=9:decisions.append({**row,"status":"DEFERRED_BOUNDED_ROLE_CAP"});continue
        pending.append({**item,"identity":identity})
    # Stop starting new candidates when this review window expires.
    deadline=time.monotonic()+210
    for item in pending:
        if time.monotonic()>=deadline:
            decisions.append({"role":item["job"]["role"],"kind":item["job"]["kind"],"status":"DEFERRED_BOUNDED_ROLE_CAP"})
            continue
        job=item["job"];identity=item["identity"];name=job["role"];kind=job["kind"];adapter=adapters[kind];compact=(kind==uv.KIND);review_fields=UV_FIELDS if compact else ROLE_FIELDS
        folder=out/(("uv_" if compact else "role_")+name);folder.mkdir()
        jobpath=folder/"job.json";lane.dump(jobpath,job)
        queue=folder/"queue.json";lane.dump(queue,{"schema":batch.QUEUE_SCHEMA,"jobs":[{"job":jobpath.name}]})
        env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")}
        try:
            key_secrets={k:os.environ.pop(k) for k in ("GH_TOKEN","GITHUB_TOKEN") if k in os.environ}
            try:key,_=batch.job_key(job,jobpath,commit)
            finally:os.environ.update(key_secrets)
            raw=subprocess.check_output([sys.executable,str(native.GAME/"tools/vibe_native_batch.py"),"--queue",str(queue),"--history-dir",str(folder/"history"),"--workers","1","--timeout","150"],env=env,timeout=180)
            summary=json.loads(raw);events=[x for x in summary.get("results",[]) if x.get("event")=="completed" and x.get("key")==key]
            if len(events)!=1:raise ValueError("no exact completed role attempt")
            event=events[0];stage,report=batch.event_receipt(folder/"history",event)
            if (report.get("source_commit")!=commit or report.get("recipe_family")!=kind
                or report.get("stage_only") is not True or any(report.get(k)!=identity.get(k) for k in review_fields)
                or any(report.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation"))):raise ValueError("exact role result identity not verified")
            hold=(report.get("status")=="HOLD" and type(report.get("producer_exit")) is int and report["producer_exit"]!=0 and report.get("reason")==("compact UV producer failed; preserve original" if compact else "role candidate producer failed; retain original"))
            if not hold and (report.get("status")!="REVIEW_HOLD" or not batch.reusable_artifacts(stage,report)):raise ValueError("exact role result not verified: "+str(report.get("reason",""))[:150])
            proof=folder/"publish";proof.mkdir()
            maps=[] if hold else report["outputs"];records=[] if hold else adapter.manifest_records(stage,report)
            fields=[(Path(event["job_receipt"]).name,event["job_receipt_sha256"],"job_receipt")]
            fields.extend((rel,sha,"profile_receipt" if rel==report["stage_manifest"] else ("uv_patch" if compact and rel=="role_uv/uv_patch.json" else "role_texture")) for rel,sha in records)
            artifacts={}
            for rel,sha,artifact_kind in fields:
                f=lane.collect_blob(proof,batch.resolved_file(stage,rel),sha,artifact_kind,rel);artifacts.setdefault(f["name"],f)
            record={"schema":UV_SCHEMA if compact else ROLE_SCHEMA,"kind":kind,**{k:identity[k] for k in review_fields},
                    "source_commit":commit,"status":"HOLD" if hold else "REVIEW_HOLD","stage_only":True,"maps":maps,"artifacts":list(artifacts.values()),
                    "job_receipt_sha256":event["job_receipt_sha256"],"profile_receipt_sha256":report.get("stage_manifest_sha256"),"producer_exit":report.get("producer_exit"),
                    "visual_approval":False,"native_render_verified":False,"production_activation":False}
            if not role_valid(identity,record):raise ValueError("exact role terminal validation failed")
            new=[]
            for f in record["artifacts"]:
                prior=assets.get(f["name"])
                if prior:
                    if not lane.matches_remote(prior,f):raise ValueError("immutable role artifact conflict")
                else:new.append(proof/f["name"])
            if new:lane.gh("release","upload",lane.TAG,*map(str,new),"--repo",repo)
            assets=lane.release_inventory(repo)
            if any(not lane.matches_remote(assets.get(f["name"],{}),f) for f in record["artifacts"]):raise ValueError("role artifact upload not verified")
            marker=proof/role_terminal_name(identity);lane.dump(marker,record)
            if marker.name in assets:raise ValueError("unexpected existing role terminal")
            lane.gh("release","upload",lane.TAG,str(marker),"--repo",repo)
            assets=lane.release_inventory(repo)
            if (role_prior(identity,assets,repo) or {}).get("status")!=("SKIP_PERSISTED_EXACT_ROLE_HOLD" if hold else "SKIP_PERSISTED_EXACT_ROLE"):raise ValueError("role terminal upload not verified")
            decisions.append({"role":name,"kind":kind,"status":"ROLE_PRODUCER_HOLD_PERSISTED" if hold else "ROLE_REVIEW_HOLD_PERSISTED","terminal":marker.name,"maps":len(maps),"part_review":report.get("part_review",[])})
        except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as e:
            decisions.append({"role":name,"kind":kind,"status":"HOLD_ROLE_CANDIDATE","reason":str(e)[:200]})
    return {**goods_result,"status":"ROLE_TEXTURE_CANDIDATE_REVIEW_ONLY","role_reviews":decisions}

# Reuse the existing approved canonical interior producer and target engine.
# Mobile scenes fit the existing 8 MiB blob cap; do not route PackedScenes
# through the GLB registrar or claim gameplay/visual approval.
INTERIOR_SCHEMA="sea-ledger-vibe-interior-terminal-v1"

def interior_scope(spec,commit):
    from interiors import vibe_interior_stage as recipe
    row=dict(spec,lod="mobile",style="cartoon")
    facts,_=recipe.source_identity(native.ROOT.resolve(),commit,row["site"],"mobile",False,"cartoon")
    facts["source_hashes"]={k:v for k,v in facts["source_hashes"].items() if k!=(recipe.GAME/"data/explore.json").as_posix()}
    _,adapter=recipe.committed(native.ROOT.resolve(),commit,recipe.TOOL/"vibe_interior_adapter.py")
    identity={"site":row["site"],"port":facts["port"],"lod":"mobile","art_style":"cartoon","material_mode":"procedural",
              "recipe_scope":facts,"adapter_sha256":adapter,"target_43_sha256":lane.TARGET43}
    return row,identity,recipe.sha(recipe.canonical(identity))

def interior_marker(key):return "vibe-native-interior-"+key+".json"

def interior_valid(identity,key,d):
    try:
        if (d.get("schema")!=INTERIOR_SCHEMA or d.get("key")!=key or d.get("identity")!=identity
            or d.get("status") not in ("REVIEW_HOLD","HOLD") or d.get("stage_only") is not True
            or any(d.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))
            or not re.fullmatch(r"[0-9a-f]{40}",d.get("source_commit",""))):return False
        files=d["artifacts"];roles={f["kind"]:f for f in files}
        if d["status"]=="HOLD":
            if len(files)!=1 or set(roles)!={"job_receipt"} or d.get("reason_code")!="EXACT_INTERIOR_PRODUCER_HOLD" or d.get("candidate_sha256") is not None:return False
            f=files[0];m=lane.BLOB.fullmatch(f["name"])
            return (bool(m) and m.group(1)==f["sha256"]==d.get("job_receipt_sha256") and f["name"].endswith(".json")
                    and type(f["bytes"]) is int and 0<f["bytes"]<=65536)
        if len(files)!=3 or set(roles)!={"mobile_scene","job_receipt","profile_receipt"}:return False
        if len({f["name"] for f in files})!=3 or sum(f["bytes"] for f in files)>CAP:return False
        for f in files:
            if type(f["bytes"]) is not int or not 0<f["bytes"]<=lane.MAX_BLOB or not re.fullmatch(r"[0-9a-f]{64}",f["sha256"]):return False
            pat=lane.INTERIOR_SCENE_BLOB if f["kind"]=="mobile_scene" else lane.BLOB
            m=pat.fullmatch(f["name"])
            if not m or m.group(1)!=f["sha256"] or (f["kind"]!="mobile_scene" and not f["name"].endswith(".json")):return False
        return (roles["mobile_scene"]["sha256"]==d.get("candidate_sha256")
                and roles["job_receipt"]["sha256"]==d.get("job_receipt_sha256")
                and roles["profile_receipt"]["sha256"]==d.get("profile_receipt_sha256"))
    except (ValueError,KeyError,TypeError):return False

def interior_prior(identity,key,assets,repo):
    marker=interior_marker(key);item=assets.get(marker)
    if not item:return None
    try:
        if item.get("state")!="uploaded" or not 0<item["size"]<=16384:raise ValueError("invalid interior marker")
        raw=lane.gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(item["id"]))
        if len(raw)!=item["size"] or "sha256:"+hashlib.sha256(raw).hexdigest()!=item["digest"]:raise ValueError("interior marker digest changed")
        d=json.loads(raw)
        if not interior_valid(identity,key,d) or any(not lane.matches_remote(assets.get(f["name"],{}),f) for f in d["artifacts"]):
            raise ValueError("interior stored evidence incomplete")
        return {"status":"SKIP_PERSISTED_EXACT_INTERIOR_HOLD" if d["status"]=="HOLD" else "SKIP_PERSISTED_EXACT_INTERIOR","terminal":marker}
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
        return {"status":"HOLD_INVALID_INTERIOR_TERMINAL","reason":str(e)[:160]}

def target43_for_interior(out,env):
    # Same pinned executable as the existing native_source workflow. Download
    # only when an exact unprocessed mobile site exists, never once per site.
    import shutil,zipfile
    wanted=lane.TARGET43
    def valid(p):
        return p.is_file() and not p.is_symlink() and native.digest(p)==wanted and subprocess.check_output([str(p),"--version"],env=env,text=True,timeout=15).strip()=="4.3.stable.official.77dcf97d8"
    name=env.get("VIBE_GODOT43_BIN")
    if name and valid(Path(name)):return Path(name)
    folder=out/"interior_target43";folder.mkdir()
    arc=folder/"godot.zip";exe=folder/"Godot_v4.3-stable_linux.x86_64"
    subprocess.run(["curl","-fsSL","--retry","2","--max-time","120","--max-filesize","80000000","-o",str(arc),
        "https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip"],env=env,check=True,timeout=130)
    with zipfile.ZipFile(arc) as z:
        entry=z.getinfo(exe.name)
        if not 0<entry.file_size<=140*1024*1024:raise ValueError("target engine archive member size refused")
        with z.open(entry) as src,exe.open("xb") as dst:shutil.copyfileobj(src,dst)
    exe.chmod(0o755)
    if not valid(exe):raise ValueError("exact target interior executable refused")
    return exe

def retain_interiors(out,repo,commit,result):
    from interiors import vibe_interior_queue as interiors
    # The existing native job creates a single exact mobile candidate per
    # category recovery. Existing PC stage remains separate; no new placement.
    secrets={k:os.environ.pop(k) for k in ("GH_TOKEN","GITHUB_TOKEN") if k in os.environ}
    try:jobs,_=interiors.plan(native.ROOT.resolve(),commit)
    finally:os.environ.update(secrets)
    assets=lane.release_inventory(repo);decisions=[];pending=[]
    for item in jobs:
        try:
            spec,identity,key=interior_scope(item["spec"],commit)
            prior=interior_prior(identity,key,assets,repo)
            if prior:decisions.append({"site":spec["site"],**prior})
            else:pending.append((spec,identity,key))
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
            decisions.append({"site":item["spec"]["site"],"status":"HOLD_INTERIOR_SOURCE","reason":str(e)[:160]})
    if not pending:return {**result,"interior_reviews":decisions}
    spec,identity,key=pending[0]
    for other,_,_ in pending[1:]:decisions.append({"site":other["site"],"status":"DEFERRED_BOUNDED_INTERIOR_CAP"})
    env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")}
    folder=out/("interior_"+spec["site"]);folder.mkdir()
    try:
        exe=target43_for_interior(out,env)
        env["SEA_LEDGER_GODOT"]=str(exe);env["VIBE_GODOT43_BIN"]=str(exe)
        jobpath=folder/"job.json";lane.dump(jobpath,spec);queue=folder/"queue.json"
        lane.dump(queue,{"schema":batch.QUEUE_SCHEMA,"jobs":[{"job":jobpath.name}]})
        raw=subprocess.check_output([sys.executable,str(native.GAME/"tools/vibe_native_batch.py"),"--queue",str(queue),"--history-dir",str(folder/"history"),"--workers","1","--timeout","150"],env=env,timeout=180)
        events=[x for x in json.loads(raw).get("results",[]) if x.get("event")=="completed"]
        if len(events)!=1:raise ValueError("no exact interior completion")
        event=events[0];stage,report=batch.event_receipt(folder/"history",event)
        if (report.get("source_commit")!=commit or report.get("recipe_family")!="interior_stage"
            or report.get("site")!=spec["site"] or report.get("port")!=identity["port"] or report.get("lod")!="mobile"
            or report.get("art_style")!=identity["art_style"] or report.get("source_engine")!="4.3.stable.official.77dcf97d8"
            or any(report.get(k) is not False for k in ("production_activation","visual_approval","native_render_verified"))):raise ValueError("exact interior native result refused")
        if report.get("status")=="HOLD" and report.get("reason")=="existing canonical interior producer held; see local receipt":
            proof=folder/"publish";proof.mkdir()
            f=lane.collect_blob(proof,batch.resolved_file(stage,Path(event["job_receipt"]).name),event["job_receipt_sha256"],"job_receipt",Path(event["job_receipt"]).name)
            record={"schema":INTERIOR_SCHEMA,"key":key,"identity":identity,"source_commit":commit,"status":"HOLD","stage_only":True,"reason_code":"EXACT_INTERIOR_PRODUCER_HOLD",
                    "job_receipt_sha256":event["job_receipt_sha256"],"artifacts":[f],"visual_approval":False,"native_render_verified":False,"production_activation":False}
            if not interior_valid(identity,key,record):raise ValueError("interior HOLD identity refused")
            if f["name"] not in assets:lane.gh("release","upload",lane.TAG,str(proof/f["name"]),"--repo",repo)
            assets=lane.release_inventory(repo)
            if not lane.matches_remote(assets.get(f["name"],{}),f):raise ValueError("interior HOLD artifact upload not verified")
            marker=proof/interior_marker(key)
            if marker.name in assets:raise ValueError("unexpected existing interior HOLD terminal")
            lane.dump(marker,record);lane.gh("release","upload",lane.TAG,str(marker),"--repo",repo)
            if (interior_prior(identity,key,lane.release_inventory(repo),repo) or {}).get("status")!="SKIP_PERSISTED_EXACT_INTERIOR_HOLD":raise ValueError("interior HOLD upload not verified")
            decisions.append({"site":spec["site"],"status":"INTERIOR_EXACT_HOLD_PERSISTED","terminal":marker.name})
            return {**result,"interior_reviews":decisions}
        if report.get("status")!="REVIEW_HOLD" or not batch.reusable_artifacts(stage,report):raise ValueError("exact interior candidate verification refused")
        outputs=report["outputs"]
        if len(outputs)!=1 or outputs[0].get("lod")!="mobile" or outputs[0].get("candidate")!="interior_stage/mobile_HOLD.scn":
            raise ValueError("unexpected interior candidate scope")
        candidate=outputs[0];source=batch.resolved_file(stage,candidate["candidate"])
        if not 0<source.stat().st_size<=lane.MAX_BLOB or native.digest(source)!=candidate["sha256"]:raise ValueError("interior scene cap or digest")
        proof=folder/"publish";proof.mkdir()
        import shutil
        name="vibe-native-interior-scene-"+candidate["sha256"]+".scn";dest=proof/name
        shutil.copyfile(source,dest)
        if native.digest(dest)!=candidate["sha256"]:raise ValueError("interior staged scene digest changed")
        fields=[(Path(event["job_receipt"]).name,event["job_receipt_sha256"],"job_receipt"),(report["stage_manifest"],report["stage_manifest_sha256"],"profile_receipt")]
        artifacts=[{"name":name,"sha256":candidate["sha256"],"bytes":dest.stat().st_size,"kind":"mobile_scene","source_artifact":candidate["candidate"]}]
        artifacts.extend(lane.collect_blob(proof,batch.resolved_file(stage,rel),sha,kind,rel) for rel,sha,kind in fields)
        record={"schema":INTERIOR_SCHEMA,"key":key,"identity":identity,"source_commit":commit,"status":"REVIEW_HOLD","stage_only":True,
                "candidate_sha256":candidate["sha256"],"job_receipt_sha256":event["job_receipt_sha256"],"profile_receipt_sha256":report["stage_manifest_sha256"],"artifacts":artifacts,
                "visual_approval":False,"native_render_verified":False,"production_activation":False}
        if not interior_valid(identity,key,record):raise ValueError("exact interior terminal invalid")
        new=[]
        for f in artifacts:
            prior=assets.get(f["name"])
            if prior:
                if not lane.matches_remote(prior,f):raise ValueError("immutable interior artifact conflict")
            else:new.append(proof/f["name"])
        if new:lane.gh("release","upload",lane.TAG,*map(str,new),"--repo",repo)
        assets=lane.release_inventory(repo)
        if any(not lane.matches_remote(assets.get(f["name"],{}),f) for f in artifacts):raise ValueError("interior artifact upload not verified")
        marker=proof/interior_marker(key)
        if marker.name in assets:raise ValueError("unexpected existing interior terminal")
        lane.dump(marker,record);lane.gh("release","upload",lane.TAG,str(marker),"--repo",repo)
        if (interior_prior(identity,key,lane.release_inventory(repo),repo) or {}).get("status")!="SKIP_PERSISTED_EXACT_INTERIOR":raise ValueError("interior terminal upload not verified")
        decisions.append({"site":spec["site"],"status":"INTERIOR_MOBILE_REVIEW_HOLD_PERSISTED","terminal":marker.name,"bytes":source.stat().st_size,"triangles":candidate["triangles"]})
    except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as e:
        decisions.append({"site":spec["site"],"status":"HOLD_INTERIOR_STAGE","reason":str(e)[:200]})
    return {**result,"interior_reviews":decisions}

def retain_remaining(out,repo,commit,result):
    # Preserve the goods terminal used by the existing registrar while allowing
    # independent clothing/architecture work after exact goods are exhausted.
    try:roles=retain_roles(out,repo,commit,result)
    except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as e:
        roles={**result,"status":"ROLE_TEXTURE_CANDIDATE_REVIEW_ONLY","role_reviews":[{"status":"HOLD_ROLE_SOURCE","reason":str(e)[:160]}]}
    if "status" in result:
        roles["status"]=result["status"]
    # Existing exact source-only garment POSITION review is neither a role map
    # nor a UV patch. The compact proven candidate gets its own immutable receipt.
    try:
        import vibe_layer_fit_retention as fit
        roles["position_reviews"]=[fit.retain(out,repo,commit)]
    except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as e:
        roles["position_reviews"]=[{"status":"HOLD_POSITION_REVIEW_SOURCE","reason":str(e)[:160]}]
    try:
        import vibe_female_merchant_stage as merchant
        roles["female_merchant_reviews"]=[merchant.retain(out,repo,commit)]
    except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as e:
        roles["female_merchant_reviews"]=[{"status":"HOLD_FEMALE_MERCHANT_SOURCE","reason":str(e)[:180]}]
    try:return retain_interiors(out,repo,commit,roles)
    except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as e:
        return {**roles,"interior_reviews":[{"status":"HOLD_INTERIOR_SOURCE","reason":str(e)[:160]}]}


def run(out, repo):
    out = lane.external(out)
    if repo != os.environ.get("GITHUB_REPOSITORY") or not os.environ.get("GH_TOKEN"):
        raise ValueError("existing authorized source workflow context required")
    commit = lane.git("rev-parse", "HEAD")
    secrets = {k: os.environ.pop(k) for k in ("GH_TOKEN", "GITHUB_TOKEN") if k in os.environ}
    try:
        plan = goods_queue.discover(out / "discovery", commit)
    finally:
        os.environ.update(secrets)
    queued = [r for r in plan["rows"] if r["status"] == "QUEUED_ATTEMPT_ONLY"]
    result = {"discovery": plan["rows"], "production_activation": False}
    if len(queued)!=1 or (queued[0]["kind"],queued[0]["good"]) not in (("goods_profile","gum_arabic"),("goods_container_profile","whale_oil"),*((k,v[0]) for k,v in STATIC_GOODS.items())):
        return retain_remaining(out,repo,commit,result)
    row = queued[0]
    assets = lane.release_inventory(repo)
    prior = check_prior(row, assets, repo)
    discovery_dir=out/"discovery"
    # One genuinely new static attempt at most. A verified immutable persisted
    # predecessor must not block a different independent goods source.
    retained_scopes=set()
    last_prior=None;last_hold=None
    while prior and prior["status"] in ("SKIP_PERSISTED_EXACT_CATEGORY","SKIP_PERSISTED_EXACT_CATEGORY_HOLD") and row["kind"] in STATIC_GOODS:
        if row["slot_scope_sha256"] in retained_scopes or len(retained_scopes)>=len(STATIC_GOODS):
            return retain_remaining(out,repo,commit,{**result,**prior})
        retained_scopes.add(row["slot_scope_sha256"])
        if prior["status"]=="SKIP_PERSISTED_EXACT_CATEGORY":last_prior=prior
        else:last_hold=prior
        discovery_dir=out/("discovery-after-"+str(len(retained_scopes)))
        secrets = {k: os.environ.pop(k) for k in ("GH_TOKEN", "GITHUB_TOKEN") if k in os.environ}
        try:plan=goods_queue.discover(discovery_dir,commit,frozenset(retained_scopes))
        finally:os.environ.update(secrets)
        result={"discovery":plan["rows"],"production_activation":False}
        queued=[r for r in plan["rows"] if r["status"]=="QUEUED_ATTEMPT_ONLY"]
        if not queued:return retain_remaining(out,repo,commit,{**result,**(last_prior or last_hold)})
        if len(queued)!=1 or queued[0]["kind"] not in STATIC_GOODS or queued[0]["good"]!=STATIC_GOODS[queued[0]["kind"]][0]:
            return retain_remaining(out,repo,commit,{**result,**(last_prior or last_hold)})
        row=queued[0];prior=check_prior(row,assets,repo)
    if prior:
        return retain_remaining(out,repo,commit,{**result,**last_prior,"next_category_status":prior["status"]} if last_prior else {**result, **prior})
    # Never disclose the workflow token to local producer or its subprocesses.
    env = {k: v for k, v in os.environ.items() if k not in ("GH_TOKEN", "GITHUB_TOKEN")}
    raw = subprocess.check_output([sys.executable, str(native.GAME / "tools/vibe_native_batch.py"),
        "--queue", str(discovery_dir/"queue.json"), "--history-dir", str(out / "history"),
        "--workers", "1", "--timeout", "150"], env=env, timeout=180)
    summary = json.loads(raw)
    completed = [e for e in summary.get("results", []) if e.get("event") == "completed" and e.get("key") == row["key"]]
    if len(completed) != 1:
        return {**result,**last_prior,"next_category_status":"HOLD_NO_EXACT_CATEGORY_COMPLETION"} if last_prior else {**result, "status": "HOLD_NO_EXACT_CATEGORY_COMPLETION"}
    event = completed[0]
    stage, report = batch.event_receipt(out / "history", event)
    verified=(report.get("source_commit")==commit and report.get("recipe_family")==row["kind"]
        and report.get("canonical_good")==row["good"] and report.get("status")=="REVIEW_HOLD"
        and all(report.get(k)==row.get(k) for k in ("runtime_path","runtime_sha256","slot_scope_sha256")))
    verification_code="STATIC_UNVERIFIED_REPORT"
    if verified:
        try:
            verified=batch.reusable_artifacts(stage,report)
            if not verified:verification_code="STATIC_ARTIFACT_HASH_REFUSED"
        except (ValueError,OSError,KeyError,TypeError) as e:
            verified=False;verification_code="STATIC_STAGE_PROOF_SCHEMA_REFUSED" if str(e)=="exact static goods stage proof mismatch" else "STATIC_ARTIFACT_CHECK_EXCEPTION"
    if not verified:
        if row["kind"] in STATIC_GOODS:
            hold=retain_static_hold(row,event,stage,report,discovery_dir,out,repo,assets,commit,verification_code)
            return {**result,**last_prior,"next_category_status":hold["status"],"reason_code":hold.get("reason_code")} if last_prior else {**result,**hold}
        return {**result,**last_prior,"next_category_status":"HOLD_CATEGORY_OUTPUT_NOT_VERIFIED"} if last_prior else {**result, "status": "HOLD_CATEGORY_OUTPUT_NOT_VERIFIED", "reason": str(report.get("reason", ""))[:260]}
    outputs=report.get("outputs",[])
    kind=row["kind"];extra={}
    if kind=="goods_profile":
        if len(outputs)!=1 or outputs[0].get("geometry_unchanged") is not True:raise ValueError("exact material-only category output required")
        candidate=outputs[0];selected=[(candidate,"candidate")]
    elif kind in STATIC_GOODS:
        models=[x for x in outputs if x.get("lod") in ("pc","mobile") and not x.get("artifact_kind")]
        if (len(models)!=2 or sorted(x["lod"] for x in models)!=["mobile","pc"] or any(x.get("geometry_unchanged") is not False or x.get(STATIC_GOODS[kind][2]) is not True for x in models)
            or any(report.get(k)!=row.get(k) for k in ("source_reference_sha256","source_receipt_sha256"))):raise ValueError("exact geometry-changing static goods output required")
        candidate=next(x for x in models if x["lod"]=="pc");mobile=next(x for x in models if x["lod"]=="mobile")
        selected=[(candidate,"candidate"),(mobile,"candidate_mobile")]
        sp=batch.resolved_file(stage,report["static_import_proof"]);static=native.read_json(sp)
        if native.digest(sp)!=report["static_import_proof_sha256"] or static.get("schema")!="sea-ledger-"+STATIC_GOODS[kind][1]+"-static-import-proof-v1" or static.get("target_43_sha256")!=lane.TARGET43:raise ValueError("exact static goods 4.3 proof changed")
        extra={"geometry_unchanged":False,"mobile_candidate_sha256":mobile["sha256"],"source_reference_sha256":row["source_reference_sha256"],"source_receipt_sha256":row["source_receipt_sha256"],"target_43_sha256":row["target_43_sha256"],"static_import_proof_sha256":report["static_import_proof_sha256"]}
        if kind==JEWELRY_KIND:
            direct=static.get("direct_route") or {}
            if (report.get("legacy_fallback_alias")!="gem-medium" or static.get("host_manifest_sha256")!=report["stage_manifest_sha256"]
                or not direct.get("artifact") or not direct.get("sha256")):
                hold=retain_static_hold(row,event,stage,report,discovery_dir,out,repo,assets,commit,"STATIC_DIRECT_ROUTE_PROOF_MISSING")
                return {**result,**last_prior,"next_category_status":hold["status"],"reason_code":hold.get("reason_code")} if last_prior else {**result,**hold}
            extra.update(legacy_fallback_alias="gem-medium",native_direct_route_sha256=direct["sha256"])
    else:
        if (len(outputs)!=2 or sorted(x.get("lod") for x in outputs)!=["mobile","pc"] or any(x.get("geometry_unchanged") is not False or x.get("source_closed_container_proof") is not True for x in outputs)
            or any(report.get(k)!=row.get(k) for k in ("source_reference_sha256","source_receipt_sha256"))):
            raise ValueError("exact geometry-changing source container output required")
        candidate=next(x for x in outputs if x["lod"]=="pc")
        mobile=next(x for x in outputs if x["lod"]=="mobile")
        selected=[(candidate,"candidate"),(mobile,"candidate_mobile")]
        extra={"geometry_unchanged":False,"mobile_candidate_sha256":mobile["sha256"],
               "source_reference_sha256":row["source_reference_sha256"],"source_receipt_sha256":row["source_receipt_sha256"]}
    proof=out/"publish";proof.mkdir()
    fields=[(Path(event["job_receipt"]).name,event["job_receipt_sha256"],"job_receipt"),
            (report["stage_manifest"],report["stage_manifest_sha256"],"profile_receipt")]
    fields.extend((x["candidate"],x["sha256"],role) for x,role in selected)
    if kind in STATIC_GOODS:
        fields.append((report["static_import_proof"],report["static_import_proof_sha256"],"static_import_receipt"))
        for v in static["rows"]:
            model=next(x for x in models if x["lod"]==v["lod"]);probe=v["native"]
            if v["candidate_sha256"]!=model["sha256"] or probe.get("status")!=model["native_import_status"] or not probe.get("artifact") or not probe.get("sha256"):raise ValueError("exact static goods native import proof absent")
            fields.append((str(Path(report["static_import_proof"]).parent/probe["artifact"]),probe["sha256"],"native_import_"+v["lod"]))
        if kind==JEWELRY_KIND:fields.append((str(Path(report["static_import_proof"]).parent/direct["artifact"]),direct["sha256"],"native_direct_route"))
    artifacts=[lane.collect_blob(proof,batch.resolved_file(stage,rel),sha,role,rel)
               for rel,sha,role in fields]
    record={"schema":SCHEMA,"kind":kind,"good":row["good"],"key":row["key"],"runtime_sha256":row["runtime_sha256"],
            "runtime_path":row["runtime_path"],"slot_scope_sha256":row["slot_scope_sha256"],"source_commit":commit,"status":"REVIEW_HOLD",
            "candidate_sha256":candidate["sha256"],"job_receipt_sha256":event["job_receipt_sha256"],"artifacts":artifacts,
            "native_render_verified":False,"visual_approval":False,"production_activation":False,**extra}
    if not valid(row, record):
        raise ValueError("invalid category receipt")
    pending = []
    for f in artifacts:
        existing = assets.get(f["name"])
        if existing:
            if not lane.matches_remote(existing, f):raise ValueError("immutable category artifact conflict")
        else:pending.append(proof / f["name"])
    if pending:
        lane.gh("release", "upload", lane.TAG, *map(str, pending), "--repo", repo)
    assets = lane.release_inventory(repo)
    if any(not lane.matches_remote(assets.get(f["name"], {}), f) for f in artifacts):
        raise ValueError("category artifact upload not verified")
    marker = proof / terminal_name(row)
    lane.dump(marker, record)
    if marker.name in assets:raise ValueError("unexpected existing immutable category terminal")
    lane.gh("release", "upload", lane.TAG, str(marker), "--repo", repo)
    if (check_prior(row, lane.release_inventory(repo), repo) or {}).get("status") != "SKIP_PERSISTED_EXACT_CATEGORY":
        raise ValueError("category terminal upload not verified")
    return {**result, "status": "CATEGORY_REVIEW_HOLD_PERSISTED", "terminal": marker.name}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--repo", required=True)
    a = p.parse_args()
    print(json.dumps(run(a.out, a.repo), sort_keys=True))


if __name__ == "__main__":
    main()
