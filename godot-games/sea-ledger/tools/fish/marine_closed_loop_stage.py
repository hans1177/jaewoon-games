#!/usr/bin/env python3
"""Exact existing source queue routes for measured lobster and manta repair.
Lobster: real baseline and one measured texture remap. Manta: exact source
preflight selects the corrected V2; archived V1 comparison is not a fresh loop.
No arbitrary source, new placement, visual approval or runtime activation.
"""
import argparse,json,shutil,sys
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
 "lobster":{"source_sha":"6e3a05052fe263636c23973c651d6eee9ee55aef5ee378c185f8ebefb46e247a","source_blob":"d8356dcacde451d2e7800b5ec2bafe523f208293","receipt_blob":"ed3568e14bdc90e235cc19f4ba5ff6092db2202c",
   "review":"authorized construction attempt only; independent model fit and native visual verification pending","recipe_family":"clawed_crustacean","joints":59,"clips":6,"budget":{"pc":31000,"mobile":13000},
   "files":("crustacean_generator.py","crustacean_auto_repair.py","crustacean_motion_probe.gd","crustacean_auto_repair_observation.json","crustacean_lobster_observation.json")},
 "manta":{"source_sha":"0bda211125c75e19a3407dab9b2992a10da4b9c97033353838be829174f07667","source_blob":"f279797afadc1b9ab4350053bbec74bb8ebbf2d0","receipt_blob":"256f3b9859c8cd81300747afa82aa58bb0c353f5",
   "review":"source_only; construction attempt review pending","recipe_family":"manta_flat_ray","joints":20,"clips":13,"budget":{"pc":18000,"mobile":7100},
   "files":("manta_profile.py","manta_motion_probe.gd","evidence/manta_native_receipt.json","evidence/specialist_repair_fixture_receipt.json","cetacean_generator.py")}}
SUPPORTED=set(PROFILES)
def sha(p):return native.digest(p)
def identity(job,jobpath,commit):
    species=job.get("species")
    if species not in PROFILES or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported exact closed-loop profile")
    p=PROFILES[species];ref=native.validate_reference(job,jobpath)
    source="tools/fish/references/"+species+"_reference.png";receipt="tools/fish/references/"+species+"_reference_receipt.json"
    src=shared.committed(source,commit);rc=shared.committed(receipt,commit);d=native.read_json(GAME/receipt)
    if (ref!=(GAME/source).resolve() or src["blob"]!=p["source_blob"] or src["sha256"]!=p["source_sha"] or rc["blob"]!=p["receipt_blob"]
        or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
        or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot" or d.get("source_origin")!="generated_original"
        or d.get("target_asset_key")!="zoo_"+species or d.get("source_sha256")!=p["source_sha"] or d.get("source_git_blob")!=p["source_blob"] or d.get("source_bytes")!=ref.stat().st_size
        or d.get("source_review")!=p["review"] or d.get("project_original") is not True or d.get("visual_approval") is not False or d.get("production_activation") is not False):
        raise ValueError("exact closed-loop original/profile provenance mismatch")
    key="zoo_"+species
    if not any(n.get("id")==key and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):raise ValueError("canonical zoology slot absent")
    if not any(native.read_json(GAME/f).get("cards",{}).get(key,{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical card absent")
    rel="godot-games/sea-ledger/assets/animals/"+key+"_original.glb"
    if shared.git("ls-tree",commit,"--",rel) or (ROOT/rel).exists():raise ValueError("existing runtime model preserved")
    files=["tools/fish/marine_closed_loop_stage.py","tools/fish/flat_ray_stage.py","tools/fish/flat_ray_generator.py","tools/fish/fish_gltf.py","tools/fish/swim_motion.py","tools/vibe_native_job.py","tools/vibe_correction_memory.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json"]
    files+=["tools/fish/"+f for f in p["files"]]
    if species=="manta":files.append("tools/vibe_specialist_repair.py")
    bindings={f:shared.committed(f,commit) for f in files}
    return {"recipe_family":p["recipe_family"],"reference_sha256":p["source_sha"],"source_receipt_sha256":rc["sha256"],"implementation":bindings["tools/fish/marine_closed_loop_stage.py"]["sha256"],
            "dispatch_protocol":"exact_closed_loop_profile_v1","recipe_sources":bindings,"target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}
def native_classification(result,stderr=""):
    # A known Godot headless dummy renderer message is never clean technical
    # approval. Motion metrics can be separately proven; all other errors HOLD.
    lines=stderr.splitlines();errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
    known=bool(errors) and all(lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines) and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)
    if not result or (errors and not known):return "HOLD_NATIVE_MOTION"
    return "NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if known else "NATIVE43_TECHNICAL_MOTION_PASS"
def lobster_source_panels(ref):
    import numpy as np
    from PIL import Image
    from scipy import ndimage
    with Image.open(ref) as im:a=np.asarray(im.convert("RGB"),dtype=float)
    if a.shape!=(1254,1254,3):raise ValueError("lobster exact panel dimensions changed")
    bg=np.median(np.concatenate((a[:5].reshape(-1,3),a[-5:].reshape(-1,3),a[:,:5].reshape(-1,3),a[:,-5:].reshape(-1,3))),axis=0)
    labels,_=ndimage.label(ndimage.binary_closing(np.max(abs(a-bg),2)>30,iterations=2))
    counts=np.bincount(labels.ravel());counts[0]=0;parts=[]
    for k in np.argsort(counts)[-3:][::-1]:
        y,x=np.where(labels==k)
        if len(x)<50000:raise ValueError("exact observed lobster panel unresolved")
        parts.append(([int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1)],float(y.mean()),float(x.mean())))
    parts.sort(key=lambda r:r[1]);top=parts[0];side,front=sorted(parts[1:],key=lambda r:r[2])
    if not top[0][3]<min(side[0][1],front[0][1]):raise ValueError("lobster source views overlap")
    return {"dorsal":top[0],"side":side[0],"front":front[0]}
def produce(ref,stage,species):
    p=PROFILES[species];stage.mkdir(exist_ok=False);exe=shared.engine();rows=[]
    if species=="lobster":
        import crustacean_auto_repair as loop
        archive=native.read_json(GAME/"tools/fish/crustacean_auto_repair_observation.json")
        for lod in ("pc","mobile"):
            folder=stage/lod;doc=loop.run(ref,folder,lod,exe)
            selected=folder/doc["selected_candidate"]
            item=doc["candidate"] if doc["selected_candidate"].startswith("candidate/") else doc["baseline"]
            if sha(selected)!=item["sha256"]:raise ValueError("lobster exact selected candidate mismatch")
            new=item["native"];status="HOLD_NATIVE_43_UNAVAILABLE"
            if new["status"]=="NATIVE_MOTION_PASS":
                status=native_classification(new.get("result",{}).get("failures")==0,new.get("stderr",""))
            elif new["status"]!="HOLD_NATIVE_43_UNAVAILABLE":status="HOLD_NATIVE_MOTION"
            old=archive.get("prior_exact_native_candidate_evidence",{}).get(lod,{})
            archived=(old.get("sha256")==sha(selected) and old.get("prior_native",{}).get("failures")==0)
            rows.append({"lod":lod,"selected":selected.relative_to(stage).as_posix(),"selected_sha256":sha(selected),
                         "producer_receipt":(selected.parent/"receipt.json").relative_to(stage).as_posix(),
                         "repair_receipt":(folder/"auto_repair_receipt.json").relative_to(stage).as_posix(),
                         "baseline":(folder/doc["baseline"]["candidate"]).relative_to(stage).as_posix(),"baseline_sha256":doc["baseline"]["sha256"],
                         "repair_result":doc.get("result"),"technical_status":status,"archived_native_candidate_exact":archived})
    else:
        import manta_profile as maker
        # Exact observed source preflight selects the corrected V2 recipe
        # directly, not a knowingly rejected V1. Its earlier real repair
        # comparison exists as archived evidence, not a new loop.
        (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated manta source review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        archive=native.read_json(GAME/"tools/fish/evidence/manta_native_receipt.json")
        for lod in ("pc","mobile"):
            rec=maker.produce(ref,stage/lod,lod);model=stage/lod/rec["glb"]
            anchors=rec.get("measured_anchors",{})
            if not (anchors.get("auto_recipe_selection")=="spanwise_swept_wings_and_split_atlas_seams" and anchors.get("source_columns_with_gap_over_8px",0)>0):raise ValueError("exact source gap detector did not select known V2")
            proof=None;status="HOLD_NATIVE_43_UNAVAILABLE"
            if exe:
                proof=shared.probe(exe,stage,"manta_motion_probe.gd",model,[])
                metric=proof["metrics"];log=stage/proof["artifact"]
                good=proof["exit_code"]==0 and metric.get("failures")==0 and len(metric.get("clip_rows",[]))==13 and len(metric.get("transition_rows",[]))==2 and all(x.get("pass") is True for x in metric["clip_rows"]+metric["transition_rows"])
                status=native_classification(good,log.read_text())
            expected=archive.get("v2_"+lod,{})
            archived=(expected.get("producer",{}).get("glb_sha256")==sha(model) and expected.get("native",{}).get("failures")==0)
            rows.append({"lod":lod,"selected":model.relative_to(stage).as_posix(),"selected_sha256":sha(model),"producer_receipt":(model.parent/"receipt.json").relative_to(stage).as_posix(),
                         "technical_status":status,"native_motion_proof":proof,"source_preflight":anchors,"archived_native_candidate_exact":archived,
                         "repair_result":"SOURCE_PREFLIGHT_SELECTED_CORRECTED_V2; ARCHIVED_V1_V2_COMPARISON_ONLY"})
    manifest={"schema":"sea-ledger-marine-closed-loop-stage-v1","species":species,"source_sha256":sha(ref),"native_runner_sha256":shared.TARGET_43_SHA if exe else None,
              "rows":rows,"status":"REVIEW_HOLD","reason":"UNRESOLVED_SOURCE_ANATOMY_AND_NATIVE_VISUAL_APPROVAL; "+",".join(sorted(set(r["technical_status"] for r in rows))),
              "source_panels":lobster_source_panels(ref) if species=="lobster" else None,
              "experience_eligibility":"KNOWN_EXACT_TEACHER_SOURCE; NO_FRESH_CROSS_SOURCE_CLAIM",
              "retry_same_identity":False,"visual_approval":False,"production_activation":False,"native_render_verified":False}
    (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
    species=job["species"];p=PROFILES[species];ref=native.validate_reference(job,jobpath)
    copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if sha(copy)!=p["source_sha"]:raise ValueError("exact retained source mismatch")
    stage=out/"closed_loop_stage"
    code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",species],out,timeout,report)
    if code:
        report.update(status="HOLD",reason="specialist refused exact source; changed recipe needed",retry_same_identity=False);return
    manifest=stage/"manifest.json";m=native.read_json(manifest)
    if (m.get("schema")!="sea-ledger-marine-closed-loop-stage-v1" or m.get("species")!=species or m.get("source_sha256")!=p["source_sha"] or m.get("native_runner_sha256")!=key["target_43_sha256"]
        or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"] or any(m.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))):raise ValueError("closed-loop stage identity mismatch")
    outputs=[]
    for row in m["rows"]:
        lod=row["lod"];path=native.within(stage,row["selected"]);rpath=native.within(stage,row["producer_receipt"]);r=native.read_json(rpath)
        a=native.actual_glb(path)
        if (a["sha256"]!=row["selected_sha256"] or a["sha256"]!=r["glb_sha256"] or r.get("source_sha256")!=p["source_sha"] or r.get("lod")!=lod
            or a["joints"]!=p["joints"] or a["triangles"]!=r["triangles"] or not 0<a["triangles"]<=p["budget"][lod] or len(a["clips"])!=p["clips"] or set(a["clips"])!=set(r["clips"])
            or any(r.get(k) is not False for k in ("visual_approval","production_activation","native_render_verified"))
            or any(a["topology"][k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))):raise ValueError("closed-loop exact candidate geometry/rig mismatch")
        outputs.append({**a,"candidate":path.relative_to(out).as_posix(),"lod":lod,"technical_status":row["technical_status"],"repair_result":row["repair_result"],
                        "archived_native_candidate_exact":row["archived_native_candidate_exact"]})
        outputs.append({"candidate":rpath.relative_to(out).as_posix(),"sha256":sha(rpath),"artifact_kind":"proof"})
        if species=="lobster":
            repair=native.within(stage,row["repair_receipt"]);d=native.read_json(repair);baseline=native.within(stage,row["baseline"])
            if d.get("source_sha256")!=p["source_sha"] or d.get("repair_attempts",2)>1 or d.get("max_repair_attempts")!=1 or sha(baseline)!=row["baseline_sha256"] or d.get("production_activation") is not False or d.get("visual_approval") is not False:raise ValueError("bounded lobster repair evidence mismatch")
            if path!=baseline:
                if not all(d.get("comparison",{}).get(k) is True for k in ("same_geometry_skin_animation","same_anatomy_evidence","strict_measured_improvement")):raise ValueError("lobster comparison not proven")
                outputs.append({"candidate":baseline.relative_to(out).as_posix(),"sha256":sha(baseline),"artifact_kind":"repair_baseline"})
            outputs.append({"candidate":repair.relative_to(out).as_posix(),"sha256":sha(repair),"artifact_kind":"bounded_repair_proof"})
        elif row.get("native_motion_proof"):
            log=native.within(stage,row["native_motion_proof"]["artifact"])
            if sha(log)!=row["native_motion_proof"]["sha256"]:raise ValueError("manta native proof mismatch")
            outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
    outputs.append({"candidate":manifest.relative_to(out).as_posix(),"sha256":sha(manifest),"artifact_kind":"proof"})
    statusset={r["technical_status"] for r in m["rows"]}
    report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family=p["recipe_family"],reference_sha256=p["source_sha"],implementation_sha256=key["implementation"],
                  original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),outputs=outputs,
                  native_43_motion_proof={"status":next(iter(statusset)) if len(statusset)==1 else "HOLD_NATIVE_MOTION","engine_sha256":m["native_runner_sha256"]},
                  technical_motion_verified=statusset<={"NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD"},
                  source_panels=m.get("source_panels"),experience_eligibility=m["experience_eligibility"],retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
    q=argparse.ArgumentParser();q.add_argument("--produce",action="store_true",required=True);q.add_argument("--reference",type=Path,required=True);q.add_argument("--output",type=Path,required=True);q.add_argument("--species",choices=tuple(SUPPORTED),required=True)
    a=q.parse_args();produce(a.reference,a.output,a.species)
