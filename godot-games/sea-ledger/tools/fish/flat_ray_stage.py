#!/usr/bin/env python3
"""Existing native Vibe missing-knowledge adapter for exact independent flat-ray source.

Only the witnessed stingray reference is supported. Output is an external
candidate, never world placement or approved visual/native rendering. The
optional known official Godot 4.3 runner measures 13 tail/wing clips and two
start/stop joins. Missing runner or ventral source remains explicitly HOLD.
"""
import argparse,hashlib,json,os,shutil,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2]
ROOT=GAME.parents[1]
RAY_SUPPORTED={"stingray"}
SOURCE="tools/fish/references/stingray_reference.png"
SOURCE_RECEIPT="tools/fish/references/stingray_reference_receipt.json"
SOURCE_SHA="d3e389dde132f67ffd857ec570b400fc6fc015c4e526e2495398d3f90b2b3fae"
SOURCE_BLOB="09d8994d0f8dc0ab3924ce3c79e2407e66cdfa6e"
RECEIPT_BLOB="96e1f3237cbf87436a3a2dff0f69a948a73d012b"
RECIPE_FILES=("tools/fish/flat_ray_stage.py","tools/fish/flat_ray_generator.py",
              "tools/fish/flat_ray_motion_probe.gd","tools/fish/fish_gltf.py",
              "tools/fish/swim_motion.py","tools/fish/native_motion_report.gd",
              "tools/vibe_native_job.py","tools/vibe_native_batch.py","data/knowledge.json",
              "data/sea_cards.json","data/explore.json","data/story.json")
TARGET_43_SHA="6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd"
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native

def sha(p):return native.digest(p)
def git(*args):
    env={**os.environ,"GIT_NO_LAZY_FETCH":"1","GIT_TERMINAL_PROMPT":"0","GIT_ALLOW_PROTOCOL":""}
    return subprocess.check_output(["git","-C",str(ROOT),*args],text=True,env=env,timeout=15).strip()
def committed(rel,commit):
    p=GAME/rel
    if not p.is_file() or p.is_symlink():raise ValueError("missing exact committed source "+rel)
    full=p.relative_to(ROOT).as_posix();blob=git("rev-parse",commit+":"+full)
    if git("hash-object","--no-filters",str(p))!=blob:raise ValueError("changed working source "+rel)
    return {"blob":blob,"sha256":sha(p)}
def engine():
    # Runner-owned configuration, never arbitrary executable path in a job.
    # An authenticated official exact Linux target is required; 4.8 is not 4.3.
    name=os.environ.get("VIBE_GODOT43_BIN") or shutil.which("godot")
    if not name:return None
    p=Path(name).resolve()
    if not p.is_file() or sha(p)!=TARGET_43_SHA:return None
    check=subprocess.run([str(p),"--version"],capture_output=True,text=True,timeout=15)
    if check.returncode or not check.stdout.startswith("4.3.stable.official.77dcf97d8"):return None
    return p

def identity(job,jobpath,source_commit):
    if job.get("species") not in RAY_SUPPORTED or job.get("kind")!="missing_knowledge":
        raise ValueError("unsupported exact ray profile")
    if job.get("requested_quality","game_candidate")!="game_candidate":
        raise ValueError("ray volumetric master requires observed ventral and further validation")
    ref=native.validate_reference(job,jobpath)
    src=committed(SOURCE,source_commit);receipt=committed(SOURCE_RECEIPT,source_commit)
    approval=native.read_json(GAME/SOURCE_RECEIPT)
    if (src["blob"]!=SOURCE_BLOB or src["sha256"]!=SOURCE_SHA or sha(ref)!=SOURCE_SHA or receipt["blob"]!=RECEIPT_BLOB
        or job.get("reference_proof")!="source_receipt_sha256:"+receipt["sha256"]
        or approval.get("source_sha256")!=SOURCE_SHA or approval.get("target_asset_key")!="zoo_stingray"
        or approval.get("source_git_blob")!=SOURCE_BLOB or approval.get("source_origin")!="generated_original"
        or approval.get("source_review")!="authorized construction attempt only; independent model fit and native visual verification pending."
        or approval.get("visual_approval") is not False or approval.get("production_activation") is not False):
        raise ValueError("exact approved-for-attempt original/receipt identity mismatch")
    files={p:committed(p,source_commit) for p in RECIPE_FILES}
    if not any(n.get("id")=="zoo_stingray" and n.get("disc")=="zoology" for n in native.read_json(GAME/"data/knowledge.json")["nodes"]):
        raise ValueError("canonical knowledge subject missing")
    if not any(native.read_json(GAME/p).get("cards",{}).get("zoo_stingray",{}).get("field")=="Zoology" for p in ("data/sea_cards.json","data/explore.json","data/story.json")):
        raise ValueError("canonical card definition absent")
    # Preserve future application; do not recook an already existing runtime model.
    rel="godot-games/sea-ledger/assets/animals/zoo_stingray_original.glb"
    if git("ls-tree",source_commit,"--",rel) or (ROOT/rel).exists():
        raise ValueError("runtime ray already exists; use existing active asset management")
    return {"recipe_family":"flat_ray","reference_sha256":SOURCE_SHA,
            "source_receipt_sha256":receipt["sha256"],"implementation":files["tools/fish/flat_ray_generator.py"]["sha256"],
            "recipe_sources":files,"target_43_sha256":TARGET_43_SHA if engine() else None}

def probe(exe,stage,script,model,extra):
    result=subprocess.run([str(exe),"--headless","--path",str(stage),"--script",str(GAME/"tools/fish"/script),"--",str(model),*extra],capture_output=True,text=True,timeout=60)
    output=result.stdout+"\n"+result.stderr
    log=model.parent/(script+".log");log.write_text(output)
    rows=[line for line in result.stdout.splitlines() if line.startswith("{")]
    data=json.loads(rows[-1]) if rows else {}
    return {"artifact":log.relative_to(stage).as_posix(),"sha256":sha(log),"exit_code":result.returncode,"metrics":data}

def produce(ref,stage):
    from flat_ray_generator import produce as build
    stage.mkdir(exist_ok=False)
    (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated flat-ray review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    exe=engine();rows=[]
    for lod in ("pc","mobile"):
        r=build(ref,stage/lod,"stingray",lod)
        model=stage/lod/r["glb"]
        if exe:
            proofs=[probe(exe,stage,"native_motion_report.gd",model,[str(r["bone_count"])]),
                    probe(exe,stage,"flat_ray_motion_probe.gd",model,[])]
            tail,wing=[p["metrics"] for p in proofs]
            pass_=all(p["exit_code"]==0 for p in proofs) and tail.get("failures")==0 and len(tail.get("clips",[]))==13 and wing.get("failures")==0 and len(wing.get("clip_rows",[]))==13 and len(wing.get("transition_rows",[]))==2
            status="NATIVE43_TECHNICAL_MOTION_PASS" if pass_ else "HOLD_NATIVE_MOTION"
        else:proofs=[];status="HOLD_TARGET43_UNAVAILABLE"
        rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":sha(stage/lod/"receipt.json"),"technical_status":status,"native_motion_proofs":proofs})
    manifest={"schema":"sea-ledger-flat-ray-stage-v1","rows":rows,"source_sha256":sha(ref),"native_runner_sha256":TARGET_43_SHA if exe else None,
              "status":"REVIEW_HOLD","reason":"VENTRAL_REFERENCE_MISSING; "+(",".join(sorted(set(r["technical_status"] for r in rows))))+"; visual/native render approval separate","retry_same_identity":False,
              "next_input":"actual additional ventral view and matching measured recipe; native failure needs changed verified recipe or runner; no retry of identical failure",
              "production_activation":False,"visual_approval":False,"native_render_verified":False}
    (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")

def run(job,jobpath,out,report,key,timeout):
    ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png"
    shutil.copyfile(ref,copy)
    if sha(copy)!=key["reference_sha256"]:raise ValueError("retained exact original changed")
    stage=out/"ray_stage"
    code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage],out,timeout,report)
    if code:raise ValueError("flat ray producer refused; preserve owned log; changed recipe/input required")
    manifest=stage/"manifest.json";m=native.read_json(manifest)
    if m.get("source_sha256")!=SOURCE_SHA or m.get("native_runner_sha256")!=key["target_43_sha256"] or len(m.get("rows",[]))!=2:
        raise ValueError("ray manifest source/runner identity mismatch")
    outputs=[]
    for row in m["rows"]:
        lod=row["lod"];p=native.within(stage,row["receipt"]);r=native.read_json(p)
        if lod not in ("pc","mobile") or sha(p)!=row["receipt_sha256"] or r.get("source_reference_sha256")!=SOURCE_SHA:
            raise ValueError("ray source receipt mismatch")
        candidate=native.within(p.parent,r["glb"]);a=native.actual_glb(candidate);geom=r["geometry"]
        if (a["sha256"]!=r["glb_sha256"] or a["triangles"]!=geom["triangles"] or a["joints"]!=r["bone_count"]
            or set(a["clips"])!=set(r["clips"]) or any(geom[k]!=0 for k in ("welded_boundary_edges","degenerate_faces","nonmanifold_edges","uv_seam_skin_mismatches"))):
            raise ValueError("ray topology or rig identity mismatch")
        outputs.append({**a,"lod":lod,"candidate":candidate.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
        tex=native.within(p.parent,r["texture"])
        if sha(tex)!=r["texture_sha256"]:raise ValueError("ray atlas identity mismatch")
        outputs.extend({"candidate":f.relative_to(out).as_posix(),"sha256":sha(f),"artifact_kind":"proof"} for f in (p,tex))
        for proof in row["native_motion_proofs"]:
            log=native.within(stage,proof["artifact"])
            if sha(log)!=proof["sha256"]:raise ValueError("ray native evidence changed")
            outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":sha(log),"artifact_kind":"native_motion_proof"})
    report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family="flat_ray",reference_sha256=SOURCE_SHA,
                  implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),
                  stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=sha(manifest),outputs=outputs,
                  technical_motion_verified=all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]),
                  retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)

if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--produce",action="store_true",required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True)
    a=p.parse_args();produce(a.reference,a.output)
