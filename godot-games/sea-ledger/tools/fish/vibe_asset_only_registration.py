#!/usr/bin/env python3
"""Existing registration publisher extension: non-active technical asset inventory.
No new scheduler or publisher. No visual approval or hunting/knowledge activation.
"""
import re
import json
import hashlib
import struct
import math
from pathlib import Path
import shutil
import vibe_native_batch as batch_catalog
import sys
from concurrent.futures import ThreadPoolExecutor
import subprocess

ASSET_ROUTES = {s:"zoo_"+s for s in ("skate","pearl_oyster","barracuda","swordfish","flying_fish","whale_shark","blue_whale","humpback","orca","stingray","oyster","lobster","manta")}
BIRD_ROUTES=set(batch_catalog.FAMILY_BIRDS)|set(batch_catalog.native.BIRDS)|{"turkey"}
ASSET_ROUTES.update({s:batch_catalog.bird_asset_key(s) for s in BIRD_ROUTES})
ASSET_ROUTES.update({s:batch_catalog.marine_asset_key(s) for s in batch_catalog.MARINE_SPECIALISTS})
LAND_ROUTES=set(batch_catalog.FAMILY_BEASTS)
ASSET_ROUTES.update({s:batch_catalog.land_asset_key(s) for s in LAND_ROUTES})
GOOD = "gum_arabic"
ASSET_ROUTES[GOOD] = "good_gum_arabic"
OIL="whale_oil"
ASSET_ROUTES[OIL]="good_whale_oil"
FEATHER="feathers"
ASSET_ROUTES[FEATHER]="good_feathers"
VANILLA="vanilla"
ASSET_ROUTES[VANILLA]="good_vanilla"
CLOVES="cloves"
ASSET_ROUTES[CLOVES]="good_cloves"
TRAY="nitrate"
JEWELRY="p_jewelry"
ASSET_ROUTES[TRAY]="good_nitrate"
ASSET_ROUTES[JEWELRY]="good_p_jewelry"
STATIC_GOODS={FEATHER:("feather",{"mesh_instances":4,"normal_surfaces":4,"uv_surfaces":2,"materials":4,"albedo_surfaces":2}),VANILLA:("vanilla-bundle",{"mesh_instances":7,"normal_surfaces":7,"uv_surfaces":7,"materials":7,"albedo_surfaces":7}),CLOVES:("clove",{"mesh_instances":5,"normal_surfaces":5,"uv_surfaces":5,"materials":5,"albedo_surfaces":5}),TRAY:("specimen-tray",{"mesh_instances":8,"normal_surfaces":8,"uv_surfaces":8,"materials":8,"albedo_surfaces":8}),JEWELRY:("jewelry-relief",{"mesh_instances":26,"normal_surfaces":26,"uv_surfaces":6,"materials":26,"albedo_surfaces":6})}
FUSIFORM = {"barracuda","swordfish","flying_fish"}
ROUTE = "asset_only"
BATCH_ROUTE = "asset_only_batch"
MAX_ASSET_BATCH = 3
MAX_ASSET_BATCH_BYTES = 16 * 1024 * 1024
MAX_ASSET_WORKERS = 2
STATUS = "ASSET_REGISTERED_REVIEW_HOLD"


def asset_name(species):
    return ASSET_ROUTES[species]+"_review"


def asset_path(species):
    return "assets/vibe_review/"+asset_name(species)+".glb"


def source_paths(reg,species,commit):
    family="beasts" if species in LAND_ROUTES else ("birds" if species in BIRD_ROUTES else "fish")
    prefix=(batch_catalog.land_source_path(species)[:-4] if family=="beasts" else (batch_catalog.marine_source_path(species)[:-4] if family=="fish" else batch_catalog.bird_source_path(species)[:-4]))
    available=[prefix+suffix for suffix in ("_receipt.json",".receipt.json")
        if reg.lane.git("ls-tree",commit,"--","godot-games/sea-ledger/"+prefix+suffix)]
    if family=="beasts" and batch_catalog.land_custom_receipt(species):
        exact=batch_catalog.land_receipt_path(species)
        if reg.lane.git("ls-tree",commit,"--","godot-games/sea-ledger/"+exact):available.append(exact)
    if len(available)!=1:raise ValueError("exact one committed source receipt required")
    return prefix+".png",available[0],family


def side_source(reg,species,commit,receipt):
    rel="tools/fish/ref/"+species+".png"
    p=reg.committed(rel,commit);d=receipt.get("conditioned_on",{})
    if (receipt.get("source_kind")!="supplemental_dorsal_front_correction_v1"
        or receipt.get("source_review")!="HOLD_CORRECTED_SOURCE_INDEPENDENT_VALIDATION_PENDING"
        or receipt.get("source_semantics_verified") is not False
        or d.get("source_path")!="godot-games/sea-ledger/"+rel
        or d.get("source_sha256")!=reg.sha(p) or d.get("source_git_blob")!=reg.lane.git("hash-object","--no-filters",str(p))
        or d.get("source_bytes")!=p.stat().st_size):raise ValueError("exact original side lineage mismatch")
    return reg.sha(p)


def goods_identity(reg,commit):
    # Existing actual category specialist and exact current direct GoodIcon slot.
    import vibe_goods_adapter as goods
    job={"schema":reg.native.SCHEMA,"platform":"godot","kind":goods.KIND,"good":GOOD}
    identity=goods.identity(job,Path("."),commit)
    if identity.get("good")!=GOOD or identity.get("profile")!=goods.PROFILE or identity.get("runtime_path")!="res://assets/goods3d_glb/gum_arabic.glb":
        raise ValueError("exact original goods profile no longer available")
    return goods,identity


def prepare_goods(reg,d,out,repo,inventory,registry,remaining):
    if ASSET_ROUTES[GOOD] in registry["models"] or remaining<=0:return None
    if reg.lane.git("ls-tree",d["source_commit"],"--","godot-games/sea-ledger/"+asset_path(GOOD)):return None
    try:
        import vibe_category_source_lane as category
        _,identity=goods_identity(reg,d["source_commit"])
        names=sorted(n for n in inventory if reg.lane.CATEGORY_TERMINAL.fullmatch(n))
        if not 0<len(names)<=8:return None
        folder=out/GOOD;folder.mkdir()
        candidates=[]
        for name in names:
            probe=folder/(name+".check.json")
            try:
                t=reg.visual.remote_json(repo,inventory[name],probe)
                row={"key":t["key"],"species":GOOD,**{k:identity[k] for k in ("runtime_sha256","runtime_path","slot_scope_sha256")}}
                if (name!=category.terminal_name(row) or not category.valid(row,t)
                    or any(not reg.lane.matches_remote(inventory.get(a["name"],{}),a) for a in t["artifacts"])):continue
                candidates.append((probe,t,row))
            except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError):continue
        if not candidates or len({t["candidate_sha256"] for _,t,_ in candidates})!=1:return None
        probe,t,row=candidates[0]
        paths={"candidate":"candidate.glb","job_receipt":"job.json","profile_receipt":"profile.json"}
        model=next(a for a in t["artifacts"] if a["kind"]=="candidate")
        if model["bytes"]>min(remaining,reg.lane.MAX_BLOB):return None
        shutil.copyfile(probe,folder/"terminal.json")
        for a in t["artifacts"]:reg.visual.download(repo,a,inventory[a["name"]],folder/paths[a["kind"]])
        return {"species":GOOD,"route":ROUTE,"row":row,"terminal_sha256":reg.sha(folder/"terminal.json"),"candidate_sha256":model["sha256"]}
    except (ImportError,ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError):return None


def goods_decision(reg,j,folder,commit):
    import vibe_category_source_lane as category
    goods,identity=goods_identity(reg,commit)
    t=reg.native.read_json(folder/"terminal.json");job=reg.native.read_json(folder/"job.json")
    row=j["row"];p=folder/"candidate.glb";profile=folder/"profile.json"
    if (row.get("species")!=GOOD or any(row.get(k)!=identity[k] for k in ("runtime_sha256","runtime_path","slot_scope_sha256"))
        or not category.valid(row,t) or reg.sha(folder/"terminal.json")!=j["terminal_sha256"]
        or reg.sha(folder/"job.json")!=t["job_receipt_sha256"] or reg.sha(p)!=j["candidate_sha256"]
        or t["candidate_sha256"]!=j["candidate_sha256"] or job.get("recipe_family")!="goods_profile"
        or job.get("canonical_good")!=GOOD or job.get("status")!="REVIEW_HOLD"
        or any(job.get(k)!=identity[k] for k in ("runtime_sha256","runtime_path","slot_scope_sha256"))
        or any(job.get(k) is not False for k in ("visual_approval","production_activation"))):
        raise ValueError("exact persisted goods category identity mismatch")
    art={a["kind"]:a for a in t["artifacts"]}
    if any(reg.sha(folder/f)!=art[k]["sha256"] for k,f in (("candidate","candidate.glb"),("job_receipt","job.json"),("profile_receipt","profile.json"))):
        raise ValueError("persisted category proof bytes changed")
    if job.get("stage_manifest_sha256")!=reg.sha(profile):raise ValueError("exact material profile receipt changed")
    original=reg.GAME/identity["runtime_path"].removeprefix("res://")
    a,b=goods.validate_profile(original,p,reg.native.read_json(profile))
    if a["sha256"]!=identity["runtime_sha256"] or b["sha256"]!=j["candidate_sha256"]:raise ValueError("material-only source or output changed")
    metrics=geometry(reg,p)
    if metrics["joints"] or metrics["clips"] or metrics["triangles"]>12000:raise ValueError("static trade good budget mismatch")
    return {"status":"ASSET_TECHNICAL_IMPORT_CANDIDATE_READY","route":ROUTE,"id":ASSET_ROUTES[GOOD],"candidate_sha256":reg.sha(p),
        "source_sha256":identity["runtime_sha256"],"native_key":row["key"],"native_job_receipt_sha256":t["job_receipt_sha256"],
        "native_terminal_sha256":j["terminal_sha256"],"metrics":metrics,"recipe_family":"goods_profile",
        "slot_scope_sha256":identity["slot_scope_sha256"],"profile_receipt_sha256":reg.sha(profile),
        "visual_approval":False,"production_activation":False}


def marine_card_binding(species):
    if species not in batch_catalog.MARINE_SPECIALISTS:return None
    stage=batch_catalog.family_stage(species)
    selector=getattr(stage,"source_asset_key",None)
    if not callable(selector):return None
    # Green-turtle source receipt names zoo_green_turtle while its actual existing
    # canonical card is am_turtle_green. Preserve existing binding semantics for
    # every other already installed family and do not activate gameplay.
    card=(stage.canonical_card_key(species) if batch_catalog.MARINE_SPECIALISTS.get(species) in (("fish","green_turtle_family_stage"),("fish","sea_otter_family_stage"),("fish","marine_iguana_family_stage"),("fish","float_tentacle_family_stage"))
          else batch_catalog.marine_source_asset_key(species))
    return {"canonical_card_id":card,"resource_id":ASSET_ROUTES[species]}


def feather_identity(reg,commit,species=FEATHER):
    if species==FEATHER:import vibe_goods_feather_adapter as adapter
    elif species==VANILLA:import vibe_goods_vanilla_bundle_adapter as adapter
    elif species==CLOVES:import vibe_goods_clove_cluster_adapter as adapter
    elif species==TRAY:import vibe_goods_specimen_tray_adapter as adapter
    elif species==JEWELRY:import vibe_goods_jewelry_relief_adapter as adapter
    else:raise ValueError("untrusted static goods recipe")
    job={"schema":reg.native.SCHEMA,"platform":"godot","kind":adapter.KIND,"good":species}
    identity=adapter.identity(job,Path("."),commit)
    if identity.get("good")!=species or identity.get("profile")!=adapter.PROFILE or identity.get("material_only") is not False or identity.get("target_43_sha256")!=reg.lane.TARGET43:
        raise ValueError("exact current feather producer/target43 unavailable")
    return adapter,identity

FEATHER_FIELDS=("runtime_sha256","runtime_path","slot_scope_sha256","source_reference_sha256","source_receipt_sha256","target_43_sha256")
def prepare_feather(reg,d,out,repo,inventory,registry,remaining,species=FEATHER):
    if ASSET_ROUTES[species] in registry["models"] or remaining<=0:return None
    if reg.lane.git("ls-tree",d["source_commit"],"--","godot-games/sea-ledger/"+asset_path(species)):return None
    try:
        import vibe_category_source_lane as category
        adapter,identity=feather_identity(reg,d["source_commit"],species)
        row={"species":species,"kind":adapter.KIND,"good":species,**{k:identity[k] for k in FEATHER_FIELDS}}
        name=category.terminal_name(row);item=inventory.get(name)
        if not item:return None
        folder=out/species;folder.mkdir()
        t=reg.visual.remote_json(repo,item,folder/"terminal.json");row["key"]=t["key"]
        if not category.valid(row,t) or any(not reg.lane.matches_remote(inventory.get(x["name"],{}),x) for x in t["artifacts"]):raise ValueError("exact feather terminal mismatches")
        if t.get("status")=="HOLD":return None
        art={x["kind"]:x for x in t["artifacts"]};model=art["candidate"]
        if model["bytes"]>min(remaining,reg.lane.MAX_BLOB):return None
        names={"candidate":"candidate.glb","job_receipt":"job.json","profile_receipt":"profile.json","static_import_receipt":"static.json","native_import_pc":"pc.log","native_import_mobile":"mobile.log"}
        if species==JEWELRY:names["native_direct_route"]="direct.log"
        for k,n in names.items():reg.visual.download(repo,art[k],inventory[art[k]["name"]],folder/n)
        return {"species":species,"route":ROUTE,"row":row,"terminal_sha256":reg.sha(folder/"terminal.json"),"candidate_sha256":model["sha256"]}
    except (ImportError,ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError) as e:
        print("Feather registration HOLD: "+(str(e)[:220] if isinstance(e,(ValueError,KeyError,TypeError)) else type(e).__name__),file=sys.stderr)
        return None

def feather_static_log_ok(row,log,expected,species=FEATHER):
    """Exact completed static metrics, with one observed post-report dummy cleanup only."""
    try:
        p=row["native"];m=p["metrics"];lines=log.splitlines();reports=[i for i,s in enumerate(lines) if s.startswith("{")]
        if (p.get("native_render_verified") is not False or not lines or not lines[0].startswith("Godot Engine v4.3.stable.official.77dcf97d8")
            or len(reports)!=1 or json.loads(lines[reports[0]])!=m or not str(m.get("engine","")).startswith("4.3")
            or m.get("pass") is not True or m.get("triangles")!=expected["triangles"]
            or not all(m.get(k)==v for k,v in STATIC_GOODS[species][1].items())):return False
        errors=[i for i,s in enumerate(lines) if "ERROR:" in s or "WARNING:" in s]
        if p.get("status")=="NATIVE43_STATIC_IMPORT_PASS":return not errors
        if p.get("status")!="HOLD_NATIVE_IMPORT" or len(errors)!=1:return False
        i=errors[0]
        return (i>reports[0] and i+1<len(lines) and lines[i].strip()=='ERROR: Parameter "m" is null.'
            and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)")
    except (ValueError,TypeError,KeyError):return False


def jewelry_quality_ok(x,v,o,manifest):
    """New profile accepts only actual host measured source fit/aperture topology."""
    try:
        lod=x["lod"];q=v["quality"];g=q["actual_geometry"];threshold=.831 if lod=="pc" else .808
        return (lod in ("pc","mobile") and type(x["triangles"]) is int and 0<x["triangles"]<=(12000 if lod=="pc" else 6000)
            and re.fullmatch(r"[0-9a-f]{64}",x["sha256"]) and isinstance(x["bytes"],int) and 0<x["bytes"]<=8*1024*1024
            and q["local_historical_sha256"]==o["sha256"] and q["local_byte_match"] is (x["sha256"]==o["sha256"])
            and abs(q["broad_fit"]-x["fit_iou"])<=1e-10 and q["broad_fit"]>=threshold and abs(q["old_broad_fit"]-manifest["legacy_broad_iou"])<=1e-10 and q["broad_fit"]-q["old_broad_fit"]>=.20
            and x["source_geometry"]["part_names"]==o["source_geometry"]["part_names"] and x["source_geometry"]["source_hole_count_ge25px"]==12
            and g["frame_iou"]>=(.989 if lod=="pc" else .954) and len(g["source_holes"])==12 and g["source_holes_center_open"]==12 and g["source_holes_majority_open"]==12
            and all(h["center_open"] is True and h["open_fraction"]>=(.85 if lod=="pc" else .87) for h in g["source_holes"])
            and g["ring_aperture_open_rays"]==25 and g["bail_aperture_open_rays"]==25 and g["pendant_ring_sampled_overlap_count"]==0
            and max(c["nearest_actual_vertex_gap_m"] for c in g["connection_nearest_vertex_gaps"])<=.0072)
    except (TypeError,ValueError,KeyError):return False

def jewelry_direct_route_ok(proof,log,decision):
    try:
        p=proof["direct_route"];lines=log.splitlines()
        expected={"actual_direct_model_path":"res://assets/goods3d_glb/p_jewelry.glb","direct_resource_exists":True,"legacy_fallback_mapping":"gem-medium","pass":True}
        reports=[json.loads(s) for s in lines if s.startswith("{")]
        return (p.get("status")=="NATIVE43_DIRECT_ROUTE_PASS" and p.get("sha256")==decision["native_direct_route_sha256"]
            and p.get("metrics")==expected and reports==[expected] and sum(s.startswith("Godot Engine v4.3.stable.official.77dcf97d8") for s in lines)==2
            and not any("ERROR:" in s or "WARNING:" in s for s in lines)
            and decision.get("legacy_fallback_alias")=="gem-medium")
    except (TypeError,ValueError,KeyError):return False

def feather_proof_ok(reg,commit,candidate,decision,species=FEATHER):
    def refused(code,**fields):
        print("Feather retained proof HOLD: "+json.dumps({"good":species,"reason":code,**fields},sort_keys=True),file=sys.stderr)
        return False
    try:
        adapter,identity=feather_identity(reg,commit,species)
        if (decision.get("recipe_family")!=adapter.KIND or decision.get("geometry_unchanged") is not False
            or decision.get("source_sha256")!=identity["runtime_sha256"]
            or any(decision.get(k)!=identity[k] for k in ("slot_scope_sha256","source_reference_sha256","source_receipt_sha256","target_43_sha256"))):return refused("EXACT_IDENTITY")
        obs=reg.native.read_json(reg.committed(adapter.OBSERVATION,commit))
        texts={}
        roles=("profile_receipt","static_import_proof","native_import_pc","native_import_mobile")
        for key in roles+(("native_direct_route",) if species==JEWELRY else ()):
            s=decision[key+"_text"];raw=s.encode()
            if not 0<len(raw)<=65536 or hashlib.sha256(raw).hexdigest()!=decision[key+"_sha256"]:return refused("RETAINED_DIGEST",artifact=key)
            texts[key]=s
        m=json.loads(texts["profile_receipt"]);proof=json.loads(texts["static_import_proof"])
        if ((species!=JEWELRY and decision["profile_receipt_sha256"]!=obs["manifest_sha256"]) or m.get("schema")!="sea-ledger-"+STATIC_GOODS[species][0]+"-source-stage-v1" or m.get("profile")!=adapter.PROFILE
            or (m["runtime_sha256"],m["source_sha256"],m["source_receipt_sha256"])!=(identity["runtime_sha256"],identity["source_reference_sha256"],identity["source_receipt_sha256"])
            or proof.get("schema")!="sea-ledger-"+STATIC_GOODS[species][0]+"-static-import-proof-v1" or proof.get("target_43_sha256")!=reg.lane.TARGET43
            or any(m.get(k) is not False or proof.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):return refused("MANIFEST_OR_PROOF_IDENTITY")
        if species==JEWELRY and (proof.get("host_manifest_sha256")!=decision["profile_receipt_sha256"] or proof.get("local_historical_manifest_sha256")!=obs["manifest_sha256"] or not jewelry_direct_route_ok(proof,texts["native_direct_route"],decision)):
            return refused("JEWELRY_DIRECT_ROUTE_OR_HOST_MANIFEST")
        variants={x["lod"]:x for x in m["rows"]};observed={x["lod"]:x for x in obs["rows"]};probes={x["lod"]:x for x in proof["rows"]}
        if set(variants)!=set(observed) or set(variants)!=set(probes) or set(variants)!={"pc","mobile"} or any(len(rows)!=2 for rows in (m["rows"],obs["rows"],proof["rows"])):return refused("LOD_SCHEMA")
        native_ok=True
        for lod in ("pc","mobile"):
            x=variants[lod];o=observed[lod];v=probes[lod];log=texts["native_import_"+lod]
            if (v["candidate_sha256"]!=x["sha256"] or v["native"]["sha256"]!=decision["native_import_"+lod+"_sha256"]
                or (not jewelry_quality_ok(x,v,o,m) if species==JEWELRY else (x["sha256"]!=o["sha256"] or x["triangles"]!=o["triangles"] or v["depth"]!=o["sampled_depth_proof"]))):return refused("EXACT_LOD_DEPTH_OR_HASH",lod=lod)
            if not feather_static_log_ok(v,log,x,species):
                p=v["native"];metrics=p.get("metrics") or {};lines=log.splitlines()
                expected={"triangles":x["triangles"],**STATIC_GOODS[species][1]}
                errors=[line.strip() for line in lines if "ERROR:" in line or "WARNING:" in line]
                known_dummy='ERROR: Parameter "m" is null.'
                known_site="mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)"
                status=p.get("status")
                parsed_metrics=[json.loads(line) for line in lines if line.startswith("{")]
                native_ok=False
                refused("NATIVE_STATIC_IMPORT",lod=lod,
                    status=status if status in ("NATIVE43_STATIC_IMPORT_PASS","HOLD_NATIVE_IMPORT","HOLD_NATIVE_IMPORT_ERROR","HOLD_TARGET43_UNAVAILABLE") else "UNRECOGNIZED",
                    official_header=bool(lines and lines[0].startswith("Godot Engine v4.3.stable.official.77dcf97d8")),
                    metric_engine43=str(metrics.get("engine","")).startswith("4.3"),
                    metric_pass=metrics.get("pass") is True,
                    exact_log_metrics=parsed_metrics==[metrics],
                    metric_match={k:metrics.get(k)==value for k,value in expected.items()},
                    native_render_false=p.get("native_render_verified") is False,
                    error_warning_count=len(errors),
                    exact_known_dummy_count=errors.count(known_dummy),
                    exact_known_dummy_site_count=sum(known_site in line for line in lines),
                    report_precedes_known_dummy=any(line.startswith("{") and known_dummy in later for i,line in enumerate(lines) for later in lines[i+1:]))
        if not native_ok:return False
        if variants["pc"]["sha256"]!=decision["candidate_sha256"] or variants["mobile"]["sha256"]!=decision["retained_mobile_candidate_sha256"]:return refused("CANDIDATE_LOD_HASH")
        _,actual,quality=adapter.validate(candidate.parent,{**variants["pc"],"candidate":candidate.name},obs)
        if species==JEWELRY and quality!=probes["pc"]["quality"]:return refused("JEWELRY_ACTUAL_SELECTED_QUALITY")
        return (actual["sha256"]==decision["candidate_sha256"] and actual["sha256"]==reg.sha(candidate)) or refused("ACTUAL_STATIC_CANDIDATE_HASH")
    except (ImportError,ValueError,OSError,TypeError,KeyError,IndexError,subprocess.SubprocessError) as exc:return refused("CHECK_EXCEPTION",exception=type(exc).__name__)

def feather_decision(reg,j,folder,commit,species=FEATHER):
    import vibe_category_source_lane as category
    adapter,identity=feather_identity(reg,commit,species)
    t=reg.native.read_json(folder/"terminal.json");job=reg.native.read_json(folder/"job.json");row=j["row"];p=folder/"candidate.glb"
    if (row.get("species")!=species or row.get("kind")!=adapter.KIND or any(row.get(k)!=identity[k] for k in FEATHER_FIELDS)
        or not category.valid(row,t) or reg.sha(folder/"terminal.json")!=j["terminal_sha256"] or reg.sha(folder/"job.json")!=t["job_receipt_sha256"]
        or reg.sha(p)!=j["candidate_sha256"] or t["candidate_sha256"]!=j["candidate_sha256"] or job.get("recipe_family")!=adapter.KIND or job.get("canonical_good")!=species or job.get("status")!="REVIEW_HOLD"
        or any(job.get(k)!=identity[k] for k in FEATHER_FIELDS if k!="target_43_sha256") or any(job.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))):raise ValueError("exact feather persisted source mismatch")
    art={x["kind"]:x for x in t["artifacts"]};texts={}
    roles=(("profile_receipt","profile.json","profile_receipt"),("static_import_receipt","static.json","static_import_proof"),("native_import_pc","pc.log","native_import_pc"),("native_import_mobile","mobile.log","native_import_mobile"))
    for role,name,key in roles+((("native_direct_route","direct.log","native_direct_route"),) if species==JEWELRY else ()):
        raw=(folder/name).read_bytes();sha=hashlib.sha256(raw).hexdigest()
        if not 0<len(raw)<=65536 or sha!=art[role]["sha256"]:raise ValueError("exact feather retained proof changed")
        texts[key+"_sha256"]=sha;texts[key+"_text"]=raw.decode()
    if job.get("stage_manifest_sha256")!=texts["profile_receipt_sha256"] or job.get("static_import_proof_sha256")!=texts["static_import_proof_sha256"]:raise ValueError("exact feather stage proof changed")
    decision={"status":"ASSET_TECHNICAL_IMPORT_CANDIDATE_READY","route":ROUTE,"id":ASSET_ROUTES[species],"candidate_sha256":reg.sha(p),"source_sha256":identity["runtime_sha256"],"native_key":t["key"],
        "native_job_receipt_sha256":t["job_receipt_sha256"],"native_terminal_sha256":j["terminal_sha256"],"metrics":geometry(reg,p),"recipe_family":adapter.KIND,"slot_scope_sha256":identity["slot_scope_sha256"],
        "source_reference_sha256":identity["source_reference_sha256"],"source_receipt_sha256":identity["source_receipt_sha256"],"target_43_sha256":identity["target_43_sha256"],"geometry_unchanged":False,
        "retained_mobile_candidate_sha256":t["mobile_candidate_sha256"],**texts,"visual_approval":False,"production_activation":False}
    if species==JEWELRY:
        if t.get("legacy_fallback_alias")!="gem-medium" or job.get("legacy_fallback_alias")!="gem-medium" or t.get("native_direct_route_sha256")!=texts["native_direct_route_sha256"]:raise ValueError("exact jewelry original route changed")
        decision["legacy_fallback_alias"]="gem-medium"
    if not feather_proof_ok(reg,commit,p,decision,species):raise ValueError("exact feather source/depth/static target43 proof HOLD")
    return decision

def container_identity(reg,commit):
    import vibe_goods_container_adapter as adapter
    job={"schema":reg.native.SCHEMA,"platform":"godot","kind":adapter.KIND,"good":OIL}
    identity=adapter.identity(job,Path("."),commit)
    if identity.get("good")!=OIL or identity.get("profile")!=adapter.PROFILE or identity.get("material_only") is not False:
        raise ValueError("exact existing container source route unavailable")
    return adapter,identity


def prepare_container(reg,d,out,repo,inventory,registry,remaining):
    if ASSET_ROUTES[OIL] in registry["models"] or remaining<=0:return None
    if reg.lane.git("ls-tree",d["source_commit"],"--","godot-games/sea-ledger/"+asset_path(OIL)):return None
    try:
        import vibe_category_source_lane as category
        adapter,identity=container_identity(reg,d["source_commit"])
        names=sorted(n for n in inventory if reg.lane.CATEGORY_TERMINAL.fullmatch(n))
        if not 0<len(names)<=8:return None
        folder=out/OIL;folder.mkdir()
        candidates=[]
        fields=("runtime_sha256","runtime_path","slot_scope_sha256","source_reference_sha256","source_receipt_sha256")
        for name in names:
            probe=folder/(name+".check.json")
            try:
                t=reg.visual.remote_json(repo,inventory[name],probe)
                if t.get("kind")!=adapter.KIND or t.get("good")!=OIL:continue
                row={"key":t["key"],"species":OIL,"kind":adapter.KIND,"good":OIL,**{k:identity[k] for k in fields}}
                if (name!=category.terminal_name(row) or not category.valid(row,t)
                    or any(not reg.lane.matches_remote(inventory.get(x["name"],{}),x) for x in t["artifacts"])):continue
                candidates.append((probe,t,row))
            except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError):continue
        if not candidates or len({(t["candidate_sha256"],t["mobile_candidate_sha256"]) for _,t,_ in candidates})!=1:return None
        probe,t,row=candidates[0]
        model=next(x for x in t["artifacts"] if x["kind"]=="candidate")
        if model["bytes"]>min(remaining,reg.lane.MAX_BLOB):return None
        shutil.copyfile(probe,folder/"terminal.json")
        local={"candidate":"candidate.glb","job_receipt":"job.json","profile_receipt":"profile.json"}
        for x in t["artifacts"]:
            if x["kind"] in local:reg.visual.download(repo,x,inventory[x["name"]],folder/local[x["kind"]])
        return {"species":OIL,"route":ROUTE,"row":row,"terminal_sha256":reg.sha(folder/"terminal.json"),"candidate_sha256":model["sha256"]}
    except (ImportError,ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError):return None


def container_decision(reg,j,folder,commit):
    import vibe_category_source_lane as category
    adapter,identity=container_identity(reg,commit)
    t=reg.native.read_json(folder/"terminal.json");job=reg.native.read_json(folder/"job.json")
    row=j["row"];p=folder/"candidate.glb";profile=folder/"profile.json"
    fields=("runtime_sha256","runtime_path","slot_scope_sha256","source_reference_sha256","source_receipt_sha256")
    if (row.get("species")!=OIL or row.get("kind")!=adapter.KIND or any(row.get(k)!=identity[k] for k in fields)
        or not category.valid(row,t) or reg.sha(folder/"terminal.json")!=j["terminal_sha256"]
        or reg.sha(folder/"job.json")!=t["job_receipt_sha256"] or reg.sha(p)!=j["candidate_sha256"]
        or t["candidate_sha256"]!=j["candidate_sha256"] or job.get("recipe_family")!=adapter.KIND
        or job.get("canonical_good")!=OIL or job.get("status")!="REVIEW_HOLD" or any(job.get(k)!=identity[k] for k in fields)
        or any(job.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))):
        raise ValueError("exact persisted geometry-changing container receipt mismatch")
    art={x["kind"]:x for x in t["artifacts"]}
    for role,filename in (("candidate","candidate.glb"),("job_receipt","job.json"),("profile_receipt","profile.json")):
        if reg.sha(folder/filename)!=art[role]["sha256"]:raise ValueError("exact container retained proof changed")
    if job.get("stage_manifest_sha256")!=reg.sha(profile):raise ValueError("exact container profile receipt changed")
    outputs=job.get("outputs",[])
    if (len(outputs)!=2 or sorted(x.get("lod") for x in outputs)!=["mobile","pc"]
        or any(x.get("geometry_unchanged") is not False or x.get("source_closed_container_proof") is not True for x in outputs)
        or next(x for x in outputs if x["lod"]=="mobile")["sha256"]!=t["mobile_candidate_sha256"]
        or next(x for x in outputs if x["lod"]=="pc")["sha256"]!=t["candidate_sha256"]):
        raise ValueError("exact two actual container variant proof absent")
    a=adapter.validate_profile(p,profile,reg.committed(adapter.OBSERVATION,commit),"pc")
    metrics=geometry(reg,p)
    raw=profile.read_bytes()
    if not 0<len(raw)<=65536 or a["sha256"]!=metrics["sha256"]:raise ValueError("bounded source container proof")
    return {"status":"ASSET_TECHNICAL_IMPORT_CANDIDATE_READY","route":ROUTE,"id":ASSET_ROUTES[OIL],
        "candidate_sha256":reg.sha(p),"source_sha256":identity["runtime_sha256"],"native_key":row["key"],
        "native_job_receipt_sha256":t["job_receipt_sha256"],"native_terminal_sha256":j["terminal_sha256"],
        "metrics":metrics,"recipe_family":adapter.KIND,"slot_scope_sha256":identity["slot_scope_sha256"],
        "source_reference_sha256":identity["source_reference_sha256"],"source_receipt_sha256":identity["source_receipt_sha256"],
        "profile_receipt_sha256":reg.sha(profile),"profile_receipt_text":raw.decode("utf-8"),"geometry_unchanged":False,
        "retained_mobile_candidate_sha256":t["mobile_candidate_sha256"],"visual_approval":False,"production_activation":False}


def bird_slot(reg,species,commit,d=None):
    if d is None:
        _,receipt,_=source_paths(reg,species,commit);d=reg.native.read_json(reg.committed(receipt,commit))
    life=reg.native.read_json(reg.committed("data/life.json",commit))
    knowledge=reg.native.read_json(reg.committed("data/knowledge.json",commit))
    return batch_catalog.canonical_bird_slot(species,life,knowledge,d)


def source(reg,species,commit):
    if species==GOOD:return goods_identity(reg,commit)[1]["runtime_sha256"]
    if species==OIL:return container_identity(reg,commit)[1]["runtime_sha256"]
    if species in STATIC_GOODS:return feather_identity(reg,commit,species)[1]["runtime_sha256"]
    raw,receipt,family=source_paths(reg,species,commit)
    p=reg.committed(raw,commit);d=reg.native.read_json(reg.committed(receipt,commit))
    sha=reg.sha(p);blob=reg.lane.git("hash-object","--no-filters",str(p))
    if d.get("platform")!="godot" or any(d.get(k) is not False for k in ("visual_approval","production_activation")):
        raise ValueError("source is not exact Godot original attempt")
    if family=="beasts":
        batch_catalog.land_source_job(species,p,reg.committed(receipt,commit),commit)
    elif family=="fish":
        if (d.get("schema")!=batch_catalog.marine_source_schema(species) or d.get("target_asset_key")!=batch_catalog.marine_source_asset_key(species)
            or d.get("project_original") is not True or batch_catalog.marine_transport_origin(species,d.get("source_origin")) not in ("generated_original","user_original","CC0")
            or d.get("source_sha256")!=sha or d.get("source_git_blob")!=blob or d.get("source_bytes")!=p.stat().st_size):
            raise ValueError("original fish receipt identity mismatch")
        if species in FUSIFORM:side_source(reg,species,commit,d)
        if species in batch_catalog.MARINE_SPECIALISTS:
            batch_catalog.marine_exact_identity(species,p,reg.committed(receipt,commit),commit)
        cat=reg.native.read_json(reg.committed("data/knowledge.json",commit))["nodes"]
        selector=getattr(batch_catalog.family_stage(species),"canonical_card_key",None) if species in batch_catalog.MARINE_SPECIALISTS else None
        card_id=selector(species) if callable(selector) else ("pac_humpback" if species=="humpback" else ASSET_ROUTES[species])
        if not any(x.get("id")==card_id and x.get("disc")=="zoology" for x in cat):
            raise ValueError("existing canonical zoology id missing")
    else:
        corrected=batch_catalog.bird_corrected_source(species)
        expected_schema="sea-ledger-bird-reference-correction-v1" if corrected else "sea-ledger-bird-reference-intake-v1"
        if (d.get("schema")!=expected_schema or d.get("species")!=species
            or d.get("reference_origin") not in ("generated_original","user_original","CC0","generated_original_composite")
            or d.get("reference")!=p.name or d.get("reference_sha256")!=sha or d.get("reference_git_blob")!=blob
            or d.get("bytes")!=p.stat().st_size or d.get("status")!="SOURCE_ONLY_HOLD"):
            raise ValueError("original bird receipt identity mismatch")
        if corrected or batch_catalog.bird_complete_source(species):
            batch_catalog.bird_correction_identity(species,p,reg.committed(receipt,commit),commit)
        if d.get("reference_origin")=="generated_original_composite":
            if species not in batch_catalog.FAMILY_BIRDS:raise ValueError("composite requires exact trusted bird profile")
            batch_catalog.bird_composite_bindings(species,d,commit)
        bird_slot(reg,species,commit,d)
    return sha


def scope(reg,species,commit):
    if species in STATIC_GOODS:
        adapter,identity=feather_identity(reg,commit,species)
        paths=[reg.POLICY,reg.REGISTRY,"tools/vibe_native_registration.py","tools/vibe_native_registration_probe.gd","tools/fish/vibe_asset_only_registration.py","tools/vibe_native_job.py","tools/vibe_native_batch.py","tools/vibe_native_source_lane.py","tools/vibe_category_source_lane.py","tools/vibe_goods_queue.py","scripts/model_view.gd","scripts/fishing_view.gd","data/knowledge.json","assets/animals/zoo_herring_original.glb","export_presets.cfg",*identity["source_files"]]
        values={p:reg.lane.git("rev-parse",commit+":godot-games/sea-ledger/"+p) for p in set(paths)}
        values[{FEATHER:"feather_slot_scope_sha256",VANILLA:"vanilla_slot_scope_sha256",CLOVES:"cloves_slot_scope_sha256",TRAY:"nitrate_slot_scope_sha256",JEWELRY:"jewelry_slot_scope_sha256"}[species]]=identity["slot_scope_sha256"]
        return values
    if species==OIL:
        adapter,identity=container_identity(reg,commit)
        paths=[reg.POLICY,reg.REGISTRY,"tools/vibe_native_registration.py","tools/vibe_native_registration_probe.gd",
               "tools/fish/vibe_asset_only_registration.py","tools/vibe_native_job.py","tools/vibe_native_batch.py",
               "tools/vibe_native_source_lane.py","tools/vibe_category_source_lane.py","tools/vibe_goods_queue.py","scripts/model_view.gd",
               "scripts/fishing_view.gd","data/knowledge.json","assets/animals/zoo_herring_original.glb","export_presets.cfg",*identity["source_files"]]
        values={r:reg.lane.git("rev-parse",commit+":godot-games/sea-ledger/"+r) for r in set(paths)}
        values["container_slot_scope_sha256"]=identity["slot_scope_sha256"]
        return values
    if species==GOOD:
        _,identity=goods_identity(reg,commit)
        paths=[reg.POLICY,reg.REGISTRY,"tools/vibe_native_registration.py","tools/vibe_native_registration_probe.gd",
                "tools/fish/vibe_asset_only_registration.py","tools/vibe_native_job.py","tools/vibe_native_batch.py",
                "tools/vibe_native_source_lane.py","tools/vibe_category_source_lane.py","tools/vibe_goods_adapter.py",
                "tools/vibe_active_stage.py","tools/goods3d/cargo_material_profile.py","scripts/model_view.gd",
                "scripts/fishing_view.gd","scripts/good_icon.gd","data/knowledge.json","data/goods3d.json","data/ports.json",
                "ASSET_SOURCES.md","assets/animals/zoo_herring_original.glb","assets/goods3d_glb/gum_arabic.glb",
                "assets/goods3d_glb/gum_arabic.json","export_presets.cfg"]
        values={r:reg.lane.git("rev-parse",commit+":godot-games/sea-ledger/"+r) for r in paths}
        for r in ("tools/vibe_refine.py","tools/vibe_material_audit.py"):values["repo:"+r]=reg.lane.git("rev-parse",commit+":"+r)
        values["goods_slot_scope_sha256"]=identity["slot_scope_sha256"]
        return values
    raw,receipt,family=source_paths(reg,species,commit)
    paths=[reg.POLICY,reg.REGISTRY,"tools/vibe_native_registration.py","tools/vibe_native_registration_probe.gd",
        "tools/fish/vibe_asset_only_registration.py","tools/vibe_native_job.py","tools/vibe_native_batch.py",
        "tools/vibe_native_source_lane.py","scripts/model_view.gd","scripts/fishing_view.gd",
        "data/knowledge.json","data/life.json","assets/animals/zoo_herring_original.glb",raw,receipt]
    if species in FUSIFORM:paths.append("tools/fish/ref/"+species+".png")
    if batch_catalog.bird_complete_source(species):paths.extend(["tools/birds/references/tern_reference.png","data/explore.json","data/animal_ready.json","tools/fish/flat_ray_stage.py","tools/fish/fish_gltf.py"])
    if species in LAND_ROUTES:paths.extend(["scripts/beast.gd","shaders/beast_fur.gdshader"])
    if species in LAND_ROUTES and batch_catalog.land_custom_receipt(species):
        paths.extend(["scripts/port_country.gd","scripts/port_traffic.gd"])
        paths.append("tools/beasts/evidence/camel_source_surface_sliver_observation.json" if species=="camel" else "tools/beasts/evidence/equid_mule_fixture_receipt.json")
    values={r:reg.lane.git("hash-object","--no-filters",str(reg.committed(r,commit))) for r in paths}
    # The exact producer family tree is bound without copying additional files
    # during publishing. An intervening recipe/source change fails closed.
    values["export_presets.cfg"]=reg.lane.git("rev-parse",commit+":godot-games/sea-ledger/export_presets.cfg")
    values["tools/"+family+"/(tree)"]=reg.lane.git("rev-parse",commit+":godot-games/sea-ledger/tools/"+family)
    if family=="birds" and reg.native.read_json(reg.committed(receipt,commit)).get("reference_origin")=="generated_original_composite":
        path="tools/beasts/ref/"+species+"_side.png"
        values[path]=reg.lane.git("rev-parse",commit+":godot-games/sea-ledger/"+path)
    return values


def choose(reg,job,terminal):
    def artifact(row):
        if row.get("sha256") not in terminal.get("candidate_sha256s",[]):raise ValueError("exact asset candidate absent")
        matches=[a for a in terminal["artifacts"] if a.get("sha256")==row["sha256"] and a["name"].endswith(".glb")]
        if len(matches)!=1:raise ValueError("candidate artifact not unique")
        return matches[0]
    ordinary=job.get("outputs",[])
    if job.get("recipe_family") in ("quadruped_existing_beast","equid_existing_beast","camelid_padded_source","llama_camelid_source"):
        variants=[r for r in ordinary if r.get("lod")=="mobile" and str(r.get("candidate","")).endswith(".glb") and not r.get("artifact_kind")]
        if job.get("single_all_device_lod") is not True or job.get("source_texture_embedded") is not True or len(variants)!=1:raise ValueError("exact single legacy quadruped variant required")
        return artifact(variants[0])
    contact=(job.get("native_contact_repair") or {}).get("outputs",[])
    try:
        pc=reg.visual.pick_candidate(job,terminal)
        rows=contact if any(r.get("sha256")==pc["sha256"] for r in contact) else ordinary
        selected=next(r for r in rows if r.get("sha256")==pc["sha256"])
        # Preserve the PC artifact in the existing release; only stage the
        # exact paired mobile model when the PC exceeds the inventory budget.
        if ((type(selected.get("triangles")) is int and selected["triangles"]>30000)
            or pc["bytes"]>reg.lane.MAX_BLOB):
            mobile=[r for r in rows if r.get("lod")=="mobile" and type(r.get("triangles")) is int and 0<r["triangles"]<=30000]
            if len(mobile)!=1:raise ValueError("PC exceeds cap; no exact bounded mobile candidate")
            chosen=artifact(mobile[0])
            if chosen["bytes"]>reg.lane.MAX_BLOB:raise ValueError("mobile exceeds byte cap")
            return chosen
        return pc
    except (ValueError,StopIteration):pass
    # Existing waterfowl producer can retain one real mobile variant when the
    # PC attempt failed. No invented PC or all-device/motion approval.
    if job.get("recipe_family")=="waterfowl_source" and job.get("variant_coverage")=="single_actual_review_candidate":
        if job.get("all_device_compatibility_verified") is not False or job.get("available_lods")!=["mobile"] or job.get("requested_lods") not in (["mobile"],["pc","mobile"]):raise ValueError("invalid single waterfowl variant coverage")
        mobile=[r for r in ordinary if str(r.get("candidate","")).endswith(".glb")]
        if len(mobile)!=1 or mobile[0].get("lod")!="mobile" or not 0<mobile[0].get("triangles",0)<=6000 or mobile[0].get("measured_issues")!=[]:
            raise ValueError("no exact valid single waterfowl mobile candidate")
        return artifact(mobile[0])
    # Existing static/single-model fish producers may omit the LOD label.
    outputs=[r for r in ordinary if r.get("lod") is None and str(r.get("candidate","")).endswith(".glb")]
    if len(outputs)!=1:raise ValueError("no exact unique asset candidate")
    return artifact(outputs[0])


WATERFOWL={"wildduck","duck","goose"}
def waterfowl_receipts(reg,repo,inventory,folder,job,t,candidate):
    def fetch(rel,expected,path):
        a=next(x for x in t["artifacts"] if x["source_artifact"]==rel and x["sha256"]==expected)
        if a["bytes"]>65536:raise ValueError("waterfowl proof size cap")
        reg.visual.download(repo,a,inventory[a["name"]],folder/path)
    mpath=job["stage_manifest"];fetch(mpath,job["stage_manifest_sha256"],"waterfowl_manifest.json")
    m=reg.native.read_json(folder/"waterfowl_manifest.json")
    row=next(x for x in m["rows"] if x["sha256"]==candidate["sha256"])
    fetch(str(Path(mpath).parent/row["receipt"]),row["receipt_sha256"],"waterfowl_producer_receipt.json")

def waterfowl_open_surface_evidence(reg,species,commit,job,t,folder,candidate):
    if species not in WATERFOWL or job.get("recipe_family")!="waterfowl_source":return None
    mpath=folder/"waterfowl_manifest.json";rpath=folder/"waterfowl_producer_receipt.json"
    m=reg.native.read_json(mpath);r=reg.native.read_json(rpath)
    row=next(x for x in m["rows"] if x["sha256"]==candidate["sha256"])
    if (reg.sha(mpath)!=job["stage_manifest_sha256"] or reg.sha(rpath)!=row["receipt_sha256"]
        or not any(x["sha256"]==reg.sha(rpath) and x["source_artifact"]==str(Path(job["stage_manifest"]).parent/row["receipt"]) for x in t["artifacts"])
        or not any(x["sha256"]==reg.sha(mpath) and x["source_artifact"]==job["stage_manifest"] for x in t["artifacts"])):
        raise ValueError("waterfowl persisted open surface proof changed")
    return {"species":species,"manifest_sha256":reg.sha(mpath),"producer_receipt_sha256":reg.sha(rpath),
            "manifest_json":mpath.read_text(),"producer_receipt_json":rpath.read_text(),
            "candidate_sha256":candidate["sha256"],"lod":row["lod"],"source_sha256":job["reference_sha256"],
            "native_motion_status":(row.get("native") or {}).get("status"),"native_motion_approval":False}

def waterfowl_open_surface_ok(reg,id,commit,authored,decision):
    """Only known authored thin feather boundaries, no print or motion claim."""
    try:
        evidence=decision["waterfowl_open_surface"];sp=evidence["species"];lod=evidence["lod"]
        if id!="zoo_"+sp or sp not in WATERFOWL or lod not in ("pc","mobile"):return False
        if any(decision.get(k) is not False for k in ("visual_approval","production_activation")) or evidence.get("native_motion_approval") is not False:return False
        mraw=evidence["manifest_json"];rraw=evidence["producer_receipt_json"]
        if len(mraw.encode())>65536 or len(rraw.encode())>65536:return False
        if hashlib.sha256(mraw.encode()).hexdigest()!=evidence["manifest_sha256"] or hashlib.sha256(rraw.encode()).hexdigest()!=evidence["producer_receipt_sha256"]:return False
        m=json.loads(mraw);p=json.loads(rraw);row=next(x for x in m["rows"] if x["lod"]==lod)
        vertices_boundary=24 if lod=="pc" else 12
        # Original signed waterfowl recipe: seven discrete tail vanes and
        # 34 wing vanes; only mallard has two curling tail vanes.
        # Only measured exact expected counts qualify.
        # The exact producer fixes drake curls at 9x5 (24 boundary
        # edges each), only mallard; the actual persisted candidate must agree.
        expected=[7*vertices_boundary+(48 if sp=="wildduck" else 0),34*vertices_boundary];top=authored["topology"];parts=top["primitives"]
        core=p["quality_metrics"]["core_topology"]
        producer=reg.committed("tools/birds/native_avian.py",commit)
        producer_sha=reg.sha(producer);producer_ok=p["producer_sha256"]==producer_sha
        if not producer_ok and sp in ("goose","wildduck"):
            policy=reg.native.read_json(reg.committed("tools/birds/waterfowl_retry_policy.json",commit))
            wrapper=reg.committed("tools/birds/waterfowl_family_stage.py",commit)
            producer_ok=(policy.get("schema")=="sea-ledger-waterfowl-retry-policy-v1" and policy.get("producer_to")=={"blob":reg.lane.git("hash-object","--no-filters",str(producer)),"sha256":producer_sha}
                and policy.get("to")=={"blob":reg.lane.git("hash-object","--no-filters",str(wrapper)),"sha256":reg.sha(wrapper)}
                and policy.get("producer_from",{}).get("sha256")==p["producer_sha256"] and policy.get("unchanged_sources",{}).get(sp,{}).get("sha256")==decision["source_sha256"])
        return (decision["id"]==id and decision["route"]=="asset_only" and decision["source_sha256"]==evidence["source_sha256"]==m["source_sha256"]==source(reg,sp,commit)
            and evidence["candidate_sha256"]==decision["candidate_sha256"]==authored["sha256"]==row["sha256"]==p["sha256"]
            and m["schema"]=="sea-ledger-waterfowl-stage-v1" and m["species"]==p["species"]==sp and p["lod"]==lod
            and m["status"]=="REVIEW_HOLD" and m["native_runner_sha256"]==reg.lane.TARGET43
            and row["receipt_sha256"]==evidence["producer_receipt_sha256"] and evidence["native_motion_status"]==(row.get("native") or {}).get("status")
            and p["source_reference_sha256"]==m["producer_input"]["producer_input_sha256"] and producer_ok
            and p["status"]=="BUILD_UNREVIEWED_HOLD" and p["measured_retry_reasons"]==[] and row["producer_issues"]==[]
            and core["closed_manifold_edges"] is True and core["signed_volume_units3"]>0
            and not any(core[k] for k in ("boundary_edges","nonmanifold_edges","degenerate_faces","near_degenerate_faces"))
            and p["assembly_printability"]=="NOT_ASSESSED: articulated feathers are separate thin surfaces; core topology alone does not certify printing"
            and p["triangles"]==authored["triangles"] and p["joints"]==authored["joints"]==58 and set(p["clips"])==set(authored["clips"])
            and len(parts)==2 and [x["primitive"] for x in parts]==[0,1] and [x["welded_boundary_edges"] for x in parts]==expected
            and top["welded_boundary_edges"]==sum(expected) and not any(top[k] for k in ("welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))
            and all(m.get(k) is False for k in ("visual_approval","native_render_verified","production_activation")))
    except (ValueError,OSError,TypeError,KeyError,StopIteration,subprocess.SubprocessError):return False

def ratite_route(species):
    return batch_catalog.BIRD_SPECIALISTS.get(species)==("birds","ratite_family_stage")


def penguin_route(species):
    return batch_catalog.BIRD_SPECIALISTS.get(species)==("birds","penguin_family_stage")

def penguin_motion_classification(motion,log):
    try:
        lines=log.splitlines();reports=[(i,json.loads(x)) for i,x in enumerate(lines) if x.startswith("{")]
        if len(reports)!=1 or reports[0][1]!=motion.get("metrics"):return None
        at,m=reports[0];angles=m.get("terminal_root_tilt_degrees",{})
        expected={"Idle","Walk","Preen","Alert","Swim_Stroke","Swim_Glide","Dive","Surface"}
        if (not lines or not lines[0].startswith("Godot Engine v4.3.stable.official.77dcf97d8")
            or not str(m.get("engine","")).startswith("4.3") or m.get("bones")!=31 or m.get("failures")!=0
            or len(m.get("rows",[]))!=8 or {x.get("clip") for x in m["rows"]}!=expected or not all(x.get("pass") is True for x in m["rows"])
            or not (angles.get("Dive",-1)>60 and angles.get("Surface",999)<1 and angles.get("Swim_Stroke",-1)>60 and angles.get("Walk",999)<1)):return None
        errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
        if not errors and motion.get("status")=="NATIVE43_TECHNICAL_MOTION_PASS":return "NATIVE43_TECHNICAL_MOTION_PASS"
        if (motion.get("status")=="HOLD_NATIVE_MOTION" and errors
            and all(i>at and lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines)
                and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)):
            return "NATIVE43_PENGUIN_METRICS_PASS_DUMMY_RENDER_HOLD"
        return None
    except (ValueError,TypeError,KeyError):return None

def penguin_receipts(reg,repo,inventory,folder,job,t,candidate):
    if job.get("recipe_family")!="penguin_source":raise ValueError("exact penguin producer required")
    def fetch(rel,digest,name):
        rows=[x for x in t["artifacts"] if x["source_artifact"]==rel and x["sha256"]==digest]
        if len(rows)!=1 or not 0<rows[0]["bytes"]<=65536:raise ValueError("exact penguin proof artifact absent")
        reg.visual.download(repo,rows[0],inventory[rows[0]["name"]],folder/name)
    manifest=job["stage_manifest"];fetch(manifest,job["stage_manifest_sha256"],"penguin_manifest.json")
    m=reg.native.read_json(folder/"penguin_manifest.json");rows=[x for x in m["rows"] if x.get("sha256")==candidate["sha256"]]
    if len(rows)!=1:raise ValueError("exact penguin candidate manifest row absent")
    row=rows[0];parent=Path(manifest).parent
    if candidate.get("source_artifact")!=str(parent/row["candidate"]):raise ValueError("exact penguin candidate path changed")
    fetch(str(parent/row["receipt"]),row["receipt_sha256"],"penguin_producer.json")
    fetch(str(parent/row["fit_proof"]),row["fit_proof_sha256"],"penguin_fit.json")
    motion=row.get("native",{})
    if not motion.get("artifact") or not motion.get("sha256"):raise ValueError("penguin target4.3 motion proof absent")
    fetch(str(parent/motion["artifact"]),motion["sha256"],"penguin_native.log")
    if penguin_motion_classification(motion,(folder/"penguin_native.log").read_text()) is None:
        raise ValueError("penguin exact target4.3 motion HOLD: "+str(motion.get("status"))+" failures="+str((motion.get("metrics") or {}).get("failures")))

def penguin_proof(reg,folder,job,t,candidate):
    paths={"manifest":folder/"penguin_manifest.json","producer":folder/"penguin_producer.json","fit":folder/"penguin_fit.json","native_log":folder/"penguin_native.log"}
    values={}
    for name,path in paths.items():
        raw=path.read_bytes();digest=reg.sha(path)
        if not 0<len(raw)<=65536 or not any(x["sha256"]==digest and x["source_artifact"].startswith(str(Path(job["stage_manifest"]).parent)+"/") for x in t["artifacts"]):raise ValueError("exact penguin proof identity")
        values[name+"_sha256"]=digest;values[name+"_text"]=raw.decode("utf-8")
    if values["manifest_sha256"]!=job["stage_manifest_sha256"]:raise ValueError("penguin manifest digest changed")
    selected=[x for x in json.loads(values["manifest_text"])["rows"] if x.get("sha256")==candidate["sha256"]]
    if len(selected)!=1:raise ValueError("exact selected penguin row missing")
    values["motion_classification"]=penguin_motion_classification(selected[0]["native"],values["native_log_text"])
    if values["motion_classification"] is None:raise ValueError("penguin measured motion not qualified")
    values["native_motion_approval"]=False
    return values

def penguin_proof_ok(reg,species,commit,candidate,decision):
    try:
        if not penguin_route(species):return False
        stage=batch_catalog.family_stage(species);proof=decision["penguin_stage_proof"]
        for name in ("manifest","producer","fit","native_log"):
            raw=proof[name+"_text"].encode("utf-8")
            if not 0<len(raw)<=65536 or hashlib.sha256(raw).hexdigest()!=proof[name+"_sha256"]:return False
        m=json.loads(proof["manifest_text"]);producer=json.loads(proof["producer_text"]);fit=json.loads(proof["fit_text"])
        selected=[x for x in m["rows"] if x.get("sha256")==decision["candidate_sha256"]]
        if len(selected)!=1:return False
        row=selected[0];motion=row["native"];a=stage.check_file(candidate,decision["candidate_sha256"],row["lod"])
        profile_sha=reg.sha(reg.committed(stage.PROFILE_PATH,commit))
        return (decision.get("id")==batch_catalog.bird_asset_key(species) and decision.get("route")==ROUTE
            and m.get("schema")=="sea-ledger-penguin-stage-v1" and m.get("species")==species and m.get("status")=="REVIEW_HOLD"
            and m.get("source_sha256")==decision.get("source_sha256")==source(reg,species,commit)
            and m.get("profile_sha256")==profile_sha and m.get("native_runner_sha256")==reg.lane.TARGET43
            and sorted(x.get("lod") for x in m["rows"])==["mobile","pc"]
            and producer.get("schema")=="sea-ledger-penguin-source-candidate-v1" and producer.get("species")==species
            and producer.get("source_sha256")==m["source_sha256"] and producer.get("profile_sha256")==profile_sha
            and producer.get("sha256")==a["sha256"]==decision["candidate_sha256"] and producer.get("lod")==row["lod"]
            and row["receipt_sha256"]==proof["producer_sha256"] and motion["sha256"]==proof["native_log_sha256"] and row["fit_proof_sha256"]==proof["fit_sha256"]
            and producer.get("joints")==a["joints"]==31 and producer.get("triangles")==a["triangles"] and set(producer.get("clips",[]))==stage.EXPECTED
            and producer.get("webbed_digits")==3 and not a["measured_issues"] and proof.get("native_motion_approval") is False
            and min(fit["body_source_IoU_side_front"])>=.93 and min(fit["full_source_IoU_side_front"])>=.87 and bool(fit["rest_attachment"])
            and all(v["vertices_inside_body"]>=3 for v in fit["rest_attachment"].values())
            and proof.get("motion_classification") in ("NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_PENGUIN_METRICS_PASS_DUMMY_RENDER_HOLD")
            and proof["motion_classification"]==penguin_motion_classification(motion,proof["native_log_text"])
            and all(m.get(k) is False and producer.get(k) is False for k in ("visual_approval","native_render_verified","production_activation")))
    except (ValueError,OSError,TypeError,KeyError,IndexError,subprocess.SubprocessError):return False

def peafowl_route(species):
    return batch_catalog.BIRD_SPECIALISTS.get(species)==("birds","peafowl_family_stage")

def peafowl_motion_classification(motion,log):
    try:
        lines=log.splitlines();reports=[(i,json.loads(x)) for i,x in enumerate(lines) if x.startswith("{")]
        if len(reports)!=1 or reports[0][1]!=motion.get("metrics"):return None
        at,m=reports[0];train=m.get("train_tip_sample_min_y",-1)
        expected={"Idle","Walk","Peck","Alert","Preen","Train_Sway","Train_Raise"}
        if (not lines or not lines[0].startswith("Godot Engine v4.3.stable.official.77dcf97d8")
            or not str(m.get("engine","")).startswith("4.3") or m.get("bones")!=37 or m.get("failures")!=0
            or len(m.get("rows",[]))!=7 or {x.get("clip") for x in m["rows"]}!=expected or not all(x.get("pass") is True for x in m["rows"])
            or type(train) not in (int,float) or not 0<=train<float("inf")):return None
        errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
        if not errors and motion.get("status")=="NATIVE43_TECHNICAL_MOTION_PASS":return "NATIVE43_TECHNICAL_MOTION_PASS"
        if (motion.get("status")=="HOLD_NATIVE_MOTION" and errors
            and all(i>at and lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines)
                and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)):
            return "NATIVE43_PEAFOWL_METRICS_PASS_DUMMY_RENDER_HOLD"
        return None
    except (ValueError,TypeError,KeyError):return None

def peafowl_receipts(reg,repo,inventory,folder,job,t,candidate):
    if job.get("recipe_family")!="peafowl_closed_train":raise ValueError("exact peafowl producer required")
    def fetch(rel,digest,name):
        rows=[x for x in t["artifacts"] if x["source_artifact"]==rel and x["sha256"]==digest]
        if len(rows)!=1 or not 0<rows[0]["bytes"]<=65536:raise ValueError("exact peafowl proof artifact absent")
        reg.visual.download(repo,rows[0],inventory[rows[0]["name"]],folder/name)
    manifest=job["stage_manifest"];fetch(manifest,job["stage_manifest_sha256"],"peafowl_manifest.json")
    m=reg.native.read_json(folder/"peafowl_manifest.json");rows=[x for x in m["rows"] if x.get("sha256")==candidate["sha256"]]
    if len(rows)!=1:raise ValueError("exact peafowl candidate manifest row absent")
    row=rows[0];parent=Path(manifest).parent
    if candidate.get("source_artifact")!=str(parent/row["candidate"]):raise ValueError("exact peafowl candidate path changed")
    fetch(str(parent/row["receipt"]),row["receipt_sha256"],"peafowl_producer.json")
    fetch(str(parent/row["fit_proof"]),row["fit_proof_sha256"],"peafowl_fit.json")
    motion=row.get("native",{})
    if not motion.get("artifact") or not motion.get("sha256"):raise ValueError("peafowl target4.3 motion proof absent")
    fetch(str(parent/motion["artifact"]),motion["sha256"],"peafowl_native.log")
    if peafowl_motion_classification(motion,(folder/"peafowl_native.log").read_text()) is None:
        raise ValueError("peafowl exact target4.3 motion HOLD: "+str(motion.get("status"))+" failures="+str((motion.get("metrics") or {}).get("failures")))

def peafowl_proof(reg,folder,job,t,candidate):
    paths={"manifest":folder/"peafowl_manifest.json","producer":folder/"peafowl_producer.json","fit":folder/"peafowl_fit.json","native_log":folder/"peafowl_native.log"}
    values={}
    for name,path in paths.items():
        raw=path.read_bytes();digest=reg.sha(path)
        if not 0<len(raw)<=65536 or not any(x["sha256"]==digest and x["source_artifact"].startswith(str(Path(job["stage_manifest"]).parent)+"/") for x in t["artifacts"]):raise ValueError("exact peafowl proof identity")
        values[name+"_sha256"]=digest;values[name+"_text"]=raw.decode("utf-8")
    if values["manifest_sha256"]!=job["stage_manifest_sha256"]:raise ValueError("peafowl manifest digest changed")
    selected=[x for x in json.loads(values["manifest_text"])["rows"] if x.get("sha256")==candidate["sha256"]]
    if len(selected)!=1:raise ValueError("exact selected peafowl row missing")
    values["motion_classification"]=peafowl_motion_classification(selected[0]["native"],values["native_log_text"])
    if values["motion_classification"] is None:raise ValueError("peafowl measured motion not qualified")
    values["native_motion_approval"]=False
    return values

def peafowl_proof_ok(reg,species,commit,candidate,decision):
    try:
        if not peafowl_route(species):return False
        stage=batch_catalog.family_stage(species);proof=decision["peafowl_stage_proof"]
        for name in ("manifest","producer","fit","native_log"):
            raw=proof[name+"_text"].encode("utf-8")
            if not 0<len(raw)<=65536 or hashlib.sha256(raw).hexdigest()!=proof[name+"_sha256"]:return False
        m=json.loads(proof["manifest_text"]);producer=json.loads(proof["producer_text"]);fit=json.loads(proof["fit_text"])
        selected=[x for x in m["rows"] if x.get("sha256")==decision["candidate_sha256"]]
        if len(selected)!=1:return False
        row=selected[0];motion=row["native"];a=stage.check_file(candidate,decision["candidate_sha256"],row["lod"])
        profile_sha=reg.sha(reg.committed(stage.PROFILE_PATH,commit))
        return (decision.get("id")==batch_catalog.bird_asset_key(species) and decision.get("route")==ROUTE
            and m.get("schema")=="sea-ledger-peafowl-stage-v1" and m.get("species")==species and m.get("status")=="REVIEW_HOLD"
            and m.get("source_sha256")==decision.get("source_sha256")==source(reg,species,commit)
            and m.get("profile_sha256")==profile_sha and m.get("native_runner_sha256")==reg.lane.TARGET43
            and sorted(x.get("lod") for x in m["rows"])==["mobile","pc"]
            and producer.get("schema")=="sea-ledger-peafowl-closed-train-candidate-v1" and producer.get("species")==species
            and producer.get("source_sha256")==m["source_sha256"] and producer.get("profile_sha256")==profile_sha
            and producer.get("sha256")==a["sha256"]==decision["candidate_sha256"] and producer.get("lod")==row["lod"]
            and row["receipt_sha256"]==proof["producer_sha256"] and motion["sha256"]==proof["native_log_sha256"] and row["fit_proof_sha256"]==proof["fit_sha256"]
            and producer.get("joints")==a["joints"]==37 and producer.get("triangles")==a["triangles"] and set(producer.get("clips",[]))==stage.EXPECTED
            and not a["measured_issues"] and proof.get("native_motion_approval") is False
            and min(fit["body_source_IoU_side_front"])>=.93 and fit["full_source_IoU_side_front"][0]>=.88 and fit["dorsal_train_IoU"]>=.95 and bool(fit["rest_attachment"])
            and all(v["vertices_inside_body"]>=3 for v in fit["rest_attachment"].values())
            and proof.get("motion_classification") in ("NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_PEAFOWL_METRICS_PASS_DUMMY_RENDER_HOLD")
            and proof["motion_classification"]==peafowl_motion_classification(motion,proof["native_log_text"])
            and all(m.get(k) is False and producer.get(k) is False for k in ("visual_approval","native_render_verified","production_activation")))
    except (ValueError,OSError,TypeError,KeyError,IndexError,subprocess.SubprocessError):return False

def ratite_motion_classification(motion,log):
    """Retain the actual motion measurements, never grant renderer/visual approval.
    Known target4.3 dummy-storage teardown AFTER the complete measured report
    is a distinct diagnostic; no other native error or failed motion passes.
    The original producer receipt did not record exit code for a HOLD, so the
    dummy case is not claimed as clean motion approval.
    """
    try:
        lines=log.splitlines();reports=[(i,json.loads(x)) for i,x in enumerate(lines) if x.startswith("{")]
        if len(reports)!=1 or reports[0][1]!=motion.get("metrics"):return None
        at,m=reports[0]
        if (not lines or not lines[0].startswith("Godot Engine v4.3.stable.official.77dcf97d8")
            or m.get("grounded_only_exact") is not True or m.get("failures")!=0
            or len(m.get("rows",[]))!=7 or not all(x.get("pass") is True for x in m["rows"])):
            return None
        errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
        if not errors and motion.get("status")=="NATIVE43_TECHNICAL_MOTION_PASS":
            return "NATIVE43_TECHNICAL_MOTION_PASS"
        if (motion.get("status")=="HOLD_NATIVE_MOTION" and errors
            and all(i>at and lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines)
                and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)):
            return "NATIVE43_GROUNDED_METRICS_PASS_DUMMY_RENDER_HOLD"
        return None
    except (ValueError,TypeError,KeyError):return None


def ratite_receipts(reg,repo,inventory,folder,job,t,candidate):
    if job.get("recipe_family")!="ratite_source":raise ValueError("exact ratite producer required")
    def fetch(rel,digest,name,cap=65536):
        rows=[x for x in t["artifacts"] if x["source_artifact"]==rel and x["sha256"]==digest]
        if len(rows)!=1 or not 0<rows[0]["bytes"]<=cap:raise ValueError("exact ratite proof artifact absent or oversized")
        reg.visual.download(repo,rows[0],inventory[rows[0]["name"]],folder/name)
    manifest=job["stage_manifest"]
    fetch(manifest,job["stage_manifest_sha256"],"ratite_manifest.json")
    m=reg.native.read_json(folder/"ratite_manifest.json")
    rows=[x for x in m["rows"] if x.get("sha256")==candidate["sha256"]]
    if len(rows)!=1:raise ValueError("exact ratite candidate manifest row missing")
    row=rows[0];parent=Path(manifest).parent
    if candidate.get("source_artifact")!=str(parent/row["candidate"]):raise ValueError("exact ratite candidate path changed")
    fetch(str(parent/row["receipt"]),row["receipt_sha256"],"ratite_producer.json")
    motion=row.get("native",{})
    # Fetch the exact persisted log even on a technical HOLD. This is only
    # diagnosis; no renderer warning, error or failed metric is waived.
    if motion.get("artifact") and motion.get("sha256"):
        fetch(str(parent/motion["artifact"]),motion["sha256"],"ratite_native.log")
    log=folder/"ratite_native.log"
    classification=ratite_motion_classification(motion,log.read_text(encoding="utf-8")) if log.is_file() else None
    if classification is None:
        metric=motion.get("metrics") or {};details=[]
        if log.is_file():
            lines=log.read_text(encoding="utf-8",errors="replace").splitlines()
            for i,line in enumerate(lines):
                if "ERROR:" in line or "WARNING:" in line:
                    # Native engine diagnostics only (no token or tool environment).
                    clean=re.sub(r"[^A-Za-z0-9_ .:/()'<>\"=,\\-]","?",line)[:160]
                    details.append(clean)
                    if i+1<len(lines) and lines[i+1].strip().startswith("at:"):
                        details.append(re.sub(r"[^A-Za-z0-9_ .:/()'<>\"=,\\-]","?",lines[i+1])[:160])
                    if len(details)>=4:break
        raise ValueError("ratite "+str(row.get("lod"))+" target4.3 status="+str(motion.get("status"))+
                         " grounded="+str(metric.get("grounded_only_exact"))+" failures="+str(metric.get("failures"))+
                         " native diagnostics="+str(details))
    if not (folder/"ratite_native.log").is_file():raise ValueError("qualified ratite native log absent")


def ratite_proof(reg,folder,job,t,candidate):
    paths={"manifest":folder/"ratite_manifest.json","producer":folder/"ratite_producer.json","native_log":folder/"ratite_native.log"}
    values={}
    for name,path in paths.items():
        digest=reg.sha(path);raw=path.read_bytes()
        if not 0<len(raw)<=65536:raise ValueError("ratite proof byte bound")
        values[name+"_sha256"]=digest;values[name+"_text"]=raw.decode("utf-8")
        if not any(x["sha256"]==digest and x["source_artifact"].startswith(str(Path(job["stage_manifest"]).parent)+"/") for x in t["artifacts"]):
            raise ValueError("ratite exact retained proof absent")
    if values["manifest_sha256"]!=job["stage_manifest_sha256"]:raise ValueError("ratite manifest digest differs")
    selected=[x for x in json.loads(values["manifest_text"])["rows"] if x.get("sha256")==candidate["sha256"]]
    if len(selected)!=1:raise ValueError("exact selected ratite row missing")
    values["motion_classification"]=ratite_motion_classification(selected[0]["native"],values["native_log_text"])
    if values["motion_classification"] is None:raise ValueError("unqualified ratite native measurements")
    values["native_motion_approval"]=False
    return values


def ratite_proof_ok(reg,species,commit,candidate,decision):
    try:
        if not ratite_route(species):return False
        stage=batch_catalog.family_stage(species)
        proof=decision["ratite_stage_proof"]
        for name in ("manifest","producer","native_log"):
            raw=proof[name+"_text"].encode("utf-8")
            if not 0<len(raw)<=65536 or hashlib.sha256(raw).hexdigest()!=proof[name+"_sha256"]:return False
        m=json.loads(proof["manifest_text"]);producer=json.loads(proof["producer_text"])
        selected=[x for x in m["rows"] if x.get("sha256")==decision["candidate_sha256"]]
        if len(selected)!=1:return False
        row=selected[0];motion=row["native"];metric=motion["metrics"]
        a=stage.check_file(candidate,decision["candidate_sha256"],row["lod"],species)
        logs=proof["native_log_text"].splitlines()
        diagnostics=[json.loads(x) for x in logs if x.startswith("{")]
        profile_sha=reg.sha(reg.committed(stage.PROFILE_PATH,commit))
        return (decision.get("id")==batch_catalog.bird_asset_key(species) and decision.get("route")==ROUTE
            and m.get("schema")=="sea-ledger-ratite-stage-v1" and m.get("species")==species and m.get("status")=="REVIEW_HOLD"
            and m.get("source_sha256")==decision.get("source_sha256")==source(reg,species,commit)
            and m.get("profile_sha256")==profile_sha and m.get("native_runner_sha256")==reg.lane.TARGET43
            and sorted(x.get("lod") for x in m["rows"])==["mobile","pc"]
            and producer.get("schema")=="sea-ledger-ratite-family-candidate-v1" and producer.get("species")==species
            and producer.get("source_sha256")==m["source_sha256"] and producer.get("profile_sha256")==profile_sha
            and producer.get("sha256")==a["sha256"]==decision["candidate_sha256"] and producer.get("lod")==row["lod"]
            and row["receipt_sha256"]==proof["producer_sha256"] and motion["sha256"]==proof["native_log_sha256"]
            and producer.get("flightless") is True and producer.get("joints")==a["joints"]==stage.expected_joints(species)
            and producer.get("triangles")==a["triangles"] and set(producer.get("clips",[]))==stage.EXPECTED_MOTION
            and not a["measured_issues"] and proof.get("native_motion_approval") is False
            and diagnostics==[metric] and proof.get("motion_classification") in ("NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_GROUNDED_METRICS_PASS_DUMMY_RENDER_HOLD")
            and proof["motion_classification"]==ratite_motion_classification(motion,proof["native_log_text"])
            and str(metric.get("engine","")).startswith("4.3") and metric.get("grounded_only_exact") is True
            and metric.get("bones")==a["joints"] and metric.get("failures")==0 and len(metric.get("rows",[]))==7
            and {x.get("clip") for x in metric["rows"]}==stage.EXPECTED_MOTION and all(x.get("pass") is True for x in metric["rows"])
            and all(m.get(k) is False and producer.get(k) is False for k in ("visual_approval","native_render_verified","production_activation")))
    except (ValueError,OSError,TypeError,KeyError,IndexError,subprocess.SubprocessError):return False


def quadruped_receipt(reg,repo,inventory,folder,job,t):
    rel=job["stage_manifest"];sha_=job["stage_manifest_sha256"]
    a=next(x for x in t["artifacts"] if x["source_artifact"]==rel and x["sha256"]==sha_)
    if a["bytes"]>65536:raise ValueError("quadruped proof size cap")
    reg.visual.download(repo,a,inventory[a["name"]],folder/"quadruped_manifest.json")
def embedded_skin_sha(candidate):
    raw=candidate.read_bytes()
    size,tag=struct.unpack_from("<I4s",raw,12);doc=json.loads(raw[20:20+size]);at=20+size
    bs,bk=struct.unpack_from("<I4s",raw,at)
    if tag!=b"JSON" or bk!=b"BIN\x00" or at+8+bs!=len(raw):raise ValueError("invalid embedded texture GLB")
    images=[x for x in doc.get("images",[]) if x.get("name")=="Exact existing maker side-skin source" and x.get("mimeType")=="image/jpeg" and "uri" not in x]
    if len(images)!=1:raise ValueError("missing exact embedded side source JPEG")
    view=doc["bufferViews"][images[0]["bufferView"]];offset=view.get("byteOffset",0);n=view["byteLength"]
    if view.get("buffer",0)!=0 or not 0<n<=bs-offset:raise ValueError("invalid exact embedded side source bounds")
    return hashlib.sha256(raw[at+8+offset:at+8+offset+n]).hexdigest()
def quadruped_animation_alias(raw,old,new):
    """Reversible GLB JSON-name-only correction. The binary chunk and all
    animation sampler/channel entries remain byte-identical."""
    if {old,new}!={"sit_loop","sit_rest_loop"} or len(raw)<28 or struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):raise ValueError("unsupported exact animation alias")
    size,tag=struct.unpack_from("<I4s",raw,12);at=20+size
    if tag!=b"JSON" or at+8>len(raw):raise ValueError("invalid GLB JSON chunk")
    bs,bk=struct.unpack_from("<I4s",raw,at)
    if bk!=b"BIN\x00" or at+8+bs!=len(raw):raise ValueError("invalid exact GLB binary")
    body=raw[20:at].rstrip(b" ");doc=json.loads(body)
    animations=doc["animations"];names=[x["name"] for x in animations]
    if len(names)!=len(set(names)) or names.count(old)!=1 or new in names or "sit" not in names or "sit_rest" in names:raise ValueError("exact sit animation collision contract mismatch")
    old_token=('"name":"'+old+'"').encode();new_token=('"name":"'+new+'"').encode()
    if body.count(old_token)!=1:raise ValueError("animation name metadata not unique")
    changed=body.replace(old_token,new_token,1)
    expected=json.loads(body);expected["animations"][names.index(old)]["name"]=new
    if json.loads(changed)!=expected:raise ValueError("animation alias modifies other GLB metadata")
    result=changed+b" "*(-len(changed)%4);binchunk=raw[at:]
    out=struct.pack("<4sII",b"glTF",2,20+len(result)+len(binchunk))+struct.pack("<I4s",len(result),b"JSON")+result+binchunk
    return out,hashlib.sha256(binchunk).hexdigest()
def quadruped_alias_proof(before,after):
    check,binsha=quadruped_animation_alias(before,"sit_loop","sit_rest_loop")
    inverse,backsha=quadruped_animation_alias(after,"sit_rest_loop","sit_loop")
    if check!=after or inverse!=before or binsha!=backsha:raise ValueError("quadruped alias is not exact reversible metadata")
    return {"schema":"sea-ledger-quadruped-import-alias-v1","before_sha256":hashlib.sha256(before).hexdigest(),
            "after_sha256":hashlib.sha256(after).hexdigest(),"binary_chunk_sha256":binsha,
            "original_name":"sit_loop","alias_name":"sit_rest_loop","metadata_only":True,"motion_approval":False,"visual_approval":False,"production_activation":False}
def equid_expected_open(reg,species,commit,m,actual):
    # Exact source-specific measured fixture, not a general boundary allowance.
    # Source, skin, before/after repair and every actual primitive must match.
    if species!="mule" or not batch_catalog.land_custom_receipt(species):return False
    d=reg.native.read_json(reg.committed("tools/beasts/evidence/equid_mule_fixture_receipt.json",commit))
    obs=d["actual_manifest"];row=obs["rows"][0]
    return (d.get("schema")=="sea-ledger-equid-fixture-observation-v1" and obs.get("species")==species
        and obs.get("source_sha256")==m.get("source_sha256") and obs.get("source_skin_sha256")==m.get("source_skin_sha256")
        and m.get("body_index_repair")==obs.get("body_index_repair")
        and actual["topology"]==row["topology"] and actual["triangles"]==row["triangles"]
        and actual["joints"]==row["joints"] and actual["clips"]==row["clips"]
        and actual["topology"]["welded_boundary_edges"]==112
        and all(obs.get(k) is False for k in ("visual_approval","native_render_verified","production_activation")))
def camelid_expected_open(reg,species,commit,m,actual):
    if species!="camel" or batch_catalog.LAND_SPECIALISTS.get(species)!=("beasts","camelid_family_stage"):return False
    stage=batch_catalog.family_stage(species);p=stage.PROFILES[species]
    d=reg.native.read_json(reg.committed(p["repair_observation"],commit));repair=m.get("source_sliver_repair",{})
    obs=d.get("actual_repaired",{});top=actual["topology"]
    keys=("schema","species","baseline_sha256","candidate_sha256","normalized_source_sha256","source_metadata_sha256","faces_added","body_boundary_before","body_boundary_after","body_nonmanifold_before","body_nonmanifold_after","old_buffer_prefix_byte_identical","all_original_vertex_attributes_preserved","source_side_pixels_changed","orthogonal_projection_pixels_changed_2048")
    return (d.get("schema")=="sea-ledger-source-surface-sliver-repair-v1" and d.get("species")==species
        and d.get("source_original_sha256")==m.get("source_sha256")==p["source_sha256"]
        and m.get("baseline_sha256")==d.get("baseline_sha256")==p["baseline_sha256"]
        and actual["sha256"]==d.get("candidate_sha256")==p["candidate_sha256"]
        and m.get("source_skin_sha256")==p["source_skin_sha256"] and m.get("source_metadata_sha256")==p["source_metadata_sha256"]
        and hashlib.sha256((json.dumps(repair,indent=2)+"\n").encode()).hexdigest()==m.get("source_sliver_repair_sha256")
        and all(repair.get(k)==d.get(k) for k in keys)
        and repair.get("body_boundary_before")==6 and repair.get("body_boundary_after")==0
        and repair.get("old_buffer_prefix_byte_identical") is True and repair.get("all_original_vertex_attributes_preserved") is True
        and repair.get("source_side_pixels_changed")==0 and repair.get("orthogonal_projection_pixels_changed_2048")==[0,0,0]
        and obs.get("parts")==p["known_parts"] and obs.get("actual_final_paired_pad_sections")==obs.get("actual_final_paired_pad_total")==36
        and actual["triangles"]==p["triangles"]==11696 and actual["joints"]==p["joints"]==39
        and actual["clips"]==p["required_clips"] and top["welded_boundary_edges"]==112
        and not any(top[k] for k in ("welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))
        and len(top["primitives"])==len(p["known_parts"])
        and all(q["mesh"]==k["mesh"] and q["triangles"]==k["triangles"] and q["welded_boundary_edges"]==k["boundary"] and not any(q[z] for z in ("welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")) for q,k in zip(top["primitives"],p["known_parts"]))
        and all(d.get(k) is False and repair.get(k) is False for k in ("visual_approval","native_render_verified","production_activation")))

def llama_attachment_proof(reg,species,commit,m,actual,candidate):
    if species!="llama" or batch_catalog.LAND_SPECIALISTS.get(species)!=("beasts","llama_camelid_stage"):return False
    stage=batch_catalog.family_stage(species);repair=m.get("source_ear_seating",{})
    observed=reg.native.read_json(reg.committed("tools/beasts/evidence/llama_ear_seating_observation.json",commit))
    if (m.get("source_sha256")!=stage.SOURCE_SHA or m.get("baseline_sha256")!=stage.BASE
        or actual["sha256"]!=stage.CANDIDATE or m.get("source_skin_sha256")!=stage.SKIN or m.get("source_metadata_sha256")!=stage.METADATA
        or hashlib.sha256((json.dumps(repair,indent=2)+"\n").encode()).hexdigest()!=m.get("source_ear_seating_sha256")):return False
    # The exact existing source-specific validator rechecks actual candidate,
    # source-supported ear seating, all authored-frame attachments and topology.
    measured=stage.validate_review(candidate,repair)
    return measured==actual and observed.get("candidate_sha256")==stage.CANDIDATE and observed.get("baseline_sha256")==stage.BASE

def quadruped_alias_required(m):
    rows=m.get("rows",[])
    return len(rows)==1 and {"sit","sit_loop"}.issubset(rows[0].get("clips",[]))
def quadruped_proof_ok(reg,species,commit,candidate,decision):
    try:
        proof=decision["quadruped_stage_proof"];raw=proof["manifest_json"]
        if len(raw.encode())>65536 or hashlib.sha256(raw.encode()).hexdigest()!=proof["manifest_sha256"]:return False
        m=json.loads(raw);r=m["rows"][0];actual=reg.native.actual_glb(candidate)
        alias=decision.get("quadruped_import_alias");original_sha=actual["sha256"];expected_clips=r["clips"]
        if alias is not None:
            if species not in LAND_ROUTES or not quadruped_alias_required(m):return False
            after=candidate.read_bytes();before,_=quadruped_animation_alias(after,"sit_rest_loop","sit_loop")
            if alias!=quadruped_alias_proof(before,after):return False
            original_sha=alias["before_sha256"];expected_clips=["sit_rest_loop" if x=="sit_loop" else x for x in expected_clips]
        stage=batch_catalog.family_stage(species);motion=m.get("native_motion_proof") or {};metric=motion.get("metrics") or {}
        equid=m.get("schema")=="sea-ledger-equid-family-producer-v1"
        camelid=m.get("schema")=="sea-ledger-camelid-source-producer-v1"
        llama=m.get("schema")=="sea-ledger-llama-camelid-source-producer-v1"
        repair=m.get("body_index_repair",{})
        if repair.get("status")=="NO_BODY_REPAIR_NEEDED" and (repair.get("removed_opposite_duplicate_pairs")!=[] or repair.get("filled_micro_triangle_loops")!=[]):return False
        open_proof=(llama_attachment_proof(reg,species,commit,m,actual,candidate) if llama else camelid_expected_open(reg,species,commit,m,actual) if camelid else equid_expected_open(reg,species,commit,m,actual) if equid else (m.get("intended_open_nonbody_proof") is True and stage.intended_open_layout(species,m["source_sha256"],actual,repair,m["source_skin_sha256"])))
        return (species in LAND_ROUTES and m["species"]==species and decision["id"]==batch_catalog.land_asset_key(species)
            and decision["route"]==ROUTE and m["schema"] in ("sea-ledger-quadruped-family-producer-v1","sea-ledger-equid-family-producer-v1","sea-ledger-camelid-source-producer-v1","sea-ledger-llama-camelid-source-producer-v1") and m["status"]=="REVIEW_HOLD"
            and len(m["rows"])==1 and r["lod"]=="mobile" and m["single_all_device_lod"] is True and m["source_texture_embedded"] is True
            and m["source_sha256"]==decision["source_sha256"]==source(reg,species,commit)
            and r["candidate_sha256"]==original_sha and actual["sha256"]==decision["candidate_sha256"] and r["topology"]==actual["topology"]
            and expected_clips==actual["clips"]
            and m["source_skin_sha256"]==embedded_skin_sha(candidate)
            and open_proof
            and m["native_runner_sha256"]==reg.lane.TARGET43 and m["technical_status"] in (("NATIVE43_MOTION_METRICS_PASS","NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD") if equid or camelid or llama else ("NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD"))
            and motion.get("exit_code")==0 and metric.get("bones")==actual["joints"] and metric.get("failures")==0
            and len(metric.get("rows",[]))==4 and all(x.get("pass") is True for x in metric["rows"])
            and re.fullmatch(r"[0-9a-f]{64}",motion.get("sha256","")) is not None
            and all(m.get(k) is False for k in ("visual_approval","native_render_verified","production_activation"))
            and all(decision.get(k) is False for k in ("visual_approval","production_activation")))
    except (ValueError,OSError,TypeError,KeyError,IndexError,struct.error,subprocess.SubprocessError):return False


TERN_CLIPS={"Idle":1,"Walk":2,"Run":2,"Peck":1,"Alert":1,"Fly_Takeoff":2,"Fly_Flap":2,"Fly_Glide":2,"Fly_Land":2,"Flee_Start":2}
TERN_LOOPS={"Idle","Walk","Run","Fly_Flap","Fly_Glide"}

def tern_route(species):
    return batch_catalog.BIRD_SPECIALISTS.get(species)==("birds","tern_seabird_stage") and species=="tern"

def tern_motion_classification(motion,log):
    """Exact wing/foot motion measurements, not rendered or flight realism approval."""
    try:
        lines=log.splitlines();reports=[(i,json.loads(x)) for i,x in enumerate(lines) if x.startswith("{")]
        if len(reports)!=1 or reports[0][1]!=motion.get("metrics"):return None
        at,m=reports[0];rows=m.get("rows",[])
        finite=lambda x:type(x) in (int,float) and math.isfinite(x)
        if (not lines or not lines[0].startswith("Godot Engine v4.3.stable.official.77dcf97d8") or not str(m.get("engine","")).startswith("4.3")
            or motion.get("native_render_verified") is not False or m.get("bones")!=39 or m.get("failures")!=0
            or len(rows)!=10 or {x.get("clip") for x in rows}!=set(TERN_CLIPS)
            or not finite(m.get("deployed_wing_span_m")) or m["deployed_wing_span_m"]<.20):return None
        for x in rows:
            clip=x["clip"];a=x["minimum_motion"];b=x["max_step_m"];c=x["seam_m"]
            if (x.get("pass") is not True or x.get("driven_bones")!=TERN_CLIPS[clip] or not all(finite(q) for q in (a,b,c))
                or min(a,b,c)<0 or (a<=.00005 and clip!="Fly_Glide") or b>=.035 or (clip in TERN_LOOPS and c>=.001)):return None
        errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
        if not errors and motion.get("status")=="NATIVE43_TECHNICAL_MOTION_PASS":return "NATIVE43_TECHNICAL_MOTION_PASS"
        if (motion.get("status")=="HOLD_NATIVE_MOTION" and errors
            and all(i>at and lines[i].strip()=='ERROR: Parameter "m" is null.' and i+1<len(lines)
                and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)):
            return "NATIVE43_MEASURED_MOTION_PASS_DUMMY_RENDER_HOLD"
        return None
    except (ValueError,TypeError,KeyError):return None

def tern_receipts(reg,repo,inventory,folder,job,t,candidate):
    if job.get("recipe_family")!="tern_seabird_source":raise ValueError("exact tern producer required")
    def fetch(rel,digest,name):
        matches=[x for x in t["artifacts"] if x["source_artifact"]==rel and x["sha256"]==digest]
        if len(matches)!=1 or not 0<matches[0]["bytes"]<=65536:raise ValueError("exact tern retained proof absent")
        reg.visual.download(repo,matches[0],inventory[matches[0]["name"]],folder/name)
    manifest=job["stage_manifest"];fetch(manifest,job["stage_manifest_sha256"],"tern_manifest.json")
    m=reg.native.read_json(folder/"tern_manifest.json");rows=[x for x in m["rows"] if x.get("sha256")==candidate["sha256"]]
    if len(rows)!=1:raise ValueError("exact tern candidate row absent")
    row=rows[0];parent=Path(manifest).parent
    if candidate.get("source_artifact")!=str(parent/row["candidate"]):raise ValueError("exact tern candidate path changed")
    fetch(str(parent/row["receipt"]),row["receipt_sha256"],"tern_producer.json")
    motion=row["native"]
    if not motion.get("artifact") or not motion.get("sha256"):raise ValueError("tern target4.3 motion proof absent")
    fetch(str(parent/motion["artifact"]),motion["sha256"],"tern_native.log")
    if tern_motion_classification(motion,(folder/"tern_native.log").read_text()) is None:raise ValueError("tern exact target4.3 motion HOLD")

def tern_proof(reg,folder,job,t,candidate):
    paths={"manifest":folder/"tern_manifest.json","producer":folder/"tern_producer.json","native_log":folder/"tern_native.log"};values={"native_motion_approval":False}
    for name,path in paths.items():
        raw=path.read_bytes();digest=hashlib.sha256(raw).hexdigest()
        if not 0<len(raw)<=65536 or not any(x["sha256"]==digest and x["source_artifact"].startswith(str(Path(job["stage_manifest"]).parent)+"/") for x in t["artifacts"]):raise ValueError("tern exact proof identity")
        values[name+"_text"]=raw.decode("utf-8");values[name+"_sha256"]=digest
    if values["manifest_sha256"]!=job["stage_manifest_sha256"]:raise ValueError("tern manifest digest changed")
    m=json.loads(values["manifest_text"]);rows=[x for x in m["rows"] if x.get("sha256")==candidate["sha256"]]
    if len(rows)!=1:raise ValueError("tern exact selected proof absent")
    values["motion_classification"]=tern_motion_classification(rows[0]["native"],values["native_log_text"])
    if values["motion_classification"] is None:raise ValueError("tern measured motion HOLD")
    return values

def tern_proof_ok(reg,species,commit,candidate,decision):
    try:
        if not tern_route(species):return False
        stage=batch_catalog.family_stage(species);proof=decision["tern_stage_proof"]
        for name in ("manifest","producer","native_log"):
            raw=proof[name+"_text"].encode("utf-8")
            if not 0<len(raw)<=65536 or hashlib.sha256(raw).hexdigest()!=proof[name+"_sha256"]:return False
        m=json.loads(proof["manifest_text"]);p=json.loads(proof["producer_text"])
        selected=[x for x in m["rows"] if x.get("sha256")==decision["candidate_sha256"]]
        if len(selected)!=1:return False
        row=selected[0];motion=row["native"];profile=reg.committed(stage.PROFILE_PATH,commit);profile_sha=reg.sha(profile)
        src=reg.committed(batch_catalog.bird_source_path(species),commit);sha=source(reg,species,commit)
        a=reg.native.check_bird_file(candidate,decision["candidate_sha256"],row["lod"])
        quality=stage.source_fit(candidate,src,row["lod"])
        return (decision.get("id")==batch_catalog.bird_asset_key(species) and decision.get("route")==ROUTE
            and m.get("schema")=="sea-ledger-tern-seabird-stage-v1" and m.get("species")==species and m.get("status")=="REVIEW_HOLD"
            and m.get("source_sha256")==decision.get("source_sha256")==sha and m.get("profile_sha256")==profile_sha
            and m.get("native_runner_sha256")==reg.lane.TARGET43 and sorted(x.get("lod") for x in m["rows"])==["mobile","pc"]
            and p.get("schema")=="sea-ledger-tern-seabird-candidate-v1" and p.get("species")==species and p.get("lod")==row["lod"] and p.get("status")=="REVIEW_HOLD"
            and p.get("source_sha256")==sha and p.get("profile_sha256")==profile_sha
            and p.get("sha256")==a["sha256"]==decision["candidate_sha256"] and p.get("joints")==a["joints"]==39
            and p.get("triangles")==a["triangles"]==quality["triangles"] and p.get("bytes")==a["bytes"]
            and set(p.get("clips",[]))==set(a["clips"])==set(quality["clips"])==set(TERN_CLIPS)
            and p.get("webbed_digits")==3 and p.get("forked_tail_branches")==2 and p.get("source_panels")==stage.PROFILES[species]["component_bounds"]
            and row["receipt_sha256"]==proof["producer_sha256"] and motion["sha256"]==proof["native_log_sha256"]
            and quality==row["quality"] and not a["measured_issues"] and proof.get("native_motion_approval") is False
            and proof["motion_classification"]==tern_motion_classification(motion,proof["native_log_text"]) and proof["motion_classification"] is not None
            and all(m.get(k) is False and p.get(k) is False for k in ("visual_approval","native_render_verified","production_activation")))
    except (ImportError,ValueError,OSError,KeyError,TypeError,IndexError,subprocess.SubprocessError):return False

def prepare(reg,d,out,repo,inventory,registry,*,include_categories=True):
    jobs=[];seen=set();reserved=0
    for row in d["rows"]:
        if len(jobs)>=MAX_ASSET_BATCH:break
        sp=row["species"]
        if sp not in ASSET_ROUTES or sp in seen or ASSET_ROUTES[sp] in registry["models"]:continue
        path=asset_path(sp)
        if reg.lane.git("ls-tree",d["source_commit"],"--","godot-games/sea-ledger/"+path):continue
        item=inventory.get(row["terminal_name"])
        if not item:continue
        folder=out/sp
        if folder.exists():continue
        folder.mkdir();selected_lod="unknown"
        try:
            if source(reg,sp,d["source_commit"])!=row["source_sha256"]:raise ValueError("current original changed")
            t=reg.visual.remote_json(repo,item,folder/"terminal.json")
            if (not reg.lane.terminal_valid(row,folder/"terminal.json") or t["status"]!="REVIEW_HOLD"
                or any(not reg.lane.matches_remote(inventory.get(a["name"],{}),a) for a in t["artifacts"])):
                raise ValueError("verified exact native candidate terminal required")
            a=next(a for a in t["artifacts"] if a["sha256"]==t["job_receipt_sha256"])
            reg.visual.download(repo,a,inventory[a["name"]],folder/"job.json")
            j=reg.native.read_json(folder/"job.json");candidate=choose(reg,j,t)
            if ratite_route(sp) or penguin_route(sp) or peafowl_route(sp) or tern_route(sp):
                selected=[x.get("lod") for x in j.get("outputs",[]) if x.get("sha256")==candidate.get("sha256")]
                if len(selected)==1 and selected[0] in ("pc","mobile"):selected_lod=selected[0]
            if candidate["bytes"]>reg.lane.MAX_BLOB:raise ValueError("asset candidate cap")
            if reserved+candidate["bytes"]>MAX_ASSET_BATCH_BYTES:continue
            reg.visual.download(repo,candidate,inventory[candidate["name"]],folder/"candidate.glb")
            if sp in WATERFOWL and j.get("recipe_family")=="waterfowl_source":waterfowl_receipts(reg,repo,inventory,folder,j,t,candidate)
            if ratite_route(sp):ratite_receipts(reg,repo,inventory,folder,j,t,candidate)
            if penguin_route(sp):penguin_receipts(reg,repo,inventory,folder,j,t,candidate)
            if peafowl_route(sp):peafowl_receipts(reg,repo,inventory,folder,j,t,candidate)
            if tern_route(sp):tern_receipts(reg,repo,inventory,folder,j,t,candidate)
            if sp in LAND_ROUTES and j.get("recipe_family") in ("quadruped_existing_beast","equid_existing_beast","camelid_padded_source","llama_camelid_source"):quadruped_receipt(reg,repo,inventory,folder,j,t)
            jobs.append({"species":sp,"route":ROUTE,"row":row,"terminal_sha256":reg.sha(folder/"terminal.json"),
                    "candidate_sha256":candidate["sha256"]});seen.add(sp);reserved+=candidate["bytes"]
        except (ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError) as e:
            if ratite_route(sp) or penguin_route(sp) or tern_route(sp):
                # Controlled receipt/proof error text; never dump raw HTTP or environment.
                reason=str(e)[:650] if isinstance(e,(ValueError,KeyError,TypeError)) else type(e).__name__
                print("Source bird registration HOLD species="+sp+" lod="+selected_lod+" reason="+reason,file=sys.stderr)
            continue
    if include_categories and len(jobs)<MAX_ASSET_BATCH:
        good=prepare_goods(reg,d,out,repo,inventory,registry,MAX_ASSET_BATCH_BYTES-reserved)
        if good:jobs.append(good)
        elif len(jobs)<MAX_ASSET_BATCH:
            closed=prepare_container(reg,d,out,repo,inventory,registry,MAX_ASSET_BATCH_BYTES-reserved)
            if closed:jobs.append(closed)
            elif len(jobs)<MAX_ASSET_BATCH:
                for good_id in (FEATHER,VANILLA,CLOVES,TRAY,JEWELRY):
                    if len(jobs)>=MAX_ASSET_BATCH:break
                    static_job=prepare_feather(reg,d,out,repo,inventory,registry,MAX_ASSET_BATCH_BYTES-reserved,good_id)
                    if static_job:jobs.append(static_job);reserved+=(out/good_id/"candidate.glb").stat().st_size
    return jobs


def geometry(reg,candidate):
    a=reg.native.actual_glb(candidate);top=a["topology"]
    if (not 0<a["triangles"]<=30000 or a["bytes"]>reg.lane.MAX_BLOB
        or any(top[k] for k in ("welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))):
        raise ValueError("authored asset geometry is technically invalid or outside budget")
    # Open boundaries are retained diagnostic information, not visual approval.
    return {k:a[k] for k in ("sha256","bytes","triangles","joints","clips","topology")}


def registry_row(species,decision,proof_hash):
    return {"asset":asset_name(species),"route":ROUTE,"status":STATUS,
            "candidate_sha256":decision["candidate_sha256"],"source_sha256":decision["source_sha256"],
            "registration_proof_sha256":proof_hash,"visual_approval":False,"production_activation":False,
            **({"canonical_bird_slot":decision["canonical_bird_slot"]} if "canonical_bird_slot" in decision else {})}


def proof_ok(reg,r,id,candidate_sha):
    return (r.get("schema")=="sea-ledger-registration-runtime-proof-v1" and r.get("engine_sha256")==reg.lane.TARGET43
        and r.get("id")==id and r.get("candidate_sha256")==candidate_sha and r.get("actual_godot_load") is True
        and r.get("actual_consumer_route") is False and r.get("asset_review_inactive") is True
        and all(r.get(k) is True for k in ("discovered_gate","existing_fishing_preserved","unsupported_registration_refused")))


def stage(reg,j,plan_path,out,commit,registry):
    sp=j["species"];id=ASSET_ROUTES[sp];folder=plan_path.parent/sp
    if sp in (GOOD,OIL,*STATIC_GOODS):
        if id in registry["models"] or reg.lane.git("ls-tree",commit,"--","godot-games/sea-ledger/"+asset_path(sp)):
            raise ValueError("existing registration preserved")
        p=folder/"candidate.glb";decision=(goods_decision(reg,j,folder,commit) if sp==GOOD else container_decision(reg,j,folder,commit) if sp==OIL else feather_decision(reg,j,folder,commit,sp))
    else:
        row=j["row"];t=reg.native.read_json(folder/"terminal.json");job=reg.native.read_json(folder/"job.json")
        p=folder/"candidate.glb";source_sha=source(reg,sp,commit)
        if (row["species"]!=sp or row["source_sha256"]!=source_sha or not reg.lane.terminal_valid(row,folder/"terminal.json")
            or t["status"]!="REVIEW_HOLD" or reg.sha(folder/"terminal.json")!=j["terminal_sha256"]
            or reg.sha(folder/"job.json")!=t["job_receipt_sha256"] or job.get("reference_sha256")!=source_sha
            or any(job.get(k) is not False for k in ("production_activation","visual_approval"))
            or choose(reg,job,t)["sha256"]!=j["candidate_sha256"] or reg.sha(p)!=j["candidate_sha256"]):
            raise ValueError("exact asset intake identity mismatch")
        if id in registry["models"] or reg.lane.git("ls-tree",commit,"--","godot-games/sea-ledger/"+asset_path(sp)):
            raise ValueError("existing registration or review model preserved")
        side_sha=None
        if sp in FUSIFORM:
            _,receipt,_=source_paths(reg,sp,commit)
            side_sha=side_source(reg,sp,commit,reg.native.read_json(reg.committed(receipt,commit)))
            if job.get("side_source_sha256")!=side_sha:raise ValueError("native dual-source side lineage changed")
        metrics=geometry(reg,p)
        decision={"status":"ASSET_TECHNICAL_IMPORT_CANDIDATE_READY","route":ROUTE,"id":id,"candidate_sha256":reg.sha(p),
                  "source_sha256":source_sha,"native_key":row["key"],"native_job_receipt_sha256":t["job_receipt_sha256"],
                  "native_terminal_sha256":j["terminal_sha256"],"metrics":metrics,**({"side_source_sha256":side_sha} if side_sha else {}),
                  "visual_approval":False,"production_activation":False}
    if sp in BIRD_ROUTES:decision["canonical_bird_slot"]=bird_slot(reg,sp,commit)
    if tern_route(sp):
        decision["tern_stage_proof"]=tern_proof(reg,folder,job,t,choose(reg,job,t))
        if not tern_proof_ok(reg,sp,commit,p,decision):raise ValueError("exact tern native source/fit/attachment proof HOLD")
    if peafowl_route(sp):
        decision["peafowl_stage_proof"]=peafowl_proof(reg,folder,job,t,choose(reg,job,t))
        if not peafowl_proof_ok(reg,sp,commit,p,decision):raise ValueError("exact peafowl native source/fit/train proof HOLD")
    if penguin_route(sp):
        decision["penguin_stage_proof"]=penguin_proof(reg,folder,job,t,choose(reg,job,t))
        if not penguin_proof_ok(reg,sp,commit,p,decision):raise ValueError("exact penguin native source/fit/swim proof HOLD")
    if ratite_route(sp):
        decision["ratite_stage_proof"]=ratite_proof(reg,folder,job,t,choose(reg,job,t))
        if not ratite_proof_ok(reg,sp,commit,p,decision):raise ValueError("exact ratite grounded-only source and target4.3 motion proof HOLD")
    binding=marine_card_binding(sp)
    if binding is not None:decision["canonical_marine_card_binding"]=binding
    if sp in WATERFOWL and job.get("recipe_family")=="waterfowl_source":
        decision["waterfowl_open_surface"]=waterfowl_open_surface_evidence(reg,sp,commit,job,t,folder,choose(reg,job,t))
    if sp in LAND_ROUTES:
        mp=folder/"quadruped_manifest.json";m=reg.native.read_json(mp)
        if reg.sha(mp)!=job["stage_manifest_sha256"] or not any(x["source_artifact"]==job["stage_manifest"] and x["sha256"]==reg.sha(mp) for x in t["artifacts"]):raise ValueError("exact quadruped manifest changed")
        if not any(x["sha256"]==m["source_skin_sha256"] and x["source_artifact"].endswith("/legacy/"+sp+"_skin.jpg") for x in t["artifacts"]):raise ValueError("exact legacy side texture proof absent")
        if not any(x["sha256"]==m["native_motion_proof"]["sha256"] and x["source_artifact"]==str(Path(job["stage_manifest"]).parent/m["native_motion_proof"]["artifact"]) for x in t["artifacts"]):raise ValueError("exact 4.3 quadruped motion proof absent")
        if sp=="camel" and job.get("recipe_family")=="camelid_padded_source":
            required=[(str(Path(job["stage_manifest"]).parent/"source_sliver_repair.json"),m["source_sliver_repair_sha256"]),(str(Path(job["stage_manifest"]).parent/"baseline/camel_original.glb"),m["baseline_sha256"])]
            if any(not any(x["source_artifact"]==rel and x["sha256"]==sha for x in t["artifacts"]) for rel,sha in required):raise ValueError("exact camel baseline/repair proof absent")
        if sp=="llama" and job.get("recipe_family")=="llama_camelid_source":
            required=[(str(Path(job["stage_manifest"]).parent/"source_ear_seating.json"),m["source_ear_seating_sha256"]),(str(Path(job["stage_manifest"]).parent/"baseline/llama_original.glb"),m["baseline_sha256"])]
            if any(not any(x["source_artifact"]==rel and x["sha256"]==sha for x in t["artifacts"]) for rel,sha in required):raise ValueError("exact llama baseline/attachment proof absent")
        decision["quadruped_stage_proof"]={"manifest_sha256":reg.sha(mp),"manifest_json":mp.read_text(),"single_all_device_lod":True,"visual_approval":False,"motion_approval":False}
        if not quadruped_proof_ok(reg,sp,commit,p,decision):raise ValueError("quadruped exact source/body/expected open parts or target4.3 metrics HOLD")
        if quadruped_alias_required(m):
            # Exact observed target 4.3 editor importer strips _loop and
            # collided with the distinct sit clip. Do not rerun the maker.
            before=p.read_bytes();after,_=quadruped_animation_alias(before,"sit_loop","sit_rest_loop")
            alias=quadruped_alias_proof(before,after);fixed=folder/"candidate_import_alias.glb"
            with fixed.open("xb") as f:f.write(after)
            decision.update(quadruped_import_alias=alias,candidate_sha256=reg.sha(fixed),metrics=geometry(reg,fixed));p=fixed
            if not quadruped_proof_ok(reg,sp,commit,p,decision):raise ValueError("exact quadruped alias proof changed")
    test=json.loads(json.dumps(registry));test["models"][id]=registry_row(sp,decision,"0"*64)
    runtime=reg.runtime_probe(p,id,test,out/"runtime_fixture",commit,asset_only=True,material_proof=decision if sp==GOOD or "waterfowl_open_surface" in decision or sp in LAND_ROUTES else None)
    if not proof_ok(reg,runtime,id,decision["candidate_sha256"]) or ("quadruped_import_alias" in decision and runtime.get("quadruped_import_alias_verified") is not True):raise ValueError("asset-only native proof missing")
    dest=out/"candidate_stage";dest.mkdir()
    reg.lane.dump(dest/"registration_proof.json",{"schema":reg.SCHEMA,"source_commit":commit,"decision":decision,
        "runtime_proof":runtime,"production_activation":False})
    ph=reg.sha(dest/"registration_proof.json");test["models"][id]=registry_row(sp,decision,ph)
    (dest/"native_knowledge_models.json").write_text(json.dumps(test,indent=2,sort_keys=True)+"\n")
    model=asset_name(sp)+".glb";shutil.copyfile(p,dest/model)
    m={"schema":"sea-ledger-native-registration-stage-v1","source_commit":commit,"id":id,"route":ROUTE,
       "status":"STAGED_PR_ONLY","files":[{"local":model,"path":asset_path(sp),"sha256":decision["candidate_sha256"]},
        {"local":"native_knowledge_models.json","path":reg.REGISTRY,"sha256":reg.sha(dest/"native_knowledge_models.json")},
        {"local":"registration_proof.json","path":"tools/registration_evidence/"+id+"_"+ph+".json","sha256":ph}],
       "direct_main_write":False,"production_activation":False,"scope":scope(reg,sp,commit)}
    reg.lane.dump(dest/"registration_manifest.json",m)
    return {"species":sp,"status":"STAGED_PR_ONLY","route":ROUTE,"manifest":"candidate_stage/registration_manifest.json"}


def verify_item(reg,stage,current,m,proof_local):
    sp=next((s for s,i in ASSET_ROUTES.items() if i==m.get("id")),None)
    if (sp is None or m.get("schema")!="sea-ledger-native-registration-stage-v1" or m.get("status")!="STAGED_PR_ONLY"
        or m.get("route")!=ROUTE or m.get("direct_main_write") is not False or m.get("production_activation") is not False
        or not re.fullmatch(r"[0-9a-f]{40}",m.get("source_commit",""))
        or current!=reg.lane.git("rev-parse","HEAD") or m.get("scope")!=scope(reg,sp,current)):
        raise ValueError("exact asset-only publish scope changed")
    proof_path=reg.native.within(stage,proof_local);proof=reg.native.read_json(proof_path);decision=proof["decision"];runtime=proof["runtime_proof"]
    ph=reg.sha(proof_path);model=asset_name(sp)+".glb";p=reg.native.within(stage,model)
    if (proof.get("schema")!=reg.SCHEMA or proof.get("source_commit")!=m["source_commit"] or proof.get("production_activation") is not False
        or decision.get("status")!="ASSET_TECHNICAL_IMPORT_CANDIDATE_READY" or decision.get("route")!=ROUTE or decision.get("id")!=m["id"]
        or decision.get("visual_approval") is not False or decision.get("production_activation") is not False
        or any(not re.fullmatch(r"[0-9a-f]{64}",decision.get(k,"")) for k in ("native_key","native_job_receipt_sha256","native_terminal_sha256"))
        or decision.get("source_sha256")!=source(reg,sp,current) or decision.get("candidate_sha256")!=reg.sha(p)
        or decision.get("metrics")!=geometry(reg,p) or not proof_ok(reg,runtime,m["id"],reg.sha(p))):
        raise ValueError("asset-only technical proof changed")
    if sp in FUSIFORM:
        _,receipt,_=source_paths(reg,sp,current)
        if decision.get("side_source_sha256")!=side_source(reg,sp,current,reg.native.read_json(reg.committed(receipt,current))):raise ValueError("staged dual-source lineage changed")
    if sp in BIRD_ROUTES and decision.get("canonical_bird_slot")!=bird_slot(reg,sp,current):raise ValueError("canonical bird slot changed")
    if tern_route(sp) and not tern_proof_ok(reg,sp,current,p,decision):raise ValueError("exact staged tern source/fit/attachment proof changed")
    if peafowl_route(sp) and not peafowl_proof_ok(reg,sp,current,p,decision):raise ValueError("exact staged peafowl source/fit/train proof changed")
    if penguin_route(sp) and not penguin_proof_ok(reg,sp,current,p,decision):raise ValueError("exact staged penguin source/fit/swim proof changed")
    if ratite_route(sp) and not ratite_proof_ok(reg,sp,current,p,decision):raise ValueError("exact staged ratite ground-only proof changed")
    binding=marine_card_binding(sp)
    if binding is not None and decision.get("canonical_marine_card_binding")!=binding:raise ValueError("canonical marine card/model binding changed")
    if (runtime.get("generated_optional_lod_diagnostic") or {}).get("intentional_waterfowl_feather_surfaces") is True and not waterfowl_open_surface_ok(reg,m["id"],current,reg.native.actual_glb(p),decision):raise ValueError("staged waterfowl boundary proof changed")
    if sp in LAND_ROUTES:
        qm=json.loads(decision["quadruped_stage_proof"]["manifest_json"])
        if not quadruped_proof_ok(reg,sp,current,p,decision) or (quadruped_alias_required(qm) and (not decision.get("quadruped_import_alias") or runtime.get("quadruped_import_alias_verified") is not True)):
            raise ValueError("staged quadruped proof changed")
    if sp in STATIC_GOODS and not feather_proof_ok(reg,current,p,decision,sp):raise ValueError("exact staged feather source/depth/static proof changed")
    if sp==OIL:
        adapter,identity=container_identity(reg,current)
        raw=decision.get("profile_receipt_text","").encode("utf-8")
        if (decision.get("recipe_family")!=adapter.KIND or decision.get("geometry_unchanged") is not False or not 0<len(raw)<=65536
            or hashlib.sha256(raw).hexdigest()!=decision.get("profile_receipt_sha256") or any(decision.get(k)!=identity[k] for k in ("slot_scope_sha256","source_reference_sha256","source_receipt_sha256"))
            or [x["sha256"] for x in json.loads(raw).get("outputs",[]) if x.get("variant")=="mobile"]!=[decision.get("retained_mobile_candidate_sha256")]):
            raise ValueError("exact staged container source proof changed")
        adapter.validate_profile(p,raw,reg.committed(adapter.OBSERVATION,current),"pc")
    if sp==GOOD:
        _,identity=goods_identity(reg,current)
        if (decision.get("recipe_family")!="goods_profile" or decision.get("slot_scope_sha256")!=identity["slot_scope_sha256"]
            or not re.fullmatch(r"[0-9a-f]{64}",decision.get("profile_receipt_sha256",""))
            or decision["metrics"]["joints"] or decision["metrics"]["clips"] or decision["metrics"]["triangles"]>12000):raise ValueError("staged goods material identity changed")
    expected={model:asset_path(sp),proof_local:"tools/registration_evidence/"+m["id"]+"_"+ph+".json"}
    registry=reg.native.read_json(reg.committed(reg.REGISTRY,current))
    if m["id"] in registry["models"]:raise ValueError("existing registration preserved")
    return expected,registry_row(sp,decision,ph)


def verify_files(reg,stage,current,m,expected,registry_delta):
    if len(m["files"])!=len(expected) or {f["local"]:f["path"] for f in m["files"]}!=expected:raise ValueError("asset-only path allowlist mismatch")
    for f in m["files"]:
        if reg.sha(reg.native.within(stage,f["local"]))!=f["sha256"]:raise ValueError("staged bytes changed")
        if f["path"]!=reg.REGISTRY and ((reg.GAME/f["path"]).exists() or reg.lane.git("ls-tree",current,"--","godot-games/sea-ledger/"+f["path"])):
            raise ValueError("existing runtime/evidence preserved")
    registry=reg.native.read_json(reg.committed(reg.REGISTRY,current))
    if set(registry_delta)&set(registry["models"]):raise ValueError("existing registration preserved")
    registry["models"].update(registry_delta)
    if reg.native.read_json(stage/"native_knowledge_models.json")!=registry:raise ValueError("registry delta not exact")
    return {"ready":True,"route":m["route"],"asset_count":len(registry_delta),
        "paths":[(reg.GAME/f["path"]).relative_to(reg.ROOT).as_posix() for f in m["files"]],"source_commit":m["source_commit"]}


def verify(reg,stage,current,m):
    expected,row=verify_item(reg,stage,current,m,"registration_proof.json")
    expected["native_knowledge_models.json"]=reg.REGISTRY
    return verify_files(reg,stage,current,m,expected,{m["id"]:row})


def stage_batch(reg,jobs,plan_path,out,commit,registry):
    """One publication, exact successful independent imports only. Two bounded
    existing engine imports may run concurrently; each has its own workspace."""
    if not 1<=len(jobs)<=MAX_ASSET_BATCH or len({j["species"] for j in jobs})!=len(jobs) or any(j.get("route")!=ROUTE or j["species"] not in ASSET_ROUTES for j in jobs):
        raise ValueError("bounded asset-only intake required")
    if sum((plan_path.parent/j["species"]/"candidate.glb").stat().st_size for j in jobs)>MAX_ASSET_BATCH_BYTES:
        raise ValueError("asset-only intake byte cap")
    def one(j):
        sp=j["species"];sub=out/("asset_"+sp);sub.mkdir()
        try:
            result=stage(reg,j,plan_path,sub,commit,registry)
            return result,sub/"candidate_stage"
        except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
            reason=re.sub(r"(?i)(bearer\\s+)[A-Za-z0-9._-]+",r"\\1[redacted]",str(e))
            reason=re.sub(r"(?:gh[pousr]_|github_pat_)[A-Za-z0-9_]+","[redacted]",reason)[:260]
            print("Asset-only registration HOLD "+sp+": "+reason,file=sys.stderr)
            return {"species":sp,"route":ROUTE,"status":"HOLD","reason":reason},None
    with ThreadPoolExecutor(max_workers=min(MAX_ASSET_WORKERS,len(jobs))) as pool:
        finished=list(pool.map(one,jobs))
    accepted=[(r,p) for r,p in finished if p is not None]
    if not accepted:return [r for r,_ in finished]
    dest=out/"candidate_stage";dest.mkdir()
    merged=json.loads(json.dumps(registry));files=[];items=[]
    for result,p in accepted:
        m=reg.native.read_json(p/"registration_manifest.json");id=m["id"]
        # Existing exact single-stage proof and registry delta are retained,
        # but its per-item registry file is not copied into the aggregate.
        proof_local=id+"_registration_proof.json"
        for f in m["files"]:
            if f["path"]==reg.REGISTRY:continue
            local=proof_local if f["local"]=="registration_proof.json" else f["local"]
            source_path=reg.native.within(p,f["local"])
            if reg.sha(source_path)!=f["sha256"]:raise ValueError("asset staged bytes changed")
            shutil.copyfile(source_path,dest/local)
            files.append({**f,"local":local})
        original=reg.native.read_json(p/"native_knowledge_models.json")
        if id in merged["models"] or set(original["models"])-set(registry["models"])!={id}:
            raise ValueError("aggregate registry collision")
        merged["models"][id]=original["models"][id]
        items.append({"id":id,"scope":m["scope"],"proof_local":proof_local})
    (dest/"native_knowledge_models.json").write_text(json.dumps(merged,indent=2,sort_keys=True)+"\n")
    files.append({"local":"native_knowledge_models.json","path":reg.REGISTRY,"sha256":reg.sha(dest/"native_knowledge_models.json")})
    manifest={"schema":"sea-ledger-native-registration-stage-v1","source_commit":commit,"route":BATCH_ROUTE,"status":"STAGED_PR_ONLY",
              "asset_count":len(items),"items":items,"files":files,"direct_main_write":False,"production_activation":False}
    reg.lane.dump(dest/"registration_manifest.json",manifest)
    return [r for r,_ in finished]


def verify_batch(reg,stage,current,m):
    items=m.get("items",[])
    if (m.get("schema")!="sea-ledger-native-registration-stage-v1" or m.get("route")!=BATCH_ROUTE or m.get("status")!="STAGED_PR_ONLY"
        or m.get("direct_main_write") is not False or m.get("production_activation") is not False
        or not 1<=len(items)<=MAX_ASSET_BATCH or m.get("asset_count")!=len(items)
        or len({i["id"] for i in items})!=len(items) or len(m["files"])!=2*len(items)+1):
        raise ValueError("invalid exact asset-only aggregate manifest")
    expected={"native_knowledge_models.json":reg.REGISTRY};delta={};total=0
    for item in items:
        id=item["id"];proof_local=id+"_registration_proof.json"
        if item.get("proof_local")!=proof_local:raise ValueError("invalid aggregate proof name")
        single={**m,"route":ROUTE,"id":id,"scope":item["scope"]}
        paths,row=verify_item(reg,stage,current,single,proof_local)
        if set(expected)&set(paths) or id in delta:raise ValueError("aggregate path collision")
        total+=reg.native.within(stage,row["asset"]+".glb").stat().st_size
        if total>MAX_ASSET_BATCH_BYTES:raise ValueError("aggregate asset byte cap")
        expected.update(paths);delta[id]=row
    return verify_files(reg,stage,current,m,expected,delta)
