#!/usr/bin/env python3
"""Exact source-defined equid review lane reusing the existing Godot beast maker."""
import argparse, hashlib, json, math, shutil, struct, subprocess, sys
from pathlib import Path
from importlib.metadata import version

GAME=Path(__file__).resolve().parents[2]
ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
from beasts.quadruped_family_stage import embed_skin

PROFILES=json.loads(Path(__file__).with_name("equid_family_profiles.json").read_text())
SUPPORTED=frozenset(PROFILES)
EXTRA_PINS={"fast-simplification":"0.2.0","scikit-image":"0.26.0"}

def asset_key(species):
    return PROFILES[species]["asset_id"]

def source_path(species):
    return PROFILES[species]["source"]

def receipt_path(species):
    return PROFILES[species]["receipt"]

def sha(p):
    return native.digest(p)

def identity(job,jobpath,source_commit):
    s=job.get("species")
    if s not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":
        raise ValueError("unsupported exact equid profile")
    p=PROFILES[s]
    ref=native.validate_reference(job,jobpath)
    rel=source_path(s); rrel=receipt_path(s)
    src=shared.committed(rel,source_commit); rec=shared.committed(rrel,source_commit)
    d=native.read_json(GAME/rrel)
    if (ref!=(GAME/rel).resolve() or src!={"blob":p["source_git_blob"],"sha256":p["source_sha256"]} or rec["blob"]!=p["source_receipt_git_blob"]
        or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot"
        or d.get("target_asset_key")!=s or d.get("species")!=s or d.get("source_path")!=rel
        or d.get("source_sha256")!=src["sha256"] or d.get("source_git_blob")!=src["blob"]
        or d.get("source_bytes")!=ref.stat().st_size or [d.get("width"),d.get("height")]!=p["source_dimensions"]
        or d.get("mode")!="RGB" or d.get("source_kind")!="quadruped_side_front_rear_reference"
        or d.get("source_review")!="HOLD_SOURCE_NATIVE_VALIDATION_PENDING" or d.get("source_origin")!="generated_original"
        or d.get("project_original") is not True or d.get("runtime_glb_present") is not False
        or any(d.get(k) is not False for k in ("source_semantics_verified","geometry_produced","visual_approval","production_activation"))
        or job.get("reference_receipt_sha256")!=rec["sha256"] or job.get("reference_proof")!="source_receipt_sha256:"+rec["sha256"]):
        raise ValueError("exact existing equid original receipt mismatch")
    paths=["tools/beasts/equid_family_stage.py","tools/beasts/equid_family_profiles.json","tools/beasts/beast.py","tools/beasts/auto.py","tools/beasts/heads.py","tools/beasts/quadruped_family_stage.py","tools/beasts/quadruped_family_motion_probe.gd","tools/vibe_native_job.py","tools/vibe_native_batch.py","tools/fish/flat_ray_stage.py","scripts/port_country.gd","scripts/port_traffic.gd"]
    bindings={f:shared.committed(f,source_commit) for f in paths}
    country=(GAME/paths[-2]).read_text();traffic=(GAME/paths[-1]).read_text()
    if (p["runtime_slot"]!="port_traffic_and_country" or 'static func beast(k: String) -> ArrayMesh:' not in country
        or f'"{s}": [' not in country or f'"{s}" if "노새" in kind or "나귀" in kind' not in traffic
        or 'var bm := Country.beast(beast)' not in traffic):
        raise ValueError("existing exact transport slot not proven")
    for f in ("assets/beasts/"+s+".glb","assets/animals/"+s+".glb","assets/animals/zoo_"+s+"_original.glb"):
        if (GAME/f).exists() or shared.git("ls-tree",source_commit,"--","godot-games/sea-ledger/"+f):
            raise ValueError("existing exact model preserved")
    return {"recipe_family":"equid_existing_beast","reference_sha256":src["sha256"],"source_receipt_sha256":rec["sha256"],
        "implementation":bindings["tools/beasts/equid_family_stage.py"]["sha256"],"recipe_sources":bindings,
        "extra_dependencies":EXTRA_PINS,"target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}

def measure_and_make(source,stage,species):
    import numpy as np
    from PIL import Image
    from scipy import ndimage as nd
    from beasts import beast, auto
    # Existing beast.py uses absolute sibling imports; keep its bytes untouched.
    p=PROFILES[species]
    if sha(source)!=p["source_sha256"]:raise ValueError("source bytes changed")
    im=Image.open(source);im.load()
    if im.mode!="RGB" or list(im.size)!=p["source_dimensions"]:raise ValueError("source layout changed")
    side=im.crop(tuple(p["side_crop"])); orig=np.asarray(side).astype(float)
    def mask(a):
        bg=np.median(np.concatenate((a[:4].reshape(-1,3),a[:,:4].reshape(-1,3),a[:,-4:].reshape(-1,3)),axis=0),axis=0)
        fg=np.max(abs(a-bg),axis=2)>30
        c,n=nd.label(nd.binary_closing(fg,iterations=2))
        if not n:raise ValueError("empty equid panel")
        counts=np.bincount(c.ravel()); counts[0]=0
        return c==np.argmax(counts)
    def spans(a):
        y,x=np.where(a);return (int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1))
    front=mask(np.asarray(im.crop(tuple(p["front_crop"]))).astype(float));rear=mask(np.asarray(im.crop(tuple(p["rear_crop"]))).astype(float))
    sb=spans(mask(orig)); fb=spans(front);rb=spans(rear)
    def body_width(f,b):
        rows=range(round(b[1]+.40*(b[3]-b[1])),round(b[1]+.58*(b[3]-b[1])))
        return float(np.median([np.ptp(np.where(f[y])[0])+1 for y in rows if f[y].any()]))
    def side_depth():
        m=mask(orig); xs=np.linspace(*p["side_body_sample_x"],12).astype(int)
        return float(np.median([np.ptp(np.where(m[:,x])[0])+1 for x in xs if m[:,x].any()]))
    height=sb[3]-sb[1]; widths=[body_width(front,fb)*height/(fb[3]-fb[1]),body_width(rear,rb)*height/(rb[3]-rb[1])]
    if min(widths)<.65*max(widths) or min(widths)<=0:raise ValueError("front/rear source gross width inconsistent")
    # Width correction bounded against perspective discrepancy; not measured dorsal geometry.
    wr=float(np.clip(np.mean(widths)/side_depth()*.90,.55,p["max_body_width_ratio"]))
    size=(round(side.width*p["side_fit_factor"]),round(side.height*p["side_fit_factor"]))
    if size[0]>1000 or size[1]>500:raise ValueError("normalized side would clip")
    ox=(1000-size[0])//2;oy=(500-size[1])//2
    bg=tuple(np.median(orig[:12].reshape(-1,3),axis=0).astype(int))
    normal=Image.new("RGB",(1000,1000),bg);normal.paste(side.resize(size,Image.Resampling.LANCZOS),(ox,oy))
    sheet=stage/"normalized_source.png";normal.save(sheet)
    def xy(v):return (round(ox+v[0]*size[0]/side.width,2),round(oy+v[1]*size[1]/side.height,2))
    scale=p["source_scale_anchor"]; met=scale["creative_height_m"]/((scale["ground_y"]-scale["withers_y"])*size[1]/side.height)
    hand={"m":met,**{k:xy(v) for k,v in p["head_tail_landmarks_pixels"].items()}}
    beast.SHEETS[species]=str(sheet)
    _,fg=beast.outline(species);legs=auto.legs(fg)
    if len(legs) not in (3,4):raise ValueError("separate front/rear limb evidence required")
    marks=auto.marks(fg,hand,hoof=True)
    # Front legs overlap in source side; derive one-limb lower radius from a
    # separately visible rear leg rather than counting merged front pair.
    track=legs[-1]["tr"]; a=round(marks["hock"][1]+.225*(marks["g"]-marks["hock"][1]));b=round(marks["g"]-.324*(marks["g"]-marks["hock"][1]))
    region=track[(track[:,0]>a)&(track[:,0]<b),2]
    if not len(region):raise ValueError("single-limb radius unavailable")
    marks["_leg"]=float(np.median(region))/2*met
    beast.REF[species]=marks;beast.HAND[species]=hand
    beast.CUT[species]=[[xy(v) for v in p["ear_cut_polygon_pixels"]]]
    beast.WID[species]=tuple(p["fixed_inferred_width_ratios"])+(wr,)
    spec=beast.W_(species,**dict(beast.HOOF,**p["profile"]))
    beast.SPEC[species]=spec;beast.autoset(spec)
    # Reuse existing horse-family quadruped gaits and rig bake, not predator
    # attacks. Suppress excessive predator-like jaw/spine/tail motion in run.
    original_clips=beast.clips
    def equid_clips(sp):
        clips=original_clips(sp)
        out={k:clips[k] for k in p["required_clips"]}
        for n in ("idle","walk","trot","run"):
            for k in out[n][0]:
                k["jaw"][0]=min(float(k["jaw"][0]),.03)
                if n=="run":
                    k["flex"][0]*=.38;k["neck"][0]*=.75;k["tail"][0]*=.42;k["ear"][0]*=.45
        return out
    beast.clips=equid_clips
    legacy=stage/"legacy";legacy.mkdir()
    try:beast.write(spec,str(legacy))
    finally:beast.clips=original_clips
    return {"normal_source_sha256":sha(sheet),"side_panel":list(sb),"front_panel":list(fb),"rear_panel":list(rb),"gross_width_side_units":widths,
      "gross_side_depth":side_depth(),"bounded_width_ratio":wr,"side_leg_runs":len(legs),"individual_rear_limb_radius_m":marks["_leg"],
      "creative_scale_m_per_pixel":met,"actual_clip_names":p["required_clips"],"head_tail_landmarks":hand,
      "source_layout_note":p["notes"]}

def produce(source,stage,species):
    p=PROFILES[species]
    for k,v in EXTRA_PINS.items():
        if version(k)!=v:raise ValueError("existing maker dependency mismatch: "+k)
    stage.mkdir(exist_ok=False)
    measure=measure_and_make(source,stage,species)
    legacy=stage/"legacy"; original=legacy/(species+".glb");skin=legacy/(species+"_skin.jpg");meta=legacy/"beasts.json"
    candidate=stage/(species+"_original.glb")
    body_repair=embed_skin(original,skin,native.read_json(meta)[species],candidate)
    a=native.actual_glb(candidate);top=a["topology"]
    if a["joints"]!=p["joints"] or a["triangles"]>p["triangle_budget"] or a["clips"]!=p["required_clips"]:
        raise ValueError("equid exact rig/clip/triangle contract mismatch")
    by={x["mesh"]:x for x in top["primitives"]}
    if any(top[k] for k in ("welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")) or any(by["body"][k] for k in ("welded_boundary_edges","welded_nonmanifold_edges")):
        raise ValueError("equid closed body/mesh integrity failed")
    if any(x["welded_boundary_edges"] for x in by.values() if x["mesh"] not in ("ears","mouth")):
        raise ValueError("unexplained nonbody boundary")
    technical="HOLD_TARGET43_UNAVAILABLE";motion=None;exe=shared.engine()
    if exe:
        (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Equid review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        log=stage/"native43_motion.log"
        r=subprocess.run([str(exe),"--headless","--audio-driver","Dummy","--path",str(stage),"--script",str(GAME/"tools/beasts/quadruped_family_motion_probe.gd"),"--",str(candidate),str(p["joints"])],capture_output=True,text=True,timeout=100)
        text=r.stdout+"\n"+r.stderr;log.write_text(text)
        metrics={}
        for l in r.stdout.splitlines():
            if l.startswith("{"):
                try:metrics=json.loads(l)
                except ValueError:pass
        lines=text.splitlines(); errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
        dummy_only=bool(errors) and all(lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines) and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)
        passed=r.returncode==0 and metrics.get("bones")==p["joints"] and metrics.get("failures")==0 and len(metrics.get("rows",[]))==4 and all(x.get("pass") is True for x in metrics["rows"]) and (not errors or dummy_only)
        technical=("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if dummy_only else "NATIVE43_MOTION_METRICS_PASS") if passed else "HOLD_NATIVE_MOTION"
        motion={"artifact":log.name,"sha256":sha(log),"metrics":metrics,"exit_code":r.returncode}
    proof={"schema":"sea-ledger-equid-family-producer-v1","species":species,"source_sha256":sha(source),"rows":[{"lod":"mobile","candidate":candidate.name,"candidate_sha256":sha(candidate),"triangles":a["triangles"],"joints":a["joints"],"clips":a["clips"],"topology":top}],
      "measurements":measure,"legacy_glb_sha256":sha(original),"source_skin_sha256":sha(skin),"source_metadata_sha256":sha(meta),"body_index_repair":body_repair,
      "source_texture_embedded":True,"single_all_device_lod":True,"technical_status":technical,"native_motion_proof":motion,"native_runner_sha256":shared.TARGET_43_SHA if exe else None,
      "status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False}
    (stage/"manifest.json").write_text(json.dumps(proof,indent=2)+"\n")

def run(job,jobpath,out,report,key,timeout):
    ref=native.validate_reference(job,jobpath);species=job["species"];copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if sha(copy)!=key["reference_sha256"]:raise ValueError("copied source changed")
    stage=out/"equid_stage"
    status=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",species],out,timeout,report)
    if status:report.update(status="HOLD",reason="existing exact equid maker refused source",retry_same_identity=False);return
    mp=stage/"manifest.json";m=native.read_json(mp)
    if m.get("schema")!="sea-ledger-equid-family-producer-v1" or m.get("species")!=species or m.get("source_sha256")!=key["reference_sha256"] or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation")) or len(m.get("rows",[]))!=1:raise ValueError("stage identity mismatch")
    row=m["rows"][0];candidate=native.within(stage,row["candidate"]);a=native.actual_glb(candidate)
    if row["lod"]!="mobile" or sha(candidate)!=row["candidate_sha256"]:raise ValueError("candidate changed")
    outputs=[{**a,"lod":"mobile","candidate":candidate.relative_to(out).as_posix(),"technical_status":m["technical_status"]}]
    for name in ("manifest.json","normalized_source.png","legacy/"+species+".glb","legacy/"+species+"_skin.jpg","legacy/beasts.json"):
        q=native.within(stage,name);outputs.append({"candidate":q.relative_to(out).as_posix(),"sha256":sha(q),"artifact_kind":"proof"})
    if m.get("native_runner_sha256")!=key["target_43_sha256"]:raise ValueError("native runner identity changed")
    motion=m.get("native_motion_proof")
    if motion:
        q=native.within(stage,motion["artifact"])
        if sha(q)!=motion["sha256"]:raise ValueError("native motion changed")
        outputs.append({"candidate":q.relative_to(out).as_posix(),"sha256":sha(q),"artifact_kind":"native_motion_proof"})
    report.update(status="REVIEW_HOLD",reason="source-bound existing equid maker; hidden geometry and visual review pending",recipe_family="equid_existing_beast",reference_sha256=key["reference_sha256"],implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=mp.relative_to(out).as_posix(),stage_manifest_sha256=sha(mp),outputs=outputs,single_all_device_lod=True,source_texture_embedded=True,technical_motion_verified=m["technical_status"] in ("NATIVE43_MOTION_METRICS_PASS","NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD"),native_43_motion_proof={"status":m["technical_status"],"engine_sha256":m["native_runner_sha256"]},retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)

if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--produce",action="store_true",required=True);a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--species",choices=tuple(SUPPORTED),required=True);x=a.parse_args();produce(x.reference,x.output,x.species)
