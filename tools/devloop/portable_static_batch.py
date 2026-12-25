#!/usr/bin/env python3
"""Batch-build static and rigged GLB candidates offline from a JSON job manifest.

python portable_static_batch.py jobs.json --source-root originals -o new-candidates --workers 2
Manifest: {"jobs":[{"key":"house","source":"house.glb","up":"Z","height":12,
                    "yaw":45,"dedupe":true,"lod_ratios":[0.65,0.35]}]}
Use kind=animated for rigged/animated asset lossless texture and motion processing.
No upload, registration, publication, or modification of source assets.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import re
import tempfile

from static_asset_normalize import normalize
from texture_dedupe import dedupe
from static_lod_candidates import generate
from animation_plateau import optimize, MAX_BYTES
from glb_tool import Glb

ALLOWED = {"key", "source", "up", "yaw", "height", "longest", "dedupe", "lod_ratios", "kind"}


def sha(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        while block := f.read(1024*1024):
            h.update(block)
    return h.hexdigest()


def preflight(jobs, root):
    if not isinstance(jobs, list) or not 1 <= len(jobs) <= 1000:
        raise ValueError("1..1000 job entries required")
    keys = set()
    prepared = []
    for job in jobs:
        if not isinstance(job, dict) or set(job) - ALLOWED:
            raise ValueError("unknown job options")
        key, rel = job["key"], job["source"]
        if not isinstance(key, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,80}", key) or key.lower() in keys:
            raise ValueError("invalid or duplicate job key")
        keys.add(key.lower())
        if not isinstance(rel, str) or Path(rel).is_absolute():
            raise ValueError("relative source path required")
        source = (root/rel).resolve()
        if root not in source.parents or source.suffix.lower() != ".glb":
            raise ValueError("source must be a GLB within the input directory")
        if job.get("kind", "static") not in ("static","animated"):
            raise ValueError("unsupported kind")
        if job.get("kind")=="animated" and any(k in job for k in ("up","yaw","height","longest","lod_ratios")):
            raise ValueError("animated jobs preserve existing pose and world transform")
        if job.get("up", "Y") not in ("X","Y","Z"):
            raise ValueError("unsupported up axis")
        if type(job.get("dedupe", True)) is not bool:
            raise ValueError("dedupe must be boolean")
        for field in ("yaw","height","longest"):
            if field in job and type(job[field]) not in (int,float):
                raise ValueError("numeric transform options required")
        ratios = job.get("lod_ratios", [])
        if not isinstance(ratios, list) or len(ratios)>5 or any(type(x) not in (int,float) for x in ratios):
            raise ValueError("invalid LOD ratios")
        if ratios and (not all(0 < x < 1 for x in ratios) or any(a<=b for a,b in zip(ratios,ratios[1:]))):
            raise ValueError("descending LOD ratios required")
        prepared.append((job,source))
    return prepared


def process(job, source, out):
    key = job["key"]
    row = {"key":key, "source":job["source"], "status":"FAILED", "runtimeVerified":False}
    try:
        if not source.is_file():
            raise ValueError("source file missing")
        original = sha(source)
        row["sourceSha256"] = original
        with tempfile.TemporaryDirectory(prefix="vibe-job-",dir=out) as staging:
            stage=Path(staging)
            model=stage/"model.glb"
            if job.get("kind")=="animated":
                if source.stat().st_size>MAX_BYTES:
                    raise ValueError("animated source too large")
                data=source.read_bytes()
                candidate=Glb(data)
                if not candidate.j.get("skins") and not candidate.j.get("animations"):
                    raise ValueError("animated job requires skin or animation")
                current=source
                deduped=stage/"deduped.glb"
                if job.get("dedupe",True):
                    try:
                        row["dedupe"]=dedupe(source,deduped)
                        if deduped.exists():
                            current=deduped
                    except ValueError as exc:
                        if str(exc) not in ("unknown extension may reference binary data","unsupported extension","unsupported image type","embedded images only"):
                            raise
                        row["dedupe"]={"status":"SKIPPED_UNSUPPORTED","reason":str(exc)}
                else:
                    row["dedupe"]={"status":"not_requested"}
                try:
                    packed, row["animation"]=optimize(current.read_bytes())
                    if packed is not None:
                        model.write_bytes(packed)
                except ValueError as exc:
                    if str(exc)!="Unsupported GLB or opaque references":
                        raise
                    row["animation"]={"state":"SKIPPED_UNSUPPORTED","reason":str(exc)}
                if not model.exists() and current!=source:
                    current.rename(model)
                if deduped.exists():
                    deduped.unlink()
                if not model.exists():
                    if sha(source)!=original:
                        raise ValueError("source changed during batch")
                    row.update(status="UNCHANGED",sourcePreserved=True)
                    return row
            else:
                normalized=stage/"normalized.glb"
                row["normalization"]=normalize(source,normalized,up=job.get("up","Y"),yaw=job.get("yaw",0),
                                              height=job.get("height"),longest=job.get("longest"))
                if job.get("dedupe",True):
                    row["dedupe"]=dedupe(normalized,model)
                else:
                    row["dedupe"]={"status":"not_requested"}
                if not model.exists():
                    normalized.rename(model)
                else:
                    normalized.unlink()
                ratios=job.get("lod_ratios",[])
                if ratios:
                    # All LODs start from the same normalized + losslessly optimized model.
                    row["lod"]=generate(model,stage/"lod",ratios)
            if sha(source)!=original:
                raise ValueError("source changed during batch")
            row["model"]={"file":key+"/model.glb","sha256":sha(model),"bytes":model.stat().st_size}
            row["status"]="CANDIDATE"
            row["sourcePreserved"]=True
            # Commit complete job directories only; no partial assets are retained.
            stage.rename(out/key)
        return row
    except (ValueError, OSError, KeyError, IndexError, TypeError) as exc:
        row.update(status="FAILED",error=str(exc)[:200])
        return row


def batch(manifest, root, out, workers=2):
    root, out = Path(root).resolve(), Path(out).resolve()
    if not root.is_dir() or out.exists() or root==out or root in out.parents or out in root.parents:
        raise ValueError("input root and new output directory must be separate")
    if not 1<=workers<=4:
        raise ValueError("workers must be 1..4")
    spec=json.loads(Path(manifest).read_text(encoding="utf-8-sig"))
    prepared=preflight(spec["jobs"],root)
    out.mkdir(parents=True,exist_ok=False)
    with ThreadPoolExecutor(max_workers=workers) as pool:
        rows=list(pool.map(lambda args:process(*args,out),prepared))
    result={"status":"CANDIDATES_ONLY","total":len(rows),
            "completed":sum(r["status"]=="CANDIDATE" for r in rows),
            "unchanged":sum(r["status"]=="UNCHANGED" for r in rows),
            "failed":sum(r["status"]=="FAILED" for r in rows),
            "registrationPerformed":False,"runtimeVerified":False,"jobs":rows}
    with (out/"batch-report.json").open("x",encoding="utf-8") as f:
        json.dump(result,f,ensure_ascii=False,indent=2)
        f.write("\n")
    return result


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("manifest")
    p.add_argument("--source-root",required=True)
    p.add_argument("-o","--out",required=True)
    p.add_argument("--workers",type=int,default=2)
    a=p.parse_args()
    try:
        r=batch(a.manifest,a.source_root,a.out,a.workers)
        print(json.dumps(r,ensure_ascii=False))
        raise SystemExit(1 if r["failed"] else 0)
    except (ValueError,OSError,KeyError,TypeError) as exc:
        p.exit(1,f"batch: {exc}\n")
