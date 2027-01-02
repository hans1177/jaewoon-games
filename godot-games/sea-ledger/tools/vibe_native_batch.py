#!/usr/bin/env python3
"""Bounded Godot-only original-asset job pool with append-only measured recipe memory.
No game placement, production activation, model retraining, paid APIs, or Roblox resources.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import struct
import time
import uuid
import sys
import importlib
from importlib.metadata import version,PackageNotFoundError

import vibe_native_job as native

GAME=native.GAME
ROOT=native.ROOT
QUEUE_SCHEMA="sea-ledger-godot-vibe-queue-v1"
EVENT_SCHEMA="sea-ledger-godot-vibe-history-v1"
SHEET_FISH={"seabream","seabass","skipjack","sardine","croaker"}
FISH=SHEET_FISH | {"cod","herring","mackerel","salmon","tuna","mahi"}
RAY_SUPPORTED={"stingray"}
MARINE_SUPPORTED={"dolphin","orca","oyster"}
CLOSED_LOOP_SUPPORTED={"lobster","manta"}
# New source-bound family variants use the existing pool and terminal format.
FUSIFORM_SUPPORTED={"barracuda","swordfish","flying_fish"}
# Trusted existing maker modules only; each module's exact committed SUPPORTED
# profile registry determines species. Source receipts never choose a module.
TRUSTED_BIRD_MAKERS=("compact_galliform_stage","waterfowl_family_stage","wading_family_stage","raptor_family_stage","seabird_family_stage","ratite_family_stage","crane_wading_stage","eider_family_stage","penguin_family_stage","peafowl_family_stage","tern_seabird_stage","psittacine_family_stage","hummingbird_family_stage","toucan_family_stage","alcid_family_stage","pelican_family_stage")
def installed_bird_profiles():
    routes={}
    for module in TRUSTED_BIRD_MAKERS:
        if not (GAME/"tools/birds"/(module+".py")).is_file():continue
        path=str(GAME/"tools/birds")
        if path not in sys.path:sys.path.append(path)
        stage=importlib.import_module("birds."+module)
        supported=stage.SUPPORTED
        if not isinstance(supported,(set,frozenset,tuple,list)) or not callable(stage.identity) or not callable(stage.run):
            raise ValueError("invalid trusted bird maker profile registry")
        for species in supported:
            if not re.fullmatch(r"[a-z][a-z0-9_]{0,79}",species) or species in routes:raise ValueError("ambiguous trusted bird profile")
            routes[species]=("birds",module)
    return routes
BIRD_SPECIALISTS=installed_bird_profiles()
FAMILY_BIRDS=set(BIRD_SPECIALISTS)
def bird_source_path(species):
    stage=family_stage(species) if species in FAMILY_BIRDS else None
    selector=getattr(stage,"source_path",None) if stage else None
    source=selector(species) if callable(selector) else "tools/birds/references/"+species+"_reference.png"
    standard="tools/birds/references/"+species+"_reference.png"
    corrected="tools/birds/references/"+species+"_pose_corrected_reference.png"
    if (source!=standard and not (BIRD_SPECIALISTS.get(species)==("birds","crane_wading_stage") and source==corrected)
        and not (species=="tern" and BIRD_SPECIALISTS.get(species)==("birds","tern_seabird_stage")
            and source=="tools/birds/references/tern_complete_views_reference.png")):
        raise ValueError("trusted bird source selector outside exact canonical scope")
    return source
def bird_corrected_source(species):
    return (BIRD_SPECIALISTS.get(species)==("birds","crane_wading_stage")
        and bird_source_path(species)=="tools/birds/references/"+species+"_pose_corrected_reference.png")
def bird_complete_source(species):
    return (BIRD_SPECIALISTS.get(species)==("birds","tern_seabird_stage") and species=="tern"
        and bird_source_path(species)=="tools/birds/references/tern_complete_views_reference.png")
def bird_correction_identity(species,source,receipt,commit):
    if not (bird_corrected_source(species) or bird_complete_source(species)) or source.resolve()!=(GAME/bird_source_path(species)).resolve():
        raise ValueError("exact trusted corrected bird source required")
    stage=family_stage(species)
    if receipt.resolve()!=(GAME/stage.receipt_path(species)).resolve():raise ValueError("exact corrected bird receipt path required")
    rs=native.digest(receipt)
    job={"schema":native.SCHEMA,"platform":"godot","kind":"missing_knowledge","species":species,
         "reference":str(source.resolve()),"reference_sha256":native.digest(source),"reference_receipt_sha256":rs,
         "reference_origin":"generated_original","reference_review":"approved_for_attempt","reference_proof":"source_receipt_sha256:"+rs,
         "requested_quality":"game_candidate"}
    return stage.identity(job,source,commit)
def bird_asset_key(species):
    stage=family_stage(species) if species in FAMILY_BIRDS else None
    selector=getattr(stage,"asset_key",None) if stage else None
    key=selector(species) if callable(selector) else "zoo_"+species
    if not isinstance(key,str) or not re.fullmatch(r"[a-z][a-z0-9_]{1,100}",key):
        raise ValueError("invalid trusted bird review resource")
    return key
BALEEN_SUPPORTED={"blue_whale","humpback"}
FAMILY_SPECIALISTS={**BIRD_SPECIALISTS,"skate":("fish","flat_ray_family"),"pearl_oyster":("fish","bivalve_family_stage"),"whale_shark":("fish","whale_shark_stage"),**{s:("fish","fusiform_stage") for s in FUSIFORM_SUPPORTED},**{s:("fish","baleen_family_stage") for s in BALEEN_SUPPORTED}}
# Only reviewed committed modules can add profiles; a receipt never chooses code.
TRUSTED_MARINE_MAKERS=("crustacean_family_stage","sirenian_family_stage","cephalopod_family_stage","freshwater_family_stage","narwhal_stage","elongate_family_stage","sperm_whale_stage","benthic_soft_family_stage","pinniped_family_stage","walrus_family_stage","sea_otter_family_stage","otariid_family_stage","green_turtle_family_stage","upright_marine_family_stage","giant_clam_stage","marine_iguana_family_stage","float_tentacle_family_stage","aperture_carrier_family_stage","coiled_shell_cephalopod_family_stage","decapod_cephalopod_family_stage")
def installed_marine_profiles():
    routes={}
    for module in TRUSTED_MARINE_MAKERS:
        if not (GAME/"tools/fish"/(module+".py")).is_file():continue
        path=str(GAME/"tools/fish")
        if path not in sys.path:sys.path.append(path)
        stage=importlib.import_module("fish."+module)
        supported=stage.SUPPORTED
        if not isinstance(supported,(set,frozenset,tuple,list)) or not callable(stage.identity) or not callable(stage.run):
            raise ValueError("invalid trusted marine maker profile registry")
        for species in supported:
            if not re.fullmatch(r"[a-z][a-z0-9_]{0,79}",species) or species in routes or species in FAMILY_SPECIALISTS or species in FISH|RAY_SUPPORTED|MARINE_SUPPORTED|CLOSED_LOOP_SUPPORTED:
                raise ValueError("ambiguous trusted marine profile")
            routes[species]=("fish",module)
    return routes
MARINE_SPECIALISTS=installed_marine_profiles()
FAMILY_SPECIALISTS.update(MARINE_SPECIALISTS)
FAMILY_FISH=set(FAMILY_SPECIALISTS)-FAMILY_BIRDS
TRUSTED_LAND_MAKERS=("quadruped_family_stage","equid_family_stage","camelid_family_stage","llama_camelid_stage")
def installed_land_profiles():
    routes={}
    for module in TRUSTED_LAND_MAKERS:
        if not (GAME/"tools/beasts"/(module+".py")).is_file():continue
        path=str(GAME/"tools/beasts")
        if path not in sys.path:sys.path.append(path)
        stage=importlib.import_module("beasts."+module)
        if not isinstance(stage.SUPPORTED,(set,frozenset,tuple,list)) or not all(callable(getattr(stage,k,None)) for k in ("identity","run","source_path","asset_key")):
            raise ValueError("invalid trusted land maker profile")
        for species in stage.SUPPORTED:
            if not re.fullmatch(r"[a-z][a-z0-9_]{0,79}",species) or species in routes or species in FAMILY_SPECIALISTS or species in set(native.BIRDS)|FISH|RAY_SUPPORTED|MARINE_SUPPORTED|CLOSED_LOOP_SUPPORTED:
                raise ValueError("ambiguous trusted land profile")
            routes[species]=("beasts",module)
    return routes
LAND_SPECIALISTS=installed_land_profiles()
FAMILY_SPECIALISTS.update(LAND_SPECIALISTS)
FAMILY_BEASTS=set(LAND_SPECIALISTS)
def land_source_path(species):
    rel=family_stage(species).source_path(species)
    if not isinstance(rel,str) or not re.fullmatch(r"tools/beasts/references/"+re.escape(species)+r"_reference\.png",rel):
        raise ValueError("trusted land source selector outside canonical scope")
    return rel
def land_asset_key(species):
    k=family_stage(species).asset_key(species)
    if not isinstance(k,str) or not re.fullmatch(r"[a-z][a-z0-9_]{1,100}",k):raise ValueError("invalid trusted land review resource")
    return k
def land_receipt_path(species):
    stage=family_stage(species)
    selector=getattr(stage,"receipt_path",None)
    source=land_source_path(species)
    rel=selector(species) if callable(selector) else source[:-4]+".receipt.json"
    if rel not in (source[:-4]+".receipt.json",source+".receipt.json"):
        raise ValueError("trusted land receipt outside canonical source namespace")
    return rel
def land_independent_review(species):
    if species not in LAND_SPECIALISTS:return False
    p=getattr(family_stage(species),"PROFILES",{}).get(species,{})
    return p.get("independent_review_only") is True and isinstance(p.get("preserve_legacy"),dict)
def land_custom_receipt(species):
    return species in LAND_SPECIALISTS and callable(getattr(family_stage(species),"receipt_path",None))
def land_source_job(species,source,receipt,commit):
    if species not in LAND_SPECIALISTS or source.resolve()!=(GAME/land_source_path(species)).resolve():raise ValueError("exact land profile/source not installed")
    if receipt.resolve()!=(GAME/land_receipt_path(species)).resolve():raise ValueError("exact trusted land receipt selector mismatch")
    d=native.read_json(receipt);rs=native.digest(receipt)
    origin=d.get("source_origin") if land_custom_receipt(species) else d.get("reference_origin")
    if origin=="generated_original_composite":origin="generated_original"
    job={"schema":native.SCHEMA,"platform":"godot","kind":"missing_knowledge","species":species,
         "reference":str(source.resolve()),"reference_sha256":native.digest(source),"reference_receipt_sha256":rs,
         "reference_origin":origin,"reference_review":"approved_for_attempt","reference_proof":"source_receipt_sha256:"+rs,"requested_quality":"game_candidate"}
    family_stage(species).identity(job,source,commit)
    return job
def marine_source_path(species):
    if species in MARINE_SPECIALISTS:
        selector=getattr(family_stage(species),"source_path",None)
        rel=selector(species) if callable(selector) else "tools/fish/references/"+species+"_reference.png"
    else:
        rel="tools/fish/references/"+species+("_dorsal_front_corrected_v1.png" if species in FUSIFORM_SUPPORTED else "_reference.png")
    if not isinstance(rel,str) or not re.fullmatch(r"tools/fish/references/"+re.escape(species)+r"_[a-z0-9_]+\.png",rel):
        raise ValueError("trusted source selector outside canonical scope")
    return rel
def marine_asset_key(species):
    # Exact installed regional sea otter route; all prior marine resource IDs unchanged.
    if MARINE_SPECIALISTS.get(species)==("fish","sea_otter_family_stage"):
        key=family_stage(species).asset_key(species)
        if key!="pac_sea_otter":raise ValueError("exact regional sea otter resource changed")
        return key
    if MARINE_SPECIALISTS.get(species)==("fish","marine_iguana_family_stage"):
        key=family_stage(species).asset_key(species)
        if key!="pac_marine_iguana":raise ValueError("exact regional iguana resource changed")
        return key
    if MARINE_SPECIALISTS.get(species)==("fish","float_tentacle_family_stage"):
        key=family_stage(species).asset_key(species)
        if key!="am_manowar_jelly":raise ValueError("exact canonical Physalia resource changed")
        return key
    return "zoo_"+species
def marine_source_asset_key(species):
    selector=getattr(family_stage(species),"source_asset_key",None) if species in MARINE_SPECIALISTS else None
    key=selector(species) if callable(selector) else "zoo_"+species
    if not isinstance(key,str) or not re.fullmatch(r"[a-z][a-z0-9_]{0,99}",key):raise ValueError("invalid trusted marine source identity")
    return key
def marine_source_schema(species):
    return "sea-ledger-native-reference-supplement-v1" if MARINE_SPECIALISTS.get(species) in (("fish","elongate_family_stage"),("fish","otariid_family_stage")) else "sea-ledger-original-source-art-v1"
def marine_transport_origin(species,origin):
    # Only an installed exact trusted specialist can opt into a composite.
    # The exact maker identity independently verifies all committed parents.
    selector=getattr(family_stage(species),"composite_origin",None) if species in MARINE_SPECIALISTS else None
    if origin=="generated_original_composite" and callable(selector) and selector(species)==origin:return "generated_original"
    return origin
def marine_exact_identity(species,source,receipt,commit):
    """Recheck trusted family source, including linked supplements, without manufacturing."""
    if species not in MARINE_SPECIALISTS:raise ValueError("not a trusted marine profile")
    if source.resolve()!=(GAME/marine_source_path(species)).resolve():raise ValueError("exact specialist source selector mismatch")
    d=native.read_json(receipt);receipt_sha=native.digest(receipt)
    job={"schema":native.SCHEMA,"platform":"godot","kind":"missing_knowledge","species":species,
         "reference":str(source.resolve()),"reference_sha256":native.digest(source),"reference_receipt_sha256":receipt_sha,
         "reference_origin":marine_transport_origin(species,d.get("source_origin")),"reference_review":"approved_for_attempt",
         "reference_proof":"source_receipt_sha256:"+receipt_sha,"requested_quality":"game_candidate"}
    return family_stage(species).identity(job,source,commit)

def family_stage(species):
    folder,module=FAMILY_SPECIALISTS[species]
    # Existing specialist scripts also use sibling absolute imports. Only append
    # exact source directories; no dependency installation during job planning.
    path=str(GAME/"tools"/folder)
    if path not in sys.path:sys.path.append(path)
    return importlib.import_module(folder+"."+module)
KNOWN_REPAIR_REASONS={"core silhouette","head retention","bill silhouette","bill attachment","fold clearance","fold span",
                      "uv overlap","uv coverage","triangle budget","foot contact","clip continuity"}
MAX_WORKERS=4
MAX_JOBS=64

def h(data):return hashlib.sha256(data).hexdigest()
def encoded(x):return json.dumps(x,ensure_ascii=False,sort_keys=True,separators=(",",":")).encode("utf-8")
def dependency_identity():
    out={}
    for n in ("numpy","scipy","Pillow"):
        try:out[n]=version(n)
        except PackageNotFoundError:out[n]=None
    return out

def source_sha(rel):
    p=GAME/"tools"/rel
    return native.digest(p) if p.is_file() else None

def active_fish_identity(job,jobpath,source_commit):
    """Optional actual active fish recipe, using the existing per-category adapter only."""
    import vibe_active_stage as active
    receipt=(jobpath.parent/str(job["active_receipt"])).resolve()
    if native.digest(receipt)!=job.get("active_receipt_sha256"):raise ValueError("active receipt SHA mismatch")
    data=native.read_json(receipt)
    active.validate_capture(data,source_commit)
    runtime=job.get("active_runtime_path");spec=str(job.get("species",""))
    if spec not in FISH:raise ValueError("unsupported exact fish species")
    rows=[r for r in data["assets"] if isinstance(r,dict) and r.get("runtime_path")==runtime]
    if len(rows)!=1:raise ValueError("active fish not observed exactly once")
    rel,path,raw,scope=active.slot_scope(rows[0])
    if runtime!="res://assets/animals/zoo_"+spec+"_original.glb":raise ValueError("not exact active original fish path")
    files=["tools/fish/vibe_adapter.py","tools/fish/batch_original_fish.py","tools/fish/"+("herring" if spec in SHEET_FISH else spec)+"_generator.py","tools/fish/mesh_repair.py",
           "tools/fish/fish_gltf.py","tools/fish/swim_motion.py","tools/fish/body_master_check.py","tools/fish/multiview_infer.py","scripts/fishing_view.gd"]
    hashes={}
    for name in files:
        p=GAME/name
        if not p.is_file() or not active.tracked(source_commit,"godot-games/sea-ledger/"+name,p.read_bytes()):
            raise ValueError("exact active fish recipe not yet installed/committed: "+name)
        hashes[name]=native.digest(p)
    if not active.tracked(source_commit,"godot-games/sea-ledger/"+rel.as_posix(),raw):
        raise ValueError("active fish bytes not committed")
    # Read-only adapter recipe/mapping functions; never invoke its CLI at planning time.
    fish_dir=str(GAME/"tools/fish")
    if fish_dir not in sys.path:sys.path.insert(0,fish_dir)
    adapter=importlib.import_module("vibe_adapter")
    if spec not in adapter.active_mapping(GAME) or spec not in adapter.RECIPES:
        raise ValueError("exact fish kind not active")
    ref=native.validate_reference(job,jobpath)
    expected_ref,expected_glb=adapter.RECIPES[spec]
    if native.digest(ref)!=expected_ref or active.sha(raw)!=expected_glb:
        raise ValueError("active fish or authorized exact reference identity mismatch")
    scope.update(source_git_blob=active.blob(raw),fishing_view_sha256=hashes["scripts/fishing_view.gd"])
    scope_hash=h(encoded(scope))
    return {"runtime_path":runtime,"runtime_sha256":expected_glb,"slot_scope_sha256":scope_hash,
            "reference_sha256":expected_ref,"recipe_files":hashes,"requested_quality":"exact_active_reproduction"}


def reviewed_shared_dispatch_alias(key,species,source_commit):
    """Exact reviewed dispatcher revision, preserving already persisted native
    keys for families whose selected production branch is unchanged. Future
    dispatcher bytes require a new explicit scoped compatibility mapping;
    family recipe/source/runner changes remain independent and invalidate key.
    """
    if species not in RAY_SUPPORTED|MARINE_SUPPORTED|CLOSED_LOOP_SUPPORTED|{"turkey","gum_arabic","skate","pearl_oyster"}|FAMILY_FISH|FAMILY_BIRDS|FAMILY_BEASTS:return
    p=GAME/"tools/vibe_native_dispatch_compat.json"
    if not p.is_file() or p.is_symlink():return
    try:
        rel=p.relative_to(ROOT).as_posix()
        git=lambda *args:subprocess.check_output(["git","-C",str(ROOT),*args],text=True,timeout=10).strip()
        if git("hash-object","--no-filters",str(p))!=git("rev-parse",source_commit+":"+rel):return
        doc=native.read_json(p);rule=doc["batch"];target=rule["to"];family=rule["families"][species]
        if doc.get("schema")!="sea-ledger-vibe-dispatch-compat-v2":return
        active=rule.get("active_families")
        if active is not None and (not isinstance(active,list) or any(not isinstance(s,str) or s not in rule["families"] for s in active) or len(set(active))!=len(active) or species not in active):return
        if target["sha256"]!=native.digest(Path(__file__)) or git("hash-object","--no-filters",str(Path(__file__)))!=target["blob"]:return
        if key["batch_version"]!=target["sha256"] or not re.fullmatch(r"[0-9a-f]{64}",family["batch_version"]):return
        recipe=key.get("recipe_sources",{})
        nested=family.get("nested_batch")
        if nested is not None:
            if recipe.get("tools/vibe_native_batch.py")!=target:return
            if not re.fullmatch(r"[0-9a-f]{40}",nested["blob"]) or not re.fullmatch(r"[0-9a-f]{64}",nested["sha256"]):return
        elif "tools/vibe_native_batch.py" in recipe:return
        key["batch_version"]=family["batch_version"]
        if nested is not None:recipe["tools/vibe_native_batch.py"]=nested
    except (KeyError,TypeError,ValueError,OSError,subprocess.SubprocessError):return

def job_key(job,jobpath,source_commit):
    """Deduplicate exact content/procedure identity, not filenames or user-supplied labels."""
    if job.get("schema")!=native.SCHEMA or job.get("platform")!="godot":raise ValueError("Godot-only job schema required")
    kind=job.get("kind");species=str(job.get("species",""))
    key={"kind":kind,"species":species,"dispatcher":native.digest(Path(native.__file__)),"batch_version":native.digest(Path(__file__))}
    if kind=="interior_stage":
        from interiors import vibe_interior_adapter as interior
        key.update(interior.identity(job,jobpath,source_commit))
    elif kind=="active_beast":
        import vibe_beast_stage as beast
        key.update(beast.job_identity(job,jobpath,source_commit))
    elif kind=="goods_profile":
        import vibe_goods_adapter as goods
        key.update(goods.identity(job,jobpath,source_commit))
    elif kind in ("goods_feather_profile","goods_vanilla_bundle_profile","goods_clove_cluster_profile","goods_specimen_tray_profile","goods_jewelry_relief_profile"):
        if kind=="goods_feather_profile":import vibe_goods_feather_adapter as static_goods
        elif kind=="goods_vanilla_bundle_profile":import vibe_goods_vanilla_bundle_adapter as static_goods
        elif kind=="goods_clove_cluster_profile":import vibe_goods_clove_cluster_adapter as static_goods
        elif kind=="goods_specimen_tray_profile":import vibe_goods_specimen_tray_adapter as static_goods
        else:import vibe_goods_jewelry_relief_adapter as static_goods
        key.update(static_goods.identity(job,jobpath,source_commit))
    elif kind=="goods_container_profile":
        import vibe_goods_container_adapter as container
        key.update(container.identity(job,jobpath,source_commit))
    elif kind=="active_materials":
        r=(jobpath.parent/str(job["active_receipt"])).resolve()
        actual=native.digest(r)
        if actual!=job.get("active_receipt_sha256"):raise ValueError("active receipt SHA mismatch")
        key.update(soft_normal_review=bool(job.get("soft_normal_review")),stage=source_sha("vibe_active_stage.py"))
        if job.get("active_runtime_path"):
            import vibe_active_stage as active
            row,rel,path,raw,proof,scope_sha=active.active_slot(native.read_json(r),source_commit,job["active_runtime_path"])
            key.update(runtime_path=row["runtime_path"],runtime_sha256=active.sha(raw),slot_scope_sha256=scope_sha,
                       neutral_refine_sha256=native.digest(ROOT/"tools/vibe_refine.py"),
                       neutral_material_sha256=native.digest(ROOT/"tools/vibe_material_audit.py"))
        else:
            key.update(active_receipt_sha256=actual,source_commit=source_commit)
    elif kind=="active_fish":
        key.update(active_fish_identity(job,jobpath,source_commit))
    elif kind=="compact_role_uv":
        import vibe_uv_repack_stage as uv
        key.update(uv.identity(job,source_commit))
    elif kind=="role_outfit_profile":
        import vibe_role_outfit_stage as role
        key.update(role.identity(job,source_commit))
    elif kind=="active_outfit":
        import vibe_outfit_stage as outfit
        key.update(outfit.identity(job,source_commit))
    elif kind=="missing_knowledge":
        r=native.validate_reference(job,jobpath)
        key.update(reference_sha256=native.digest(r),requested_quality=job.get("requested_quality","game_candidate"))
        if job.get("reference_receipt_sha256"):
            key["reference_receipt_sha256"]=job["reference_receipt_sha256"]
        if species in FAMILY_SPECIALISTS:
            stage=family_stage(species)
            key.update(stage.identity(job,jobpath,source_commit),dependencies=dependency_identity())
            if key.get("recipe_family")=="upright_marine_family":key["extra_dependencies"]={"fast-simplification":"0.2.0","scikit-image":"0.26.0"}
        elif species in CLOSED_LOOP_SUPPORTED:
            from fish import marine_closed_loop_stage as loop
            key.update(loop.identity(job,jobpath,source_commit),dependencies=dependency_identity())
        elif species in MARINE_SUPPORTED:
            from fish import marine_native_stage as marine
            key.update(marine.identity(job,jobpath,source_commit),dependencies=dependency_identity())
        elif species in RAY_SUPPORTED:
            from fish import flat_ray_stage as ray
            key.update(ray.identity(job,jobpath,source_commit),dependencies=dependency_identity())
        elif species in native.BIRDS:key.update(wrapper=source_sha("birds/build_birds.py"),implementation=source_sha("birds/native_avian.py"))
        elif species=="guineafowl":key.update(implementation=source_sha("birds/guineafowl_profile.py"))
        elif species=="turkey":
            life_file=GAME/"data/life.json";life=native.read_json(life_file)
            if species not in life["species"] or not any(species in port.get(field,[]) for port in life["ports"].values() for field in ("common","rare")):
                raise ValueError("turkey is not an existing canonical hunting slot")
            key.update(implementation=source_sha("birds/galliform_turkey.py"),layout_scorer=source_sha("char_sheet_score.py"),
                       hunting_catalog_sha256=native.digest(life_file))
            if job.get("turkey_geometry_candidate") is True:
                receipt,_=native.turkey_geometry_reference(job,r)
                key.update(turkey_geometry_candidate=True,geometry_implementation=source_sha("birds/turkey_native_mesh.py"),
                           reference_receipt_sha256=native.digest(receipt),motion_observation=source_sha("birds/turkey_motion_observation.json"),
                           geometry_dispatcher=source_sha("vibe_native_job.py"),native_motion_probe=source_sha("birds/turkey_native_motion.gd"),
                           contact_repair_implementation=source_sha("birds/turkey_contact_repair.py"),
                           target_43_sha256=native.TURKEY_TARGET43_SHA if native.turkey_target43() else None,dependencies=dependency_identity())
        elif species in FISH:key.update(wrapper=source_sha("fish/batch_original_fish.py"),implementation=source_sha("fish/"+("herring" if species in SHEET_FISH else species)+"_generator.py"),repair=source_sha("fish/mesh_repair.py"),
                                        gltf=source_sha("fish/fish_gltf.py"),motion=source_sha("fish/swim_motion.py"))
    else:raise ValueError("unsupported job kind")
    if kind=="missing_knowledge":reviewed_shared_dispatch_alias(key,species,source_commit)
    elif kind=="goods_profile":reviewed_shared_dispatch_alias(key,str(job.get("good","")),source_commit)
    return h(encoded(key)),key

def history_read(path):
    if not path.exists():return []
    rows=[];prev="0"*64
    with path.open(encoding="utf-8") as f:
        for line in f:
            if not line.strip():raise ValueError("history blank/corrupt line, preserve ledger")
            a=json.loads(line);digest=a.get("event_sha256")
            b={k:v for k,v in a.items() if k!="event_sha256"}
            if a.get("schema")!=EVENT_SCHEMA or a.get("previous_sha256")!=prev or a.get("sequence")!=len(rows)+1 or digest!=h(encoded(b)):
                raise ValueError("history chain broken; do not overwrite or auto repair")
            rows.append(a);prev=digest
    return rows

def history_append(path,rows,event):
    b={"schema":EVENT_SCHEMA,"sequence":len(rows)+1,"previous_sha256":rows[-1]["event_sha256"] if rows else "0"*64,**event}
    b["event_sha256"]=h(encoded(b))
    # Main thread only. Exclusive queue lock prevents concurrent ledger writers.
    with path.open("a",encoding="utf-8") as f:
        f.write(encoded(b).decode()+"\n");f.flush()
        import os
        os.fsync(f.fileno())
    rows.append(b)

def resolved_file(base,name):
    return native.within(base,name)

def event_receipt(base,event):
    p=resolved_file(base,event["job_receipt"])
    if native.digest(p)!=event["job_receipt_sha256"]:raise ValueError("history receipt changed")
    r=native.read_json(p)
    if r.get("production_activation") is not False or r.get("visual_approval") is not False:raise ValueError("invalid review-only receipt")
    return p.parent,r

def candidate_records(stage,receipt):
    if receipt.get("recipe_family")=="compact_role_uv":
        import vibe_uv_repack_stage as uv
        return uv.manifest_records(stage,receipt)
    if receipt.get("recipe_family")=="role_outfit_profile":
        import vibe_role_outfit_stage as role
        return role.manifest_records(stage,receipt)
    out=[]
    for row in receipt.get("outputs",[]):
        if row.get("candidate"):out.append((row["candidate"],row["sha256"]))
    if receipt.get("stage_manifest"):
        p=resolved_file(stage,receipt["stage_manifest"])
        if native.digest(p)!=receipt["stage_manifest_sha256"]:raise ValueError("stage receipt changed")
        if receipt.get("recipe_family") in ("goods_feather_profile","goods_vanilla_bundle_profile","goods_clove_cluster_profile","goods_specimen_tray_profile","goods_jewelry_relief_profile"):
            profile={"goods_feather_profile":"feather","goods_vanilla_bundle_profile":"vanilla-bundle","goods_clove_cluster_profile":"clove","goods_specimen_tray_profile":"specimen-tray","goods_jewelry_relief_profile":"jewelry-relief"}[receipt["recipe_family"]]
            m=native.read_json(p);q=resolved_file(stage,receipt["static_import_proof"]);proof=native.read_json(q)
            if (m.get("schema")!="sea-ledger-"+profile+"-source-stage-v1" or proof.get("schema")!="sea-ledger-"+profile+"-static-import-proof-v1" or native.digest(q)!=receipt["static_import_proof_sha256"]
                or any(proof.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation")) or sorted(x["lod"] for x in proof["rows"])!=["mobile","pc"]):raise ValueError("exact static goods stage proof mismatch")
            out.append((receipt["stage_manifest"],receipt["stage_manifest_sha256"]))
        if receipt.get("recipe_family") in ("compact_galliform","waterfowl_source","wading_source","raptor_source","seabird_source","ratite_source","crane_wading_source","tern_seabird_source","psittacine_source","hummingbird_source","toucan_source","pelican_source"):
            data=native.read_json(p)
            if (receipt.get("status")!="REVIEW_HOLD" or data.get("schema")!={"compact_galliform":"sea-ledger-compact-galliform-stage-v1","waterfowl_source":"sea-ledger-waterfowl-stage-v1","wading_source":"sea-ledger-wading-stage-v1","raptor_source":"sea-ledger-raptor-stage-v1","seabird_source":"sea-ledger-seabird-stage-v1","ratite_source":"sea-ledger-ratite-stage-v1","crane_wading_source":"sea-ledger-crane-wading-stage-v1","tern_seabird_source":"sea-ledger-tern-seabird-stage-v1","psittacine_source":"sea-ledger-psittacine-stage-v1","hummingbird_source":"sea-ledger-hummingbird-stage-v1","toucan_source":"sea-ledger-toucan-stage-v1","pelican_source":"sea-ledger-pelican-stage-v1"}[receipt["recipe_family"]] or data.get("source_sha256")!=receipt.get("reference_sha256") or any(data.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation")) or sorted((r["lod"],r["sha256"]) for r in data["rows"])!=sorted((r["lod"],r["sha256"]) for r in receipt["outputs"])):raise ValueError("compact manifest identity mismatch")
            out.append((receipt["stage_manifest"],receipt["stage_manifest_sha256"]))
            if receipt["recipe_family"]=="waterfowl_source":
                source=data["producer_input"]
                if source.get("source_sha256")!=receipt["reference_sha256"]:raise ValueError("waterfowl producer source changed")
                if source.get("kind")=="lossless_source_panel_compaction":
                    if source.get("artifact")!="producer_reference.png" or source.get("resampling") is not False:raise ValueError("waterfowl compact source identity")
                    q=native.within(p.parent,source["artifact"])
                    if native.digest(q)!=source["producer_input_sha256"]:raise ValueError("waterfowl compact source digest")
                    out.append((q.relative_to(stage).as_posix(),source["producer_input_sha256"]))
                elif source.get("kind")!="identity" or source.get("producer_input_sha256")!=receipt["reference_sha256"]:raise ValueError("waterfowl source layout identity")
                idx=native.within(p.parent,data["producer_index"])
                if native.digest(idx)!=data["producer_index_sha256"]:raise ValueError("waterfowl producer index digest")
                out.append((idx.relative_to(stage).as_posix(),data["producer_index_sha256"]))
            for row in data["rows"]:
                out.append(((p.parent/row["receipt"]).relative_to(stage).as_posix(),row["receipt_sha256"]))
                proof=row.get("native_motion_proof") or row.get("native")
                if isinstance(proof,dict) and proof.get("artifact") and proof.get("sha256"):
                    out.append(((p.parent/proof["artifact"]).relative_to(stage).as_posix(),proof["sha256"]))
        if receipt.get("recipe_family") in ("eider_source","penguin_source","peafowl_closed_train","alcid_source"):
            data=native.read_json(p)
            if (receipt.get("status")!="REVIEW_HOLD" or data.get("schema")!={"eider_source":"sea-ledger-eider-stage-v1","penguin_source":"sea-ledger-penguin-stage-v1","peafowl_closed_train":"sea-ledger-peafowl-stage-v1","alcid_source":"sea-ledger-alcid-stage-v1"}[receipt["recipe_family"]] or data.get("species")!={"eider_source":"eider","penguin_source":"penguin","peafowl_closed_train":"peafowl","alcid_source":"puffin"}[receipt["recipe_family"]]
                or data.get("source_sha256")!=receipt.get("reference_sha256") or any(data.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))
                or sorted(r["lod"] for r in data["rows"])!=["mobile","pc"]
                or sorted((r["lod"],r["sha256"]) for r in data["rows"])!=sorted((r["lod"],r["sha256"]) for r in receipt["outputs"] if r.get("lod") in ("mobile","pc") and not r.get("artifact_kind"))):
                raise ValueError("exact source-specific bird native stage proof mismatch")
            for row in data["rows"]:
                required=[(row["receipt"],row["receipt_sha256"]),(row["fit_proof"],row["fit_proof_sha256"])]
                proof=row.get("native",{})
                if proof.get("artifact"):required.append((proof["artifact"],proof["sha256"]))
                if any(((p.parent/rel).relative_to(stage).as_posix(),sha) not in out for rel,sha in required):raise ValueError("exact source-specific bird retained proof absent")
            out.append((receipt["stage_manifest"],receipt["stage_manifest_sha256"]))
        if receipt.get("recipe_family") in ("clawless_crustacean","sirenian_family","cephalopod","freshwater_fusiform","narwhal_single_tusk","elongate_marine_family","sperm_whale_articulated_jaw","benthic_soft_family","pinniped_phocid_source","pinniped_odobenid_source","otter_mustelid_source","pinniped_otariid_source","green_turtle_rigid_shell_source","upright_marine_family","giant_clam_three_source","marine_iguana_source","float_tentacle_source","aperture_carrier_source","coiled_shell_cephalopod_source","decapod_cephalopod_source"):
            data=native.read_json(p)
            schema={"clawless_crustacean":"sea-ledger-marine-specialist-stage-v1","sirenian_family":"sea-ledger-sirenian-stage-v1","cephalopod":"sea-ledger-cephalopod-stage-v1","freshwater_fusiform":"sea-ledger-freshwater-stage-v1","narwhal_single_tusk":"sea-ledger-narwhal-stage-v1","elongate_marine_family":"sea-ledger-elongate-marine-stage-v1","sperm_whale_articulated_jaw":"sea-ledger-sperm-whale-stage-v1","benthic_soft_family":"sea-ledger-benthic-soft-stage-v1","pinniped_phocid_source":"sea-ledger-pinniped-family-stage-v1","pinniped_odobenid_source":"sea-ledger-walrus-family-stage-v1","otter_mustelid_source":"sea-ledger-sea-otter-family-stage-v1","pinniped_otariid_source":"sea-ledger-otariid-family-stage-v1","green_turtle_rigid_shell_source":"sea-ledger-green-turtle-family-stage-v1","upright_marine_family":"sea-ledger-upright-marine-stage-v1","giant_clam_three_source":"sea-ledger-marine-specialist-stage-v1","marine_iguana_source":"sea-ledger-marine-iguana-stage-v1","float_tentacle_source":"sea-ledger-float-tentacle-stage-v1","aperture_carrier_source":"sea-ledger-aperture-carrier-stage-v1","coiled_shell_cephalopod_source":"sea-ledger-coiled-shell-cephalopod-stage-v1","decapod_cephalopod_source":"sea-ledger-8plus2-cephalopod-stage-v1"}[receipt["recipe_family"]]
            if (receipt.get("status")!="REVIEW_HOLD" or data.get("schema")!=schema or data.get("source_sha256")!=receipt.get("reference_sha256")
                or any(data.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))
                or sorted(row["lod"] for row in data["rows"])!=["mobile","pc"]):
                raise ValueError("marine family stage proof mismatch")
            manifest=(receipt["stage_manifest"],receipt["stage_manifest_sha256"])
            if manifest not in out:out.append(manifest)
        if receipt.get("recipe_family") in ("flat_ray_family_observed_ventral","fusiform","baleen_family"):
            data=native.read_json(p)
            expected={"flat_ray_family_observed_ventral":"sea-ledger-flat-ray-stage-v1","fusiform":"sea-ledger-fusiform-stage-v1","baleen_family":"sea-ledger-baleen-stage-v1"}[receipt["recipe_family"]]
            if receipt.get("status")!="REVIEW_HOLD" or data.get("schema")!=expected or any(data.get(k) is not False for k in ("visual_approval","production_activation")):raise ValueError("family stage receipt mismatch")
            out.append((receipt["stage_manifest"],receipt["stage_manifest_sha256"]))
        if receipt.get("recipe_family") in ("quadruped_existing_beast","equid_existing_beast","camelid_padded_source","llama_camelid_source"):
            data=native.read_json(p)
            expected={"quadruped_existing_beast":"sea-ledger-quadruped-family-producer-v1","equid_existing_beast":"sea-ledger-equid-family-producer-v1","camelid_padded_source":"sea-ledger-camelid-source-producer-v1","llama_camelid_source":"sea-ledger-llama-camelid-source-producer-v1"}[receipt["recipe_family"]]
            if (receipt.get("status")!="REVIEW_HOLD" or data.get("schema")!=expected or data.get("source_sha256")!=receipt.get("reference_sha256")
                or data.get("single_all_device_lod") is not True or data.get("source_texture_embedded") is not True
                or any(data.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))
                or len(data.get("rows",[]))!=1 or data["rows"][0].get("lod")!="mobile"
                or len([r for r in receipt["outputs"] if r.get("lod")=="mobile" and r["sha256"]==data["rows"][0]["candidate_sha256"]])!=1):
                raise ValueError("exact quadruped stage proof mismatch")
            manifest=(receipt["stage_manifest"],receipt["stage_manifest_sha256"])
            if manifest not in out:out.append(manifest)
        if receipt.get("recipe_family")=="turkey_source_geometry":
            data=native.read_json(p)
            if (receipt.get("status")!="REVIEW_HOLD" or data.get("schema")!="sea-ledger-turkey-source-mesh-v1"
                or data.get("status")!="REVIEW_HOLD" or data.get("source_sha256")!=receipt.get("reference_sha256")
                or any(data.get(k) is not False for k in ("source_semantics_verified","native_render_verified","visual_approval","production_activation"))
                or sorted(x.get("lod") for x in data.get("outputs",[]))!=["mobile","pc"]
                or sorted((x["lod"],x["sha256"]) for x in data["outputs"])!=sorted((x["lod"],x["sha256"]) for x in receipt["outputs"])):
                raise ValueError("turkey geometry review receipt identity mismatch")
            for log in receipt.get("native_43_motion_proof",{}).get("logs",[]):
                out.append((log["artifact"],log["sha256"]))
            for row in receipt["outputs"]:
                if row.get("pre_repair_candidate"):
                    out.append((row["pre_repair_candidate"],row["pre_repair_sha256"]))
            correction=receipt.get("native_contact_repair")
            if correction:
                if correction.get("attempts")!=1 or correction.get("production_activation") is not False or correction.get("visual_approval") is not False:
                    raise ValueError("invalid bounded contact repair")
                if sorted((x["lod"],x["source_sha256"]) for x in correction["outputs"])!=sorted((x["lod"],x["sha256"]) for x in receipt["outputs"]):
                    raise ValueError("contact repair baseline mismatch")
                for x in correction["outputs"]:
                    out.append((x["candidate"],x["sha256"]))
                for log in correction["native_43_motion_proof"]["logs"]:
                    out.append((log["artifact"],log["sha256"]))
            out.append((receipt["stage_manifest"],receipt["stage_manifest_sha256"]))
        if receipt.get("recipe_family")=="turkey_rig_profile":
            data=native.read_json(p)
            if (receipt.get("status")!="REVIEW_HOLD" or data.get("schema")!="sea-ledger-turkey-rig-profile-v1"
                or data.get("status")!="SOURCE_BOUND_RECIPE_ONLY_HOLD" or data.get("source_sha256")!=receipt.get("reference_sha256")
                or any(data.get(k) is not False for k in ("geometry_produced","native_render_verified","visual_approval","production_activation"))):
                raise ValueError("turkey review-only recipe identity mismatch")
            # Deduplicate exact recipe-only bytes, never treat a JSON as a GLB.
            out.append((receipt["stage_manifest"],receipt["stage_manifest_sha256"]))
        if receipt.get("recipe","").endswith("vibe_active_stage.py"):
            for row in native.read_json(p).get("rows",[]):
                if row.get("candidate"):out.append(((p.parent/row["candidate"]).relative_to(stage).as_posix(),row["output_sha256"]))
    return out

def beast_manifest_valid(stage,receipt):
    """Hash-bound current specialist bundle or precise terminal HOLD.
    No geometry/visual approval inferred from a retained source or reason.
    """
    try:
        if receipt.get("recipe_family")!="active_beast" or receipt.get("status") not in ("NO_CHANGE","HOLD","REVIEW_HOLD"):
            return False
        if any(receipt.get(k) is not False for k in ("production_activation","visual_approval","native_render_verified")):return False
        p=resolved_file(stage,receipt["stage_manifest"])
        if native.digest(p)!=receipt["stage_manifest_sha256"]:return False
        m=native.read_json(p);identity=m["identity"];rows=m["outputs"]
        if (m.get("schema")!="sea-ledger-active-beast-stage-v1" or m.get("production_activation") is not False or
            m.get("status")!=receipt["status"] or m.get("reason")!=receipt.get("reason") or rows!=receipt.get("outputs") or
            h(encoded(identity))!=receipt["source_identity_sha256"] or any(identity.get(k)!=receipt.get(k) for k in
                ("runtime_path","runtime_sha256","slot_scope_sha256"))):
            return False
        if receipt["status"]!="REVIEW_HOLD":return rows==[]
        species=identity["species"]
        expected={"beast_stage/"+species+".glb","beast_stage/beasts.json","beast_stage/"+species+"_skin.jpg"}
        if identity["baseline"]["head_mapping"]:expected.add("beast_stage/"+species+"_head.jpg")
        if len(rows)!=len(expected) or {r["candidate"] for r in rows}!=expected:return False
        return all(native.digest(resolved_file(stage,r["candidate"]))==r["sha256"] for r in rows)
    except (ValueError,TypeError,KeyError,OSError):return False

def reusable_artifacts(stage,receipt):
    if receipt.get("recipe_family")=="active_beast":
        return receipt.get("status")!="HOLD" and beast_manifest_valid(stage,receipt)
    if receipt.get("runtime_path") and receipt.get("status") not in ("REVIEW_HOLD","NO_CHANGE_OR_HOLD"):return False
    records=candidate_records(stage,receipt)
    if not records:
        # Exact slot NO_CHANGE is terminal until source or observed material scope changes.
        if receipt.get("runtime_path") and receipt.get("status")=="NO_CHANGE_OR_HOLD" and receipt.get("stage_manifest"):
            p=resolved_file(stage,receipt["stage_manifest"])
            if native.digest(p)!=receipt.get("stage_manifest_sha256"):return False
            rows=native.read_json(p).get("rows",[])
            return len(rows)==1 and rows[0].get("status")=="NO_CHANGE" and rows[0].get("runtime_path")==receipt["runtime_path"] and rows[0].get("slot_scope_sha256")==receipt.get("slot_scope_sha256") and (receipt.get("recipe_family")!="goods_profile" or rows[0].get("runtime_sha256")==receipt.get("runtime_sha256"))
        return False
    if "original_reference_copy" in receipt:
        p=resolved_file(stage,receipt["original_reference_copy"])
        if native.digest(p)!=receipt["reference_sha256"]:raise ValueError("retained reference changed")
    if receipt.get("recipe_family")=="active_fish":
        try:
            if native.digest(resolved_file(stage,receipt["active_original_copy"]))!=receipt["runtime_sha256"]:return False
        except (ValueError,OSError,KeyError):return False
    if receipt.get("runtime_path") and receipt.get("stage_manifest") and receipt.get("recipe","").endswith("vibe_active_stage.py"):
        p=resolved_file(stage,receipt["stage_manifest"])
        for row in native.read_json(p).get("rows",[]):
            if row.get("candidate"):
                try:
                    original=resolved_file(p.parent,row["original_copy"])
                    if native.digest(original)!=row.get("runtime_sha256"):return False
                except (ValueError,OSError,KeyError):return False
    for rel,sha in records:
        try:
            if native.digest(resolved_file(stage,rel))!=sha:return False
        except (OSError,ValueError):return False
    return True

def learned_profile(stage,receipt,key):
    """Learn only actual successful repair settings justified by earlier measured failures.
    Never cross recipe/source versions or apply a model-specific profile to another image.
    """
    if receipt.get("status")!="READY_FOR_NATIVE_VISUAL_REVIEW" or receipt.get("implementation_sha256")!=key.get("implementation"):return None
    profiles=[]
    for row in receipt.get("outputs",[]):
        if row.get("lod") not in ("pc","mobile") or row.get("measured_issues") or row.get("producer_issues"):return None
        counts=row.get("attempt_receipts",[])
        if not counts:return None
        previous=set();winner=None;failed=[]
        for d in sorted(counts,key=lambda r:r["attempt"]):
            p=resolved_file(stage,d["receipt"])
            if native.digest(p)!=d["sha256"]:return None
            r=native.read_json(p);m=r.get("quality_metrics",{});issues=r.get("measured_retry_reasons",[])
            if (r.get("producer_sha256")!=key["implementation"] or r.get("source_reference_sha256")!=key["reference_sha256"]
                or r.get("species")!=key["species"] or r.get("lod")!=row["lod"] or r.get("core_master_sha256")):return None
            i=m.get("repair_pass");reason=m.get("repair_reason")
            if i!=d["attempt"] or i not in (0,1,2) or any(x not in KNOWN_REPAIR_REASONS for x in issues):return None
            expected="initial" if i==0 else "; ".join(sorted(previous))
            if reason!=expected:return None
            if issues:
                previous.update(issues);failed.append({"repair_pass":i,"repair_reason":reason,"measured_issues":issues,"receipt_sha256":d["sha256"]})
            else:
                if r.get("sha256")!=row["sha256"]:return None
                winner={"lod":row["lod"],"repair_pass":i,"repair_reason":reason,"expected_sha256":r["sha256"],
                        "source_attempt_receipt_sha256":d["sha256"],"failed_profiles":failed}
                break
        if not winner:return None
        profiles.append(winner)
    return profiles if sorted(p["lod"] for p in profiles)==["mobile","pc"] and any(p["failed_profiles"] for p in profiles) else None

def replay(job,jobpath,out,report,key,profile,timeout):
    """Run actual producer once per LOD using learned exact settings; fully recheck output."""
    ref=native.validate_reference(job,jobpath);copy=out/("original_reference"+ref.suffix.lower())
    shutil.copyfile(ref,copy)
    if native.digest(copy)!=key["reference_sha256"]:raise ValueError("reference changed during copy")
    script=GAME/"tools/birds/native_avian.py"
    if native.digest(script)!=key["implementation"]:raise ValueError("learned implementation changed")
    report.update(species=key["species"],reference_sha256=key["reference_sha256"],reference_origin=job["reference_origin"],
                  reference_proof=job["reference_proof"],reference_review=job["reference_review"],original_reference_copy=copy.name,
                  implementation_sha256=key["implementation"],learned_profile_replay=True,learned_parameters=profile,reference_views_verified=[],
                  hidden_surface_status="NOT_VERIFIED",high_detail_master_geometry="NOT_PRODUCED_BY_CURRENT_RECIPE",
                  additional_reference_request=["rear view","underside/ventral view"])
    results=[];deadline=time.monotonic()+timeout
    for p in profile:
        stage=out/p["lod"];stage.mkdir()
        target=stage/(key["species"]+"_"+p["lod"]+"_learned_HOLD.glb")
        args=["--reference",copy,"--output",target,"--species",key["species"],"--lod",p["lod"],"--repair-pass",p["repair_pass"],"--repair-reason",p["repair_reason"]]
        remaining=int(deadline-time.monotonic())
        if remaining<1:raise ValueError("shared learned replay timeout exhausted")
        if native.call(script,args,stage,remaining,report)!=0:raise ValueError("learned profile producer failed; keep HOLD, do not rerun known failure")
        receipt=target.with_suffix(".receipt.json");e=native.read_json(receipt)
        if (e.get("producer_sha256")!=key["implementation"] or e.get("source_reference_sha256")!=key["reference_sha256"]
            or e.get("species")!=key["species"] or e.get("lod")!=p["lod"] or e.get("core_master_sha256")):raise ValueError("learned replay receipt identity mismatch")
        metrics=e.get("quality_metrics",{})
        if not all(k in e.get("panels",{}) for k in ("side","front","dorsal")):raise ValueError("learned replay source view receipt incomplete")
        if metrics.get("repair_pass")!=p["repair_pass"] or metrics.get("repair_reason")!=p["repair_reason"]:raise ValueError("learned settings not used")
        actual=native.check_bird_file(target,e["sha256"],p["lod"])
        issues=e.get("measured_retry_reasons",[])
        exact=actual["sha256"]==p["expected_sha256"]
        results.append({**actual,"candidate":target.relative_to(out).as_posix(),"producer_issues":issues,"producer_metrics":metrics,
                        "learned_exact_hash_match":exact,"replayed_receipt":receipt.relative_to(out).as_posix(),
                        "replayed_receipt_sha256":native.digest(receipt),"previous_failed_profiles_avoided":len(p["failed_profiles"])})
    good=all(x["learned_exact_hash_match"] and not x["measured_issues"] and not x["producer_issues"] for x in results)
    report.update(outputs=results,status="READY_FOR_NATIVE_VISUAL_REVIEW" if good else "REVIEW_HOLD",
                  reference_views_verified=["side","front","dorsal"],reason="Exact learned settings replayed and remeasured; no visual approval")

def fish(job,jobpath,out,report,key,timeout):
    """Exact reviewed original fish profiles only, no automatic application to another species."""
    spec=key["species"]
    if job.get("requested_quality","game_candidate")!="game_candidate":
        report.update(reason="Fish static master recipe not installed; request additional measured source views")
        return
    ref=native.validate_reference(job,jobpath);refs=out/"references";refs.mkdir()
    copy=refs/(spec+"_reference.png");shutil.copyfile(ref,copy)
    if native.digest(copy)!=key["reference_sha256"]:raise ValueError("fish original reference changed")
    stage=out/"fish_stage"
    report.update(species=spec,reference_sha256=key["reference_sha256"],reference_origin=job["reference_origin"],
                  reference_proof=job["reference_proof"],reference_review=job["reference_review"],original_reference_copy=copy.relative_to(out).as_posix(),
                  implementation_sha256=key["implementation"],repair_source_sha256=key["repair"],hidden_surface_status="NOT_VERIFIED",
                  high_detail_master_geometry="NOT_PRODUCED_BY_CURRENT_RECIPE")
    code=native.call(GAME/"tools/fish/batch_original_fish.py",["--references",refs,"--output",stage,"--jobs",1,"--species",spec],out,timeout,report)
    m=resolved_file(stage,"original_fish_batch_receipt.json")
    rows=json.loads(m.read_text(encoding="utf-8"))
    if len(rows)!=1:raise ValueError("unexpected fish producer receipt count")
    row=rows[0];p=resolved_file(stage,spec+"/zoo_"+spec+"_original.glb")
    a=native.actual_glb(p)
    if row.get("species")!=spec or row.get("referenceSha256")!=key["reference_sha256"] or row.get("glbSha256")!=a["sha256"] or row.get("triangles")!=a["triangles"]:raise ValueError("fish producer result identity mismatch")
    report.update(outputs=[{**a,"candidate":p.relative_to(out).as_posix(),"matches_reviewed_bytes":row.get("matchesReviewedBytes") is True}],
                  stage_manifest=m.relative_to(out).as_posix(),stage_manifest_sha256=native.digest(m),
                  status="READY_FOR_NATIVE_VISUAL_REVIEW" if code==0 and row.get("matchesReviewedBytes") is True else "REVIEW_HOLD")

def active_fish(job,jobpath,out,report,key,timeout):
    """Execute the actual installed fish adapter only; a byte-identical reproduction is NO_CHANGE."""
    import vibe_active_stage as active
    spec=key["species"]
    ref=native.validate_reference(job,jobpath);refs=out/"references";refs.mkdir()
    copy=refs/(spec+"_reference.png");shutil.copyfile(ref,copy)
    if native.digest(copy)!=key["reference_sha256"]:raise ValueError("reference changed while copying")
    source=GAME/key["runtime_path"].removeprefix("res://")
    original=out/"original_active.glb";shutil.copyfile(source,original)
    if native.digest(original)!=key["runtime_sha256"]:raise ValueError("active original changed")
    report.update(recipe_family="active_fish",runtime_path=key["runtime_path"],runtime_sha256=key["runtime_sha256"],
                  slot_scope_sha256=key["slot_scope_sha256"],reference_sha256=key["reference_sha256"],
                  original_reference_copy=copy.relative_to(out).as_posix(),active_original_copy=original.name)
    stage=out/"fish_active_stage"
    code=native.call(GAME/"tools/fish/vibe_adapter.py",["--project",GAME,"--output",stage,"--references",refs,"--species",spec],out,timeout,report)
    m=resolved_file(stage,"fish_stage_manifest.json");rows=json.loads(m.read_text(encoding="utf-8"))
    if len(rows)!=1:raise ValueError("unexpected active fish adapter receipt count")
    row=rows[0]
    report.update(stage_manifest=m.relative_to(out).as_posix(),stage_manifest_sha256=native.digest(m),adapter_decision=row.get("decision"))
    if code!=0 or row.get("decision")!="READY_FOR_NATIVE_VISUAL_REVIEW":
        report.update(reason="active fish adapter held exact reproduction",status="HOLD")
        return
    p=resolved_file(stage,row["candidatePath"]);a=native.actual_glb(p)
    if (row.get("noActivation") is not True or row.get("species")!=spec or "res://"+str(row.get("runtimePath"))!=key["runtime_path"]
        or row.get("activeInputSha256")!=key["runtime_sha256"] or row.get("sourceReferenceSha256")!=key["reference_sha256"]
        or row.get("candidateSha256")!=a["sha256"] or a["sha256"]!=key["runtime_sha256"] or row.get("triangles")!=a["triangles"]):
        raise ValueError("active fish exact reproduction identity/receipt mismatch")
    report.update(outputs=[{**a,"candidate":p.relative_to(out).as_posix()}],status="NO_CHANGE_OR_HOLD",
                  exact_reproduction=True,reason="reproduced bytes equal active original; no improvement or replacement claimed")


def worker(item,source_commit,timeout):
    job,jobpath,out,key,profile=item["job"],item["jobpath"],item["out"],item["key"],item.get("profile")
    out.mkdir(parents=True)
    report={"schema":"sea-ledger-godot-vibe-job-receipt-v1","status":"HOLD","production_activation":False,
            "visual_approval":False,"native_render_verified":False,"source_commit":source_commit,"job_sha256":item["job_sha256"]}
    begun=time.time()
    try:
        if native.digest(jobpath)!=item["job_sha256"] or job_key(job,jobpath,source_commit)[0]!=item["key_hash"]:raise ValueError("job or exact recipe changed after scheduling")
        # Bind early deterministic producer HOLD to the verified input, rather
        # than waiting for a successful model report to supply its source SHA.
        if key["kind"]=="missing_knowledge":
            report["reference_sha256"]=key["reference_sha256"]
        if profile:
            report["learned_from"]=item["learned_from"]
            replay(job,jobpath,out,report,key,profile,timeout)
        elif key["kind"]=="active_fish":active_fish(job,jobpath,out,report,key,timeout)
        elif key["kind"] in ("goods_feather_profile","goods_vanilla_bundle_profile","goods_clove_cluster_profile","goods_specimen_tray_profile","goods_jewelry_relief_profile"):
            if key["kind"]=="goods_feather_profile":import vibe_goods_feather_adapter as static_goods
            elif key["kind"]=="goods_vanilla_bundle_profile":import vibe_goods_vanilla_bundle_adapter as static_goods
            elif key["kind"]=="goods_clove_cluster_profile":import vibe_goods_clove_cluster_adapter as static_goods
            elif key["kind"]=="goods_specimen_tray_profile":import vibe_goods_specimen_tray_adapter as static_goods
            else:import vibe_goods_jewelry_relief_adapter as static_goods
            static_goods.run(job,jobpath,out,report,key,timeout)
        elif key["kind"]=="goods_container_profile":
            import vibe_goods_container_adapter as container
            container.run(job,jobpath,out,report,key,timeout)
        elif key["kind"]=="compact_role_uv":
            import vibe_uv_repack_stage as uv
            uv.run(job,out,report,key,timeout)
        elif key["kind"]=="role_outfit_profile":
            import vibe_role_outfit_stage as role
            role.run(job,out,report,key,timeout)
        elif key["kind"]=="active_outfit":
            import vibe_outfit_stage as outfit
            outfit.run(job,out,report,key,timeout)
        elif key["species"] in FAMILY_SPECIALISTS and key["kind"]=="missing_knowledge":
            if key.get("recipe_family")=="upright_marine_family" and any(version(k)!=v for k,v in key["extra_dependencies"].items()):raise ValueError("existing upright marine dependency identity changed")
            family_stage(key["species"]).run(job,jobpath,out,report,key,timeout)
        elif key["species"] in CLOSED_LOOP_SUPPORTED and key["kind"]=="missing_knowledge":
            from fish import marine_closed_loop_stage as loop
            loop.run(job,jobpath,out,report,key,timeout)
        elif key["species"] in MARINE_SUPPORTED and key["kind"]=="missing_knowledge":
            from fish import marine_native_stage as marine
            marine.run(job,jobpath,out,report,key,timeout)
        elif key["species"] in RAY_SUPPORTED and key["kind"]=="missing_knowledge":
            from fish import flat_ray_stage as ray
            ray.run(job,jobpath,out,report,key,timeout)
        elif key["species"] in FISH and key["kind"]=="missing_knowledge":fish(job,jobpath,out,report,key,timeout)
        else:native.run(job,jobpath,out,report,timeout)
        if native.digest(jobpath)!=item["job_sha256"] or job_key(job,jobpath,source_commit)[0]!=item["key_hash"]:raise ValueError("job or exact source changed during run")
        if key["kind"]=="missing_knowledge" and report.get("reference_sha256")!=key["reference_sha256"]:
            raise ValueError("producer receipt source does not match exact scheduled source")
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError,struct.error,AssertionError) as e:
        # An exception is not a deterministic producer terminal. Never retain
        # partial models or a stale source/activation claim; the queue can retry.
        if key["kind"]=="missing_knowledge":
            for field in ("reference_sha256","retry_same_identity","outputs","stage_manifest","stage_manifest_sha256","native_contact_repair"):
                report.pop(field,None)
        report.update(status="HOLD",reason=str(e)[:500])
    finally:
        report["began_unix"]=begun;report["finished_unix"]=time.time()
        (out/"job_receipt.json").write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    return report

def canonical_bird_slot(species,life,knowledge,receipt):
    """Existing game animal or exact canonical zoology card; no spawn permission."""
    mapping=receipt.get("canonical_mapping") or {}
    runtime_key=mapping.get("runtime_key")
    if runtime_key is not None and runtime_key!=species:raise ValueError("bird canonical runtime mapping mismatch")
    nodes={n.get("id") for n in knowledge.get("nodes",[]) if n.get("disc")=="zoology" and isinstance(n.get("id"),str)}
    declared=mapping.get("card_id")
    stage=family_stage(species) if species in FAMILY_BIRDS else None
    selector=getattr(stage,"asset_key",None) if stage else None
    trusted=bird_asset_key(species) if callable(selector) else None
    if trusted is not None:
        if trusted not in nodes or (declared is not None and declared!=trusted) or mapping.get("canonical_card_key") not in (None,trusted) or receipt.get("canonical_card_key") not in (None,trusted):raise ValueError("trusted bird canonical card mismatch")
        return {"life_species":species if species in life.get("species",{}) else None,"card_id":trusted}
    candidates=sorted(n for n in nodes if n=="zoo_"+species or n.endswith("_"+species))
    if declared is not None:
        if declared not in nodes or not (declared=="zoo_"+species or declared.endswith("_"+species)):raise ValueError("bird canonical card mapping mismatch")
        card=declared
    else:card="zoo_"+species if "zoo_"+species in nodes else (candidates[0] if len(candidates)==1 else None)
    life_key=species if species in life.get("species",{}) else None
    if not life_key and not card:raise ValueError("no existing canonical animal or knowledge card")
    return {"life_species":life_key,"card_id":card}


def bird_composite_bindings(species,receipt,commit):
    """Generic exact first-party composite provenance; maker identity remains required."""
    proof=receipt.get("provenance") or {};assembly=proof.get("assembly") or {}
    normal=assembly.get("interpolation")=="none; no scaling or recoloring"
    # Exact independently authored flamingo composite uses a different literal.
    # Its immutable source and all lossless crop/paste transforms are fixed.
    wader=(species=="flamingo" and receipt.get("reference_sha256")=="a2ebf54bdf6e2a98f83463f34111f63df25d64ee3492f4596e90c60411933678"
        and assembly=={"canvas":[2400,2150],"background_rgb":[200,200,200],"side_mirror":"horizontal flip, full 1024×1024 paste at [0,500]",
                       "front_crop":[0,0,355,1024],"front_paste":[1320,0],"dorsal_crop":[355,0,1536,1024],"dorsal_paste":[1200,1100],"interpolation":"none, no resize or recolor"})
    macaw=(species=="macaw" and receipt.get("reference_sha256")=="dabba0ec20e7d2ff91bf37e9713ac5337791fcb75b8b42c07582f91e2db254fb"
        and receipt.get("reference_git_blob")=="67816b292002327c14de689bc99aeca11db3152d"
        and assembly=={"canvas":[2400,2150],"background_rgb":[200,200,200],"side_mirror":"horizontal flip, full 1024×1024 paste at [0,500]",
                      "front_crop":[0,0,380,1024],"front_paste":[1320,0],"dorsal_crop":[380,0,1536,1024],"dorsal_paste":[1200,1100],"interpolation":"none, no resize or recolor"})
    if receipt.get("reference_origin")!="generated_original_composite" or not (normal or wader or macaw):
        raise ValueError("exact lossless composite provenance required")
    for key,rel in (("side_source","tools/beasts/ref/"+species+"_side.png"),("supplement_source","tools/birds/references/"+species+"_front_dorsal_reference.png")):
        a=proof.get(key) or {};full="godot-games/sea-ledger/"+rel
        if a.get("path")!=rel or not re.fullmatch(r"[0-9a-f]{40}",a.get("git_blob","")) or not re.fullmatch(r"[0-9a-f]{64}",a.get("sha256","")):
            raise ValueError("exact composite parent identity required")
        cmd=["git","-C",str(ROOT)]
        blob=subprocess.check_output(cmd+["rev-parse",commit+":"+full],text=True,timeout=10).strip()
        size=int(subprocess.check_output(cmd+["cat-file","-s",blob],text=True,timeout=10))
        if blob!=a["git_blob"] or size!=a.get("bytes") or not 0<size<=32*1024*1024:raise ValueError("composite parent committed size/blob mismatch")
        data=subprocess.check_output(cmd+["cat-file","-p",blob],timeout=10)
        if len(data)!=size or hashlib.sha256(data).hexdigest()!=a["sha256"]:raise ValueError("composite parent raw hash mismatch")
    return True


def registered_review_state(species,source_sha,commit):
    """Existing exact asset-only model: no remake or live placement.
    Source drift/incomplete proof is an explicit revision HOLD, not a re-bake."""
    r=GAME/"data/native_knowledge_models.json"
    if not r.is_file():return None
    resource=land_asset_key(species) if species in FAMILY_BEASTS else (bird_asset_key(species) if species in FAMILY_BIRDS else marine_asset_key(species))
    ids=[resource]+(["pac_humpback"] if species=="humpback" else [])
    doc=native.read_json(r);models=doc.get("models",{})
    if species in FAMILY_BIRDS and resource!="zoo_"+species:
        alternative="zoo_"+species
        path="godot-games/sea-ledger/assets/vibe_review/"+alternative+"_review.glb"
        if alternative in models or subprocess.check_output(["git","-C",str(ROOT),"ls-tree",commit,"--",path],text=True,timeout=10).strip():
            return {"status":"HOLD_REGISTERED_REVISION_REQUIRED","reason":"EXISTING_ALTERNATE_BIRD_REVIEW_RESOURCE_PRESERVED"}
    if MARINE_SPECIALISTS.get(species)==("fish","sea_otter_family_stage"):
        alternative="zoo_sea_otter";path="godot-games/sea-ledger/assets/vibe_review/"+alternative+"_review.glb"
        if alternative in models or subprocess.check_output(["git","-C",str(ROOT),"ls-tree",commit,"--",path],text=True,timeout=10).strip():
            return {"status":"HOLD_REGISTERED_REVISION_REQUIRED","reason":"EXISTING_ALTERNATE_SEA_OTTER_REVIEW_RESOURCE_PRESERVED"}
        path="godot-games/sea-ledger/assets/vibe_review/"+resource+"_review.glb"
        if resource not in models and subprocess.check_output(["git","-C",str(ROOT),"ls-tree",commit,"--",path],text=True,timeout=10).strip():
            return {"status":"HOLD_REGISTERED_REVISION_REQUIRED","reason":"EXISTING_ORPHAN_SEA_OTTER_REVIEW_RESOURCE_PRESERVED"}
    if MARINE_SPECIALISTS.get(species)==("fish","marine_iguana_family_stage"):
        alternative="zoo_marine_iguana";path="godot-games/sea-ledger/assets/vibe_review/"+alternative+"_review.glb"
        if alternative in models or subprocess.check_output(["git","-C",str(ROOT),"ls-tree",commit,"--",path],text=True,timeout=10).strip():
            return {"status":"HOLD_REGISTERED_REVISION_REQUIRED","reason":"EXISTING_ALTERNATE_IGUANA_REVIEW_RESOURCE_PRESERVED"}
        path="godot-games/sea-ledger/assets/vibe_review/"+resource+"_review.glb"
        if resource not in models and subprocess.check_output(["git","-C",str(ROOT),"ls-tree",commit,"--",path],text=True,timeout=10).strip():
            return {"status":"HOLD_REGISTERED_REVISION_REQUIRED","reason":"EXISTING_ORPHAN_IGUANA_REVIEW_RESOURCE_PRESERVED"}
    if MARINE_SPECIALISTS.get(species)==("fish","float_tentacle_family_stage"):
        alternative="zoo_manowar_jelly";path="godot-games/sea-ledger/assets/vibe_review/"+alternative+"_review.glb"
        if alternative in models or subprocess.check_output(["git","-C",str(ROOT),"ls-tree",commit,"--",path],text=True,timeout=10).strip():
            return {"status":"HOLD_REGISTERED_REVISION_REQUIRED","reason":"EXISTING_ALTERNATE_PHYSALIA_REVIEW_RESOURCE_PRESERVED"}
        path="godot-games/sea-ledger/assets/vibe_review/"+resource+"_review.glb"
        if resource not in models and subprocess.check_output(["git","-C",str(ROOT),"ls-tree",commit,"--",path],text=True,timeout=10).strip():
            return {"status":"HOLD_REGISTERED_REVISION_REQUIRED","reason":"EXISTING_ORPHAN_PHYSALIA_REVIEW_RESOURCE_PRESERVED"}
    found=[(i,models[i]) for i in ids if i in models and models[i].get("route")=="asset_only"]
    if not found:return None
    try:
        if len(found)!=1 or doc.get("schema")!="sea-ledger-native-knowledge-model-registry-v1":raise ValueError("ambiguous review registry")
        id,row=found[0];expected=resource+"_review"
        def obj(path):
            rel="godot-games/sea-ledger/"+path
            n=int(subprocess.check_output(["git","-C",str(ROOT),"cat-file","-s",commit+":"+rel],text=True,timeout=10))
            if not 0<n<=8*1024*1024:raise ValueError("review asset byte cap")
            return subprocess.check_output(["git","-C",str(ROOT),"show",commit+":"+rel],timeout=10)
        if hashlib.sha256(obj("data/native_knowledge_models.json")).hexdigest()!=native.digest(r):
            raise ValueError("registry not exact committed bytes")
        if (row.get("status")!="ASSET_REGISTERED_REVIEW_HOLD" or row.get("asset")!=expected or row.get("source_sha256")!=source_sha
            or row.get("visual_approval") is not False or row.get("production_activation") is not False):
            raise ValueError("registered source or scope changed")
        ph=row["registration_proof_sha256"];ch=row["candidate_sha256"]
        if not re.fullmatch(r"[0-9a-f]{64}",ph) or not re.fullmatch(r"[0-9a-f]{64}",ch):raise ValueError("invalid review identity")
        pb=obj("tools/registration_evidence/"+id+"_"+ph+".json")
        if hashlib.sha256(pb).hexdigest()!=ph or hashlib.sha256(obj("assets/vibe_review/"+expected+".glb")).hexdigest()!=ch:
            raise ValueError("registered proof or model bytes changed")
        proof=json.loads(pb);d=proof.get("decision",{});runtime=proof.get("runtime_proof",{})
        if (proof.get("schema")!="sea-ledger-native-knowledge-registration-v1" or proof.get("production_activation") is not False
            or d.get("id")!=id or d.get("route")!="asset_only" or d.get("source_sha256")!=source_sha or d.get("candidate_sha256")!=ch
            or runtime.get("candidate_sha256")!=ch or runtime.get("actual_godot_load") is not True
            or runtime.get("actual_consumer_route") is not False or runtime.get("asset_review_inactive") is not True):
            raise ValueError("exact inactive registration proof missing")
        return {"status":"SKIP_REGISTERED_EXACT_REVIEW","reason":"EXACT_REGISTERED_SOURCE_MODEL_PROOF","source_sha256":source_sha}
    except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
        return {"status":"HOLD_REGISTERED_REVISION_REQUIRED","reason":str(e)[:220]}


def discover_reference_jobs(run,source_commit):
    """Bounded direct-child scan; exact source/sidecar only, no Roblox or live placement.
    User-authorized drop folders are intake; source receipt is not visual approval.
    """
    life=native.read_json(GAME/"data/life.json");knowledge=native.read_json(GAME/"data/knowledge.json")
    jobs=[];results=[]
    # Existing exact species routes; no generic fallback/surrogate.
    bird_supported=set(native.BIRDS)|{"turkey"}|FAMILY_BIRDS
    fish_supported=set(FISH)|RAY_SUPPORTED|MARINE_SUPPORTED|CLOSED_LOOP_SUPPORTED|FAMILY_FISH
    for family,supported in (("birds",bird_supported),("fish",fish_supported)):
        folder=GAME/"tools"/family/"references"
        if not folder.exists():continue
        if folder.is_symlink() or not folder.is_dir():
            results.append({"family":family,"status":"HOLD","reason":"REFERENCE_FOLDER_NOT_CANONICAL"});continue
        files=sorted(folder.glob("*.png"))
        for source in files[:256]:
            row={"family":family,"source":source.name,"status":"HOLD"}
            try:
                match=re.fullmatch(r"([a-z][a-z0-9_]{0,79})_reference\.png",source.name)
                if family=="birds":
                    selected=[sp for sp in FAMILY_BIRDS if bird_corrected_source(sp) and source.name==Path(bird_source_path(sp)).name]
                    if len(selected)==1:match=re.fullmatch(r"("+re.escape(selected[0])+r")_pose_corrected_reference\.png",source.name)
                    if source.name=="tern_complete_views_reference.png" and bird_complete_source("tern"):match=re.fullmatch(r"(tern)_complete_views_reference\.png",source.name)
                if not match and family=="fish":
                    corrected=re.fullmatch(r"([a-z][a-z0-9_]{0,79})_dorsal_front_corrected_v1\.png",source.name)
                    if corrected and corrected.group(1) in FUSIFORM_SUPPORTED:match=corrected
                    if not match:
                        selected=[sp for sp in MARINE_SPECIALISTS if source.name==Path(marine_source_path(sp)).name]
                        if len(selected)==1:match=re.fullmatch(r"("+re.escape(selected[0])+r")_[a-z0-9_]+\.png",source.name)
                if not match:raise ValueError("UNSUPPORTED_CANONICAL_FILENAME")
                species=match.group(1);row["species"]=species
                if family=="birds" and species in FAMILY_BIRDS and source.name!=Path(bird_source_path(species)).name:
                    if (bird_corrected_source(species) or bird_complete_source(species)) and source.name==species+"_reference.png":
                        row.update(status="SKIP_SUPERSEDED_SOURCE",reason="PRESERVED_ORIGINAL_PARENT_OF_TRUSTED_CORRECTED_SOURCE");results.append(row);continue
                    raise ValueError("EXACT_SPECIALIST_SOURCE_REQUIRED")
                if family=="fish" and species in FUSIFORM_SUPPORTED|set(MARINE_SPECIALISTS) and source.name!=Path(marine_source_path(species)).name:
                    if marine_source_schema(species)=="sea-ledger-native-reference-supplement-v1" and source.name==species+"_reference.png":
                        row.update(status="SKIP_SUPERSEDED_SOURCE",reason="PRESERVED_ORIGINAL_PARENT_OF_TRUSTED_SUPPLEMENT");results.append(row);continue
                    raise ValueError("EXACT_SPECIALIST_SOURCE_REQUIRED")
                paths=["assets/animals/"+species+".glb","assets/beasts/"+species+".glb"] if family=="birds" else ["assets/animals/zoo_"+species+"_original.glb"]
                if family=="birds" and species in FAMILY_BIRDS:
                    # Existing live resource and exact stage-declared canonical
                    # key both prevent duplicate production or replacement.
                    paths.extend(["assets/animals/zoo_"+species+"_original.glb","assets/animals/"+bird_asset_key(species)+"_original.glb","assets/birds/"+species+".glb"])
                # Sparse hosted checkout can omit actual runtime model blobs;
                # the exact committed tree still proves an existing slot.
                def committed_exists(rel):
                    full=(GAME/rel).relative_to(ROOT).as_posix()
                    return bool(subprocess.run(["git","-C",str(ROOT),"ls-tree",source_commit,"--",full],capture_output=True,text=True,timeout=10).stdout.strip())
                if any((GAME/p).exists() or committed_exists(p) for p in paths):
                    row.update(status="SKIP_EXISTING_RUNTIME",reason="EXACT_RUNTIME_ASSET_EXISTS");results.append(row);continue
                if species not in supported:
                    raise ValueError("SPECIALIZED_ADAPTER_NOT_INSTALLED_OR_SUPPORTED")
                if source.is_symlink() or not source.is_file() or source.stat().st_size>32*1024*1024:
                    raise ValueError("SOURCE_NOT_CANONICAL_OR_TOO_LARGE")
                candidates=[source.with_suffix(".receipt.json"),source.with_name(source.stem+"_receipt.json")]
                present=[p for p in candidates if p.exists() or p.is_symlink()]
                if len(present)!=1:raise ValueError("EXACT_SOURCE_PROVENANCE_RECEIPT_REQUIRED")
                receipt=present[0]
                if receipt.is_symlink() or not receipt.is_file() or receipt.stat().st_size>64*1024:
                    raise ValueError("INVALID_CANONICAL_SOURCE_RECEIPT")
                d=native.read_json(receipt);raw=source.read_bytes()
                sha=native.digest(source);blob=hashlib.sha1(b"blob "+str(len(raw)).encode("ascii")+bytes([0])+raw).hexdigest()
                receipt_sha=native.digest(receipt)
                # Bind to the recorded checkout, not just a filename or newly
                # fabricated sidecar. The source producer commits its own receipt.
                for path,want in ((source,blob),(receipt,hashlib.sha1(b"blob "+str(receipt.stat().st_size).encode("ascii")+bytes([0])+receipt.read_bytes()).hexdigest())):
                    rel=path.relative_to(ROOT).as_posix()
                    got=subprocess.run(["git","-C",str(ROOT),"rev-parse",source_commit+":"+rel],capture_output=True,text=True,check=False,timeout=10)
                    if got.returncode or got.stdout.strip()!=want:raise ValueError("SOURCE_OR_RECEIPT_NOT_EXACT_COMMITTED_ORIGINAL")
                if (d.get("platform")!="godot" or any(d.get(k) is not False for k in ("visual_approval","production_activation"))):
                    raise ValueError("SOURCE_RECEIPT_SCOPE_NOT_GODOT_HOLD")
                if family=="birds":
                    corrected=bird_corrected_source(species)
                    expected_schema="sea-ledger-bird-reference-correction-v1" if corrected else "sea-ledger-bird-reference-intake-v1"
                    if (d.get("schema")!=expected_schema or d.get("species")!=species
                        or d.get("reference")!=source.name or d.get("reference_sha256")!=sha or d.get("reference_git_blob")!=blob
                        or d.get("bytes")!=len(raw) or d.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or d.get("status")!="SOURCE_ONLY_HOLD"
                        or d.get("source_semantics_verified") is not False or d.get("geometry_produced") is not False):
                        raise ValueError("BIRD_SOURCE_RECEIPT_IDENTITY_MISMATCH")
                    layout=d.get("layout",{})
                    rear_profile=(BIRD_SPECIALISTS.get(species)==("birds","ratite_family_stage")
                        and family_stage(species).PROFILES[species].get("third_view")=="rear" and layout.get("kind")=="avian_side_front_rear")
                    corrected_layout=corrected and isinstance(layout.get("panels"),list) and [x[0] if isinstance(x,list) and len(x)==6 else None for x in layout["panels"]]==["side","front","dorsal"]
                    if (layout.get("kind")!="avian_side_front_dorsal" and not rear_profile and not corrected_layout) or len(layout.get("panels",[]))!=3:
                        raise ValueError("SPECIALIZED_BIRD_LAYOUT_REQUIRED")
                    if corrected or bird_complete_source(species):bird_correction_identity(species,source,receipt,source_commit)
                    origin=d.get("reference_origin")
                    canonical_bird_slot(species,life,knowledge,d)
                    composite=origin=="generated_original_composite"
                    if composite:
                        if species not in FAMILY_BIRDS:raise ValueError("COMPOSITE_REQUIRES_TRUSTED_FAMILY")
                        bird_composite_bindings(species,d,source_commit)
                        # Generic transport origin is original; immutable receipt remains
                        # composite and exact maker profile independently validates it.
                        origin="generated_original"
                else:
                    if (d.get("schema")!=marine_source_schema(species) or d.get("target_asset_key")!=marine_source_asset_key(species)
                        or d.get("source_sha256")!=sha or d.get("source_git_blob")!=blob or d.get("source_bytes")!=len(raw)
                        or d.get("project_original") is not True or (species not in MARINE_SPECIALISTS and not (species in FAMILY_FISH and ((species=="skate" and d.get("source_review")=="HOLD_MISSING_TRUE_FRONT; preserve ventral as observed source") or (species=="pearl_oyster" and d.get("source_review")=="HOLD_LAYOUT_ANATOMY_PENDING; no visual approval") or (species=="whale_shark" and d.get("source_review")=="HOLD specialized whale-shark profile not yet implemented") or (species in FUSIFORM_SUPPORTED and d.get("source_kind")=="supplemental_dorsal_front_correction_v1" and d.get("source_review")=="HOLD_CORRECTED_SOURCE_INDEPENDENT_VALIDATION_PENDING"))) and "authorized construction attempt only" not in str(d.get("source_review","")) and not ((species=="dolphin" and d.get("source_review")=="HOLD specialized marine mammal profile not yet implemented" and sha=="2f79c866fd89e07583a57d1e1514125ea7fcb82cecad48473663a0c76e262bf6") or (species=="orca" and d.get("source_review")=="HOLD specialized cetacean profile not yet implemented" and sha=="267c483825043720de8c8701c8309fe5b8677f4879961fb182a9f6e6aa930119") or (species=="manta" and d.get("source_review")=="source_only; construction attempt review pending" and sha=="0bda211125c75e19a3407dab9b2992a10da4b9c97033353838be829174f07667")))):
                        raise ValueError("FISH_SOURCE_RECEIPT_IDENTITY_MISMATCH")
                    origin=d.get("source_origin")
                    if species in MARINE_SPECIALISTS:
                        marine_exact_identity(species,source,receipt,source_commit)
                        origin=marine_transport_origin(species,origin)
                    if species in CLOSED_LOOP_SUPPORTED and not (GAME/"tools/fish/marine_closed_loop_stage.py").is_file():raise ValueError("CLOSED_LOOP_SPECIALIST_NOT_INSTALLED")
                    if species in MARINE_SUPPORTED and not (GAME/"tools/fish/marine_native_stage.py").is_file():raise ValueError("MARINE_SPECIALIST_NOT_INSTALLED")
                    if species=="stingray" and not (GAME/"tools/fish/flat_ray_stage.py").is_file():
                        raise ValueError("RAY_SPECIALIST_NOT_INSTALLED")
                if origin not in ("user_original","generated_original","CC0"):raise ValueError("SOURCE_ORIGIN_NOT_AUTHORIZED")
                registered=registered_review_state(species,sha,source_commit)
                if registered:
                    row.update(registered);results.append(row);continue
                if len(jobs)>=MAX_JOBS:row.update(status="DEFERRED",reason="BOUNDED_QUEUE_CAP");results.append(row);continue
                job={"schema":native.SCHEMA,"platform":"godot","kind":"missing_knowledge","species":species,
                     "reference":str(source.resolve()),"reference_sha256":sha,"reference_receipt_sha256":receipt_sha,
                     "reference_origin":origin,"reference_review":"approved_for_attempt",
                     "reference_proof":"Owner-authorized canonical original folder; exact committed source receipt "+receipt_sha+"; attempt only, not visual/native approval.",
                     "requested_quality":"game_candidate"}
                if species=="turkey" and family=="birds":job["turkey_geometry_candidate"]=True
                if species in RAY_SUPPORTED|MARINE_SUPPORTED|CLOSED_LOOP_SUPPORTED|FAMILY_FISH and family=="fish":job["reference_proof"]="source_receipt_sha256:"+receipt_sha
                if family=="birds" and d.get("reference_origin")=="generated_original_composite":job["reference_proof"]="exact generated-original composite parent-bound receipt "+receipt_sha+"; attempt only"
                name=family+"_"+species+".json"
                with (run/name).open("x",encoding="utf-8") as f:json.dump(job,f,ensure_ascii=False,separators=(",",":"))
                jobs.append({"job":name})
                row.update(status="QUEUED_ATTEMPT_ONLY",source_sha256=sha,reference_receipt_sha256=receipt_sha)
            except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
                row.update(status="HOLD",reason=str(e)[:260])
            results.append(row)
        if len(files)>256:results.append({"family":family,"status":"DEFERRED","reason":"BOUNDED_FOLDER_SCAN","remaining":len(files)-256})
    queue={"schema":QUEUE_SCHEMA,"jobs":jobs}
    q=run/"discovered_queue.json"
    with q.open("x",encoding="utf-8") as f:json.dump(queue,f,ensure_ascii=False,separators=(",",":"))
    return q,jobs,results

def main():
    p=argparse.ArgumentParser(description=__doc__);mode=p.add_mutually_exclusive_group(required=True);mode.add_argument("--queue",type=Path);mode.add_argument("--discover",action="store_true");p.add_argument("--history-dir",type=Path,required=True)
    p.add_argument("--workers",type=int,default=2);p.add_argument("--timeout",type=int,default=900)
    a=p.parse_args();q=a.queue.resolve() if a.queue else None;base=a.history_dir.resolve()
    if base.is_relative_to(ROOT.resolve()):raise SystemExit("external history/staging directory required")
    if not 1<=a.workers<=MAX_WORKERS or not 1<=a.timeout<=900:raise SystemExit("bounded workers 1..4 and timeout 1..900 required")
    jobs=[]
    if q:
        queue=native.read_json(q);jobs=queue.get("jobs",[])
        if queue.get("schema")!=QUEUE_SCHEMA or not 1<=len(jobs)<=MAX_JOBS:raise SystemExit("queue schema / 1..64 explicit jobs required")
    base.mkdir(parents=True,exist_ok=True);lock=base/"queue.lock"
    try:lock.mkdir()
    except FileExistsError:raise SystemExit("queue already running or interrupted; preserve lock/history for review")
    try:
        path=base/"history.jsonl";history=history_read(path);latest={};training={};attempts={}
        for event in history:
            if event.get("event")=="completed":
                latest[event.get("key")]=event
                attempts[event.get("key")]=attempts.get(event.get("key"),0)+1
                if not event.get("learning_replay") and event.get("status")=="READY_FOR_NATIVE_VISUAL_REVIEW":training[event.get("key")]=event
        source_commit=subprocess.check_output(["git","-C",str(ROOT),"rev-parse","HEAD"],text=True).strip()
        run_id=uuid.uuid4().hex;run=base/"runs"/run_id;run.mkdir(parents=True);results=[];items=[];seen={}
        discovery=[]
        if a.discover:q,jobs,discovery=discover_reference_jobs(run,source_commit)
        for index,entry in enumerate(jobs):
            try:
                jp=(q.parent/str(entry["job"])).resolve();job=native.read_json(jp);k,key=job_key(job,jp,source_commit)
                previous=latest.get(k);profile=None;learned_from=None
                if k in seen:
                    event={"event":"duplicate_in_queue","run":run_id,"index":index,"key":k,"same_as_index":seen[k],"status":"DUPLICATE_WAIT_FOR_SAME_RUN"}
                    results.append(event);history_append(path,history,event);continue
                seen[k]=index
                if previous:
                    stage,r=event_receipt(base,previous)
                    if key.get("kind")=="active_beast" and r.get("status")=="HOLD" and beast_manifest_valid(stage,r):
                        event={"event":"active_beast_terminal_hold","run":run_id,"index":index,"key":k,
                               "prior_receipt":previous["job_receipt"],"status":"HOLD","reason":r.get("reason")}
                        results.append(event);history_append(path,history,event);continue
                    artifact_ok=reusable_artifacts(stage,r)
                    if artifact_ok and not entry.get("replay_learned"):
                        event={"event":"duplicate_verified","run":run_id,"index":index,"key":k,"prior_receipt":previous["job_receipt"],"status":"DUPLICATE_VERIFIED_REVIEW_ONLY"}
                        results.append(event);history_append(path,history,event);continue
                    if key.get("kind")=="interior_stage" and attempts.get(k,0)>=(2 if key.get("target_43") and r.get("reason")=="recipe timeout; owned subprocess tree stopped" else 1):
                        event={"event":"interior_retry_limit","run":run_id,"index":index,"key":k,
                               "prior_receipt":previous["job_receipt"],"status":"HOLD",
                               "reason":"bounded interior attempts exhausted; wait for changed source/runner"}
                        results.append(event);history_append(path,history,event);continue
                    if key.get("kind")=="missing_knowledge" and key.get("species")=="turkey" and attempts.get(k,0)>=(2 if r.get("reason")=="recipe timeout; owned subprocess tree stopped" else 1):
                        event={"event":"turkey_recipe_retry_limit","run":run_id,"index":index,"key":k,
                               "prior_receipt":previous["job_receipt"],"status":"HOLD",
                               "reason":"bounded recipe-only attempts exhausted; wait for changed source/recipe"}
                        results.append(event);history_append(path,history,event);continue
                    if key.get("kind")=="missing_knowledge" and key.get("species") in RAY_SUPPORTED|MARINE_SUPPORTED|CLOSED_LOOP_SUPPORTED|set(FAMILY_SPECIALISTS) and attempts.get(k,0)>=1:
                        event={"event":"ray_recipe_retry_limit","run":run_id,"index":index,"key":k,
                               "prior_receipt":previous["job_receipt"],"status":"HOLD","reason":"bounded specialized marine attempt exhausted; wait changed exact source/recipe/native runner"}
                        results.append(event);history_append(path,history,event);continue
                    if key.get("runtime_path") and attempts.get(k,0)>=(1 if key["kind"] in ("active_fish","active_beast") else 2):
                        event={"event":"active_retry_limit","run":run_id,"index":index,"key":k,
                               "prior_receipt":previous["job_receipt"],"status":"HOLD","reason":"bounded exact slot/source/recipe attempts exhausted; wait for changed observation or recipe"}
                        results.append(event);history_append(path,history,event);continue
                    if key["species"] in native.BIRDS and key["kind"]=="missing_knowledge":
                        teacher=training.get(k)
                        if teacher:
                            ts,tr=event_receipt(base,teacher);profile=learned_profile(ts,tr,key)
                            if profile:learned_from={"history_event_sha256":teacher["event_sha256"],"job_receipt":teacher["job_receipt"],"job_receipt_sha256":teacher["job_receipt_sha256"]}
                    if entry.get("replay_learned") and not profile:
                        raise ValueError("no exact prior measured repair-success profile; do not invent tuning")
                item={"index":index,"key_hash":k,"key":key,"job":job,"jobpath":jp,"out":run/f"job_{index:03d}","profile":profile,"learned_from":learned_from,"job_sha256":native.digest(jp)}
                items.append(item)
                history_append(path,history,{"event":"scheduled","run":run_id,"index":index,"key":k,"recipe_identity":key,"job_sha256":native.digest(jp),"learning_replay":bool(profile)})
            except (ValueError,KeyError,TypeError,OSError) as e:
                event={"event":"input_hold","run":run_id,"index":index,"status":"HOLD","reason":str(e)[:500]}
                results.append(event);history_append(path,history,event)
        with ThreadPoolExecutor(max_workers=a.workers) as ex:
            futures=[(item,ex.submit(worker,item,source_commit,a.timeout)) for item in items]
            for item,future in futures:
                r=future.result();receipt=item["out"]/"job_receipt.json"
                event={"event":"completed","run":run_id,"index":item["index"],"key":item["key_hash"],"status":r["status"],
                       "job_receipt":receipt.relative_to(base).as_posix(),"job_receipt_sha256":native.digest(receipt),
                       "outputs":[{"sha256":x.get("sha256"),"candidate":x.get("candidate")} for x in r.get("outputs",[])],
                       "learning_replay":bool(item["profile"]),"began_unix":r["began_unix"],"finished_unix":r["finished_unix"]}
                results.append(event);history_append(path,history,event)
        # Same-run duplicate is not left as an unresolved wait after the producer finishes.
        by_index={x["index"]:x for x in results}
        for waiting in list(results):
            if waiting["event"]!="duplicate_in_queue":continue
            first=by_index[waiting["same_as_index"]];verified=first["event"]=="duplicate_verified"
            if first.get("job_receipt"):
                try:
                    stage,rec=event_receipt(base,first);verified=reusable_artifacts(stage,rec)
                except (ValueError,OSError,KeyError,TypeError):verified=False
            resolved={"event":"duplicate_in_queue_resolved","run":run_id,"index":waiting["index"],"key":waiting["key"],
                      "same_as_index":waiting["same_as_index"],"status":"DUPLICATE_VERIFIED_SAME_RUN_REVIEW_ONLY" if verified else "DUPLICATE_HELD_SAME_RUN"}
            results[results.index(waiting)]=resolved;history_append(path,history,resolved)
        summary={"schema":"sea-ledger-godot-vibe-batch-receipt-v1","run":run_id,"workers":a.workers,
                 "production_activation":False,"visual_approval":False,"results":sorted(results,key=lambda x:x["index"]),**({"discovery":discovery} if a.discover else {})}
        (run/"batch_receipt.json").write_text(json.dumps(summary,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
        print(json.dumps(summary,indent=2,ensure_ascii=False))
    finally:lock.rmdir()

if __name__=="__main__":main()
