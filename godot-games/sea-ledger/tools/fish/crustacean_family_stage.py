#!/usr/bin/env python3
"""Exact clawless crustacean-family specialist; legacy marine identities unchanged.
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

PROFILES={}
for species,profile in json.loads(Path(__file__).with_name("crustacean_family_profiles.json").read_text()).items():
    if profile["key"]!="zoo_"+species:raise ValueError("invalid exact crustacean family key")
    PROFILES[species]={**profile,"family":"clawless_crustacean","source_sha":profile["source_sha256"],
        "generator":"crustacean_family_generator.py","probe":"crustacean_family_motion_probe.gd",
        "schema":"sea-ledger-clawless-crustacean-candidate-v1","joints":57,"clips":5,"budget":{"pc":31000,"mobile":13000}}
SUPPORTED=frozenset(PROFILES)
def source_path(species):
    if species not in SUPPORTED:raise ValueError("unsupported exact crustacean profile")
    return "tools/fish/references/"+species+"_dorsal_corrected_v2.png"
def canonical_card_key(species):
    if species not in SUPPORTED:raise ValueError("unsupported crustacean species")
    return PROFILES[species]["canonical_card_id"]
def sha(p):return native.digest(p)
def identity(job,jobpath,source_commit):
    species=job.get("species")
    if species not in PROFILES or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported crustacean family")
    p=PROFILES[species];ref=native.validate_reference(job,jobpath)
    source="tools/fish/references/"+species+"_dorsal_corrected_v2.png";receipt=source[:-4]+"_receipt.json"
    orig="tools/fish/references/"+species+"_reference.png";orig_receipt=orig[:-4]+"_receipt.json"
    src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit)
    parent=shared.committed(orig,source_commit);parent_rc=shared.committed(orig_receipt,source_commit)
    d=native.read_json(GAME/receipt);base=native.read_json(GAME/orig_receipt);condition=d.get("conditioned_on",{})
    if (ref!=(GAME/source).resolve() or src["blob"]!=p["source_git_blob"] or src["sha256"]!=p["source_sha"] or rc["blob"]!=p["source_receipt_git_blob"]
        or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
        or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot" or d.get("source_origin")!="generated_original"
        or d.get("project_original") is not True or d.get("source_sha256")!=p["source_sha"] or d.get("source_git_blob")!=p["source_git_blob"]
        or d.get("target_asset_key")!="zoo_"+species or d.get("source_bytes")!=ref.stat().st_size or d.get("source_kind")!="supplemental_dorsal_correction_v2"
        or d.get("source_review")!="HOLD_CORRECTED_SOURCE_INDEPENDENT_VALIDATION_PENDING" or d.get("visual_approval") is not False or d.get("production_activation") is not False
        or parent["sha256"]!=p["parent_source_sha256"] or base.get("source_sha256")!=parent["sha256"]
        or condition.get("source_sha256")!=parent["sha256"] or condition.get("source_git_blob")!=parent["blob"] or condition.get("source_receipt_git_blob")!=parent_rc["blob"]):
        raise ValueError("corrected source or exact parent lineage mismatch")
    files=("tools/fish/crustacean_family_stage.py","tools/fish/crustacean_family_generator.py","tools/fish/crustacean_family_motion_probe.gd",
           "tools/fish/crustacean_family_profiles.json","tools/fish/crustacean_generator.py","tools/fish/flat_ray_stage.py",
           "tools/fish/fish_gltf.py","tools/fish/swim_motion.py","tools/vibe_native_job.py","tools/vibe_native_batch.py",
           "data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json",orig,orig_receipt)
    bindings={f:shared.committed(f,source_commit) for f in files}
    key="zoo_"+species;card=canonical_card_key(species)
    if not any(n.get("id")==card and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical zoology slot absent")
    if not any(native.read_json(GAME/f).get("cards",{}).get(card,{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical card absent")
    rel="godot-games/sea-ledger/assets/animals/"+key+"_original.glb"
    if shared.git("ls-tree",source_commit,"--",rel) or (ROOT/rel).exists():raise ValueError("existing native model preserved")
    return {"recipe_family":p["family"],"reference_sha256":p["source_sha"],"source_receipt_sha256":rc["sha256"],
        "implementation":bindings["tools/fish/crustacean_family_generator.py"]["sha256"],"recipe_sources":bindings,"target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
def produce(ref,stage,species):
    p=PROFILES[species];stage.mkdir(exist_ok=False)
    (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated source-bound marine review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    exe=shared.engine();rows=[]
    from crustacean_family_generator import produce as build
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
            good=good and m.get("bones")==p["joints"] and len(m.get("rows",[]))==p["clips"] and any(x.get('clip')=='Walk' and x.get('driven_bones')==10 for x in m['rows']) and all(x.get("pass") is True for x in m["rows"])
            status=("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if dummy_only else "NATIVE43_TECHNICAL_MOTION_PASS") if good else "HOLD_NATIVE_MOTION"
        rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"technical_status":status,"native_motion_proof":proof})
    manifest={"schema":"sea-ledger-marine-specialist-stage-v1","species":species,"source_sha256":sha(ref),"rows":rows,
              "native_runner_sha256":shared.TARGET_43_SHA if exe else None,"status":"REVIEW_HOLD",
              "reason":"CORRECTED_DORSAL_ONLY; HIDDEN_DEPTH_AND_UNDERSIDE_INFERRED"+"; visual/native render approval separate",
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
        count=r["triangles"]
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
