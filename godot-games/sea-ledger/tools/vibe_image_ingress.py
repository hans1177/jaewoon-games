#!/usr/bin/env python3
"""Read-only Godot image-only ingress; content-addressed provisional intake.
Existing native discovery/receipt validators remain authoritative.
No repository writes, generation dispatch, visual approval or game promotion.
"""
import argparse, hashlib, io, json, re, subprocess
from collections import defaultdict
from pathlib import Path
from vibe_missing_source_inventory import TAXON, ALIASES, GROUP, BIRDS

SCHEMA="sea-ledger-vibe-image-ingress-v1"
NAME=re.compile(r"([a-z][a-z0-9_]{0,79})_reference\.png")
SHA=re.compile(r"[0-9a-f]{40}")
MAX_RAW=32*1024*1024
MAX_FILES=256
MISSING=["exact_source_origin_and_rights","exact_species_identity","actual_source_view_semantics","hash_bound_source_receipt"]
def encode(d):
    return json.dumps(d,sort_keys=True,ensure_ascii=False,separators=(",",":")).encode()
def hash256(raw):
    return hashlib.sha256(raw).hexdigest()
def gitblob(raw):
    return hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()
def git(repo,*args):
    return subprocess.run(["git","-C",str(repo),*args],text=True,capture_output=True,timeout=15,check=False)
def read_json(p):
    return json.loads(p.read_text(encoding="utf-8"))
def committed(repo,commit,rel):
    r=git(repo,"rev-parse",commit+":"+rel)
    return r.stdout.strip() if r.returncode==0 and SHA.fullmatch(r.stdout.strip()) else None
def catalog(game):
    cards={}
    for n in ("life","explore","story","sea_cards"):
        cards.update(read_json(game/"data"/(n+".json"))["cards"])
    life=read_json(game/"data/life.json")
    known={"birds":set(),"fish":set()}
    for key,c in cards.items():
        if key in TAXON and key not in GROUP and c.get("field")=="Zoology":
            known["birds" if TAXON[key]=="bird" else "fish"].add(ALIASES.get(key,key.removeprefix("zoo_")))
    for port in life["ports"].values():
        known["birds"].update(i for i in port.get("common",[])+port.get("rare",[]) if i in BIRDS and i in life["species"])
    m=re.search(r'const MODEL := \{([^\n]+)\}',(game/"scripts/fishing_view.gd").read_text())
    if not m:raise ValueError("FISHING_CATALOG_SCHEMA_CHANGED")
    fish=dict(re.findall(r'"([^"]+)": "zoo_([a-z0-9_]+)_original"',m.group(1)))
    if not fish or set(k for p in life["ports"].values() for k in p.get("kinds",[]))-fish.keys():
        raise ValueError("FISHING_RUNTIME_MAPPING_INCOMPLETE")
    known["fish"].update(fish.values())
    return known
def inspect_png(raw):
    """Bounded component diagnostic only, not semantic/anatomy verification."""
    from PIL import Image
    with Image.open(io.BytesIO(raw)) as im:
        w,h=im.size
        if im.format!="PNG" or getattr(im,"n_frames",1)!=1 or not (256<=w<=4096 and 256<=h<=4096 and w*h<=16000000):
            raise ValueError("STATIC_PNG_OR_DIMENSIONS_INVALID")
        im.load(); alpha=im.convert("RGBA").getchannel("A").getextrema()
        rgb=im.convert("RGB");rgb.thumbnail((224,224));sw,sh=rgb.size;p=rgb.load()
        border=[p[x,y] for x in range(sw) for y in range(sh) if x<3 or y<3 or x>=sw-3 or y>=sh-3]
        med=[sorted(v[i] for v in border)[len(border)//2] for i in range(3)]
        mask={(x,y) for x in range(sw) for y in range(sh) if max(abs(p[x,y][i]-med[i]) for i in range(3))>40}
        occupancy=len(mask)/(sw*sh);boxes=[]
        while mask:
            todo=[mask.pop()];n=0;x0=sw;y0=sh;x1=y1=0
            while todo:
                x,y=todo.pop();n+=1;x0=min(x0,x);y0=min(y0,y);x1=max(x1,x);y1=max(y1,y)
                for q in ((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
                    if q in mask:mask.remove(q);todo.append(q)
            if n>=max(24,sw*sh*.015):boxes.append((n,[x0,y0,x1+1,y1+1]))
        boxes.sort(reverse=True)
        clear=len(boxes)==3 and .04<=occupancy<=.76 and all(0<b[0] and 0<b[1] and b[2]<sw and b[3]<sh for _,b in boxes)
        return {"width":w,"height":h,"mode":im.mode,"opaque":alpha==(255,255),
                "layout_diagnostic":"THREE_COMPONENT_CANDIDATE" if clear else "UNRESOLVED_COMPONENT_LAYOUT",
                "component_count":len(boxes),"diagnostic_canvas":[sw,sh],
                "diagnostic_boxes":[{"pixels":n,"box":b} for n,b in boxes[:8]],"semantic_layout_verified":False}
def exact_receipt(d,sp,family,p,raw):
    if d.get("platform")!="godot" or d.get("visual_approval") is not False or d.get("production_activation") is not False:return False
    if family=="birds":
        return (d.get("schema")=="sea-ledger-bird-reference-intake-v1" and d.get("species")==sp and d.get("reference")==p.name and
                d.get("reference_sha256")==hash256(raw) and d.get("reference_git_blob")==gitblob(raw) and d.get("bytes")==len(raw) and
                d.get("reference_origin") in ("user_original","generated_original","CC0"))
    return (d.get("schema")=="sea-ledger-original-source-art-v1" and d.get("target_asset_key")=="zoo_"+sp and
            d.get("source_sha256")==hash256(raw) and d.get("source_git_blob")==gitblob(raw) and d.get("source_bytes")==len(raw) and
            d.get("source_origin") in ("user_original","generated_original","CC0"))
def recover_committed_receipt(repo,commit,game,p,raw,family,sp,out):
    """Recover exact existing authority if a sparse checkout omitted its sidecar.
    Current Git tree only: never resurrect a deleted/revoked receipt from history.
    """
    candidates=(p.with_suffix(".receipt.json"),p.with_name(p.stem+"_receipt.json"))
    proven=[(q,committed(repo,commit,q.relative_to(repo).as_posix())) for q in candidates]
    proven=[(q,h) for q,h in proven if h]
    if len(proven)!=1:return None
    q,h=proven[0]
    if committed(repo,commit,p.relative_to(repo).as_posix())!=gitblob(raw):return None
    r=subprocess.run(["git","-C",str(repo),"show",commit+":"+q.relative_to(repo).as_posix()],capture_output=True,timeout=15,check=False)
    if r.returncode or not 0<len(r.stdout)<=65536 or gitblob(r.stdout)!=h:return None
    try:d=json.loads(r.stdout)
    except (TypeError,ValueError):return None
    if not exact_receipt(d,sp,family,p,raw):return None
    name="vibe-existing-source-receipt-"+hash256(r.stdout)+".json"
    dst=out/name
    if dst.is_symlink():raise ValueError("UNSAFE_RECOVERED_RECEIPT")
    if dst.exists():
        if not dst.is_file() or dst.read_bytes()!=r.stdout:raise ValueError("RECOVERED_RECEIPT_IMMUTABILITY_ERROR")
    else:
        with dst.open("xb") as f:f.write(r.stdout)
    return {"recovered_receipt":name,"existing_receipt":q.relative_to(game).as_posix(),"existing_receipt_sha256":hash256(r.stdout)}
def scan(game,out,source_commit=None):
    game=Path(game).absolute()
    r=git(game,"rev-parse","--show-toplevel")
    if r.returncode:raise ValueError("GODOT_CHECKOUT_REQUIRED")
    repo=Path(r.stdout.strip()).resolve()
    if game.is_symlink() or game.resolve()!=repo/"godot-games/sea-ledger":raise ValueError("GODOT_ONLY_CANONICAL_PATH_REQUIRED")
    h=git(repo,"rev-parse","HEAD");commit=h.stdout.strip()
    if h.returncode or not SHA.fullmatch(commit) or (source_commit and source_commit!=commit):raise ValueError("EXACT_CHECKOUT_REQUIRED")
    out=Path(out).absolute()
    if out.is_symlink() or out.resolve().is_relative_to(repo):raise ValueError("EXTERNAL_INTAKE_DIRECTORY_REQUIRED")
    out.mkdir(parents=True,exist_ok=True);known=catalog(game);rows=[];seen=defaultdict(list)
    for family in ("birds","fish"):
        folder=game/"tools"/family/"references"
        if not folder.exists():continue
        if folder.is_symlink() or not folder.is_dir() or folder.resolve()!=folder:raise ValueError("REFERENCE_FOLDER_NOT_CANONICAL")
        files=sorted(p for p in folder.iterdir() if p.suffix.lower()==".png")
        for p in files[:MAX_FILES]:
            row={"schema":SCHEMA,"platform":"godot","family":family,"source":p.relative_to(game).as_posix(),"status":"HOLD",
                 "visual_approval":False,"production_activation":False,"native_bake_dispatched":False,"semantic_layout_verified":False}
            try:
                if p.is_symlink() or not p.is_file() or not 0<p.stat().st_size<=MAX_RAW:raise ValueError("UNSAFE_OR_OVERSIZE_SOURCE")
                raw=p.read_bytes()
                if len(raw)>MAX_RAW:raise ValueError("SOURCE_CHANGED_OR_OVERSIZE")
                sha=hash256(raw);gb=gitblob(raw);row.update(source_sha256=sha,source_git_blob=gb,source_bytes=len(raw));seen[sha].append(row)
                m=NAME.fullmatch(p.name)
                if not m:raise ValueError("UNSUPPORTED_CANONICAL_FILENAME")
                sp=m.group(1);row["species"]=sp
                if sp not in known[family]:raise ValueError("UNKNOWN_OR_WRONG_FAMILY_CANONICAL_SPECIES")
                row["committed_source_blob"]=committed(repo,commit,p.relative_to(repo).as_posix())
                row["image"]=inspect_png(raw)
                live=["assets/animals/"+sp+".glb","assets/beasts/"+sp+".glb","assets/birds/"+sp+".glb"] if family=="birds" else ["assets/animals/zoo_"+sp+"_original.glb"]
                if any((game/x).is_file() or committed(repo,commit,(game/x).relative_to(repo).as_posix()) for x in live):
                    row.update(status="SKIP_EXISTING_RUNTIME",reason="EXACT_RUNTIME_ALREADY_PRESENT");continue
                receipts=[q for q in (p.with_suffix(".receipt.json"),p.with_name(p.stem+"_receipt.json")) if q.exists() or q.is_symlink()]
                if not receipts:
                    recovered=recover_committed_receipt(repo,commit,game,p,raw,family,sp,out)
                    if recovered:
                        row.update(status="EXISTING_COMMITTED_RECEIPT_RECOVERY",reason="EXACT_CURRENT_COMMITTED_METADATA_RECOVERED_EXTERNALLY",**recovered)
                    else:
                        missing=list(MISSING)
                        if not row["image"]["opaque"]:missing.append("opaque_reference_layout")
                        if row["image"]["layout_diagnostic"]!="THREE_COMPONENT_CANDIDATE":missing.append("complete_multiview_layout")
                        row.update(status="HOLD_METADATA_REQUEST",reason="EXACT_SOURCE_PROVENANCE_RECEIPT_REQUIRED",missing_fields=missing)
                elif len(receipts)!=1 or receipts[0].is_symlink() or not receipts[0].is_file() or receipts[0].stat().st_size>65536:
                    row.update(reason="AMBIGUOUS_OR_UNSAFE_SOURCE_RECEIPT")
                else:
                    q=receipts[0];rr=q.read_bytes();d=json.loads(rr)
                    row.update(existing_receipt=q.relative_to(game).as_posix(),existing_receipt_sha256=hash256(rr))
                    exact=row["committed_source_blob"]==gb and committed(repo,commit,q.relative_to(repo).as_posix())==gitblob(rr)
                    if exact and exact_receipt(d,sp,family,p,raw):
                        row.update(status="EXISTING_RECEIPT_HANDOFF",reason="EXACT_EXISTING_RECEIPT_FOR_NATIVE_DISCOVERY")
                    else:row.update(reason="EXACT_EXISTING_RECEIPT_IDENTITY_OR_SCOPE_MISMATCH")
            except (ValueError,OSError,TypeError,KeyError,ImportError) as e:row["reason"]=str(e)[:180]
            finally:rows.append(row)
        if len(files)>MAX_FILES:rows.append({"family":family,"status":"DEFERRED","reason":"BOUNDED_FOLDER_SCAN","remaining":len(files)-MAX_FILES})
    for group in seen.values():
        if len({r["source"] for r in group})>1:
            for r in group:r.update(status="HOLD_DUPLICATE_RAW",reason="IDENTICAL_RAW_BYTES_AT_MULTIPLE_SOURCE_PATHS",duplicate_sources=sorted(x["source"] for x in group))
    records=[]
    for row in rows:
        if row.get("schema")!=SCHEMA:continue
        raw=encode(row);name="vibe-ingress-v1-"+hash256(raw)+".json";dst=out/name
        if dst.is_symlink():raise ValueError("UNSAFE_EXISTING_INTAKE_RECORD")
        if dst.exists():
            if not dst.is_file() or dst.read_bytes()!=raw:raise ValueError("IMMUTABLE_INTAKE_RECORD_MISMATCH")
        else:
            with dst.open("xb") as f:f.write(raw)
        records.append(name)
    return {"schema":SCHEMA,"source_commit":commit,"records":records,"rows":rows,"native_bake_dispatched":False,"production_activation":False}
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[1]);p.add_argument("--out",type=Path,required=True);p.add_argument("--source-commit")
    a=p.parse_args(); print(json.dumps(scan(a.root,a.out,a.source_commit),ensure_ascii=False,sort_keys=True))
if __name__=="__main__":main()
