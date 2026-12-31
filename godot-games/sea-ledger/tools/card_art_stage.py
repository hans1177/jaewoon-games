#!/usr/bin/env python3
"""Optional direct knowledge-card source lane. No scheduler, release or game write.

An existing trusted controller must provide a complete, current snapshot of
published candidate release assets and open/queued canonical card IDs/paths.
A missing or partial snapshot refuses planning, not an empty-queue assumption.
The controller must refresh main and claims before any future publishing step.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time

GAME=Path(__file__).resolve().parents[1]
SCHEMA="sea-ledger-direct-card-snapshot-v1"
RECIPE="sea-ledger-direct-card-portrait-v1"
PREFIX="godot-games/sea-ledger/"
ID=re.compile(r"[a-z][a-z0-9_]{0,100}\Z")
HEX=re.compile(r"[0-9a-f]{64}\Z")
COMMIT=re.compile(r"[0-9a-f]{40}\Z")
RAW_WH=(512,736)
CARD_WH=(358,512)
MAX_SOURCE=32*1024*1024
GEN_BUDGET=5400
CONTROL_BUDGET=480  # Complete exact roster refresh before claim/publish.
JOB_LIMIT=9600
JOB_TAIL=720
QA_RESERVE=1200   # existing strict exposure + independent semantic vision, 600 each
PRIMARY=2
PROMPT_RECIPE="sea-ledger-direct-card-clean-painterly-v1"
NEGATIVE="text, letters, numbers, captions, labels, watermark, border, card frame, collage, multiple panels, diagrams with text, toy, plastic, chibi, caricature, exaggerated anatomy, distorted proportions, flat icon, pixel art, neon colors, oversaturated colors, lowres, blurry, nude, underwear, bare chest, gore, wounds"
STYLE="single opaque vertical museum knowledge illustration, clean semi-realistic cartoon style with subtle painterly texture, natural proportions and credible anatomy, recognizable silhouettes and forms, clear color planes, gentle dimensional shading, believable materials and restrained natural colors, historically appropriate natural context, balanced focal composition, edge-to-edge environment, no text or labels, no lettering, no border, no frame, no collage"

def encoded(obj):
    return (json.dumps(obj,ensure_ascii=False,sort_keys=True,separators=(",",":"))+"\n").encode("utf-8")

def digest(raw):
    return hashlib.sha256(raw).hexdigest()

def file_sha(path):
    h=hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda:f.read(1024*1024),b""):h.update(block)
    return h.hexdigest()

def decode_json(raw):
    def pairs(rows):
        out={}
        for key,value in rows:
            if key in out:raise ValueError("duplicate JSON key")
            out[key]=value
        return out
    return json.loads(raw,object_pairs_hook=pairs)

def read_json(path,limit=8*1024*1024):
    if not path.is_file() or path.is_symlink() or not 0<path.stat().st_size<=limit:
        raise ValueError("required JSON unavailable or oversized")
    return decode_json(path.read_text(encoding="utf-8"))

def write_new(path,obj):
    with path.open("xb") as f:f.write(encoded(obj))

def canonical_paths(card):
    return {PREFIX+"assets/cards/"+card+".webp",
            PREFIX+"tools/cardart/references/"+card+"_reference.png",
            PREFIX+"tools/cardart/references/"+card+"_reference.receipt.json"}

def card_prompt(card,row):
    return f'{row["name"]} ({card}), {row["field"]}: {row["description"]}. '+STYLE

def semantic_question(card,row):
    return (f'Is this a coherent single clean painterly semi-realistic museum knowledge illustration of {row["name"]} ({card}), '
            f'{row["description"]}, with the correct identifiable subject, credible subject anatomy or form '
            'and materials where applicable, restrained colors, clear focal composition, and no visible text, '
            'labels, border, collage, modern anachronism, or serious visual defect? '
            'Answer YES only if certain, otherwise NO.')

def claim_id(card,row,model):
    # Stable across unrelated main commits and scheduler run numbers, but
    # distinct for a changed art direction. Card-ID holds still block redraws.
    return digest(encoded({"recipe":RECIPE,"prompt_recipe":PROMPT_RECIPE,
                           "card_id":card,"card":row,"model":model,
                           "prompt":card_prompt(card,row),"negative":NEGATIVE,
                           "semantic_question":semantic_question(card,row)}))

def _set_list(values,predicate,field):
    if not isinstance(values,list) or len(values)>50000 or any(not isinstance(v,str) or not predicate(v) for v in values) or len(values)!=len(set(values)):
        raise ValueError("invalid/incomplete "+field)
    return set(values)

def plan(cards,model,commit,tracked,snapshot,local_claims=()):
    """Pure planner. Only exact Explore card IDs; never infer taxon aliases."""
    if not isinstance(cards,dict) or not cards or len(cards)>10000 or not COMMIT.fullmatch(commit):
        raise ValueError("canonical Explore/commit unavailable")
    if not isinstance(model,dict) or model.get("paid") is not False or not all(isinstance(model.get(k),str) for k in ("diffusion","llm","vae","license")):
        raise ValueError("existing free provider identity unavailable")
    if (not isinstance(snapshot,dict) or snapshot.get("schema")!=SCHEMA or snapshot.get("source_commit")!=commit
        or any(snapshot.get(k) is not True for k in ("open_paths_complete","queued_ids_complete","release_assets_complete"))):
        raise ValueError("trusted controller inventory incomplete or stale")
    if any(not isinstance(k,str) or not ID.fullmatch(k) for k in cards):
        raise ValueError("noncanonical card ID")
    opened=_set_list(snapshot.get("open_paths"),lambda v:v.startswith(PREFIX) and "\\" not in v and ".." not in v.split("/"),"open_paths")
    queued=_set_list(snapshot.get("queued_ids"),lambda v:ID.fullmatch(v) is not None,"queued_ids")
    local=set(local_claims)
    if any(not ID.fullmatch(k) for k in local):raise ValueError("invalid local claim")
    releases=snapshot.get("release_assets")
    if not isinstance(releases,list) or len(releases)>50000:raise ValueError("invalid release inventory")
    names=set()
    for row in releases:
        if not isinstance(row,dict) or not isinstance(row.get("name"),str) or row["name"] in names:
            raise ValueError("invalid/duplicate release inventory identity")
        names.add(row["name"])
    release_cards=set()
    for name in names:
        match=re.fullmatch(r"card_([a-z][a-z0-9_]{0,100})__[0-9a-f]{64}__(raw\.png|card\.webp|receipt_[0-9a-f]{64}\.json)",name)
        if match:release_cards.add(match.group(1))
    result={"schema":RECIPE,"source_commit":commit,"present":[],"source_or_open_hold":[],"queued_hold":[],"release_hold":[],"local_hold":[],"unsupported_hold":[],"pending":[]}
    for card,row in sorted(cards.items()):
        paths=canonical_paths(card)
        if PREFIX+"assets/cards/"+card+".webp" in tracked:
            result["present"].append(card);continue
        if tracked.intersection(paths) or opened.intersection(paths):
            result["source_or_open_hold"].append(card);continue
        if card in queued:
            result["queued_hold"].append(card);continue
        if card in local:
            result["local_hold"].append(card);continue
        # Any exact partial source/receipt is a HOLD, not permission to redraw.
        # The future existing release consumer must validate the full digest-bound trio.
        # Use a double underscore delimiter: no accidental prefix collision with another ID.
        if card in release_cards:
            result["release_hold"].append(card);continue
        if (not isinstance(row,dict) or any(not isinstance(row.get(k),str) or not 0<len(row[k])<=1000 for k in ("name","description","field"))):
            result["unsupported_hold"].append(card);continue
        result["pending"].append({"id":card,"claim_sha256":claim_id(card,row,model),
            "name":row["name"],"description":row["description"],"field":row["field"]})
    return result

def git(*args,timeout=30):
    from char_handoff import clean_env
    return subprocess.check_output(["git","-C",str(GAME),*args],env=clean_env(),timeout=timeout)

def inventory(snapshot,out,commit=None):
    commit=commit or git("rev-parse","HEAD").decode().strip()
    if not COMMIT.fullmatch(commit):raise ValueError("invalid exact source commit")
    if git("rev-parse","--show-prefix").decode().strip()!=PREFIX:raise ValueError("unexpected canonical checkout")
    cards=decode_json(git("show",commit+":"+PREFIX+"data/explore.json"))["cards"]
    cfg=decode_json(git("show",commit+":"+PREFIX+"tools/creature_art.json"))
    install_cfg=decode_json(git("show",commit+":"+PREFIX+"tools/char_design.json"))
    if cfg["model"]!=install_cfg["model"]:raise ValueError("existing free model configuration mismatch")
    paths=set(git("ls-tree","-r","--full-tree","--name-only",commit,"--",PREFIX+"assets/cards",PREFIX+"tools/cardart/references").decode().splitlines())
    local=set()
    if out is not None and out.exists():
        if out.is_symlink() or not out.is_dir():raise ValueError("invalid local stage")
        for p in out.glob("*.claim.json"):
            local.add(p.name.removesuffix(".claim.json"))
        for p in out.glob("card_*__*"):
            match=re.fullmatch(r"card_([a-z][a-z0-9_]{0,100})__[0-9a-f]{64}__(raw\.png|card\.webp|receipt_[0-9a-f]{64}\.json)",p.name)
            if match:local.add(match.group(1))
    return plan(cards,cfg["model"],commit,paths,snapshot,local),cfg["model"]

def model_identity(cli,mdir,deadline):
    # Read the same installed free model and executable only, no fallback or downloads.
    files={"sd-cli":cli,"diffusion":mdir/"dit.gguf","llm":mdir/"llm.gguf","vae":mdir/"vae.safetensors"}
    result={}
    for k,p in files.items():
        if time.monotonic()>=deadline or not p.is_file() or p.is_symlink() or not p.stat().st_size:
            raise ValueError("installed model identity unavailable")
        result[k]={"sha256":file_sha(p),"bytes":p.stat().st_size}
    # The existing workflow already writes these records for its verified
    # installed binary and model weights. Compare actual bytes; never select an
    # alternate provider or trust a renamed binary.
    p=cli.parent/"sd-cli.sha256";weights=mdir/"hashes.txt"
    if any(not x.is_file() or x.is_symlink() or not 0<x.stat().st_size<=4096 for x in (p,weights)):
        raise ValueError("existing installation receipt unavailable")
    if p.read_text().strip()!=result["sd-cli"]["sha256"]:raise ValueError("existing binary receipt mismatch")
    expected={files[k].name:result[k]["sha256"] for k in ("diffusion","llm","vae")}
    actual={}
    for line in weights.read_text().splitlines():
        parts=line.split()
        if len(parts)!=2 or not HEX.fullmatch(parts[0]) or parts[1] in actual:
            raise ValueError("existing weight receipt invalid")
        actual[parts[1]]=parts[0]
    if actual!=expected:raise ValueError("existing weight receipt mismatch")
    if time.monotonic()>=deadline:raise ValueError("model identity budget exhausted")
    return result

def numeric_portrait(raw,dest):
    # Not the creature sheet scorer: intentional full-bleed natural backgrounds.
    # Technical screen only; semantic/no-text and exposure must independently pass.
    from PIL import Image, ImageStat, ImageOps
    if raw.is_symlink() or not raw.is_file() or not 0<raw.stat().st_size<=MAX_SOURCE:
        raise ValueError("missing/oversized portrait")
    with Image.open(raw) as im:
        if im.format!="PNG" or im.size!=RAW_WH or im.mode!="RGB" or getattr(im,"n_frames",1)!=1:
            raise ValueError("exact opaque RGB portrait required")
        im.load()
        small=im.resize((128,184),Image.Resampling.LANCZOS)
        spread=max(ImageStat.Stat(small).stddev)
        if spread<8 or len(small.getcolors(128*184) or [])<128:
            raise ValueError("blank/near-uniform portrait")
        # Actual source landscape must not be warped; aspect difference <1px crop.
        card=ImageOps.fit(im,CARD_WH,method=Image.Resampling.LANCZOS)
        with dest.open("xb") as f:card.save(f,"WEBP",quality=90,method=6)
    with Image.open(dest) as card:
        if card.format!="WEBP" or card.mode!="RGB" or card.size!=CARD_WH:
            raise ValueError("derived card format mismatch")
        card.load()
    return {"raw_wh":list(RAW_WH),"card_wh":list(CARD_WH),"opaque_rgb":True,
            "nonblank_spread":round(spread,4),"raw_sha256":file_sha(raw),"card_sha256":file_sha(dest),
            "raw_bytes":raw.stat().st_size,"card_bytes":dest.stat().st_size}

def stage(planned,model,cli,mdir,out,draw_command,*,reserve=None,publish=None):
    """Bounded optional local staging, no publishing or production activation."""
    from char_handoff import command, vision, EXPOSURE
    if os.environ.get("VIBE_AUTO")!="1" or os.environ.get("VIBE_DIRECT_CARDS")!="1":
        raise ValueError("existing controller must explicitly select card mode")
    started=float(os.environ["VIBE_JOB_STARTED_UNIX"])
    now=time.time()
    if not 0<=now-started<JOB_LIMIT-JOB_TAIL:raise ValueError("existing job identity/deadline unavailable")
    hard=time.monotonic()+started+JOB_LIMIT-JOB_TAIL-now
    generation_deadline=min(time.monotonic()+GEN_BUDGET,hard)
    if not planned["pending"]:return []
    if not out.is_dir() or out.is_symlink():raise ValueError("existing dedicated output folder required")
    ids=model_identity(cli,mdir,generation_deadline)
    results=[]
    selected=planned["pending"][:PRIMARY]
    control_reserve=CONTROL_BUDGET*(int(reserve is not None)+int(publish is not None))
    for i,row in enumerate(selected):
        # Complete one card before spending the remainder on a second. The
        # larger exact inventory allowance must not starve both draws.
        remaining=min(generation_deadline,hard)-time.monotonic()
        share=min(1800,remaining-QA_RESERVE-control_reserve)
        if share<300:break
        card=row["id"];claim=row["claim_sha256"]
        claimfile=out/(card+".claim.json")
        try:
            write_new(claimfile,{"schema":RECIPE,"card_id":card,"claim_sha256":claim,
                                "source_commit":planned["source_commit"],"status":"CLAIMED_SOURCE_ONLY"})
        except FileExistsError:
            continue
        if reserve is not None and not reserve(row,planned["source_commit"],min(generation_deadline,hard,time.monotonic()+CONTROL_BUDGET)):
            print("VIBE_DIRECT_CARD",card,"CLAIM_NOT_ACQUIRED_HOLD",flush=True)
            continue
        prefix="card_"+card+"__"+claim+"__"
        raw=out/(prefix+"raw.png");dest=out/(prefix+"card.webp")
        receipt={"schema":RECIPE,"card_id":card,"claim_sha256":claim,
                 "source_commit":planned["source_commit"],"model":model,"model_files":ids,
                 "provider":"local_stable_diffusion_cpp","license":model["license"],
                 "source_origin":"generated_original_local_zimage",
                 "status":"HOLD","visual_approval":False,"production_activation":False}
        prompt=card_prompt(card,row)
        question=semantic_question(card,row)
        seed=int(claim[:8],16)%2147483000
        receipt.update(prompt_recipe=PROMPT_RECIPE,prompt=prompt,negative=NEGATIVE,semantic_question=question,seed=seed)
        try:
            if raw.exists() or dest.exists():raise ValueError("exact local output already present")
            gen_end=min(generation_deadline-QA_RESERVE-CONTROL_BUDGET*int(publish is not None),time.monotonic()+share)
            command(draw_command(str(cli),str(mdir),prompt,NEGATIVE,seed,*RAW_WH,str(raw)),gen_end,share)
            receipt["format_proof"]=numeric_portrait(raw,dest)
            qa_end=min(hard,generation_deadline-CONTROL_BUDGET*int(publish is not None),time.monotonic()+QA_RESERVE)
            receipt["exposure"]=vision(raw,EXPOSURE,b"NO",qa_end)
            receipt["semantic"]=vision(raw,question,b"YES",qa_end)
            if (file_sha(raw)!=receipt["format_proof"]["raw_sha256"] or file_sha(dest)!=receipt["format_proof"]["card_sha256"]):
                raise ValueError("source changed during QA")
            receipt["status"]="TECHNICAL_AND_VISION_PASSED_REVIEW_HOLD"
            receipt["source_name"]=raw.name;receipt["candidate_name"]=dest.name
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
            receipt["hold_reason"]=type(e).__name__   # no private paths or child error output
        # Always durable local HOLD receipt. No automatic second draw of the same ID.
        rsha=digest(encoded(receipt))
        receipt_path=out/(prefix+"receipt_"+rsha+".json")
        write_new(receipt_path,receipt)
        if publish is not None and receipt["status"]=="TECHNICAL_AND_VISION_PASSED_REVIEW_HOLD":
            publish(receipt,raw,dest,receipt_path,min(hard,generation_deadline,time.monotonic()+CONTROL_BUDGET))
        print("VIBE_DIRECT_CARD",card,receipt["status"],rsha,flush=True)
        results.append(receipt)
    return results

def cli_entry(argv,draw_command):
    # Mode starts with '--' and is selected by char_design; parse separately.
    mode=argv[0]
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--snapshot",required=True,type=Path);p.add_argument("--out",required=True,type=Path)
    p.add_argument("--cli",type=Path);p.add_argument("--models",type=Path)
    a=p.parse_args(argv[1:])
    planned,model=inventory(read_json(a.snapshot),a.out)
    if mode=="--card-plan":
        print(encoded(planned).decode().strip());return
    if mode!="--card-stage" or not a.cli or not a.models:
        p.error("stage requires existing --cli and --models")
    stage(planned,model,a.cli,a.models,a.out,draw_command)

