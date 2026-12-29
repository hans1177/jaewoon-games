#!/usr/bin/env python3
"""Retention-only live lobster experience adapter; existing producer recipe untouched.
Reuse frozen memory utilities and exact artifact/observation policy.
No runtime registration or changed production behavior.
"""
from vibe_correction_memory import *
from vibe_correction_memory import normalized as _frozen_normalized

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
    else:return _frozen_normalized(kind,bundle)
    rec["recipe_identity"]=sha(enc({"controller":rec["controller_sha256"],"recipe":rec["recipe_sha256"],"operation":rec["operation"]}))
    return rec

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
