#!/usr/bin/env python3
"""Exact missing-knowledge specialists: dolphin cetacean and oyster bivalve.
Authorized attempt only; existing Godot native queue, no world placement or visual approval.
"""
import argparse,json,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
try:
    from . import flat_ray_stage as shared
except ImportError:
    import flat_ray_stage as shared

PROFILES={
 "dolphin":{"family":"cetacean","source_sha":"2f79c866fd89e07583a57d1e1514125ea7fcb82cecad48473663a0c76e262bf6",
   "source_blob":"20d0ea67ae09d95af2f068456e69b783ea042a49","receipt_blob":"5e3178cc421e25a6360f370f46a685be42102a97",
   "source_review":"HOLD specialized marine mammal profile not yet implemented","generator":"cetacean_generator.py","probe":"cetacean_motion_probe.gd",
   "schema":"sea-ledger-cetacean-producer-v1","joints":13,"clips":13,"budget":{"pc":11000,"mobile":5000}},
 "orca":{"family":"cetacean","source_sha":"267c483825043720de8c8701c8309fe5b8677f4879961fb182a9f6e6aa930119",
   "source_blob":"5d97026a2a85d70e14bcfbd6c7e033b6f0fa6d3c","receipt_blob":"229f89fbf1a47b1915283db21298755e30a0374c",
   "source_review":"HOLD specialized cetacean profile not yet implemented","generator":"orca_profile.py","probe":"cetacean_motion_probe.gd",
   "schema":"sea-ledger-orca-producer-v1","joints":13,"clips":13,"budget":{"pc":11000,"mobile":5000}},
 "oyster":{"family":"bivalve","source_sha":"f608c4bbde43f38e0dcf1c05620c9c6775a19d64f2567b039f092b15ba3cb691",
   "source_blob":"a004633b88019be25bdb5dcc888d7799629471fa","receipt_blob":"b24949af9dc9c08b35dcc06fb605f57bfa74d118",
   "source_review":"authorized construction attempt only; independent model fit and native visual verification pending",
   "generator":"bivalve_generator.py","probe":"bivalve_motion_probe.gd","schema":"sea-ledger-bivalve-candidate-v2","joints":3,"clips":5,
   "budget":{"pc":35000,"mobile":12000}}}
MARINE_SUPPORTED=set(PROFILES)
def sha(p):return native.digest(p)
def identity(job,jobpath,source_commit):
    species=job.get("species")
    if species not in PROFILES or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":
        raise ValueError("unsupported exact marine specialist")
    p=PROFILES[species];ref=native.validate_reference(job,jobpath)
    source="tools/fish/references/"+species+"_reference.png";receipt="tools/fish/references/"+species+"_reference_receipt.json"
    src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit)
    d=native.read_json(GAME/receipt)
    if (ref!=(GAME/source).resolve() or src["blob"]!=p["source_blob"] or src["sha256"]!=p["source_sha"] or rc["blob"]!=p["receipt_blob"]
        or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
        or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot" or d.get("source_origin")!="generated_original"
        or d.get("project_original") is not True or d.get("source_sha256")!=p["source_sha"] or d.get("source_git_blob")!=p["source_blob"]
        or d.get("target_asset_key")!="zoo_"+species or d.get("source_bytes")!=ref.stat().st_size
        or d.get("source_review")!=p["source_review"] or d.get("visual_approval") is not False or d.get("production_activation") is not False):
        raise ValueError("exact marine original/profile provenance mismatch")
    # Dolphin's immutable intake reason predated this specialist. Its exact
    # previously blocked receipt can enter only this owner's explicitly
    # authorized attempt, not become source semantics or visual approval.
    files=("tools/fish/marine_native_stage.py","tools/fish/"+p["generator"],"tools/fish/"+p["probe"],
           "tools/fish/flat_ray_stage.py","tools/fish/fish_gltf.py","tools/fish/swim_motion.py",
           "tools/vibe_native_job.py","tools/vibe_native_batch.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json")
    if species=="orca":files+=("tools/fish/cetacean_generator.py",)
    bindings={f:shared.committed(f,source_commit) for f in files}
    key="zoo_"+species
    if not any(n.get("id")==key and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):
        raise ValueError("existing canonical zoology slot absent")
    if not any(native.read_json(GAME/f).get("cards",{}).get(key,{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):
        raise ValueError("existing canonical card absent")
    rel="godot-games/sea-ledger/assets/animals/"+key+"_original.glb"
    if shared.git("ls-tree",source_commit,"--",rel) or (ROOT/rel).exists():raise ValueError("exact live marine model already exists")
    return {"recipe_family":p["family"],"reference_sha256":p["source_sha"],"source_receipt_sha256":rc["sha256"],
            "implementation":bindings["tools/fish/"+p["generator"]]["sha256"],"recipe_sources":bindings,
            "target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
def produce(ref,stage,species):
    p=PROFILES[species];stage.mkdir(exist_ok=False)
    (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated source-bound marine review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    exe=shared.engine();rows=[]
    if species=="dolphin":
        from cetacean_generator import produce as build
    elif species=="orca":
        from orca_profile import produce as orca_build
        def build(ref,out,species,lod):return orca_build(ref,out,lod)
    else:
        from bivalve_generator import produce as build
    for lod in ("pc","mobile"):
        r=build(ref,stage/lod,species,lod);model=stage/lod/r["glb"]
        status="HOLD_TARGET43_UNAVAILABLE";proof=None
        if exe:
            proof=shared.probe(exe,stage,p["probe"],model,[]);m=proof["metrics"]
            log=stage/proof["artifact"]
            raw=log.read_text()
            lines=raw.splitlines()
            errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
            dummy_only=bool(errors) and all(lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines)
                 and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)
            # This known headless rendering diagnostic is NOT ignored as visual
            # or full technical approval. Keep native motion measurements
            # distinct from renderer HOLD; unknown diagnostics fail closed.
            good=(proof["exit_code"]==0 and m.get("failures")==0 and (not errors or dummy_only))
            if species in ("dolphin","orca"):
                good=good and m.get("bone_count")==13 and len(m.get("clips",[]))==13 and len(m.get("transitions",[]))==2 and all(x.get("pass") is True for x in m["clips"]+m["transitions"])
            else:
                good=good and m.get("bones")==3 and m.get("meshes")==4 and len(m.get("rows",[]))==5 and all(x.get("pass") is True for x in m["rows"])
            status=("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if dummy_only else "NATIVE43_TECHNICAL_MOTION_PASS") if good else "HOLD_NATIVE_MOTION"
        rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"technical_status":status,"native_motion_proof":proof})
    manifest={"schema":"sea-ledger-marine-specialist-stage-v1","species":species,"source_sha256":sha(ref),"rows":rows,
              "native_runner_sha256":shared.TARGET_43_SHA if exe else None,"status":"REVIEW_HOLD",
              "reason":("VENTRAL_AND_TRUE_FLUKE_VIEW_MISSING" if species in ("dolphin","orca") else "HIDDEN_VALVE_THICKNESS_AND_TISSUE_DEPTH_INFERRED")+"; visual/native render approval separate",
              "retry_same_identity":False,"native_render_verified":False,"visual_approval":False,"production_activation":False}
    (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
    species=job["species"];p=PROFILES[species];ref=native.validate_reference(job,jobpath)
    copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if sha(copy)!=p["source_sha"]:raise ValueError("exact original copy mismatch")
    stage=out/"marine_stage"
    code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",species],out,timeout,report)
    if code:
        report.update(status="HOLD",reason="specialist refused source; exact changed recipe required",retry_same_identity=False);return
    manifest=stage/"manifest.json";m=native.read_json(manifest)
    if (m.get("schema")!="sea-ledger-marine-specialist-stage-v1" or m.get("species")!=species or m.get("source_sha256")!=p["source_sha"]
        or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]
        or any(m.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation"))):
        raise ValueError("marine stage manifest identity mismatch")
    outputs=[]
    for row in m["rows"]:
        lod=row["lod"];rpath=native.within(stage,row["receipt"]);r=native.read_json(rpath)
        if (sha(rpath)!=row["receipt_sha256"] or r.get("schema")!=p["schema"] or r.get("species")!=species or r.get("source_sha256")!=p["source_sha"]
            or r.get("lod")!=lod or any(r.get(k) is not False for k in ("native_render_verified","visual_approval","production_activation"))):
            raise ValueError("marine producer receipt identity mismatch")
        candidate=native.within(rpath.parent,r["glb"]);a=native.actual_glb(candidate)
        count=r.get("triangles",sum(x["triangles"] for x in r["geometry"].values()))
        if (a["sha256"]!=r["glb_sha256"] or a["joints"]!=p["joints"] or a["triangles"]!=count or not 0<count<=p["budget"][lod]
            or len(a["clips"])!=p["clips"] or set(a["clips"])!=set(r["clips"])
            or any(a["topology"][k]!=0 for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))):
            raise ValueError("marine geometry/rig/LOD budget mismatch")
        outputs.append({**a,"lod":lod,"candidate":candidate.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
        outputs.append({"candidate":rpath.relative_to(out).as_posix(),"sha256":sha(rpath),"artifact_kind":"proof"})
        proof=row.get("native_motion_proof")
        if proof:
            log=native.within(stage,proof["artifact"])
            if sha(log)!=proof["sha256"]:raise ValueError("marine native motion proof mismatch")
            outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
    outputs.append({"candidate":manifest.relative_to(out).as_posix(),"sha256":sha(manifest),"artifact_kind":"proof"})
    report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family=p["family"],reference_sha256=p["source_sha"],
                  implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),
                  stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),outputs=outputs,
                  technical_motion_verified=all(r["technical_status"] in ("NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD") for r in m["rows"]),
                  native_43_motion_proof={"status":"NATIVE43_TECHNICAL_MOTION_PASS" if all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]) else ("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if all(r["technical_status"] in ("NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD") for r in m["rows"]) else "HOLD_NATIVE_MOTION"),"engine_sha256":m["native_runner_sha256"]},
                  retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("--produce",action="store_true",required=True);parser.add_argument("--reference",type=Path,required=True);parser.add_argument("--output",type=Path,required=True);parser.add_argument("--species",choices=tuple(PROFILES),required=True)
    args=parser.parse_args();produce(args.reference,args.output,args.species)
