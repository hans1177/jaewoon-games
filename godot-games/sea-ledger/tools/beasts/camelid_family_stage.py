#!/usr/bin/env python3
"""Source-bound camelid review stage: exact existing source → one known baseline
→ one actual source-supported index-only repair. No automatic activation.
"""
import argparse,json,shutil,subprocess,sys
from pathlib import Path
from importlib.metadata import version,PackageNotFoundError
GAME=Path(__file__).resolve().parents[2]; ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
sys.path.insert(0,str(GAME/"tools/beasts"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
PROFILES=json.loads(Path(__file__).with_name("camelid_family_profiles.json").read_text())
SUPPORTED=frozenset(PROFILES)
EXTRA_PINS={"fast-simplification":"0.2.0","scikit-image":"0.26.0"}
def sha(p):return native.digest(p)
def asset_key(s):return PROFILES[s]["asset_id"]
def source_path(s):return PROFILES[s]["source"]
def receipt_path(s):return PROFILES[s]["receipt"]
def identity(job,jobpath,source_commit):
    s=job.get("species")
    if s not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported exact camelid profile")
    p=PROFILES[s];ref=native.validate_reference(job,jobpath);rel=source_path(s);rr=receipt_path(s)
    src=shared.committed(rel,source_commit);rec=shared.committed(rr,source_commit);d=native.read_json(GAME/rr)
    if (ref!=(GAME/rel).resolve() or src!={"blob":p["source_git_blob"],"sha256":p["source_sha256"]} or rec["blob"]!=p["source_receipt_git_blob"]
        or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot" or d.get("target_asset_key")!=s or d.get("species")!=s
        or d.get("source_path")!=rel or d.get("source_sha256")!=src["sha256"] or d.get("source_git_blob")!=src["blob"]
        or d.get("source_bytes")!=ref.stat().st_size or [d.get("width"),d.get("height")]!=p["source_dimensions"] or d.get("mode")!="RGB"
        or d.get("source_kind")!="quadruped_side_front_rear_reference" or d.get("source_review")!="HOLD_SOURCE_NATIVE_VALIDATION_PENDING"
        or d.get("source_origin")!="generated_original" or d.get("project_original") is not True or d.get("runtime_glb_present") is not False
        or any(d.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))
        or job.get("reference_receipt_sha256")!=rec["sha256"] or job.get("reference_proof")!="source_receipt_sha256:"+rec["sha256"]):
        raise ValueError("exact camelid independent source proof mismatch")
    for f in ("assets/beasts/"+s+".glb","assets/animals/"+s+".glb","assets/animals/"+s+"_original.glb","assets/animals/zoo_"+s+"_original.glb"):
        if (GAME/f).exists() or shared.git("ls-tree",source_commit,"--","godot-games/sea-ledger/"+f):raise ValueError("existing exact model preserved")
    paths=["tools/beasts/camelid_family_stage.py","tools/beasts/camelid_family_profiles.json","tools/beasts/camelid_source_probe.py","tools/beasts/camelid_source_hold_profiles.json",
      "tools/beasts/source_surface_sliver_repair.py","tools/beasts/evidence/camel_padded_source_observation.json",p["repair_observation"],"tools/beasts/beast.py","tools/beasts/auto.py","tools/beasts/heads.py",
      "tools/beasts/quadruped_family_stage.py","tools/beasts/quadruped_family_motion_probe.gd","tools/vibe_native_job.py","tools/vibe_native_batch.py","tools/fish/flat_ray_stage.py","scripts/port_country.gd","scripts/port_traffic.gd"]
    bindings={f:shared.committed(f,source_commit) for f in paths}
    country=(GAME/paths[-2]).read_text();traffic=(GAME/paths[-1]).read_text()
    if 'static func beast(k: String) -> ArrayMesh:' not in country or '"camel": [' not in country or '"camel" if "낙타" in kind' not in traffic or 'var bm := Country.beast(beast)' not in traffic:
        raise ValueError("existing camel procedural fallback slot not proven")
    return {"recipe_family":"camelid_padded_source","reference_sha256":src["sha256"],"source_receipt_sha256":rec["sha256"],
      "implementation":bindings["tools/beasts/camelid_family_stage.py"]["sha256"],"recipe_sources":bindings,"extra_dependencies":EXTRA_PINS,
      "target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}

def validate_review(p,baseline,candidate,repair):
    from beasts import source_surface_sliver_repair as sliver
    if (sha(baseline)!=p["baseline_sha256"] or sha(candidate)!=p["candidate_sha256"]
        or repair.get("schema")!="sea-ledger-source-surface-sliver-repair-v1" or repair.get("baseline_sha256")!=p["baseline_sha256"] or repair.get("candidate_sha256")!=p["candidate_sha256"]
        or repair.get("normalized_source_sha256")!=p["normalized_source_sha256"] or repair.get("source_metadata_sha256")!=p["source_metadata_sha256"]
        or [r.get("indices") for r in repair.get("faces_added",[])]!=p["repair_faces"]
        or repair.get("body_boundary_before")!=6 or repair.get("body_boundary_after")!=0 or repair.get("body_nonmanifold_before")!=0 or repair.get("body_nonmanifold_after")!=0
        or repair.get("old_buffer_prefix_byte_identical") is not True or repair.get("all_original_vertex_attributes_preserved") is not True
        or repair.get("source_side_pixels_changed")!=0 or repair.get("orthogonal_projection_pixels_changed_2048")!=[0,0,0]
        or any(repair.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation"))):
        raise ValueError("exact observed camelid source sliver repair changed")
    x,xb=sliver.load_glb(baseline);y,yb=sliver.load_glb(candidate)
    if yb[:len(xb)]!=xb:raise ValueError("repair changed original source buffer")
    old=x["meshes"][0]["primitives"][0];new=y["meshes"][0]["primitives"][0]
    if old["attributes"]!=new["attributes"]:raise ValueError("repair changed original vertex/skin/UV references")
    # Exact JSON difference limited to appended index accessor/view, primitive index ref and buffer size.
    y["meshes"][0]["primitives"][0]["indices"]=old["indices"];y["buffers"][0]["byteLength"]=x["buffers"][0]["byteLength"]
    y["accessors"]=y["accessors"][:len(x["accessors"])];y["bufferViews"]=y["bufferViews"][:len(x["bufferViews"])]
    if y!=x:raise ValueError("repair changed unrelated GLB geometry or animation")
    a=native.actual_glb(candidate);top=a["topology"]
    if a["joints"]!=p["joints"] or a["triangles"]!=p["triangles"] or a["triangles"]>p["triangle_budget"] or a["clips"]!=p["required_clips"]:
        raise ValueError("camelid rig/clip/mobile budget mismatch")
    parts=top["primitives"];expected=p["known_parts"]
    if (top["welded_boundary_edges"]!=sum(r["boundary"] for r in expected) or len(parts)!=len(expected)
        or any(top[k] for k in ("welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))):
        raise ValueError("source repair did not close intended body")
    for part,want in zip(parts,expected):
        if (part["mesh"]!=want["mesh"] or part["triangles"]!=want["triangles"] or part["welded_boundary_edges"]!=want["boundary"]
            or any(part[k] for k in ("welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))):
            raise ValueError("observed body/accessory topology changed")
    return a

def produce(source,stage,s):
    from beasts import source_surface_sliver_repair as sliver
    p=PROFILES[s]
    actual_deps={}
    for k,v in EXTRA_PINS.items():
        try:actual_deps[k]=version(k)
        except PackageNotFoundError as e:raise ValueError("existing maker dependency unavailable: "+k) from e
        if actual_deps[k]!=v:raise ValueError("existing maker dependency mismatch: "+k)
    stage.mkdir(exist_ok=False);base=stage/"baseline"
    r=subprocess.run([sys.executable,str(GAME/"tools/beasts/camelid_source_probe.py"),"--species",s,"--source",str(source),"--output",str(base)],capture_output=True,text=True,timeout=780)
    (stage/"producer.log").write_text(r.stdout+"\n"+r.stderr)
    if r.returncode:raise ValueError("exact existing camelid source probe refused")
    baseline=base/(s+"_original.glb");normalized=base/"normalized_source.png";meta=base/"legacy/beasts.json";raw=base/"legacy"/(s+".glb");skin=base/"legacy"/(s+"_skin.jpg")
    if sha(baseline)!=p["baseline_sha256"] or sha(raw)!=p["baseline_raw_sha256"] or sha(normalized)!=p["normalized_source_sha256"] or sha(meta)!=p["source_metadata_sha256"] or sha(skin)!=p["source_skin_sha256"]:
        raise ValueError("exact retained baseline differs; do not retry or repair")
    candidate=stage/(s+"_original.glb")
    repair=sliver.repair(baseline,normalized,meta,s,candidate,p["baseline_sha256"],p["normalized_source_sha256"],p["source_metadata_sha256"])
    rp=stage/"source_sliver_repair.json";rp.write_text(json.dumps(repair,indent=2)+"\n")
    a=validate_review(p,baseline,candidate,repair);technical="HOLD_TARGET43_UNAVAILABLE";motion=None;exe=shared.engine()
    if exe:
        (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Camelid source review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        log=stage/"native43_motion.log"
        run=subprocess.run([str(exe),"--headless","--audio-driver","Dummy","--path",str(stage),"--script",str(GAME/"tools/beasts/quadruped_family_motion_probe.gd"),"--",str(candidate),str(p["joints"])],capture_output=True,text=True,timeout=100)
        raw_log=run.stdout+"\n"+run.stderr;log.write_text(raw_log);metrics={}
        for line in run.stdout.splitlines():
            if line.startswith("{"):
                try:metrics=json.loads(line)
                except ValueError:pass
        lines=raw_log.splitlines();errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
        dummy_only=bool(errors) and all(lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines) and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)
        good=run.returncode==0 and metrics.get("bones")==p["joints"] and metrics.get("failures")==0 and len(metrics.get("rows",[]))==4 and all(x.get("pass") is True for x in metrics["rows"]) and (not errors or dummy_only)
        technical=("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if dummy_only else "NATIVE43_MOTION_METRICS_PASS") if good else "HOLD_NATIVE_MOTION"
        motion={"artifact":log.name,"sha256":sha(log),"metrics":metrics,"exit_code":run.returncode}
    proof={"schema":"sea-ledger-camelid-source-producer-v1","species":s,"source_sha256":sha(source),
      "rows":[{"lod":"mobile","candidate":candidate.name,"candidate_sha256":sha(candidate),"triangles":a["triangles"],"joints":a["joints"],"clips":a["clips"],"topology":a["topology"]}],
      "baseline_sha256":sha(baseline),"source_skin_sha256":sha(skin),"source_metadata_sha256":sha(meta),"source_sliver_repair":repair,"source_sliver_repair_sha256":sha(rp),
      "source_texture_embedded":True,"single_all_device_lod":True,"actual_extra_dependencies":actual_deps,"technical_status":technical,"native_motion_proof":motion,
      "native_runner_sha256":shared.TARGET_43_SHA if exe else None,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False}
    (stage/"manifest.json").write_text(json.dumps(proof,indent=2)+"\n")

def run(job,jobpath,out,report,key,timeout):
    s=job["species"];ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if sha(copy)!=key["reference_sha256"]:raise ValueError("copied source changed")
    stage=out/"camelid_stage"
    code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",s],out,timeout,report)
    if code:
        # Retain only bounded exception summaries from this owned producer,
        # not arbitrary stdout/stderr or environment values.
        import re
        errors=[]
        for label,log in (("stage",out/"producer.log"),("baseline",stage/"producer.log")):
            if not log.is_file() or log.is_symlink():continue
            with log.open("rb") as f:
                f.seek(max(0,log.stat().st_size-16384))
                tail=f.read(16384).decode("utf-8",errors="replace")
            for line in tail.splitlines():
                if not re.fullmatch(r"(?:ValueError|RuntimeError|FileNotFoundError|ModuleNotFoundError|ImportError|KeyError|TypeError|AssertionError|OSError|TimeoutError|AttributeError): .{1,512}",line):continue
                line=re.sub(r"/(?:home|tmp|workspace|opt)/[^ '\"]+", "<runner-path>", line)
                line=re.sub(r"(?i)(?:gh[pousr]_[A-Za-z0-9]+|github_pat_[A-Za-z0-9_]+|sk-[A-Za-z0-9_-]+)", "<redacted>",line)
                errors.append(label+": "+line[:180])
        report.update(status="HOLD",reason=("exact independent camelid baseline/repair refused; exit="+str(code)+"; "+" | ".join(errors[-3:]))[:500],producer_diagnostic=errors[-3:],retry_same_identity=False)
        print("Camelid exact producer HOLD: "+report["reason"],file=sys.stderr)
        return
    mp=stage/"manifest.json";m=native.read_json(mp)
    if m.get("schema")!="sea-ledger-camelid-source-producer-v1" or m.get("species")!=s or m.get("source_sha256")!=key["reference_sha256"] or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation")) or len(m.get("rows",[]))!=1:raise ValueError("exact camelid stage mismatch")
    row=m["rows"][0];candidate=native.within(stage,row["candidate"]);p=PROFILES[s]
    baseline=native.within(stage,"baseline/"+s+"_original.glb");rp=native.within(stage,"source_sliver_repair.json")
    if row["lod"]!="mobile" or sha(candidate)!=row["candidate_sha256"] or sha(rp)!=m["source_sliver_repair_sha256"]:raise ValueError("candidate/repair receipt changed")
    a=validate_review(p,baseline,candidate,native.read_json(rp))
    outputs=[{**a,"lod":"mobile","candidate":candidate.relative_to(out).as_posix(),"technical_status":m["technical_status"]}]
    for name in ("manifest.json","source_sliver_repair.json","producer.log","baseline/"+s+"_original.glb","baseline/normalized_source.png","baseline/legacy/"+s+".glb","baseline/legacy/"+s+"_skin.jpg","baseline/legacy/beasts.json","baseline/hold_receipt.json"):
        q=native.within(stage,name);outputs.append({"candidate":q.relative_to(out).as_posix(),"sha256":sha(q),"artifact_kind":"proof"})
    if m.get("native_runner_sha256")!=key["target_43_sha256"]:raise ValueError("native runner identity changed")
    motion=m.get("native_motion_proof")
    if motion:
        q=native.within(stage,motion["artifact"])
        if sha(q)!=motion["sha256"]:raise ValueError("native motion log changed")
        outputs.append({"candidate":q.relative_to(out).as_posix(),"sha256":sha(q),"artifact_kind":"native_motion_proof"})
    report.update(status="REVIEW_HOLD",reason="exact source-bound camelid padded toe model with observed index-only sliver repair; visual/game review pending",recipe_family="camelid_padded_source",
      reference_sha256=key["reference_sha256"],implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=mp.relative_to(out).as_posix(),stage_manifest_sha256=sha(mp),outputs=outputs,single_all_device_lod=True,source_texture_embedded=True,
      technical_motion_verified=m["technical_status"] in ("NATIVE43_MOTION_METRICS_PASS","NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD"),native_43_motion_proof={"status":m["technical_status"],"engine_sha256":m["native_runner_sha256"]},retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)

if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--produce",action="store_true",required=True);a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--species",choices=tuple(SUPPORTED),required=True);x=a.parse_args();produce(x.reference,x.output,x.species)
