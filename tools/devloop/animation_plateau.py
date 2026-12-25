#!/usr/bin/env python3
"""Offline, lossless GLB animation plateau reduction (no game or upload integration).

Shrink consecutive identical keys in STEP and constant LINEAR intervals, keeping
each clip's first and last timestamp. Arbitrary motion, quaternion sign changes,
CUBICSPLINE and morph-weight tracks are not approximated. Originals untouched.
Usage: python tools/devloop/animation_plateau.py model.glb -o model.local.glb
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct

import numpy as np
from glb_tool import Glb

MAX_BYTES = 128 * 1024 * 1024
TOP_KEYS = {"asset", "extensionsUsed", "extensionsRequired", "scene", "scenes",
            "nodes", "cameras", "meshes", "skins", "materials", "textures",
            "images", "samplers", "animations", "accessors", "bufferViews", "buffers"}


def parse(raw):
    if len(raw) > MAX_BYTES or len(raw) < 28:
        raise ValueError("GLB size out of range")
    magic, version, size, jslen, tag = struct.unpack_from("<4sIII4s", raw)
    pos = 20 + jslen
    if ((magic, version, size, tag) != (b"glTF", 2, len(raw), b"JSON")
            or jslen % 4 or pos + 8 > len(raw)):
        raise ValueError("GLB header")
    n, tag = struct.unpack_from("<I4s", raw, pos)
    if not n or n % 4 or tag != b"BIN\0" or pos + 8 + n != len(raw):
        raise ValueError("Expected one embedded BIN chunk")
    def unique(pairs):
        obj = {}
        for key, val in pairs:
            if key in obj:
                raise ValueError("Duplicate JSON key")
            obj[key] = val
        return obj
    j = json.loads(raw[20:pos], object_pairs_hook=unique)
    def opaque(v):
        if isinstance(v, dict):
            return "extras" in v or "extensions" in v or any(opaque(x) for x in v.values())
        if isinstance(v, list):
            return any(opaque(x) for x in v)
        return False
    # Compaction remaps accessor/view indices, so opaque custom references
    # cannot be safely inferred. Do not alter these assets.
    if (set(j) - TOP_KEYS or j.get("asset", {}).get("version") != "2.0"
            or j.get("extensionsUsed") or j.get("extensionsRequired") or opaque(j)
            or len(j.get("buffers", [])) != 1
            or any("uri" in x for k in ("buffers", "images") for x in j.get(k, []))
            or not n - 3 <= j["buffers"][0]["byteLength"] <= n):
        raise ValueError("Unsupported GLB or opaque references")
    return Glb(raw)


def floats(g, ai, typ):
    if type(ai) is not int or not 0 <= ai < len(g.j.get("accessors", [])):
        raise ValueError("Invalid accessor index")
    a = g.j["accessors"][ai]
    if (set(a) - {"bufferView", "byteOffset", "componentType", "count",
                  "type", "min", "max", "name", "normalized"}
            or a.get("type") != typ or a.get("componentType") != 5126
            or a.get("normalized") or "bufferView" not in a):
        return None
    vi, count = a["bufferView"], a["count"]
    if type(vi) is not int or not 0 <= vi < len(g.j["bufferViews"]):
        raise ValueError("Invalid view index")
    v = g.j["bufferViews"][vi]
    width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[typ] * 4
    stride, offset = v.get("byteStride", width), a.get("byteOffset", 0)
    start, length = v.get("byteOffset", 0), v["byteLength"]
    if (type(count) is not int or count < 1 or offset < 0 or offset % 4
            or start < 0 or start % 4 or stride < width or stride % 4
            or v.get("buffer") != 0 or offset + (count-1)*stride + width > length
            or start + length > g.j["buffers"][0]["byteLength"]):
        raise ValueError("Invalid animation accessor bounds")
    values = g.accessor(ai).astype("<f4")
    if not np.isfinite(values).all():
        raise ValueError("Non-finite animation value")
    return values


def keep_indices(vals, interpolation):
    n = len(vals)
    if n < 3:
        return np.arange(n)
    # Exact float32 bit equality, including quaternion sign and signed zero.
    same = np.all(vals[1:].view("<u4") == vals[:-1].view("<u4"), axis=1)
    keep = np.ones(n, dtype=bool)
    if interpolation == "STEP":
        keep[1:-1] = ~same[:-1]
    else:
        keep[1:-1] = ~(same[:-1] & same[1:])
    return np.flatnonzero(keep)


def optimize(raw):
    g = parse(raw)
    history = []
    cache = {}
    def subset(ai, vals, indices, typ):
        key = (ai, tuple(int(i) for i in indices))
        if key in cache:
            return cache[key]
        original = g.j["accessors"][ai]
        arr = vals[indices]
        ni = g.add_accessor(arr, 5126, typ, minmax=(typ == "SCALAR" or "min" in original or "max" in original))
        if "name" in original:
            g.j["accessors"][ni]["name"] = original["name"]
        cache[key] = ni
        return ni
    for anim_id, anim in enumerate(g.j.get("animations", [])):
        samplers = anim["samplers"]
        targets = {}
        for ch in anim["channels"]:
            idx = ch["sampler"]
            if type(idx) is not int or not 0 <= idx < len(samplers):
                raise ValueError("Invalid animation sampler")
            targets.setdefault(idx, set()).add(ch["target"]["path"])
        for si, sampler in enumerate(samplers):
            paths = targets.get(si, set())
            mode = sampler.get("interpolation", "LINEAR")
            if mode not in ("STEP", "LINEAR") or not paths or not paths <= {"translation", "rotation", "scale"}:
                continue
            if "rotation" in paths and len(paths) != 1:
                continue
            typ = "VEC4" if paths == {"rotation"} else "VEC3"
            ti, vi = sampler["input"], sampler["output"]
            ts, vs = floats(g, ti, "SCALAR"), floats(g, vi, typ)
            if ts is None or vs is None:
                continue
            if len(ts) != len(vs) or ts[0] < 0 or np.any(ts[1:] <= ts[:-1]):
                raise ValueError("Invalid animation key sequence")
            if typ == "VEC4" and not np.allclose(np.linalg.norm(vs.astype(np.float64), axis=1), 1, atol=1e-6, rtol=0):
                continue
            keep = keep_indices(vs, mode)
            if len(keep) == len(ts):
                continue
            sampler["input"] = subset(ti, ts, keep, "SCALAR")
            sampler["output"] = subset(vi, vs, keep, typ)
            history.append({"animation": anim_id, "sampler": si, "interpolation": mode,
                            "before": len(ts), "after": len(keep)})
    report = {"sourceSha256": hashlib.sha256(raw).hexdigest(), "originalBytes": len(raw),
              "removedKeys": 0, "savedBytes": 0, "tracks": [], "state": "NO_SMALLER_CANDIDATE"}
    if not history:
        return None, report
    # Existing compactor keeps all still-referenced mesh, skin, image and
    # animation view contents byte-for-byte, including shared accessors.
    if not g.compact():
        raise ValueError("Source cannot be compacted safely")
    candidate = g.to_bytes()
    if len(candidate) >= len(raw):
        return None, report
    report.update(state="LOCAL_CANDIDATE", candidateSha256=hashlib.sha256(candidate).hexdigest(),
                  candidateBytes=len(candidate), savedBytes=len(raw)-len(candidate),
                  removedKeys=sum(x["before"]-x["after"] for x in history), tracks=history)
    return candidate, report


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("-o", "--out", required=True, type=Path)
    args = p.parse_args()
    try:
        if args.out.suffix.lower() != ".glb" or args.out.exists() or args.out.resolve() == args.source.resolve():
            raise ValueError("New GLB output required")
        with args.source.open("rb") as f:
            raw = f.read(MAX_BYTES + 1)
        candidate, report = optimize(raw)
        if candidate is not None:
            with args.out.open("xb") as f:
                f.write(candidate)
        print(json.dumps(report, ensure_ascii=False))
        return 0
    except (ValueError, TypeError, KeyError, IndexError, OSError, OverflowError) as exc:
        p.exit(1, f"animation plateau: {exc}\n")


if __name__ == "__main__":
    raise SystemExit(main())
