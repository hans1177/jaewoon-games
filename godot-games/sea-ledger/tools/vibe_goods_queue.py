#!/usr/bin/env python3
"""Discover exact existing Godot trade-good profile attempts for Vibe's common batch.

Standalone planner only: does not schedule, generate, approve or register assets.
No imported Roblox sources. Unchanged originals remain in their existing slots.
"""
import argparse
import json
from pathlib import Path
import subprocess

import vibe_goods_adapter as goods
import vibe_goods_container_adapter as container
import vibe_goods_feather_adapter as feather
import vibe_goods_vanilla_bundle_adapter as vanilla
import vibe_goods_clove_cluster_adapter as cloves
import vibe_goods_specimen_tray_adapter as tray
import vibe_goods_jewelry_relief_adapter as jewelry
import hashlib,re
import vibe_native_batch as batch
import vibe_native_job as native


def registered_state(good,scope,commit):
    # Exact committed review inventory proof, never reprocess an existing
    # registration or overwrite a drifted one.
    registry="godot-games/sea-ledger/data/native_knowledge_models.json";rid="good_"+good
    git=lambda *args:subprocess.check_output(["git","-C",str(native.ROOT),*args],timeout=10)
    def obj(path):
        size=int(git("cat-file","-s",commit+":"+path))
        if not 0<size<=8*1024*1024:raise ValueError("registered good proof size")
        return git("show",commit+":"+path)
    try:
        doc=json.loads(obj(registry));row=doc["models"].get(rid)
        path="godot-games/sea-ledger/assets/vibe_review/"+rid+"_review.glb"
        if row is None:
            if git("ls-tree",commit,"--",path):return {"status":"HOLD","reason":"unregistered existing review resource preserved"}
            return None
        if (doc.get("schema")!="sea-ledger-native-knowledge-model-registry-v1" or row.get("route")!="asset_only"
            or row.get("asset")!=rid+"_review" or row.get("status")!="ASSET_REGISTERED_REVIEW_HOLD"
            or row.get("source_sha256")!=scope["runtime_sha256"] or any(row.get(k) is not False for k in ("visual_approval","production_activation"))):
            raise ValueError("registered good source or scope changed")
        ph=row["registration_proof_sha256"];ch=row["candidate_sha256"]
        if not all(re.fullmatch(r"[0-9a-f]{64}",v) for v in (ph,ch)):raise ValueError("invalid exact registry digest")
        proof=obj("godot-games/sea-ledger/tools/registration_evidence/"+rid+"_"+ph+".json")
        if hashlib.sha256(proof).hexdigest()!=ph or hashlib.sha256(obj(path)).hexdigest()!=ch:raise ValueError("registered good resource digest")
        p=json.loads(proof);decision=p["decision"];runtime=p["runtime_proof"]
        if (p.get("production_activation") is not False or decision.get("id")!=rid or decision.get("source_sha256")!=scope["runtime_sha256"]
            or decision.get("candidate_sha256")!=ch or runtime.get("actual_godot_load") is not True or runtime.get("asset_review_inactive") is not True
            or runtime.get("actual_consumer_route") is not False or runtime.get("candidate_sha256")!=ch):
            raise ValueError("registered actual inactive good proof differs")
        return {"status":"SKIP_REGISTERED_EXACT_REVIEW","reason":"exact existing original and review registration"}
    except (ValueError,TypeError,KeyError,OSError,subprocess.SubprocessError) as e:
        return {"status":"HOLD","reason":"existing registered good preserved: "+str(e)[:180]}


def discover(out: Path, source_commit: str, retained_scopes=frozenset()):
    out = out.resolve()
    if out.is_relative_to(native.ROOT.resolve()):
        raise ValueError("external staging directory required")
    actual = subprocess.check_output(
        ["git", "-C", str(native.ROOT), "rev-parse", "HEAD"],
        text=True, timeout=10).strip()
    if actual != source_commit:
        raise ValueError("source commit is not exact checkout HEAD")
    out.mkdir(parents=True, exist_ok=False)
    rows, jobs = [], []
    for adapter,good in [(goods,g) for g in sorted(goods.GOODS)]+[(container,g) for g in sorted(container.GOODS)]+[(feather,g) for g in sorted(feather.GOODS)]+[(vanilla,g) for g in sorted(vanilla.GOODS)]+[(cloves,g) for g in sorted(cloves.GOODS)]+[(tray,g) for g in sorted(tray.GOODS)]+[(jewelry,g) for g in sorted(jewelry.GOODS)]:
        row = {"good": good, "kind": adapter.KIND, "production_activation": False,
               "visual_approval": False}
        job = {"schema": native.SCHEMA, "platform": "godot",
               "kind": adapter.KIND, "good": good}
        name = "goods_" + good + ".json"
        path = out / name
        try:
            key, scope = batch.job_key(job, path, source_commit)
            # Existing specialist proves exact adopted original, direct catalog,
            # Godot runtime resolver, profile source, and committed GLB bytes.
            if (scope.get("good") != good
                or scope.get("runtime_path") != "res://assets/goods3d_glb/" + good + ".glb"):
                raise ValueError("unexpected direct runtime slot")
            row.update(key=key, runtime_sha256=scope["runtime_sha256"],
                       runtime_path=scope["runtime_path"],
                       slot_scope_sha256=scope["slot_scope_sha256"])
            if scope.get("profile") is None:
                row.update(status="NO_CHANGE", reason="NO_EXACT_INSTALLED_REPAIR_PROFILE")
            elif (adapter is goods and good=="gum_arabic" and scope["profile"]==goods.PROFILE) or (adapter is container and good in container.GOODS and scope["profile"]==container.PROFILE) or (adapter in (feather,vanilla,cloves,tray,jewelry) and good in adapter.GOODS and scope["profile"]==adapter.PROFILE):
                if adapter in (container,feather,vanilla,cloves,tray,jewelry):
                    row.update(source_reference_sha256=scope["source_reference_sha256"],source_receipt_sha256=scope["source_receipt_sha256"])
                if adapter in (feather,vanilla,cloves,tray,jewelry):row["target_43_sha256"]=scope.get("target_43_sha256")
                prior=registered_state(good,scope,source_commit)
                if prior:row.update(prior)
                elif adapter in (feather,vanilla,cloves,tray,jewelry) and scope.get("target_43_sha256")!=native.TURKEY_TARGET43_SHA:row.update(status="HOLD",reason="EXACT_TARGET43_UNAVAILABLE_NO_ATTEMPT")
                elif adapter in (feather,vanilla,cloves,tray,jewelry) and scope["slot_scope_sha256"] in retained_scopes:row.update(status="SKIP_PERSISTED_EXACT_CATEGORY",reason="verified prior static category marker retained")
                elif jobs:row.update(status="DEFERRED",reason="ONE_EXISTING_CATEGORY_ATTEMPT_PER_RUN")
                else:
                    with path.open("x", encoding="utf-8") as f:
                        json.dump(job, f, sort_keys=True, separators=(",", ":"))
                    jobs.append({"job": name})
                    row.update(status="QUEUED_ATTEMPT_ONLY", reason="EXACT_EXISTING_CARGO_PROFILE" if adapter is goods else ("EXACT_SOURCE_FEATHER_PROFILE" if adapter is feather else "EXACT_SOURCE_VANILLA_BUNDLE_PROFILE" if adapter is vanilla else "EXACT_SOURCE_CLOVE_CLUSTER_PROFILE" if adapter is cloves else "EXACT_SOURCE_VISUAL_SPECIMEN_TRAY_PROFILE" if adapter is tray else "EXACT_SOURCE_DECORATIVE_JEWELRY_RELIEF_PROFILE" if adapter is jewelry else "EXACT_SOURCE_CLOSED_CONTAINER_PROFILE"))
            else:
                raise ValueError("unreviewed trade-good recipe; no automatic routing")
        except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as e:
            row.update(status="HOLD", reason=str(e)[:260])
        rows.append(row)
    queue = {"schema": batch.QUEUE_SCHEMA, "jobs": jobs}
    # The existing batch rejects empty queues; caller must not invoke it
    # when count is zero. No second queue format or separate worker.
    with (out / "queue.json").open("x", encoding="utf-8") as f:
        json.dump(queue, f, sort_keys=True, separators=(",", ":"))
    result = {"schema": "sea-ledger-vibe-goods-discovery-v1",
              "source_commit": source_commit, "rows": rows, "count": len(jobs),
              "queue": "queue.json", "production_activation": False}
    with (out / "discovery.json").open("x", encoding="utf-8") as f:
        json.dump(result, f, sort_keys=True, separators=(",", ":"))
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--source-commit", required=True)
    a = p.parse_args()
    print(json.dumps(discover(a.out, a.source_commit), sort_keys=True))


if __name__ == "__main__":
    main()
