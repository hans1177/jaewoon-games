#!/usr/bin/env python3
"""Knowledge-only automatic registration staging. No direct main write.
Independent calibrated source/render proof plus native load are mandatory.
Empty current production calibration leaves all present candidates on HOLD.
"""
import argparse,hashlib,json,math,os,re,shutil,subprocess,sys
from pathlib import Path
import vibe_native_job as native
import vibe_native_source_lane as lane
import vibe_native_visual_lane as visual
GAME=native.GAME
ROOT=native.ROOT
POLICY="tools/vibe_native_registration_policy.json"
REGISTRY="data/native_knowledge_models.json"
SCHEMA="sea-ledger-native-knowledge-registration-v1"
POLICY_SCHEMA="sea-ledger-native-registration-policy-v1"
REGISTRY_SCHEMA="sea-ledger-native-knowledge-model-registry-v1"
VIEWS={"side","front","dorsal","ventral"}
ROUTES={"dolphin":"zoo_dolphin","orca":"zoo_orca","stingray":"zoo_stingray","oyster":"zoo_oyster"}
HEX=re.compile(r"^[0-9a-f]{64}$")
def sha(p):return native.digest(p)
def committed(rel,commit):
    if not isinstance(rel,str) or Path(rel).is_absolute() or ".." in Path(rel).parts or "\\" in rel:raise ValueError("registration source path outside scope")
    p=GAME/rel
    if p.is_symlink() or not p.is_file():raise ValueError("missing registry/policy source")
    full=p.relative_to(ROOT).as_posix()
    blob=lane.git("rev-parse",commit+":"+full)
    if lane.git("hash-object","--no-filters",str(p))!=blob:raise ValueError("registration source changed")
    return p
def inspect_artifact(record,folder,kind,name):
    a=next((x for x in record["artifacts"] if x.get("kind")==kind and x.get("source_artifact")==name),None)
    if not a:raise ValueError("exact "+kind+" "+name+" absent")
    if not lane.BLOB.fullmatch(a["name"]) or not HEX.fullmatch(a.get("sha256","")):raise ValueError("invalid content-addressed artifact")
    p=native.within(folder,a["name"])
    if p.stat().st_size!=a["bytes"] or sha(p)!=a["sha256"]:raise ValueError("registration artifact hash mismatch")
    return p
CREATIVE_DOLPHIN_MODE="linked_creative_four_view"
CREATIVE_DOLPHIN_LIMITATIONS={"INDEPENDENT_VISUAL_THRESHOLDS_NOT_CALIBRATED","TRUE_VENTRAL_OR_HIDDEN_SURFACE_UNVERIFIED",
    "MONO_VIEW_MASKS_DO_NOT_PROVE_SEAM_SELF_INTERSECTION_OR_GROUND_CONTACT","VENTRAL_CREATIVE_SOURCE_SEMANTICS_NOT_VERIFIED"}
DOLPHIN_SEMANTIC="tools/fish/evidence/dolphin_source_semantic_receipt.json"
DOLPHIN_VENTRAL="tools/fish/references/dolphin_ventral_reference.png"
DOLPHIN_VENTRAL_RECEIPT="tools/fish/references/dolphin_ventral_reference_receipt.json"
DOLPHIN_PARENT_RECEIPT="tools/fish/references/dolphin_reference_receipt.json"

def creative_source_bundle(profile,commit):
    """Only committed independent source evidence, not a mutable origin receipt."""
    if profile.get("source_semantic_evidence_path")!=DOLPHIN_SEMANTIC or profile.get("source_verifier_path")!="tools/fish/dolphin_source_semantics.py":raise ValueError("unapproved creative source evidence path")
    return {"evidence":committed(DOLPHIN_SEMANTIC,commit),"ventral":committed(DOLPHIN_VENTRAL,commit),
        "ventral_receipt":committed(DOLPHIN_VENTRAL_RECEIPT,commit),"parent_receipt":committed(DOLPHIN_PARENT_RECEIPT,commit),
        "verifier":committed(profile["source_verifier_path"],commit)}

def creative_source_inputs(profile,source_receipt,source,bundle):
    """Exact four-view creative reference. This does not prove specimen anatomy."""
    from PIL import Image
    import numpy as np
    # Existing standalone fish makers use sibling absolute imports. Give
    # this exact committed source folder the same import scope as native
    # production without changing or rebuilding any candidate.
    fish_dir=GAME/"tools/fish"
    sys.path.insert(0,str(fish_dir))
    try:
        from fish import cetacean_generator as maker
    finally:
        sys.path.remove(str(fish_dir))
    if not isinstance(bundle,dict):raise ValueError("linked independent creative source proof absent")
    evidence=native.read_json(bundle["evidence"]);supp=native.read_json(bundle["ventral_receipt"])
    if (sha(bundle["evidence"])!=profile["source_semantic_evidence_sha256"] or sha(bundle["verifier"])!=profile["source_verifier_sha256"]
        or evidence.get("schema")!="sea-ledger-dolphin-four-view-creative-semantic-v1"
        or evidence.get("status")!="CREATIVE_SOURCE_SEMANTICS_PASS_MODEL_REVIEW_HOLD" or evidence.get("scope")!="zoo_dolphin optional knowledge viewer only"
        or evidence.get("source_semantics_verified") is not True or evidence.get("parent_source_sha256")!=sha(source)
        or evidence.get("parent_source_git_blob")!=source_receipt.get("source_git_blob") or evidence.get("parent_receipt_sha256")!=sha(bundle["parent_receipt"])
        or native.read_json(bundle["parent_receipt"])!=source_receipt or evidence.get("ventral_source_sha256")!=sha(bundle["ventral"])
        or evidence.get("ventral_receipt_sha256")!=sha(bundle["ventral_receipt"]) or evidence.get("ventral_source_git_blob")!=supp.get("source_git_blob")
        or evidence.get("native_baseline_status")!="RENDER_DIAGNOSTICS_HOLD" or any(evidence.get(k) is not False for k in
            ("physical_scan_verified","scientific_taxon_verified","hidden_internal_anatomy_verified","model_native_render_verified","visual_approval","production_activation"))):
        raise ValueError("exact independent creative source semantic evidence mismatch")
    binding=visual.exact_dolphin_supplement({"species":"dolphin","source_sha256":sha(source)})
    if (not binding or binding.get("status")!="LINKED_CREATIVE_REFERENCE_HOLD" or binding.get("source_sha256")!=sha(bundle["ventral"])
        or binding.get("receipt_sha256")!=sha(bundle["ventral_receipt"]) or binding.get("source_git_blob")!=evidence["ventral_source_git_blob"]
        or binding.get("receipt_git_blob")!=evidence["ventral_receipt_git_blob"] or binding.get("source_semantics_verified") is not False or binding.get("actual_biological_scan") is not False):
        raise ValueError("exact linked ventral source receipt unavailable")
    reports=evidence.get("source_reports",[])
    if [x.get("threshold_rgb_difference") for x in reports]!=[18,24,30] or any(x.get("uniform_length_centerline_iou",0)<.89 or x.get("body_width_max_absolute_delta_over_length",1)>.02 for x in reports):
        raise ValueError("independently measured creative source correspondence failed")
    # The independently recorded source-specific guardrails are minima/maxima;
    # an activation profile may be stricter, never weaker.
    guard=evidence["proposed_dolphin_only_model_nonregression"]["views"]
    for view in VIEWS:
        v=guard[view];floor=v.get("proposed_min_iou_nonregression",v.get("proposed_min_iou_diagnostic"))
        cap=v.get("proposed_max_aspect_difference_nonregression",v.get("proposed_max_aspect_difference_diagnostic"))
        if profile["min_iou"][view]<floor or profile["max_aspect_difference"][view]>cap:raise ValueError("creative profile weakens independently recorded source guardrail "+view)
    with Image.open(source) as im:_,bounds,_=maker.panel_source(np.asarray(im.convert("RGB")))
    boxes={name:[b[0],b[1],b[2]+1,b[3]+1] for name,b in zip(("side","dorsal","front"),bounds)}
    boxes["ventral"]=binding["bbox"]
    return {"evidence":evidence,"binding":binding,"boxes":boxes,"ventral":bundle["ventral"]}

def creative_benchmark_valid(benchmark,profile,source_digest,model_digest,terminal,job,visual_receipt,artifact_dir,source_evidence,motion_hash):
    """Independent actual model-specific game review, not source semantics or
    mask score alone. No existing benchmark supplied means no registration.
    """
    from fish import vibe_dolphin_motion_recheck as mr
    rows=mr.candidate_rows(terminal,job)
    visual_path=Path(artifact_dir)/"visual.json"
    expected_motion=motion_hash or terminal["job_receipt_sha256"]
    required_flags=("visible_anatomical_shape_verified","visible_texture_countershading_verified","visible_fin_root_and_body_seams_verified",
        "visible_motion_pose_integrity_verified","creative_inferred_hidden_surface_reviewed","independent_model_quality_verified")
    return (benchmark.get("source_mode")==CREATIVE_DOLPHIN_MODE and benchmark.get("route")=="knowledge_only"
        and benchmark.get("source_semantic_evidence_sha256")==profile["source_semantic_evidence_sha256"]
        and benchmark.get("source_sha256")==source_digest and benchmark.get("ventral_source_sha256")==source_evidence["binding"]["source_sha256"]
        and benchmark.get("ventral_receipt_sha256")==source_evidence["binding"]["receipt_sha256"]
        and benchmark.get("candidate_sha256")==model_digest and benchmark.get("mobile_candidate_sha256")==rows["mobile"]["sha256"]
        and visual_path.is_file() and not visual_path.is_symlink() and native.read_json(visual_path)==visual_receipt
        and benchmark.get("visual_receipt_sha256")==sha(visual_path) and benchmark.get("visual_key")==visual_receipt.get("visual_key")
        and benchmark.get("native_motion_proof_sha256")==expected_motion
        and set(benchmark.get("reviewed_views",[]))=={"side","front","dorsal","ventral","iso","motion"}
        and all(benchmark.get(k) is True for k in required_flags)
        and all(benchmark.get(k) is False for k in ("physical_scan_verified","scientific_taxon_verified","hidden_internal_anatomy_verified","physical_printability_verified","production_activation")))

def evaluate(policy,species,source_receipt,source,candidate,terminal,job,visual_receipt,artifact_dir,benchmark,motion_recheck=None,creative_bundle=None):
    """Pure evidence gate; no mutation. Production caller supplies exact committed policy and benchmark."""
    p=policy.get("calibrated_profiles",{}).get(species)
    route=ROUTES.get(species)
    if policy.get("schema")!=POLICY_SCHEMA or route is None or policy.get("routes",{}).get(species)!=route:
        return {"status":"HOLD","reason":"NO_EXISTING_APPROVED_KNOWLEDGE_ROUTE"}
    if not isinstance(p,dict) or p.get("status")!="CALIBRATED":
        return {"status":"HOLD","reason":"NO_INDEPENDENT_CALIBRATED_PROFILE"}
    try:
        from PIL import Image
        import numpy as np
        required=set(p["required_views"])
        creative=(species=="dolphin" and p.get("source_mode")==CREATIVE_DOLPHIN_MODE)
        if p.get("source_mode") not in (None,"observed_four_view") and not creative:raise ValueError("unsupported source review mode")
        if required!=VIEWS or p["profile_id"]!=benchmark.get("profile_id") or benchmark.get("schema")!="sea-ledger-native-registration-calibration-v1" or benchmark.get("native_renderer_verified") is not True or benchmark.get("visual_approval") is not True or benchmark.get("species")!=species:
            raise ValueError("independent calibration benchmark not valid")
        source_digest=sha(source);model_digest=sha(candidate)
        if (source_receipt.get("schema")!="sea-ledger-original-source-art-v1" or source_receipt.get("platform")!="godot"
            or source_receipt.get("target_asset_key")!=route or source_receipt.get("source_sha256")!=source_digest
            or source_receipt.get("source_origin") not in ("generated_original","user_original","CC0")
            or source_receipt.get("project_original") is not True or not HEX.fullmatch(p["source_verifier_sha256"])
            or source_receipt.get("production_activation") is not False or source_receipt.get("visual_approval") is not False
            or (not creative and (source_receipt.get("source_semantics_verified") is not True or source_receipt.get("semantic_verifier_sha256")!=p["source_verifier_sha256"] or set(source_receipt.get("observed_views",{}))!=required))):
            raise ValueError("exact semantic source or observed ventral evidence missing")
        creative_sources=creative_source_inputs(p,source_receipt,source,creative_bundle) if creative else None
        old_motion=job.get("native_43_motion_proof",{})
        motion_clean=(old_motion.get("status")=="NATIVE43_TECHNICAL_MOTION_PASS" and old_motion.get("engine_sha256")==lane.TARGET43 and job.get("technical_motion_verified") is True)
        recheck_hash=None
        if not motion_clean and species=="dolphin" and motion_recheck is not None:
            from fish import vibe_dolphin_motion_recheck as mr
            mobile=Path(artifact_dir)/"mobile_candidate.glb";proof=Path(artifact_dir)/"motion_recheck.json"
            motion_id=mr.identity(terminal,job)
            if (not mobile.is_symlink() and mobile.is_file() and sha(mobile)==motion_id["candidate_sha256s"]["mobile"] and model_digest==motion_id["candidate_sha256s"]["pc"]
                and not proof.is_symlink() and proof.is_file() and native.read_json(proof)==motion_recheck
                and mr.validate_technical(motion_recheck,terminal,job,artifact_dir)):
                motion_clean=True;recheck_hash=sha(proof)
        if (terminal.get("source_sha256")!=source_digest or terminal.get("species")!=species or terminal.get("status")!="REVIEW_HOLD"
            or terminal.get("visual_approval") is not False or terminal.get("production_activation") is not False
            or model_digest not in terminal.get("candidate_sha256s",[]) or job.get("reference_sha256")!=source_digest
            or job.get("production_activation") is not False or job.get("visual_approval") is not False
            or not motion_clean):
            raise ValueError("exact clean native motion proof missing")
        if (visual_receipt.get("schema")!=visual.SCHEMA or visual_receipt.get("native_key")!=terminal.get("key") or visual_receipt.get("candidate_sha256")!=model_digest
            or visual_receipt.get("source_sha256")!=source_digest or visual_receipt.get("species")!=species
            or visual_receipt.get("native_job_receipt_sha256")!=terminal.get("job_receipt_sha256")
            or visual_receipt.get("native_renderer_capture") is not True or visual_receipt.get("native_render_verified") is not True
            or visual_receipt.get("production_activation") is not False or (not creative and visual_receipt.get("repair_reasons")!=[]) or (creative and not set(visual_receipt.get("repair_reasons",[]))<=CREATIVE_DOLPHIN_LIMITATIONS)):
            raise ValueError("real exact native visual diagnostics have unresolved reasons")
        if creative:
            hidden=visual_receipt.get("hidden_surface_diagnostics",{})
            if (hidden.get("creative_reference")!=creative_sources["binding"] or hidden.get("source_observed_biological_scan") is not False
                or hidden.get("anatomical_hidden_surface_verified") is not False or hidden.get("major_components")!=1
                or not creative_benchmark_valid(benchmark,p,source_digest,model_digest,terminal,job,visual_receipt,artifact_dir,creative_sources,recheck_hash)):
                raise ValueError("independent actual creative model quality calibration missing or invalid")
        capture=native.read_json(inspect_artifact(visual_receipt,artifact_dir,"native_render_receipt","capture"))
        if (capture.get("schema")!="sea-ledger-native-render-v1" or capture.get("engine")!="4.3-stable (official)" or capture.get("engine_hash")!="77dcf97d82cbfe4e4615475fa52ca03da645dbd8"
            or capture.get("display")=="headless" or not capture.get("adapter") or capture.get("production_activation") is not False
            or not required.issubset({x["name"] for x in capture.get("rows",[]) if x.get("mask") is True})):
            raise ValueError("real complete native render proof missing")
        actual=native.actual_glb(candidate)
        if (actual["triangles"]>p["max_triangles"] or actual["joints"]<p["min_joints"] or not set(p["required_clips"]).issubset(actual["clips"])
            or any(actual["topology"][k] for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))):
            raise ValueError("actual candidate geometry, runtime budget or motion mismatch")
        metrics={}
        with Image.open(source) as im:
            for view in sorted(required):
                mask=inspect_artifact(visual_receipt,artifact_dir,"native_mask",view)
                color=inspect_artifact(visual_receipt,artifact_dir,"native_color_frame",view)
                with Image.open(color) as c:
                    if c.size!=(512,512) or np.asarray(c.convert("RGB")).std()<3:raise ValueError("actual native color invalid")
                with Image.open(mask) as m:
                    if m.size!=(512,512):raise ValueError("actual native mask invalid")
                    a=np.asarray(m.convert("RGB")).min(axis=2)>200
                if not 500<a.sum()<512*512*.85 or a[:2].any() or a[-2:].any() or a[:,:2].any() or a[:,-2:].any():raise ValueError("actual native silhouette clipped/empty")
                box=creative_sources["boxes"][view] if creative else source_receipt["observed_views"][view]["bbox"]
                if creative and view=="ventral":
                    with Image.open(creative_sources["ventral"]) as vimg:x=visual.compare(vimg.convert("RGB"),a,box)
                else:x=visual.compare(im.convert("RGB"),a,box)
                old=visual_receipt.get("source_projection_diagnostics",{}).get(view,{})
                if abs(x["iou"]-float(old.get("iou",-1)))>1e-9:raise ValueError("visual reported metric not reproduced")
                threshold=p["min_iou"][view];aspect=p["max_aspect_difference"][view]
                if not .5<=threshold<=1.0 or not 0<=aspect<=.5 or x["iou"]<threshold or x["aspect_difference"]>aspect or x["render_major_components"]!=1:
                    raise ValueError("independent calibrated silhouette rejection "+view)
                metrics[view]=x
        return {"status":"REGISTRATION_CANDIDATE_READY","route":"knowledge_only","id":route,"candidate_sha256":model_digest,"source_sha256":source_digest,
                "profile_id":p["profile_id"],"metrics":metrics,**({"independent_motion_recheck_sha256":recheck_hash} if recheck_hash else {}),**({"source_mode":CREATIVE_DOLPHIN_MODE,"source_semantic_evidence_sha256":p["source_semantic_evidence_sha256"],"physical_scan_verified":False,"physical_printability_verified":False} if creative else {}),"production_activation":False}
    except (ValueError,KeyError,TypeError,OSError,StopIteration) as e:return {"status":"HOLD","reason":str(e)[:260]}
def _stage_candidate(decision,candidate,registry,out,source_commit,runtime_proof,scope=None):
    if decision.get("status")!="REGISTRATION_CANDIDATE_READY" or decision.get("route")!="knowledge_only" or decision.get("id") not in ROUTES.values():raise ValueError("no positive independent registration proof")
    if (runtime_proof.get("schema")!="sea-ledger-registration-runtime-proof-v1" or runtime_proof.get("engine_sha256")!=lane.TARGET43
        or runtime_proof.get("candidate_sha256")!=decision["candidate_sha256"] or runtime_proof.get("id")!=decision["id"]
        or runtime_proof.get("actual_godot_load") is not True or runtime_proof.get("actual_consumer_route") is not True
        or runtime_proof.get("discovered_gate") is not True or runtime_proof.get("existing_fishing_preserved") is not True):
        raise ValueError("actual existing runtime consumer probe missing")
    if sha(candidate)!=decision["candidate_sha256"] or registry.get("schema")!=REGISTRY_SCHEMA or not isinstance(registry.get("models"),dict):
        raise ValueError("registration input identity mismatch")
    id=decision["id"];asset=id+"_original"
    if id in registry["models"]:raise ValueError("existing registration preserved")
    rel="assets/animals/"+asset+".glb"
    if (GAME/rel).exists() or lane.git("ls-tree",source_commit,"--",(GAME/rel).relative_to(ROOT).as_posix()):raise ValueError("existing live model preserved")
    out=lane.external(out);out.mkdir(exist_ok=False)
    proof={"schema":SCHEMA,"source_commit":source_commit,"decision":decision,"runtime_proof":runtime_proof,"production_activation":False}
    lane.dump(out/"registration_proof.json",proof)
    proof_hash=sha(out/"registration_proof.json")
    registry=json.loads(json.dumps(registry))
    registry["models"][id]={"asset":asset,"route":"knowledge_only","status":"REGISTERED_EXACT","candidate_sha256":decision["candidate_sha256"],"source_sha256":decision["source_sha256"],"registration_proof_sha256":proof_hash}
    (out/"native_knowledge_models.json").write_text(json.dumps(registry,indent=2,sort_keys=True)+"\n")
    shutil.copyfile(candidate,out/(asset+".glb"))
    manifest={"schema":"sea-ledger-native-registration-stage-v1","source_commit":source_commit,"id":id,"route":"knowledge_only","status":"STAGED_PR_ONLY",
              "files":[{"local":asset+".glb","path":rel,"sha256":decision["candidate_sha256"]},{"local":"native_knowledge_models.json","path":REGISTRY,"sha256":sha(out/"native_knowledge_models.json")},
                       {"local":"registration_proof.json","path":"tools/registration_evidence/"+id+"_"+proof_hash+".json","sha256":proof_hash}],
              "direct_main_write":False,"production_activation":False,"scope":scope or {}}
    lane.dump(out/"registration_manifest.json",manifest)
    return manifest
def runtime_probe(candidate,id,registry,out,commit):
    """Actual Godot4.3 import/load of exact candidates and model_view consumer.
    Isolated GameState/L and catalog adapters, not a full game/device render.
    """
    engine=native.turkey_target43()
    if not engine:raise ValueError("exact target 4.3 unavailable")
    if id not in ROUTES.values():raise ValueError("unsupported exact knowledge id")
    out=lane.external(out);out.mkdir(exist_ok=False)
    (out/"scripts").mkdir();(out/"assets/animals").mkdir(parents=True);(out/"data").mkdir()
    view=committed("scripts/model_view.gd",commit);fish=committed("scripts/fishing_view.gd",commit);catalog=committed("data/knowledge.json",commit)
    herring=committed("assets/animals/zoo_herring_original.glb",commit)
    probe=committed("tools/vibe_native_registration_probe.gd",commit)
    shutil.copyfile(view,out/"scripts/model_view.gd");shutil.copyfile(probe,out/"probe.gd")
    shutil.copyfile(candidate,out/"assets/animals"/(id+"_original.glb"));shutil.copyfile(herring,out/"assets/animals/zoo_herring_original.glb")
    m=re.search(r"^const MODEL := (\{[^\n]+\})$",fish.read_text(),re.M)
    if not m or "zoo_herring_original" not in json.loads(m.group(1)).values():raise ValueError("exact fishing MODEL contract changed")
    (out/"scripts/fishing_view.gd").write_text("extends Node\nconst MODEL := "+m.group(1)+"\n")
    nodes={n["id"]:n["disc"] for n in native.read_json(catalog)["nodes"] if n.get("id") in (id,"zoo_herring")}
    if nodes!={id:"zoology","zoo_herring":"zoology"}:raise ValueError("canonical knowledge nodes absent")
    (out/"scripts/knowledge.gd").write_text("extends Node\nstatic func node(id:String)->Dictionary:\n\treturn {\"disc\": "+json.dumps(nodes,ensure_ascii=False)+".get(id, \"\")}\n")
    (out/"state.gd").write_text("extends Node\nvar discovered:Dictionary={}\n")
    (out/"local.gd").write_text("extends Node\nfunc _load_settings()->Dictionary:\n\treturn {}\n")
    (out/"data/native_knowledge_models.json").write_text(json.dumps(registry))
    (out/"proof.tscn").write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://probe.gd" id="1"]\n[node name="Proof" type="Node"]\nscript = ExtResource("1")\n')
    (out/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated exact knowledge registration"\nrun/main_scene="res://proof.tscn"\n[autoload]\nGameState="*res://state.gd"\nL="*res://local.gd"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")}
    logs=[];generated_lod_diagnostic=None
    for name,args in (("import",["--headless","--audio-driver","Dummy","--verbose","--path",str(out),"--editor","--import","--quit"]),
                      ("route",["--headless","--audio-driver","Dummy","--path",str(out),"--",id])):
        r=subprocess.run([str(engine),*args],capture_output=True,text=True,timeout=90,env=env);log=out/(name+".log");log.write_text(r.stdout+"\n"+r.stderr)
        raw=r.stdout+"\n"+r.stderr
        lines=raw.splitlines()
        warn=[i for i,line in enumerate(lines) if "WARNING:" in line]
        errors=[i for i,line in enumerate(lines) if "ERROR:" in line]
        # Actual 4.3 host emitted this single exact diagnostic during optional
        # importer-generated LOD simplification (import exit 0). It does not
        # prove the generated LOD is sound. The authored candidate mesh is
        # independently checked, and the actual consumer route must still be
        # completely clean. No project import setting or geometry is changed.
        optional_lod=(name=="import" and r.returncode==0 and not errors and len(warn)==1
            and lines[warn[0]].strip()=="WARNING: Ignoring face with non-finite normal in LOD generation."
            and warn[0]+1<len(lines) and lines[warn[0]+1].strip()=="at: generate_lods (scene/resources/3d/importer_mesh.cpp:521)")
        if optional_lod:
            topology=native.actual_glb(candidate)["topology"]
            if any(topology[k] for k in ("invalid_or_missing_normals","degenerate_faces","welded_boundary_edges","welded_nonmanifold_edges")):
                optional_lod=False
            else:
                generated_lod_diagnostic={"warning_count":1,"warning":lines[warn[0]].strip(),"site":lines[warn[0]+1].strip(),
                    "log_sha256":sha(log),"authored_candidate_normals_and_topology_clean":True,"generated_optional_lod_quality_verified":False,
                    "source_attribution":"not established by importer diagnostic"}
                print("Registration optional generated LOD diagnostic retained; authored mesh clean; actual route still required: "+json.dumps(generated_lod_diagnostic,sort_keys=True),file=sys.stderr)
        if r.returncode!=0 or errors or (warn and not optional_lod):
            # The previous run lost the only actual failure reason. Emit
            # bounded diagnostic lines to stderr (stdout is reserved JSON).
            # Never downgrade unknown warnings/errors or print credentials.
            lines=raw.splitlines();indices=set()
            for i,line in enumerate(lines):
                if any(x in line for x in ("ERROR:","WARNING:","Parse Error","Failed to")):
                    indices.update(range(max(0,i-1),min(len(lines),i+3)))
            excerpt="\n".join(lines[i] for i in sorted(indices)) if indices else "\n".join(lines[-12:])
            excerpt=re.sub(r"(?i)(bearer\s+)[A-Za-z0-9._-]+",r"\1[redacted]",excerpt)
            excerpt=re.sub(r"(?:gh[pousr]_|github_pat_)[A-Za-z0-9_]+","[redacted]",excerpt)
            print("Native registration "+name+" exit="+str(r.returncode)+" diagnostic:\n"+excerpt[-4000:],file=sys.stderr)
            raise ValueError("actual native registration runtime fixture failed/warned "+name)
        logs.append({"name":name,"sha256":sha(log)})
    lines=[x for x in r.stdout.splitlines() if x.startswith("{")]
    result=json.loads(lines[-1]) if lines else {}
    if result.get("id")!=id or result.get("engine")!="4.3-stable (official)" or result.get("engine_hash")!="77dcf97d82cbfe4e4615475fa52ca03da645dbd8" or any(result.get(k) is not True for k in ("actual_godot_load","actual_consumer_route","discovered_gate","existing_fishing_preserved","unsupported_registration_refused")):
        raise ValueError("actual native registration consumer proof incomplete")
    return {**result,"schema":"sea-ledger-registration-runtime-proof-v1","engine_sha256":lane.TARGET43,"candidate_sha256":sha(candidate),
            "existing_herring_sha256":sha(herring),"model_view_sha256":sha(view),"fishing_model_source_sha256":sha(fish),"logs":logs,
            **({"generated_optional_lod_diagnostic":generated_lod_diagnostic} if generated_lod_diagnostic else {}),
            "scope":"isolated actual consumer source + exact candidate/existing herring native imports; not full game, visual or device approval"}
def stage_verified(plan_path,out):
    """Token-free exact stage from an authenticated prepare plan.
    Re-evaluate evidence and run actual consumer; supplied PASS cannot skip.
    """
    d=native.read_json(plan_path)
    commit=lane.git("rev-parse","HEAD")
    if d.get("schema")!="sea-ledger-registration-intake-v1" or d.get("source_commit")!=commit or len(d.get("jobs",[]))>1:raise ValueError("exact registration intake mismatch")
    policy=native.read_json(committed(POLICY,commit));registry=native.read_json(committed(REGISTRY,commit))
    out=lane.external(out);out.mkdir(exist_ok=False);results=[]
    for j in d["jobs"]:
        species=j["species"]
        if species not in ROUTES:raise ValueError("unknown registry route")
        p=policy.get("calibrated_profiles",{}).get(species,{})
        if p.get("status")!="CALIBRATED":continue
        rel=p["benchmark_path"]
        if not rel.startswith("tools/registration_evidence/") or ".." in Path(rel).parts:raise ValueError("invalid benchmark path")
        benchmark_path=committed(rel,commit)
        if sha(benchmark_path)!=p["benchmark_sha256"]:raise ValueError("calibration benchmark identity mismatch")
        verifier=committed(p["source_verifier_path"],commit)
        if not p["source_verifier_path"].startswith("tools/") or sha(verifier)!=p["source_verifier_sha256"]:raise ValueError("semantic verifier identity mismatch")
        folder=plan_path.parent/species;source=committed("tools/fish/references/"+species+"_reference.png",commit)
        src_receipt=native.read_json(committed("tools/fish/references/"+species+"_reference_receipt.json",commit))
        if src_receipt.get("source_git_blob")!=lane.git("hash-object","--no-filters",str(source)):raise ValueError("exact source Git blob mismatch")
        if sha(folder/"terminal.json")!=j["terminal_sha256"] or sha(folder/"visual.json")!=j["visual_sha256"]:raise ValueError("authenticated terminal bytes changed")
        terminal=native.read_json(folder/"terminal.json");job=native.read_json(folder/"job.json")
        if sha(folder/"job.json")!=terminal["job_receipt_sha256"]:raise ValueError("exact native receipt bytes changed")
        vr=native.read_json(folder/"visual.json");candidate=folder/"candidate.glb"
        row=j.get("row",{})
        if row.get("species")!=species or not lane.terminal_valid(row,folder/"terminal.json") or not visual.valid(row,vr):raise ValueError("exact terminal/visual authority mismatch")
        if sha(candidate)!=j["candidate_sha256"]:raise ValueError("exact candidate bytes changed")
        # Recompute the evidence gate, not a caller's claimed result.
        motion=None
        if j.get("motion_recheck_sha256"):
            p0=folder/"motion_recheck.json"
            if p0.is_symlink() or sha(p0)!=j["motion_recheck_sha256"]:raise ValueError("exact motion recheck receipt changed")
            motion=native.read_json(p0)
        creative=creative_source_bundle(p,commit) if species=="dolphin" and p.get("source_mode")==CREATIVE_DOLPHIN_MODE else None
        decision=evaluate(policy,species,src_receipt,source,candidate,terminal,job,vr,folder,native.read_json(benchmark_path),motion,creative)
        if decision["status"]!="REGISTRATION_CANDIDATE_READY":results.append({"species":species,**decision});continue
        if decision["id"] in registry["models"] or (GAME/"assets/animals"/(decision["id"]+"_original.glb")).exists():
            results.append({"species":species,"status":"HOLD_EXISTING_RUNTIME"});continue
        test_registry=json.loads(json.dumps(registry))
        test_registry["models"][decision["id"]]={"asset":decision["id"]+"_original","route":"knowledge_only","status":"REGISTERED_EXACT","candidate_sha256":decision["candidate_sha256"],"registration_proof_sha256":"0"*64}
        proof=runtime_probe(candidate,decision["id"],test_registry,out/"runtime_fixture",commit)
        scope=registration_scope(species,p,commit)
        manifest=_stage_candidate(decision,candidate,registry,out/"candidate_stage",commit,proof,scope)
        results.append({"species":species,"status":manifest["status"],"manifest":"candidate_stage/registration_manifest.json"})
    return {"results":results,"production_activation":False}
def family_readiness_rows(d,commit,registry,policy,inventory,out,repo):
    """Reuse compact exact persisted evidence; no model/render download or maker replay."""
    from fish import vibe_family_calibration as family
    results=[];seen=set()
    for row in d["rows"]:
        sp=row["species"]
        if sp in seen or family.family_of(sp) is None:continue
        seen.add(sp)
        if "zoo_"+sp in registry.get("models",{}):
            results.append(family.readiness(sp,{},registered=True));continue
        if policy.get("calibrated_profiles",{}).get(sp,{}).get("status")=="CALIBRATED":
            # Existing independent calibrated path below evaluates exact artifacts.
            # Never download twice just to produce a readiness report.
            results.append({"species":sp,"family":family.family_of(sp),"status":"EXISTING_CALIBRATED_GATE","production_activation":False});continue
        folder=out/("family_"+sp);folder.mkdir()
        try:
            source=native.read_json(committed("tools/fish/references/"+sp+"_reference_receipt.json",commit))
            if source.get("source_sha256")!=row["source_sha256"]:raise ValueError("exact planned source changed")
            # Missing views are requests, not authorization to regenerate.
            # An extant canonical linked source remains supplied even before
            # separate semantic approval; never request a second copy.
            supplied=[]
            for view in family.FAMILIES[family.family_of(sp)]["source_views"]:
                rel="tools/fish/references/"+sp+"_"+view+"_reference"
                try:
                    raw=committed(rel+".png",commit);rec=native.read_json(committed(rel+"_receipt.json",commit))
                    if (rec.get("platform")=="godot" and rec.get("source_sha256")==sha(raw)
                        and rec.get("target_asset_key")=="zoo_"+sp and rec.get("parent_source_sha256")==row["source_sha256"] and rec.get("production_activation") is False
                        and rec.get("visual_approval") is False):
                        supplied.append(view)
                except (ValueError,OSError,KeyError,subprocess.SubprocessError):pass
            preliminary=family.readiness(sp,source,canonical_route=sp in ROUTES,linked_views=supplied)
            if preliminary.get("missing_source_views"):
                # Missing canonical source is a decisive dependency. Do not
                # re-download models or their old proof simply to rediscover it.
                preliminary["native_terminal_available"]=row["terminal_name"] in inventory
                preliminary["visual_terminal_available"]="vibe-native-visual-"+visual.key(row)+".json" in inventory
                if preliminary["native_terminal_available"]:
                    preliminary["actions"]=["REUSE_EXISTING_NATIVE_TERMINAL_AFTER_SOURCE_COMPLETE" if a=="EXACT_NATIVE_STAGE_RESULT_REQUIRED" else a for a in preliminary["actions"]]
                if preliminary["visual_terminal_available"]:
                    preliminary["actions"]=["REUSE_EXISTING_VISUAL_TERMINAL_AFTER_SOURCE_COMPLETE" if a=="ACTUAL_NATIVE_RENDER_RECEIPT_REQUIRED" else a for a in preliminary["actions"]]
                preliminary["verified_compact_receipts_only"]=False
                preliminary["deferred_existing_artifact_review"]=True
                results.append(preliminary);continue
            t=v=j=None
            if row["terminal_name"] in inventory:
                t=visual.remote_json(repo,inventory[row["terminal_name"]],folder/"native.json")
                if not lane.terminal_valid(row,folder/"native.json") or any(not lane.matches_remote(inventory.get(a["name"],{}),a) for a in t["artifacts"]):
                    raise ValueError("native terminal/artifact metadata mismatch")
                ja=next(a for a in t["artifacts"] if a["sha256"]==t["job_receipt_sha256"])
                if ja["bytes"]<=256*1024:
                    visual.download(repo,ja,inventory[ja["name"]],folder/"job.json")
                    j=native.read_json(folder/"job.json")
                    if (j.get("reference_sha256")!=row["source_sha256"] or j.get("production_activation") is not False
                        or j.get("visual_approval") is not False):raise ValueError("exact native job identity mismatch")
                vn="vibe-native-visual-"+visual.key(row)+".json"
                if vn in inventory:
                    v=visual.remote_json(repo,inventory[vn],folder/"visual.json")
                    if not visual.valid(row,v) or v.get("candidate_sha256") not in t.get("candidate_sha256s",[]) or v.get("native_job_receipt_sha256")!=t["job_receipt_sha256"] or any(not lane.matches_remote(inventory.get(a["name"],{}),a) for a in v["artifacts"]):
                        raise ValueError("visual/native terminal or artifact metadata mismatch")
            result=family.readiness(sp,source,t,v,j,canonical_route=sp in ROUTES,linked_views=supplied)
            result["verified_compact_receipts_only"]=True
            results.append(result)
        except (ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError) as e:
            results.append({"species":sp,"family":family.family_of(sp),"status":"HOLD","actions":["EXACT_FAMILY_EVIDENCE_UNAVAILABLE"],"reason":str(e)[:220],"production_activation":False})
    return results

def prepare_registration(plan_path,out,repo):
    """Authenticated exact release intake only after a committed profile is calibrated."""
    d=lane.plan_read(plan_path);commit=d["source_commit"];policy=native.read_json(committed(POLICY,commit));registry=native.read_json(committed(REGISTRY,commit))
    out=lane.external(out);out.mkdir(exist_ok=False);jobs=[]
    if policy.get("schema")!=POLICY_SCHEMA or policy.get("routes")!=ROUTES or registry.get("schema")!=REGISTRY_SCHEMA:raise ValueError("committed registration policy/registry mismatch")
    profiles=policy.get("calibrated_profiles",{})
    inventory=lane.release_inventory(repo)
    family_rows=family_readiness_rows(d,commit,registry,policy,inventory,out,repo)
    lane.dump(out/"family_readiness.json",{"schema":"sea-ledger-marine-family-readiness-v1","source_commit":commit,"rows":family_rows,"production_activation":False})
    for item in family_rows:print("Marine family evidence: "+json.dumps(item,sort_keys=True),file=sys.stderr)
    if any(p.get("status")=="CALIBRATED" for p in profiles.values()):
        for row in d["rows"]:
            sp=row["species"]
            if sp not in ROUTES or profiles.get(sp,{}).get("status")!="CALIBRATED" or ROUTES[sp] in registry.get("models",{}):continue
            vname="vibe-native-visual-"+visual.key(row)+".json"
            if row["terminal_name"] not in inventory or vname not in inventory:continue
            folder=out/sp;folder.mkdir()
            try:
                t=visual.remote_json(repo,inventory[row["terminal_name"]],folder/"terminal.json")
                v=visual.remote_json(repo,inventory[vname],folder/"visual.json")
                creative=(sp=="dolphin" and profiles[sp].get("source_mode")==CREATIVE_DOLPHIN_MODE)
                if not lane.terminal_valid(row,folder/"terminal.json") or not visual.valid(row,v) or (not creative and v.get("repair_reasons")!=[]) or (creative and not set(v.get("repair_reasons",[]))<=CREATIVE_DOLPHIN_LIMITATIONS):continue
                job=next(a for a in t["artifacts"] if a["sha256"]==t["job_receipt_sha256"])
                visual.download(repo,job,inventory[job["name"]],folder/"job.json")
                j=native.read_json(folder/"job.json");a=visual.pick_candidate(j,t)
                if a["sha256"]!=v["candidate_sha256"]:continue
                visual.download(repo,a,inventory[a["name"]],folder/"candidate.glb")
                total=0
                for art in v["artifacts"]:
                    if total+art["bytes"]>visual.MAX_VISUAL_BYTES:raise ValueError("registration visual intake cap")
                    visual.download(repo,art,inventory[art["name"]],folder/art["name"]);total+=art["bytes"]
                motion_hash=None
                if sp=="dolphin" and j.get("native_43_motion_proof",{}).get("status") in ("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD","NATIVE43_TEXTURE_ONLY_TRANSFER_PENDING"):
                    from fish import vibe_dolphin_motion_recheck as mr
                    mobile_digest=mr.identity(t,j)["candidate_sha256s"]["mobile"]
                    mobile=next(f for f in t["artifacts"] if f["sha256"]==mobile_digest and f["name"].endswith(".glb"))
                    if mobile["bytes"]>5*1024*1024:raise ValueError("mobile proof candidate cap")
                    visual.download(repo,mobile,inventory[mobile["name"]],folder/"mobile_candidate.glb")
                    motion=mr.intake(t,j,inventory,folder,repo)
                    if motion is None:continue
                    motion_hash=sha(folder/"motion_recheck.json")
                jobs.append({"species":sp,"row":row,"terminal_sha256":sha(folder/"terminal.json"),"visual_sha256":sha(folder/"visual.json"),"candidate_sha256":a["sha256"],**({"motion_recheck_sha256":motion_hash} if motion_hash else {})})
                break
            except (ValueError,OSError,KeyError,TypeError,StopIteration,subprocess.SubprocessError):continue
    lane.dump(out/"registration_plan.json",{"schema":"sea-ledger-registration-intake-v1","source_commit":commit,"jobs":jobs})
    return {"pending":len(jobs),"family_readiness":family_rows,"production_activation":False}
def registration_scope(species,profile,commit):
    paths=[POLICY,REGISTRY,"scripts/model_view.gd","scripts/fishing_view.gd","data/knowledge.json","assets/animals/zoo_herring_original.glb",
           "tools/vibe_native_registration.py","tools/vibe_native_registration_probe.gd","tools/vibe_native_visual_lane.py","tools/vibe_native_render.gd",
           "tools/vibe_native_job.py","tools/vibe_native_batch.py","tools/vibe_native_source_lane.py",
           "tools/fish/references/"+species+"_reference.png","tools/fish/references/"+species+"_reference_receipt.json",
           "tools/fish/fish_gltf.py","tools/fish/swim_motion.py","tools/fish/flat_ray_stage.py",profile["benchmark_path"],profile["source_verifier_path"]]
    if species=="stingray":paths+=["tools/fish/flat_ray_generator.py","tools/fish/flat_ray_motion_probe.gd"]
    else:
        paths+=["tools/fish/marine_native_stage.py"]
        if species in ("dolphin","orca"):paths+=["tools/fish/cetacean_generator.py","tools/fish/cetacean_motion_probe.gd"]
        if species=="dolphin":
            paths+=["tools/fish/vibe_dolphin_motion_recheck.py","tools/fish/vibe_dolphin_texture_transfer.py"]
            if profile.get("source_mode")==CREATIVE_DOLPHIN_MODE:paths += [DOLPHIN_SEMANTIC,DOLPHIN_VENTRAL,DOLPHIN_VENTRAL_RECEIPT]
        if species=="orca":paths+=["tools/fish/orca_profile.py"]
        if species=="oyster":paths+=["tools/fish/bivalve_generator.py","tools/fish/bivalve_motion_probe.gd"]
    return {rel:lane.git("hash-object","--no-filters",str(committed(rel,commit))) for rel in sorted(set(paths))}
def verify_publish(stage,current):
    """Recheck exact source scope and exact three staged paths at current main.
    No authorization from synthetic, external or stale manifests.
    """
    stage=lane.external(stage);m=native.read_json(stage/"registration_manifest.json")
    if (m.get("schema")!="sea-ledger-native-registration-stage-v1" or m.get("status")!="STAGED_PR_ONLY" or m.get("route")!="knowledge_only"
        or m.get("direct_main_write") is not False or m.get("production_activation") is not False or not re.fullmatch(r"[0-9a-f]{40}",m.get("source_commit",""))
        or m["id"] not in ROUTES.values() or current!=lane.git("rev-parse","HEAD") or not m.get("scope")):
        raise ValueError("not an authenticated production staging manifest")
    species=next(k for k,v in ROUTES.items() if v==m["id"])
    policy=native.read_json(committed(POLICY,current));profile=policy.get("calibrated_profiles",{}).get(species,{})
    if policy.get("schema")!=POLICY_SCHEMA or policy.get("routes")!=ROUTES or profile.get("status")!="CALIBRATED":raise ValueError("no committed independent profile")
    if m["scope"]!=registration_scope(species,profile,current):raise ValueError("current main source/recipe/config scope changed")
    proof=native.read_json(stage/"registration_proof.json");ph=sha(stage/"registration_proof.json");asset=m["id"]+"_original"
    decision=proof.get("decision",{});runtime=proof.get("runtime_proof",{})
    if (proof.get("schema")!=SCHEMA or proof.get("source_commit")!=m["source_commit"] or proof.get("production_activation") is not False
        or decision.get("status")!="REGISTRATION_CANDIDATE_READY" or decision.get("id")!=m["id"] or decision.get("route")!="knowledge_only"
        or decision.get("profile_id")!=profile["profile_id"] or decision.get("production_activation") is not False
        or runtime.get("schema")!="sea-ledger-registration-runtime-proof-v1" or runtime.get("engine_sha256")!=lane.TARGET43
        or runtime.get("candidate_sha256")!=decision.get("candidate_sha256") or runtime.get("id")!=m["id"]
        or any(runtime.get(k) is not True for k in ("actual_godot_load","actual_consumer_route","discovered_gate","existing_fishing_preserved","unsupported_registration_refused"))):
        raise ValueError("staged independent proof invalid")
    expected={asset+".glb":"assets/animals/"+asset+".glb","native_knowledge_models.json":REGISTRY,
              "registration_proof.json":"tools/registration_evidence/"+m["id"]+"_"+ph+".json"}
    if len(m["files"])!=3 or {f["local"]:f["path"] for f in m["files"]}!=expected:raise ValueError("registration path allowlist mismatch")
    for f in m["files"]:
        p=native.within(stage,f["local"])
        if sha(p)!=f["sha256"]:raise ValueError("staged registration bytes changed")
        if f["path"]!=REGISTRY and ((GAME/f["path"]).exists() or lane.git("ls-tree",current,"--",(GAME/f["path"]).relative_to(ROOT).as_posix())):
            raise ValueError("existing runtime/evidence path preserved")
    registry=native.read_json(committed(REGISTRY,current));after=native.read_json(stage/"native_knowledge_models.json")
    if m["id"] in registry["models"]:raise ValueError("existing registered id preserved")
    want=json.loads(json.dumps(registry));want["models"][m["id"]]={"asset":asset,"route":"knowledge_only","status":"REGISTERED_EXACT","candidate_sha256":decision["candidate_sha256"],
        "source_sha256":decision["source_sha256"],"registration_proof_sha256":ph}
    if after!=want or sha(stage/(asset+".glb"))!=decision["candidate_sha256"]:raise ValueError("registry change not exact one authorized id")
    return {"ready":True,"paths":[(GAME/f["path"]).relative_to(ROOT).as_posix() for f in m["files"]],"source_commit":m["source_commit"]}
def materialize(stage,current):
    verified=verify_publish(stage,current)
    m=native.read_json(stage/"registration_manifest.json")
    for f in m["files"]:
        dest=GAME/f["path"];dest.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(stage/f["local"],dest)
        if sha(dest)!=f["sha256"]:raise ValueError("materialized exact bytes mismatch")
    return verified
def status(commit):
    policy=native.read_json(committed(POLICY,commit));registry=native.read_json(committed(REGISTRY,commit))
    if policy.get("schema")!=POLICY_SCHEMA or policy.get("routes")!=ROUTES or registry.get("schema")!=REGISTRY_SCHEMA:raise ValueError("committed policy registry mismatch")
    from fish import vibe_family_calibration as family
    return {"family_profiles":family.FAMILIES,"eligible_profiles":[k for k,p in policy.get("calibrated_profiles",{}).items() if k in ROUTES and p.get("status")=="CALIBRATED"],
            "current_routes":ROUTES,"production_activation":False,"status":"HOLD_NO_CALIBRATED_PROFILE" if not policy.get("calibrated_profiles") else "EVIDENCE_REQUIRED"}
def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest="mode",required=True)
    sub.add_parser("status")
    q=sub.add_parser("prepare");q.add_argument("--plan",type=Path,required=True);q.add_argument("--out",type=Path,required=True);q.add_argument("--repo",required=True)
    q=sub.add_parser("stage");q.add_argument("--plan",type=Path,required=True);q.add_argument("--out",type=Path,required=True)
    for mode in ("verify","materialize"):
        q=sub.add_parser(mode);q.add_argument("--stage-dir",type=Path,required=True)
    a=p.parse_args()
    current=lane.git("rev-parse","HEAD")
    if a.mode=="status":result=status(current)
    elif a.mode=="prepare":result=prepare_registration(a.plan,a.out,a.repo)
    elif a.mode=="stage":result=stage_verified(a.plan,a.out)
    elif a.mode=="verify":result=verify_publish(a.stage_dir,current)
    else:result=materialize(a.stage_dir,current)
    print(json.dumps(result,sort_keys=True))
if __name__=="__main__":main()
