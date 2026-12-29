#!/usr/bin/env python3
"""Deterministic measurement-specific HOLD repair memory; no training or activation.
Only frozen independently reviewed observation anchors and exact retained artifact
bytes may seed a hypothesis. An existing trusted detector must measure each new
source and baseline. This module does not execute recipes or schedule work.
"""
import hashlib,json,math,re,subprocess
from pathlib import Path
SCHEMA="sea-ledger-vibe-correction-experience-v1"
HEX=re.compile(r"[0-9a-f]{64}")
PINS={
 "lobster":{"blob":"3729b364e6b30300051fa8c1d84fbbc8b24551d9","family":"clawed_crustacean","species":"lobster",
            "reason":"DETECTED_NEUTRAL_BRIGHT_PROJECTION_CONTAMINATION","operation":"neutral_bright_source_remap"},
 "manta":{"blob":"638191af3da2b2ab9b9bebc2b41bf3fcc4a80604","family":"manta_flat_ray","species":"manta",
          "reason":"MANTA_SOURCE_MASK_GAP_BRIDGE","operation":"measured_source_mask_gap_repair"},
 "turkey":{"blob":"d8566aa9138ddbd1f4d23095f2acd27746fe6a52","family":"galliform","species":"turkey",
           "reason":"WING_ROOT_ENVELOPE_AND_GAIT_REPAIR","operation":"none"}
}
MAX_FILE=32*1024*1024
def reject(reason):raise ValueError(reason)
def enc(x):return json.dumps(x,sort_keys=True,separators=(",",":"),ensure_ascii=False,allow_nan=False).encode()
def sha(raw):return hashlib.sha256(raw).hexdigest()
def blob(raw):return hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()
def raw(path,limit=MAX_FILE):
    p=Path(path)
    if p.is_symlink() or not p.is_file() or not 0<p.stat().st_size<=limit:reject("MISSING_OR_UNSAFE_EVIDENCE")
    b=p.read_bytes()
    if not 0<len(b)<=limit:reject("EVIDENCE_CHANGED_OR_OVERSIZE")
    return b
def exact(path,expected):
    b=raw(path)
    if not HEX.fullmatch(str(expected)) or sha(b)!=expected:reject("EXACT_ARTIFACT_SHA_MISMATCH")
    return b
def safe_flags(d,names=("visual_approval","production_activation")):
    if any(d.get(k) is not False for k in names):reject("APPROVAL_OR_ACTIVATION_FORBIDDEN_IN_REPAIR_MEMORY")
def finite(x):
    if type(x) not in (int,float) or not math.isfinite(x):reject("NONFINITE_OR_INVALID_METRIC")
    return x
def integral(x):
    if type(x)!=int or x<0:reject("INVALID_COUNT")
    return x
def pair_paths(bundle,lod):
    try:return bundle["lods"][lod]
    except (KeyError,TypeError):reject("MISSING_EXACT_LOD_ARTIFACTS")
def outputs(a,b):
    if a==b:reject("UNCHANGED_CANDIDATE_IS_NOT_MEASURED_REPAIR")
    return {"baseline_sha256":a,"candidate_sha256":b}
def normalized(kind,bundle):
    if kind not in PINS:reject("UNKNOWN_EXACT_EVIDENCE_ANCHOR")
    pin=PINS[kind];obs=raw(bundle["observation"],1024*1024)
    if blob(obs)!=pin["blob"]:reject("OBSERVATION_NOT_EXACT_FROZEN_REVIEWED_SOURCE")
    doc=json.loads(obs);safe_flags(doc)
    # Turkey observation alone has recorded metrics but the actual before/after
    # GLBs/receipts/logs are not presently retained in this proof bundle.
    # Never infer a successful recipe or consume a rejected attempt as learning.
    if kind=="turkey":reject("HOLD_TURKEY_EXACT_BEFORE_AFTER_ARTIFACT_ADAPTER_NOT_INSTALLED")
    rec={"schema":SCHEMA,"family":pin["family"],"species":pin["species"],"reason":pin["reason"],"operation":pin["operation"],
         "observation_git_blob":pin["blob"],"observation_sha256":sha(obs),
         "status":"MEASURED_REPAIR_HYPOTHESIS_REVIEW_HOLD","visual_approval":False,"production_activation":False,
         "game_accepted":False,"requires_new_source_measurement":True,"max_attempts_per_identity":1,"lods":{}}
    if kind=="lobster":
        if doc.get("schema")!="sea-ledger-crustacean-auto-repair-observation-v1" or doc.get("status")!="REVIEW_HOLD":reject("INVALID_LOBSTER_OBSERVATION")
        source=exact(bundle["source"],doc["source_sha256"]);controller=raw(bundle["controller"]);generator=raw(bundle["recipe"])
        if blob(controller)!=doc["controller_blob"] or blob(generator)!=doc["generator_blob"] or blob(source)!=doc["source_git_blob"]:reject("EXACT_RECIPE_OR_SOURCE_BLOB_CHANGED")
        rec.update(source_sha256=sha(source),controller_sha256=sha(controller),recipe_sha256=sha(generator),
                   native_evidence="PRIOR_EXACT_CANDIDATE_NATIVE_METRICS_RECORDED_NOT_FRESH_REPAIR_RUN",native_render_verified=False)
        for lod in ("pc","mobile"):
            files=pair_paths(bundle,lod);run=doc["actual_runs"][lod]
            if bundle.get("live_receipts") is True:
                actual=raw(files["receipt"],1024*1024);live=json.loads(actual)
                # Host playback may differ; source, geometry, texture measurements and all
                # non-native invariants MUST equal the frozen independent observation.
                def measured(d):
                    v=json.loads(json.dumps(d));v.pop("result",None)
                    for k in ("baseline","candidate"):v[k].pop("native",None)
                    v["comparison"].pop("native_motion_equivalent",None)
                    return v
                if measured(live)!=measured(run):reject("LIVE_REPAIR_METRICS_NOT_EXACT_OBSERVATION")
                if live.get("result") not in ("METRIC_IMPROVED_NATIVE_MOTION_PASS_REVIEW_HOLD","METRIC_IMPROVED_NATIVE_PENDING_REVIEW_HOLD"):reject("LIVE_REPAIR_NOT_SELECTED")
                st=live["candidate"]["native"]["status"];before_st=live["baseline"]["native"]["status"]
                if st!=before_st or st not in ("NATIVE_MOTION_PASS","HOLD_NATIVE_43_UNAVAILABLE"):reject("LIVE_NATIVE_DISPOSITION_INVALID")
                if st=="NATIVE_MOTION_PASS" and (live["baseline"]["native"].get("result")!=live["candidate"]["native"].get("result") or live["candidate"]["native"].get("result",{}).get("failures")!=0 or live["comparison"].get("native_motion_equivalent") is not True):reject("LIVE_NATIVE_MOTION_REGRESSION")
                run=live
            else:
                actual=exact(files["receipt"],doc["actual_receipt_sha256"][lod])
                if json.loads(actual)!=run:reject("REPAIR_RECEIPT_NOT_EXACT_OBSERVATION")
            safe_flags(run)
            if (run.get("schema")!="sea-ledger-crustacean-auto-repair-v1" or run.get("source_sha256")!=rec["source_sha256"]
                or run.get("lod")!=lod or run.get("status")!="REVIEW_HOLD" or run.get("detected_reason")!=pin["reason"]
                or run.get("selected_operation")!=pin["operation"] or run.get("repair_attempts")!=1 or run.get("max_repair_attempts")!=1):
                reject("UNSUPPORTED_REPAIR_SCOPE_OR_ATTEMPT_COUNT")
            before,after=run["baseline"],run["candidate"]
            b=exact(files["before"],before["sha256"]);a=exact(files["after"],after["sha256"])
            if not b.startswith(b"glTF") or not a.startswith(b"glTF"):reject("NATIVE_MODEL_BYTES_REQUIRED")
            m,n=before["measurement"],after["measurement"]
            old,new=integral(m["neutral_bright_after"]),integral(n["neutral_bright_after"])
            if not (old>new and m["operation_enabled"] is False and n["operation_enabled"] is True
                    and integral(m["sample_vertices"])==integral(n["sample_vertices"])
                    and integral(m["source_detected_neutral_bright_pixels"])>0 and integral(n["source_rejected_neutral_bright_pixels"])>0):
                reject("TARGET_METRIC_IMPROVEMENT_NOT_PROVEN")
            sig=before["geometry_skin_animation_signature"]
            if not HEX.fullmatch(str(sig)) or sig!=after["geometry_skin_animation_signature"] or any(run["comparison"].get(k) is not True for k in ("same_geometry_skin_animation","same_anatomy_evidence","strict_measured_improvement")):
                reject("MEASURED_GEOMETRY_RIG_OR_ANATOMY_REGRESSION")
            prior=doc["prior_exact_native_candidate_evidence"][lod]
            if prior.get("sha256")!=after["sha256"] or prior["prior_native"].get("failures")!=0:reject("PRIOR_NATIVE_PROOF_IDENTITY_MISMATCH")
            rec["lods"][lod]={**outputs(sha(b),sha(a)),"receipt_sha256":sha(actual),"before":{"neutral_bright":old},"after":{"neutral_bright":new},
                                "geometry_skin_animation_signature":sig,"native_status":after["native"]["status"]}
        if bundle.get("live_receipts") is True:rec["native_evidence"]="LIVE_MEASURED_REPAIR_HOLD; NATIVE_STATUS_PER_LOD"
        rec["unresolved"]="Source root asymmetry, inferred hidden anatomy; visual/native renderer approval absent."
    else:
        if doc.get("schema")!="sea-ledger-vibe-specialist-repair-fixture-v1":reject("INVALID_MANTA_OBSERVATION")
        source=raw(bundle["source"]);controller=exact(bundle["controller"],doc["adapter_sha256"]);recipe=raw(bundle["recipe"])
        if doc.get("actual_native_rerun") is not False or doc.get("prior_original_preserved") is not True:reject("UNEXPECTED_NATIVE_OR_SOURCE_DISPOSITION")
        native_evidence=raw(bundle["native_evidence"],1024*1024)
        rec.update(source_sha256=sha(source),controller_sha256=sha(controller),recipe_sha256=sha(recipe),
                   native_evidence="ARCHIVED_EXACT_CANDIDATE_PLAYBACK_BYTES_REUSED_NOT_FRESH",native_evidence_sha256=sha(native_evidence),native_render_verified=False)
        for lod in ("pc","mobile"):
            files=pair_paths(bundle,lod);run=doc["actual_"+lod];actual=raw(files["receipt"],1024*1024)
            if json.loads(actual)!=run:reject("REPAIR_RECEIPT_NOT_EXACT_OBSERVATION")
            safe_flags(run,("visual_approval","production_activation","native_render_verified","physical_device_performance_verified"))
            if (run.get("schema")!="sea-ledger-vibe-specialist-repair-v1" or run.get("status")!="MEASURED_IMPROVEMENT_HOLD" or run.get("reason")!=pin["reason"]
                or run.get("lod")!=lod or run.get("attempt")!=1 or run.get("source_sha256")!=rec["source_sha256"]
                or run.get("recipe_sha256")!=rec["recipe_sha256"] or run.get("native_evidence_sha256")!=rec["native_evidence_sha256"]):
                reject("REPAIR_IDENTITY_OR_ARCHIVED_EVIDENCE_MISMATCH")
            before,after=run["before"],run["after"]
            b=exact(files["before"],run["prior_glb_sha256"]);a=exact(files["after"],run["candidate_glb_sha256"])
            if not b.startswith(b"glTF") or not a.startswith(b"glTF") or len(b)!=before["file_bytes"] or len(a)!=after["file_bytes"]:reject("EXACT_NATIVE_MODEL_BYTES_REQUIRED")
            old,new=integral(before["gap_filled_pixels"]),integral(after["gap_filled_pixels"])
            if not (old>0 and new<=old*.2 and integral(before["source_gap_pixels"])==integral(after["source_gap_pixels"])
                and finite(after["dorsal_iou"])>=finite(before["dorsal_iou"])
                and finite(before["source_cover"])-finite(after["source_cover"])<=.001
                and integral(after["outside_source_pixels"])<=integral(before["outside_source_pixels"])
                and before["bones"]==after["bones"] and before["clips"]==after["clips"]
                and all(v is True for v in run["checks"].values()) and len(run["checks"])>=10):
                reject("MANTA_MEASUREMENT_IMPROVEMENT_OR_INVARIANT_NOT_PROVEN")
            rec["lods"][lod]={**outputs(sha(b),sha(a)),"receipt_sha256":sha(actual),
                "before":{"gap_filled_pixels":old,"dorsal_iou":before["dorsal_iou"],"source_cover":before["source_cover"]},
                "after":{"gap_filled_pixels":new,"dorsal_iou":after["dorsal_iou"],"source_cover":after["source_cover"]},
                "native_status":"PRIOR_EXACT_CANDIDATE_EVIDENCE_REUSED"}
        rec["unresolved"]=doc["actual_pc"]["unresolved"]
    rec["recipe_identity"]=sha(enc({"controller":rec["controller_sha256"],"recipe":rec["recipe_sha256"],"operation":rec["operation"]}))
    return rec

def immutable(store,name,data):
    p=store/name
    if p.is_symlink():reject("UNSAFE_MEMORY_PATH")
    try:
        with p.open("xb") as f:f.write(data)
        return True
    except FileExistsError:
        if not p.is_file() or p.read_bytes()!=data:reject("IMMUTABLE_MEMORY_COLLISION")
        return False

def store_path(store,repo=None):
    p=Path(store).absolute()
    if p.is_symlink() or (repo is not None and p.resolve().is_relative_to(Path(repo).resolve())):reject("EXTERNAL_MEMORY_DIRECTORY_REQUIRED")
    parent=p
    while not parent.exists() and parent!=parent.parent:parent=parent.parent
    git=subprocess.run(["git","-C",str(parent),"rev-parse","--show-toplevel"],capture_output=True,text=True,timeout=10,check=False)
    if git.returncode==0 and p.resolve().is_relative_to(Path(git.stdout.strip()).resolve()):reject("EXTERNAL_MEMORY_DIRECTORY_REQUIRED")
    p.mkdir(parents=True,exist_ok=True);return p

def learn(kind,bundle,store,*,repo=None):
    rec=normalized(kind,bundle);out=store_path(store,repo)
    body=enc(rec);name="vibe-correction-experience-"+sha(body)+".json"
    new=immutable(out,name,body)
    return {**rec,"record":name,"new":new}

def select_and_claim(kind,bundle,store,*,source,baseline_glb,family,species,lod,measure_current,repo=None):
    """Trusted existing detector callback must independently measure current exact source/model.
    The returned one-use claim is a hypothesis only; actual specialist must calibrate,
    run, compare and record fresh proof before retaining a candidate.
    """
    out=store_path(store,repo);teacher=normalized(kind,bundle);body=enc(teacher)
    name="vibe-correction-experience-"+sha(body)+".json"
    if raw(out/name,1024*1024)!=body:reject("EXPERIENCE_NOT_EXACTLY_REDERIVED")
    if family!=teacher["family"] or species!=teacher["species"] or lod not in teacher["lods"]:return {"status":"HOLD","reason":"CROSS_SPECIES_OR_FAMILY_NOT_ALLOWED"}
    src=raw(source);model=raw(baseline_glb)
    if not model.startswith(b"glTF"):reject("EXACT_BASELINE_GLTF_REQUIRED")
    req={"family":family,"species":species,"lod":lod,"source_sha256":sha(src),"baseline_sha256":sha(model),"recipe_identity":teacher["recipe_identity"]}
    if req["source_sha256"]==teacher["source_sha256"]:
        return {"status":"HOLD","reason":"KNOWN_SOURCE_REPAIR_ALREADY_ATTEMPTED"}
    if not callable(measure_current):return {"status":"HOLD","reason":"FRESH_TRUSTED_DETECTOR_REQUIRED"}
    d=measure_current(dict(req))
    # No external JSON or unverified supplied metric can authorize a claim.
    # The existing lane injects a trusted producer-specific measurement
    # callback, never a user-authored receipt. It re-reads exact artifacts.
    if not isinstance(d,dict) or any(d.get(k)!=v for k,v in req.items()) or d.get("reason")!=teacher["reason"] or d.get("real_measurement") is not True:
        return {"status":"HOLD","reason":"FRESH_DEFECT_OR_EXACT_IDENTITY_NOT_PROVEN"}
    if kind=="lobster":
        good=integral(d.get("neutral_bright_after"))>0 and integral(d.get("source_detected_neutral_bright_pixels"))>0
    else:
        good=integral(d.get("gap_filled_pixels"))>0 and integral(d.get("source_gap_pixels"))>0 and d["gap_filled_pixels"]<=d["source_gap_pixels"]
    if not good:return {"status":"HOLD","reason":"MEASURED_TARGET_DEFECT_NOT_PRESENT"}
    if sha(raw(source))!=req["source_sha256"] or sha(raw(baseline_glb))!=req["baseline_sha256"]:reject("INPUT_CHANGED_DURING_MEASUREMENT")
    # One attempt per exact raw+family+species+LOD+recipe, even if baseline is
    # later regenerated. Interrupted/failed claims are not retried blindly.
    identity={k:req[k] for k in ("family","species","lod","source_sha256","recipe_identity")}
    key=sha(enc(identity));claim=out/("vibe-correction-attempt-"+key+".json")
    receipt={"schema":"sea-ledger-vibe-correction-attempt-v1","identity":identity,"baseline_sha256":req["baseline_sha256"],
             "teacher_record":name,"measurement":d,"operation":teacher["operation"],"status":"RESERVED_ONE_MEASURED_HYPOTHESIS_ONLY",
             "must_remeasure_candidate":True,"visual_approval":False,"production_activation":False}
    if claim.is_symlink():reject("UNSAFE_ATTEMPT_PATH")
    try:
        with claim.open("xb") as f:f.write(enc(receipt))
    except FileExistsError:
        return {"status":"HOLD","reason":"REPAIR_ALREADY_RESERVED_OR_ATTEMPTED_NO_RETRY","attempt":claim.name}
    return {**receipt,"attempt":claim.name}
