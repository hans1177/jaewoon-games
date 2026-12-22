#!/usr/bin/env python3
"""Build portable static GLB LOD candidates independently from a single original."""
from __future__ import annotations

import argparse
import hashlib
import json
import tempfile
from pathlib import Path

import numpy as np
from glb_tool import Glb, mobile


def static_profile(path):
    g = Glb.load(path)
    if (g.j.get("skins") or g.j.get("animations") or any(n.get("skin") is not None or n.get("weights") is not None for n in g.j.get("nodes", []))
            or g.j.get("extensionsUsed") or g.j.get("extensionsRequired")):
        raise ValueError("Static unextended GLB only; skeletal or extension data protected")
    profiles = []
    for mesh in g.j.get("meshes", []):
        for p in mesh.get("primitives", []):
            a = p.get("attributes", {})
            if p.get("mode", 4) != 4 or "POSITION" not in a or p.get("targets") or p.get("extensions"):
                raise ValueError("Static triangle primitives only")
            used_accessors = list(a.values()) + ([p["indices"]] if "indices" in p else [])
            for i in used_accessors:
                acc = g.j["accessors"][i]
                if acc.get("sparse") or acc.get("extensions") or "bufferView" not in acc:
                    raise ValueError("Sparse or compressed primitive protected")
            positions = g.accessor(a["POSITION"])
            if not len(positions) or not np.isfinite(positions).all():
                raise ValueError("Invalid geometry")
            count = g.j["accessors"][p["indices"]]["count"] if "indices" in p else len(positions)
            if count <= 0 or count % 3:
                raise ValueError("Non-triangle primitive")
            profiles.append({"triangles": int(count // 3), "min": positions.min(0).tolist(),
                             "max": positions.max(0).tolist(), "material": p.get("material"),
                             "attributes": sorted(a)})
    if not profiles:
        raise ValueError("No geometry")
    return {"triangles": sum(p["triangles"] for p in profiles), "primitives": profiles,
            "nodes": g.j.get("nodes", []), "materials": g.j.get("materials", [])}


def compatible(origin, candidate):
    if (origin["nodes"] != candidate["nodes"] or origin["materials"] != candidate["materials"]
            or len(origin["primitives"]) != len(candidate["primitives"])):
        return False
    for old, new in zip(origin["primitives"], candidate["primitives"]):
        if old["material"] != new["material"] or old["attributes"] != new["attributes"] or new["triangles"] > old["triangles"]:
            return False
        lo, hi = np.array(old["min"]), np.array(old["max"])
        span = max(1e-9, float(np.linalg.norm(hi-lo)))
        if (not np.allclose(lo, new["min"], rtol=0, atol=span*1e-6)
                or not np.allclose(hi, new["max"], rtol=0, atol=span*1e-6)):
            return False
    return True


def generate(source, out, ratios):
    source, out = Path(source).resolve(), Path(out).resolve()
    if source.suffix.lower() != ".glb" or not source.is_file():
        raise ValueError("Source GLB file required")
    ratios = list(ratios)
    if not 1 <= len(ratios) <= 5 or not all(0 < r < 1 for r in ratios) or any(a <= b for a,b in zip(ratios,ratios[1:])):
        raise ValueError("Use descending ratios strictly between 0 and 1")
    if out.exists():
        raise FileExistsError("Choose a new output directory")
    original = source.read_bytes()
    origin = static_profile(source)
    source_sha = hashlib.sha256(original).hexdigest()
    output, results = [], []
    last_triangles = origin["triangles"]
    # Each candidate is generated from the same original, not a lossy previous LOD.
    with tempfile.TemporaryDirectory(prefix="vibe-static-lod-") as td:
        for index, ratio in enumerate(ratios, start=1):
            candidate = Path(td) / f"lod{index}.glb"
            notes = mobile(str(source), str(candidate), ratio=ratio)
            profile = static_profile(candidate)
            tri = profile["triangles"]
            row = {"lod": index, "targetRatio": ratio, "triangles": tri,
                   "actualRatio": tri / origin["triangles"], "notes": notes}
            if not compatible(origin, profile):
                row["status"] = "SKIPPED_PROTECTION"
            elif tri >= last_triangles:
                row["status"] = "SKIPPED_REDUNDANT"
            else:
                data = candidate.read_bytes()
                last_triangles = tri
                row.update(status="CANDIDATE", file=f"{source.stem}.lod{index}.glb",
                           sha256=hashlib.sha256(data).hexdigest(), bytes=len(data))
                output.append((row["file"], data))
            row["targetMet"] = tri <= origin["triangles"] * ratio and row["status"] == "CANDIDATE"
            results.append(row)
    if source.read_bytes() != original:
        raise ValueError("Original file changed during generation")
    out.mkdir(parents=True, exist_ok=False)
    for name, data in output:
        with (out/name).open("xb") as stream:
            stream.write(data)
    manifest = {"source":source.name, "sourceSha256":source_sha,
                "originalTriangles":origin["triangles"], "sourcePreserved":True,
                "candidateCount":len(output), "levels":results,
                "runtimeVerified":False, "registrationPerformed":False}
    with (out/"lod-report.json").open("x", encoding="utf-8") as stream:
        json.dump(manifest,stream,ensure_ascii=False,indent=2)
        stream.write("\n")
    return manifest


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("source")
    ap.add_argument("-o","--out",required=True)
    ap.add_argument("--ratios",default=".65,.35")
    args = ap.parse_args()
    print(json.dumps(generate(args.source,args.out,[float(x) for x in args.ratios.split(",")]),
                     ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
