#!/usr/bin/env python3
"""Optional build snapshot of exact already-retained role review bundles.
No new production, live role binding, runtime download, GLB duplication, or
registration. Only nine currently supported review JPEGs plus compact status.
"""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import tempfile
from PIL import Image
import io

import vibe_native_job as native
import vibe_native_source_lane as lane
import vibe_category_source_lane as category
import vibe_role_outfit_stage as role
import vibe_uv_repack_stage as uv

GAME=native.GAME
LIMIT=2*1024*1024
SCHEMA="sea-ledger-native-role-review-snapshot-v1"
ROLES={"m_farmer":("m","farmer",["doublet","doublet_in"]),"f_fishwife":("f","fishwife",["shawl"])}

def sha(raw):return hashlib.sha256(raw).hexdigest()

def decode(raw):
    d=json.loads(raw)
    if not isinstance(d,dict):raise ValueError("object required")
    return d

def pack_verified(identity,record,terminal_sha,fetch,folder):
    """Existing current identity and exact durable terminal validation reused."""
    if not category.role_valid(identity,record) or record["status"]!="REVIEW_HOLD":
        raise ValueError("no retained exact review candidate")
    bykind={a["kind"]:a for a in record["artifacts"] if a["kind"]!="role_texture"}
    def artifact(a):
        raw=fetch(a)
        if len(raw)!=a["bytes"] or len(raw)>LIMIT or sha(raw)!=a["sha256"]:
            raise ValueError("retained artifact bytes mismatch")
        return raw
    proof=decode(artifact(bykind["profile_receipt"]))
    row={"kind":record["kind"],"role":identity["role"],"runtime_path":identity["runtime_path"],
        "runtime_sha256":identity["runtime_sha256"],"source_sha256":identity["source_reference_sha256"],
        "terminal_sha256":terminal_sha,"profile_receipt_sha256":record["profile_receipt_sha256"],
        "slot_scope_sha256":identity["slot_scope_sha256"],"production_activation":False,"visual_approval":False,
        "status":"REVIEW_HOLD","parts":[]}
    if record["kind"]=="compact_role_uv":
        if (proof.get("schema")!="sea-ledger-uv-chart-repair-v1" or proof.get("status")!="REVIEW_HOLD"
            or proof.get("role")!="f_fishwife" or proof.get("piece")!="apron"
            or proof.get("body_sha256")!=identity["runtime_sha256"] or proof.get("source_sha256")!=row["source_sha256"]
            or proof.get("source_receipt_sha256")!=identity["source_receipt_sha256"]
            or proof.get("compact_patch",{}).get("sha256")!=bykind["uv_patch"]["sha256"]
            or any(proof.get(k) is not False for k in ("production_activation","visual_approval","native_render_verified"))):
            raise ValueError("compact role exact receipt mismatch")
        row.update(preview_available=False,partial_label="compact_apron",retained_maps=3,
            retained_patch_sha256=bykind["uv_patch"]["sha256"])
        # No imported human mesh UV mutation or raw GLB packaging; metadata only.
        return row
    sex,outfit,parts=ROLES[identity["role"]]
    if (proof.get("schema")!="sea-ledger-source-role-garment-profile-v1" or proof.get("status")!="REVIEW_HOLD"
        or proof.get("role")!=identity["role"] or proof.get("body_sha256")!=identity["runtime_sha256"]
        or proof.get("source_sha256")!=row["source_sha256"] or proof.get("source_receipt_sha256")!=identity["source_receipt_sha256"]
        or proof.get("geometry_rig_skin_weights_uv_unchanged") is not True or proof.get("other_parts_not_adopted") is not True
        or any(proof.get(k) is not False for k in ("production_activation","visual_approval","native_render_verified"))):
        raise ValueError("role exact receipt mismatch")
    correct=proof["selected_parts"]
    if sorted(p["piece"] for p in correct)!=parts:raise ValueError("unexpected role parts")
    byhash={a["sha256"]:a for a in record["artifacts"] if a["kind"]=="role_texture"}
    maps={(m["piece"],m["map"]):m for m in record["maps"]}
    files={}
    for p in correct:
        name=p["piece"];transform=p["shader_transform"]
        if (p.get("status")!="READY_NATIVE_REVIEW" or p.get("overlap_conflict_pixels")!=0 or p.get("material")!="wool"
            or p.get("sex")!=sex or len(transform)!=4 or not all(isinstance(x,(float,int)) and math.isfinite(x) for x in transform)
            or min(transform[2:])<=0 or len(p["files"])!=3):
            raise ValueError("unverified role atlas transform")
        triplet={}
        for q in ("dif","nor","rou"):
            f=maps[name,q]
            expected="bake_"+name+"_"+sex+"_"+q+".jpg"
            if not any(x["file"]==expected and x["sha256"]==f["sha256"] and x["bytes"]==f["bytes"] for x in p["files"]):
                raise ValueError("map/profile mismatch")
            raw=artifact(byhash[f["sha256"]])
            with Image.open(io.BytesIO(raw)) as im:
                if im.format!="JPEG" or im.size!=(512,512) or im.mode!=("L" if q=="rou" else "RGB"):
                    raise ValueError("invalid retained JPEG")
                im.verify()
            dest=name+"_"+q+".jpg";files[dest]=raw
            triplet[q]={"path":"res://assets/vibe_role_review/"+identity["role"]+"/"+dest,"sha256":f["sha256"]}
        row["parts"].append({"piece":name,"transform":transform,"maps":triplet})
    if sum(map(len,files.values()))>LIMIT:raise ValueError("role preview cap")
    folder.mkdir(parents=True,exist_ok=False)
    for name,data in files.items():(folder/name).write_bytes(data)
    row.update(preview_available=True,partial_label="wool_partial",sex=sex,outfit=outfit,retained_maps=len(files))
    return row

def build(repo,commit):
    if repo!=os.environ.get("GITHUB_REPOSITORY") or not os.environ.get("GH_TOKEN"):
        raise ValueError("existing read-only build context required")
    if lane.git("rev-parse","HEAD")!=commit:raise ValueError("build source drift")
    identities=role.discover(commit)+uv.discover(commit)
    assets=lane.release_inventory(repo)
    def fetch_remote(meta):
        item=assets.get(meta["name"],{})
        if not lane.matches_remote(item,meta):raise ValueError("immutable artifact unavailable")
        return lane.gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(item["id"]))
    root=GAME/"assets/vibe_role_review";meta=GAME/"data/native_role_review.generated.json"
    if root.exists() or meta.exists():raise ValueError("refuse to overwrite review snapshot")
    with tempfile.TemporaryDirectory(prefix=".role-review-",dir=GAME/"assets") as tmp:
        stage=Path(tmp)/"role_review";stage.mkdir()
        rows=[]
        for item in identities:
            if item.get("status")!="QUEUED_ATTEMPT_ONLY":continue
            identity={**item["identity"],"_kind":item["job"]["kind"]};name=category.role_terminal_name(identity)
            terminal=assets.get(name)
            if not terminal:continue
            try:
                if terminal["state"]!="uploaded" or not 0<terminal["size"]<=16384:raise ValueError("invalid terminal")
                raw=lane.gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(terminal["id"]))
                if len(raw)!=terminal["size"] or "sha256:"+sha(raw)!=terminal["digest"]:raise ValueError("terminal digest mismatch")
                d=decode(raw)
                if not category.role_valid(identity,d) or any(not lane.matches_remote(assets.get(a["name"],{}),a) for a in d["artifacts"]):
                    raise ValueError("immutable role bundle unavailable")
                if d["status"]!="REVIEW_HOLD":continue
                rows.append(pack_verified(identity,d,sha(raw),fetch_remote,stage/identity["role"]))
            except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
                print("Role review snapshot unavailable:",identity["role"],str(e)[:150])
        if rows:
            stage.rename(root)
            meta.write_text(json.dumps({"schema":SCHEMA,"source_commit":commit,"rows":rows},indent=2)+"\n")
        return len(rows)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo",required=True);p.add_argument("--commit",required=True)
    a=p.parse_args();print("Retained role review snapshot rows",build(a.repo,a.commit))
if __name__=="__main__":main()
