#!/usr/bin/env python3
"""One exact archived card-art batch: technical conversion only.

Run only in the existing native_source main push job. The exact source archive
is already retained in this repository. No provider, image generation, source
fetch outside the repository, automatic game adoption, or visual/origin approval.
Pending canonical sidecars deliberately keep the direct-card planner from
generating duplicates. Only small technical-review outputs go to runner temp.
"""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import subprocess
import time
import warnings

GAME=Path(__file__).resolve().parents[1]
ROOT=GAME.parents[1]
PFX="godot-games/sea-ledger/"
REPO="hans1177/jaewoon-games"
REPO_ID="1354643037"
OWNER_ID="229349415"
WORKFLOW=".github/workflows/sea-ledger-build.yml"
ARCHIVE="a7350980146586c8c33b8fb06e9eae289b8df66a"
ARCHIVE_BRANCH="dot/archive-americas-relic-five-20261230"
PENDING_SCHEMA="sea-ledger-card-archive-pending-v1"
PROOF_SCHEMA="sea-ledger-card-archive-technical-v1"
ORIGIN_REPORT="ImageGen original reported by the delegated creation task; exact Git bytes archived; no authenticated provider receipt or signed original-rights claim"
SHA=re.compile(r"[a-f0-9]{40}\Z")
IDS={
    "am_emerald_colombia":("385400638cc62545f50206b9c442763451902201",3153896),
    "am_gold_nugget_am":("a739be32f405dcf43026c273552a610012fc7c92",3131859),
    "am_jade_maya":("9af43a60a6b609ab4d2c0b43de38714dfd3405dd",2919680),
    "am_pearl_carib":("7b42db0e92e15d0ee3c16047b7311be80a444a01",3295257),
    "am_pottery_native":("6abd4f87c714ee30e3b8dba43e1298002dc1c532",3313906),
}
MAX_TOTAL_RAW=20*1024*1024
MAX_IMAGE_PIXELS=4*1024*1024
MAX_TECH_WEBP=1024*1024
CARD_WH=(358,512)
DEADLINE_SECONDS=150

def encoded(obj):
    return (json.dumps(obj,ensure_ascii=False,sort_keys=True,separators=(",",":"))+"\n").encode("utf-8")
def sha256(data):return hashlib.sha256(data).hexdigest()
def git_blob(data):return hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()
def source_path(card):return PFX+"tools/cardart/references/"+card+"_reference.png"
def sidecar_path(card):return PFX+"tools/cardart/references/"+card+"_reference.receipt.json"
def live_path(card):return PFX+"assets/cards/"+card+".webp"
def declared_pending(card,blob,size):
    return {"schema":PENDING_SCHEMA,"card_id":card,"archive_commit":ARCHIVE,
            "archive_branch":ARCHIVE_BRANCH,"archive_repo":REPO,"source_path":source_path(card),
            "source_git_blob":blob,"source_bytes":size,"origin_report":ORIGIN_REPORT,
            "provider_receipt_authenticated":False,"owner_signed_original_claim":False,
            "rights_independently_verified":False,"source_sha256":None,
            "status":"ARCHIVE_PENDING_TECHNICAL_AND_ORIGIN_REVIEW",
            "visual_approval":False,"production_activation":False}

def exact_json(data):
    def pairs(items):
        out={}
        for k,v in items:
            if k in out:raise ValueError("DUPLICATE_JSON_KEY")
            out[k]=v
        return out
    return json.loads(data,object_pairs_hook=pairs)

def clean_env():
    env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN","GIT_ASKPASS","SSH_ASKPASS")}
    env["GIT_TERMINAL_PROMPT"]="0"
    return env

def git(deadline,*args,allow_missing=False):
    remaining=min(60,deadline-time.monotonic())
    if remaining<1:raise ValueError("TECHNICAL_JOB_BUDGET_EXHAUSTED")
    cmd=["git","-C",str(ROOT),*args]
    p=subprocess.run(cmd,env=clean_env(),stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=remaining,check=False)
    if p.returncode:
        if allow_missing:return None
        raise ValueError("EXACT_GIT_COMMAND_HOLD")
    return p.stdout

def tree_blob(deadline,commit,path):
    data=git(deadline,"ls-tree","--full-tree","-z",commit,"--",path)
    if not data:return None
    rows=data.split(b"\0")
    if len(rows)!=2 or rows[-1]:raise ValueError("EXACT_TREE_ENTRY_INVALID")
    meta,sep,actual=rows[0].partition(b"\t")
    bits=meta.decode("ascii").split()
    if (sep!=b"\t" or actual.decode("utf-8")!=path or len(bits)!=3 or bits[0]!="100644"
        or bits[1]!="blob" or not SHA.fullmatch(bits[2])):
        raise ValueError("EXACT_TREE_BLOB_INVALID")
    return bits[2]

def read_blob(deadline,blob,max_size,expected_size=None):
    if not blob or not SHA.fullmatch(blob):raise ValueError("EXACT_GIT_BLOB_ID_INVALID")
    raw_size=git(deadline,"cat-file","-s",blob).decode("ascii").strip()
    if not raw_size.isdecimal():raise ValueError("EXACT_GIT_BLOB_SIZE_INVALID")
    size=int(raw_size)
    if not 0<size<=max_size or expected_size is not None and size!=expected_size:
        raise ValueError("EXACT_GIT_BLOB_SIZE_MISMATCH")
    raw=git(deadline,"cat-file","blob",blob)
    if len(raw)!=size or git_blob(raw)!=blob:raise ValueError("EXACT_GIT_BYTES_MISMATCH")
    return raw

def technical_portrait(raw):
    # Existing raw ImageGen dimensions are unknown until actual native decode.
    # A technically valid portrait must not be warped or contain transparency.
    from PIL import Image,ImageOps,ImageStat
    from importlib.metadata import version
    Image.MAX_IMAGE_PIXELS=MAX_IMAGE_PIXELS
    with warnings.catch_warnings():
        warnings.simplefilter("error",Image.DecompressionBombWarning)
        with Image.open(io.BytesIO(raw)) as im:
            w,h=im.size
            if (im.format!="PNG" or getattr(im,"n_frames",1)!=1 or w<CARD_WH[0] or h<CARD_WH[1]
                or w*h>MAX_IMAGE_PIXELS or not .62<=w/h<=.76):
                raise ValueError("SOURCE_PNG_PORTRAIT_FORMAT_HOLD")
            im.verify()
        with Image.open(io.BytesIO(raw)) as im:
            im.load()
            if im.getexif().get(274,1)!=1:raise ValueError("SOURCE_PNG_PORTRAIT_FORMAT_HOLD")
            if im.mode=="RGBA":
                if im.getchannel("A").getextrema()!=(255,255):raise ValueError("SOURCE_TRANSPARENCY_HOLD")
                im=im.convert("RGB")
            elif im.mode!="RGB" or "transparency" in im.info:raise ValueError("SOURCE_OPAQUE_RGB_HOLD")
            thumb=im.resize((128,184),Image.Resampling.LANCZOS)
            spread=max(ImageStat.Stat(thumb).stddev)
            colors=len(thumb.getcolors(128*184) or [])
            if spread<8 or colors<128:raise ValueError("SOURCE_NONBLANK_HOLD")
            cropped=ImageOps.fit(im,CARD_WH,method=Image.Resampling.LANCZOS,centering=(.5,.5))
            out=io.BytesIO()
            cropped.save(out,"WEBP",quality=90,method=6)
    webp=out.getvalue()
    if not 0<len(webp)<=MAX_TECH_WEBP:raise ValueError("TECHNICAL_WEBP_SIZE_HOLD")
    with Image.open(io.BytesIO(webp)) as result:
        if result.format!="WEBP" or result.mode!="RGB" or result.size!=CARD_WH:raise ValueError("TECHNICAL_WEBP_FORMAT_HOLD")
        result.load()
    # This is an actual technical format/crop check, not content QA.
    fitted_fraction=min((w/h)/(CARD_WH[0]/CARD_WH[1]),(CARD_WH[0]/CARD_WH[1])/(w/h))
    return webp,{"raw_format":"PNG","raw_wh":[w,h],"source_opaque_rgb":True,
                 "card_format":"WEBP","card_wh":list(CARD_WH),"card_opaque_rgb":True,
                 "nonblank_spread":round(spread,4),"distinct_thumb_colors":colors,
                 "source_fraction_retained":round(fitted_fraction,6),
                 "resize":"center_crop_no_warp","pillow":version("Pillow"),
                 "raw_sha256":sha256(raw),"raw_bytes":len(raw),"card_sha256":sha256(webp),"card_bytes":len(webp)}

def actual_context(deadline,out):
    env=os.environ
    if (env.get("GITHUB_ACTIONS")!="true" or env.get("GITHUB_JOB")!="native_source" or
        env.get("GITHUB_EVENT_NAME")!="push" or env.get("GITHUB_REF")!="refs/heads/main" or
        env.get("GITHUB_REPOSITORY","").lower()!=REPO or env.get("GITHUB_REPOSITORY_ID")!=REPO_ID or
        env.get("GITHUB_REPOSITORY_OWNER_ID")!=OWNER_ID or
        env.get("GITHUB_WORKFLOW_REF")!=REPO+"/"+WORKFLOW+"@refs/heads/main"):
        raise ValueError("EXISTING_NATIVE_MAIN_PUSH_ONLY")
    head=git(deadline,"rev-parse","HEAD").decode().strip()
    top=Path(git(deadline,"rev-parse","--show-toplevel").decode().strip()).resolve()
    origin=git(deadline,"remote","get-url","origin").decode().strip()
    if (top!=ROOT or origin not in ("https://github.com/"+REPO,"https://github.com/"+REPO+".git")
        or not SHA.fullmatch(head) or head!=env.get("GITHUB_SHA")):
        raise ValueError("EXACT_REPO_HEAD_MISMATCH")
    runner=Path(env["RUNNER_TEMP"]).resolve()
    if out.parent.resolve()!=runner or out.resolve()!=out or out.name!="vibe-card-archive-technical" or out.exists() or out.is_symlink():
        raise ValueError("LOCAL_REVIEW_SCOPE_REFUSED")
    # Current missing check is based on newly fetched main, not stale push
    # data. The executing adapter must still be identical on current main.
    path=PFX+"tools/vibe_card_archive_technical.py"
    adapter_blob=tree_blob(deadline,head,path)
    if git_blob(Path(__file__).read_bytes())!=adapter_blob:raise ValueError("EXECUTING_ADAPTER_BYTES_HOLD")
    git(deadline,"fetch","--no-tags","--depth=1","--no-recurse-submodules","origin","main")
    latest=git(deadline,"rev-parse","FETCH_HEAD").decode().strip()
    if not SHA.fullmatch(latest) or tree_blob(deadline,latest,path)!=adapter_blob:
        raise ValueError("CURRENT_ADAPTER_IDENTITY_HOLD")
    return head,latest

def exact_plan(deadline,head):
    cards=exact_json(git(deadline,"show",head+":"+PFX+"data/explore.json"))["cards"]
    if not isinstance(cards,dict):raise ValueError("CANONICAL_EXPLORE_CARDS_HOLD")
    rows=[];pending=[]
    for card,(blob,size) in sorted(IDS.items()):
        canonical=cards.get(card)
        if not isinstance(canonical,dict) or not all(isinstance(canonical.get(k),str) and canonical[k] for k in ("name","description","field")):
            raise ValueError("CANONICAL_CARD_ID_HOLD")
        # Exact full tree check, never infer absence from sparse checkout.
        if tree_blob(deadline,head,live_path(card)) or tree_blob(deadline,head,source_path(card)):
            rows.append({"card_id":card,"status":"SKIP_CURRENT_CARD_OR_SOURCE_PRESENT"})
            continue
        pending_blob=tree_blob(deadline,head,sidecar_path(card))
        reported=exact_json(read_blob(deadline,pending_blob,8192)) if pending_blob else None
        if reported!=declared_pending(card,blob,size):
            raise ValueError("EXACT_PENDING_ARCHIVE_RECEIPT_HOLD")
        pending.append((card,blob,size,pending_blob,canonical))
    if sum(r[2] for r in pending)>MAX_TOTAL_RAW:raise ValueError("EXACT_ARCHIVE_BATCH_SIZE_HOLD")
    return rows,pending

def fetch_exact_archive(deadline):
    # Only this existing same-repository immutable commit; never checkout or
    # execute code from the archive. No token is passed to subprocesses.
    kind=git(deadline,"cat-file","-t",ARCHIVE,allow_missing=True)
    if kind!=b"commit\n":
        git(deadline,"fetch","--no-tags","--depth=1","--no-recurse-submodules","origin",ARCHIVE)
        if git(deadline,"rev-parse","FETCH_HEAD").decode().strip()!=ARCHIVE:raise ValueError("EXACT_ARCHIVE_FETCH_HEAD_HOLD")
    if git(deadline,"cat-file","-t",ARCHIVE)!=b"commit\n":raise ValueError("EXACT_ARCHIVE_COMMIT_HOLD")

def run(out):
    deadline=time.monotonic()+DEADLINE_SECONDS
    workflow_head,head=actual_context(deadline,out)
    rows,pending=exact_plan(deadline,head)
    if pending:
        fetch_exact_archive(deadline)
        # Verify immutable exact source membership/bytes before any technical output.
        for card,blob,size,_,_ in pending:
            if tree_blob(deadline,ARCHIVE,source_path(card))!=blob:
                raise ValueError("EXACT_ARCHIVE_PATH_BLOB_HOLD")
    out.mkdir(mode=0o700)
    ready=0
    for card,blob,size,pending_blob,canonical in pending:
        try:
            raw=read_blob(deadline,blob,size,size)
            from PIL import Image
            try:webp,proof=technical_portrait(raw)
            except (Image.DecompressionBombError,Image.DecompressionBombWarning) as e:raise ValueError("SOURCE_PNG_PORTRAIT_FORMAT_HOLD") from e
            if time.monotonic()>=deadline:raise ValueError("TECHNICAL_JOB_BUDGET_EXHAUSTED")
        except (ValueError, OSError, subprocess.SubprocessError) as e:
            code=str(e) if isinstance(e,ValueError) else ""
            safe_codes={"SOURCE_PNG_PORTRAIT_FORMAT_HOLD","SOURCE_TRANSPARENCY_HOLD","SOURCE_OPAQUE_RGB_HOLD","SOURCE_NONBLANK_HOLD",
                        "TECHNICAL_WEBP_SIZE_HOLD","TECHNICAL_WEBP_FORMAT_HOLD","EXACT_GIT_BLOB_SIZE_MISMATCH","EXACT_GIT_BYTES_MISMATCH",
                        "EXACT_GIT_COMMAND_HOLD","TECHNICAL_JOB_BUDGET_EXHAUSTED"}
            rows.append({"card_id":card,"status":"TECHNICAL_ARCHIVE_HOLD","reason":code if code in safe_codes else "SOURCE_DECODE_OR_READ_HOLD"})
            continue
        name=card+"__technical_review.webp"
        receipt={**declared_pending(card,blob,size),"schema":PROOF_SCHEMA,"status":"TECHNICAL_FORMAT_PASSED_VISUAL_AND_ORIGIN_HOLD",
                 "raw_archive_commit_verified":ARCHIVE,"pending_receipt_git_blob":pending_blob,"checked_main":head,"workflow_head":workflow_head,
                 "canonical_card_record_sha256":sha256(encoded(canonical)),"candidate_name":name,"source_sha256":proof["raw_sha256"],
                 "format_proof":proof,"exposure_verified":False,"semantic_verified":False,
                 "visual_approval":False,"production_activation":False}
        # Do not persist raw; it already exists in the immutable source archive.
        with (out/name).open("xb") as f:f.write(webp)
        with (out/(card+"__technical_review.receipt.json")).open("xb") as f:f.write(encoded(receipt))
        rows.append({"card_id":card,"status":receipt["status"],"source_sha256":proof["raw_sha256"],
                     "candidate_sha256":proof["card_sha256"],"raw_wh":proof["raw_wh"],"card_wh":proof["card_wh"]})
        ready+=1
    summary={"schema":PROOF_SCHEMA,"archive_commit":ARCHIVE,"checked_main":head,"workflow_head":workflow_head,"ready":ready,"rows":rows,
             "visual_approval":False,"production_activation":False}
    with (out/"summary.json").open("xb") as f:f.write(encoded(summary))
    return summary

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--out",type=Path,required=True);a=p.parse_args()
    try:result=run(a.out)
    except (ValueError,KeyError,TypeError,OSError,ImportError,subprocess.SubprocessError) as e:
        known={"EXISTING_NATIVE_MAIN_PUSH_ONLY","EXACT_REPO_HEAD_MISMATCH","LOCAL_REVIEW_SCOPE_REFUSED",
               "EXECUTING_ADAPTER_BYTES_HOLD","CURRENT_ADAPTER_IDENTITY_HOLD","EXACT_PENDING_ARCHIVE_RECEIPT_HOLD",
               "CANONICAL_EXPLORE_CARDS_HOLD","CANONICAL_CARD_ID_HOLD","EXACT_ARCHIVE_BATCH_SIZE_HOLD",
               "EXACT_ARCHIVE_FETCH_HEAD_HOLD","EXACT_ARCHIVE_COMMIT_HOLD","EXACT_ARCHIVE_PATH_BLOB_HOLD",
               "EXACT_GIT_COMMAND_HOLD","EXACT_GIT_BLOB_SIZE_MISMATCH","EXACT_GIT_BYTES_MISMATCH","TECHNICAL_JOB_BUDGET_EXHAUSTED"}
        code=str(e) if isinstance(e,ValueError) else ""
        result={"schema":PROOF_SCHEMA,"ready":0,"status":"TECHNICAL_ARCHIVE_HOLD",
                "reason":code if code in known else "TECHNICAL_STAGE_REFUSED",
                "visual_approval":False,"production_activation":False}
    print(json.dumps(result,ensure_ascii=False,sort_keys=True))
if __name__=="__main__":main()
