#!/usr/bin/env python3
"""Authenticated first-party image-only → provisional native attempt handoff.
No CLI accepts user-supplied authorization JSON. A trusted upload integration
must supply the verification callback; missing proof remains HOLD.
No production rights certification, semantic/visual approval, or activation.
"""
import json
import re
from pathlib import Path
from vibe_image_ingress import (catalog, committed, exact_receipt, git, gitblob,
                               hash256, inspect_png, encode, NAME, SHA, MAX_RAW)
SCHEMA="sea-ledger-authenticated-upload-attempt-v1"
JOB_SCHEMA="sea-ledger-godot-vibe-job-v1"
# Existing generic producer path can accept external approved attempt jobs.
# Other specialist profiles bind current canonical original/receipt calibration.
GENERIC_EXTERNAL_BIRDS={"wildduck","duck"}
AUTH_ID=re.compile(r"[A-Za-z0-9_.:-]{1,160}")
ORIGINS={"owner_attested_original":"user_original","observed_first_party_generation":"generated_original"}

def immutable_write(path,data):
    if path.is_symlink():raise ValueError("SYMLINK_OUTPUT_REFUSED")
    if path.exists():
        if not path.is_file() or path.read_bytes()!=data:raise ValueError("IMMUTABLE_OUTPUT_CONFLICT")
    else:
        with path.open("xb") as f:f.write(data)

def context(game,out):
    game=Path(game).absolute();r=git(game,"rev-parse","--show-toplevel")
    if r.returncode:raise ValueError("GODOT_CHECKOUT_REQUIRED")
    repo=Path(r.stdout.strip()).resolve()
    if game.is_symlink() or game.resolve()!=repo/"godot-games/sea-ledger":raise ValueError("GODOT_ONLY_CANONICAL_PATH_REQUIRED")
    h=git(repo,"rev-parse","HEAD");commit=h.stdout.strip()
    if h.returncode or not SHA.fullmatch(commit):raise ValueError("EXACT_CHECKOUT_REQUIRED")
    out=Path(out).absolute()
    if out.is_symlink() or out.resolve().is_relative_to(repo):raise ValueError("EXTERNAL_ATTEMPT_WORKSPACE_REQUIRED")
    out.mkdir(parents=True,exist_ok=True)
    return repo,game,commit,out

def trusted_event(lookup,request):
    # Contract: lookup is called by an authenticated source transport after
    # verifying the account/ownership event. This function has no file-based
    # or command-line approval switch, no token extraction and no way to assert
    # an unverified anonymous file is the user's original.
    if lookup is None:return None
    event=lookup(dict(request))
    if not isinstance(event,dict):return None
    if event.get("event_schema")!="sea-ledger-verified-owner-upload-v1" or event.get("authenticated_owner") is not True:
        return None
    if event.get("scope")!="isolated_candidate_construction_only" or event.get("origin_attestation") not in ORIGINS:
        return None
    if not AUTH_ID.fullmatch(str(event.get("event_id",""))) or not AUTH_ID.fullmatch(str(event.get("source_record_id",""))):
        return None
    if any(event.get(k)!=request[k] for k in ("source_sha256","species","family","canonical_path")):
        return None
    # Retain only the exact evidence reference/attestation, never credentials
    # or unrelated user/transport metadata.
    return {k:event[k] for k in ("event_schema","event_id","source_record_id","scope","origin_attestation","source_sha256","species","family","canonical_path","authenticated_owner")}

def prepare(game,source,out,*,verify_upload=None):
    repo,game,commit,out=context(game,out)
    source=Path(source).absolute()
    if source.is_symlink() or not source.is_file() or not 0<source.stat().st_size<=MAX_RAW:
        raise ValueError("UNSAFE_SOURCE")
    try:rel=source.relative_to(game).as_posix()
    except ValueError:raise ValueError("CANONICAL_REFERENCE_FOLDER_REQUIRED")
    m=re.fullmatch(r"tools/(birds|fish)/references/([a-z][a-z0-9_]{0,79})_reference\.png",rel)
    if not m or source.resolve()!=game/rel:raise ValueError("CANONICAL_REFERENCE_FILENAME_REQUIRED")
    family,sp=m.groups()
    if sp not in catalog(game)[family]:raise ValueError("UNKNOWN_OR_WRONG_FAMILY_CANONICAL_SPECIES")
    raw=source.read_bytes()
    if len(raw)>MAX_RAW:raise ValueError("SOURCE_CHANGED_OR_OVERSIZE")
    sha=hash256(raw);git_hash=gitblob(raw)
    row={"schema":SCHEMA,"source_sha256":sha,"source_git_blob":git_hash,"source_bytes":len(raw),
         "species":sp,"family":family,"canonical_path":rel,"visual_approval":False,"production_activation":False,
         "rights_independently_verified":False,"source_semantics_verified":False,"native_approved":False}
    def hold(reason):
        row.update(status="HOLD",reason=reason)
        result=encode(row);name="vibe-upload-observation-"+hash256(result)+".json"
        immutable_write(out/name,result)
        return {**row,"record":name}
    try:row["image"]=inspect_png(raw)
    except (OSError,ValueError) as e:return hold("INVALID_STATIC_IMAGE: "+str(e)[:100])
    if not row["image"]["opaque"]:return hold("OPAQUE_SOURCE_REQUIRED")
    live=["assets/animals/"+sp+".glb","assets/beasts/"+sp+".glb","assets/birds/"+sp+".glb"] if family=="birds" else ["assets/animals/zoo_"+sp+"_original.glb"]
    if any((game/x).is_file() or committed(repo,commit,(game/x).relative_to(repo).as_posix()) for x in live):return hold("EXACT_RUNTIME_ALREADY_PRESENT")
    # Prevent same raw reused as another species across existing canonical
    # folders, including file names that have not yet acquired a receipt.
    for f in ("birds","fish"):
        folder=game/"tools"/f/"references"
        if not folder.is_dir() or folder.is_symlink():continue
        candidates=sorted(folder.glob("*.png"))
        if len(candidates)>256:return hold("DUPLICATE_SCAN_BOUND_EXCEEDED")
        for q in candidates:
            if q!=source and not q.is_symlink() and q.is_file() and q.stat().st_size==len(raw) and hash256(q.read_bytes())==sha:
                return hold("IDENTICAL_RAW_AT_OTHER_SOURCE_PATH")
    # Existing first-party receipt is direct exact evidence: hand it back to
    # existing native discovery. Do not fabricate a replacement or new job.
    receipts=[q for q in (source.with_suffix(".receipt.json"),source.with_name(source.stem+"_receipt.json")) if q.exists() or q.is_symlink()]
    if receipts:
        if len(receipts)!=1 or receipts[0].is_symlink() or not receipts[0].is_file() or receipts[0].stat().st_size>65536:
            return hold("AMBIGUOUS_OR_UNSAFE_EXISTING_RECEIPT")
        q=receipts[0];rr=q.read_bytes()
        try:d=json.loads(rr)
        except ValueError:return hold("INVALID_EXISTING_RECEIPT")
        if (committed(repo,commit,source.relative_to(repo).as_posix())==git_hash
            and committed(repo,commit,q.relative_to(repo).as_posix())==gitblob(rr) and exact_receipt(d,sp,family,source,raw)):
            row.update(status="EXISTING_AUTHORITATIVE_RECEIPT_HANDOFF",existing_receipt=q.relative_to(game).as_posix(),
                       existing_receipt_sha256=hash256(rr))
            data=encode(row);n="vibe-upload-observation-"+hash256(data)+".json";immutable_write(out/n,data)
            return {**row,"record":n}
        return hold("EXISTING_RECEIPT_IDENTITY_OR_SCOPE_MISMATCH")
    request={k:row[k] for k in ("source_sha256","species","family","canonical_path")}
    event=trusted_event(verify_upload,request)
    if not event:return hold("AUTHENTICATED_ORIGINAL_UPLOAD_ATTESTATION_REQUIRED")
    # Existing policy requires authorized original/user-owned/CC0. Owner
    # attestation is accurately retained as such, not an independent rights check.
    row.update(source_origin=ORIGINS[event["origin_attestation"]],
               source_origin_basis=event["origin_attestation"],transport_verified_event=event,
               attempt_authorized=True)
    if row["image"]["layout_diagnostic"]!="THREE_COMPONENT_CANDIDATE":
        return hold("STRUCTURAL_MULTIVIEW_LAYOUT_UNRESOLVED")
    # Authorize processing attempt only, not actual anatomy/camera semantics.
    # The exact native specialist must still decide whether it has a valid,
    # calibrated recipe for this image. New raw is never substituted into the
    # existing source-specific fish/ray/turkey profiles.
    row.update(status="PROVISIONAL_ATTEMPT_INTAKE",source_semantics_verified=False,rights_independently_verified=False,
               recipe_route="GENERIC_EXTERNAL_BIRD" if family=="birds" and sp in GENERIC_EXTERNAL_BIRDS else "SPECIALIST_EXACT_PROFILE_REQUIRED")
    # Immutable external raw/receipt: same authenticated source event behaves
    # identically on repeat, and no canonical images/receipts are overwritten.
    receipt=encode(row);proofhash=hash256(receipt);folder=out/("authenticated-"+proofhash)
    if folder.is_symlink() or (folder.exists() and not folder.is_dir()):raise ValueError("UNSAFE_ATTEMPT_DIRECTORY")
    folder.mkdir(exist_ok=True)
    rawpath=folder/"source.png";recpath=folder/"provisional_intake.json"
    immutable_write(rawpath,raw);immutable_write(recpath,receipt)
    job={"schema":JOB_SCHEMA,"platform":"godot","kind":"missing_knowledge","species":sp,
         "reference":"source.png","reference_sha256":sha,"reference_receipt_sha256":proofhash,
         "reference_origin":row["source_origin"],"reference_review":"approved_for_attempt",
         "reference_proof":"authenticated-upload-intake-sha256:"+proofhash,
         "requested_quality":"game_candidate","authenticated_intake":"provisional_intake.json",
         "candidate_only":True,"production_activation":False,"visual_approval":False}
    # Generic external job can enter existing batch only through an integration
    # that revalidates the authenticated event via validate_handoff below.
    # For a specialized profile this is an intake record, not a runnable queue
    # job. The actual calibrator must explicitly bind exact raw/receipt first.
    jobname="candidate_job.json" if row["recipe_route"]=="GENERIC_EXTERNAL_BIRD" else "specialist_attempt_request.json"
    immutable_write(folder/jobname,encode(job))
    return {**row,"workspace":folder.name,"receipt":recpath.name,"attempt_job":jobname}

def validate_handoff(jobpath,verify_upload):
    """Existing queue integration MUST reverify the trusted event before enqueue.
    This does not replace any native validator or specialist/source hash check.
    """
    jobpath=Path(jobpath).resolve();job=json.loads(jobpath.read_bytes());folder=jobpath.parent
    if job.get("schema")!=JOB_SCHEMA or job.get("candidate_only") is not True or job.get("visual_approval") is not False or job.get("production_activation") is not False:
        raise ValueError("CANDIDATE_ONLY_JOB_REQUIRED")
    if job.get("authenticated_intake")!="provisional_intake.json" or job.get("reference")!="source.png":
        raise ValueError("EXACT_EXTERNAL_INTAKE_PATH_REQUIRED")
    p=folder/"provisional_intake.json";raw=folder/"source.png"
    if p.is_symlink() or raw.is_symlink() or not p.is_file() or not raw.is_file() or p.stat().st_size>65536 or raw.stat().st_size>MAX_RAW:raise ValueError("UNSAFE_HANDOFF")
    body=p.read_bytes();r=json.loads(body);data=raw.read_bytes();sha=hash256(data)
    if (r.get("schema")!=SCHEMA or r.get("status")!="PROVISIONAL_ATTEMPT_INTAKE" or r.get("attempt_authorized") is not True
        or r.get("recipe_route")!="GENERIC_EXTERNAL_BIRD" or r.get("family")!="birds" or r.get("species") not in GENERIC_EXTERNAL_BIRDS
        or any(r.get(k) is not False for k in ("visual_approval","production_activation","source_semantics_verified","rights_independently_verified","native_approved"))
        or job.get("kind")!="missing_knowledge" or job.get("platform")!="godot" or job.get("reference_review")!="approved_for_attempt"
        or job.get("requested_quality")!="game_candidate"):
        raise ValueError("SPECIALIST_CALIBRATION_OR_ATTEMPT_EVIDENCE_REQUIRED")
    if hash256(body)!=job.get("reference_receipt_sha256") or job.get("reference_proof")!="authenticated-upload-intake-sha256:"+hash256(body) or r.get("source_sha256")!=sha or job.get("reference_sha256")!=sha or r.get("species")!=job.get("species") or r.get("source_origin")!=job.get("reference_origin"):
        raise ValueError("EXACT_HANDOFF_IDENTITY_MISMATCH")
    req={k:r[k] for k in ("source_sha256","species","family","canonical_path")}
    event=trusted_event(verify_upload,req)
    if not event or event!=r.get("transport_verified_event") or ORIGINS[event["origin_attestation"]]!=r.get("source_origin"):
        raise ValueError("UPLOAD_AUTHORITY_REVERIFY_FAILED")
    if r.get("source_git_blob")!=gitblob(data) or r.get("source_bytes")!=len(data) or r.get("canonical_path")!="tools/birds/references/"+r["species"]+"_reference.png":
        raise ValueError("SOURCE_BYTES_OR_CANONICAL_PATH_CHANGED")
    im=inspect_png(data)
    if im!=r.get("image") or im.get("opaque") is not True or im.get("layout_diagnostic")!="THREE_COMPONENT_CANDIDATE":
        raise ValueError("SOURCE_LAYOUT_CHANGED")
    return job
