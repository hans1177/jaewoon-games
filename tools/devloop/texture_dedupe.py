#!/usr/bin/env python3
"""Offline lossless GLB texture deduplication; no resampling or source overwrite.

Identical encoded PNG/JPEG payloads share one bufferView. Image identities,
texture/sampler indices, transforms, UVs, materials and mesh/animation data
remain intact. Unknown GLB extensions are refused rather than guessed.
"""
import argparse
import hashlib
import json
from pathlib import Path

from glb_tool import Glb

SAFE_EXT = {"KHR_texture_transform", "KHR_mesh_quantization"}


def dedupe(src, out):
    src, out = Path(src), Path(out)
    if src.resolve() == out.resolve() or out.exists() or out.suffix.lower() != ".glb":
        raise ValueError("new GLB output required")
    raw = src.read_bytes()
    g = Glb(raw)
    j = g.j
    if len(j.get("buffers", [])) != 1 or "uri" in j["buffers"][0]:
        raise ValueError("self-contained single-buffer GLB required")
    if (set(j.get("extensionsUsed", [])) | set(j.get("extensionsRequired", []))) - SAFE_EXT:
        raise ValueError("unknown extension may reference binary data")
    def extensions(obj):
        if isinstance(obj, dict):
            if set(obj.get("extensions", {})) - SAFE_EXT:
                raise ValueError("unsupported extension")
            for k, v in obj.items():
                if k != "extras":
                    extensions(v)
        elif isinstance(obj, list):
            for item in obj:
                extensions(item)
    extensions(j)
    views = j.get("bufferViews", [])
    payloads = []
    for i, view in enumerate(views):
        start, size = view.get("byteOffset", 0), view["byteLength"]
        if (view.get("buffer") != 0 or start < 0 or size <= 0
                or start + size > min(len(g.bin), j["buffers"][0]["byteLength"])):
            raise ValueError("invalid buffer view")
        payloads.append(g.view_bytes(i))
    def index(i):
        if type(i) is not int or not 0 <= i < len(views):
            raise ValueError("invalid bufferView reference")
        return i
    images = j.get("images", [])
    if any("uri" in im or "bufferView" not in im for im in images):
        raise ValueError("embedded images only")
    pinned = set()
    refs = []
    for a in j.get("accessors", []):
        if "bufferView" in a:
            refs.append(a)
        if "sparse" in a:
            refs.extend([a["sparse"]["indices"], a["sparse"]["values"]])
    pinned.update(index(a["bufferView"]) for a in refs)
    first, duplicates = {}, set()
    for im in images:
        vi = index(im["bufferView"])
        mime = im.get("mimeType")
        if mime not in ("image/png", "image/jpeg"):
            raise ValueError("unsupported image type")
        key = (mime, hashlib.sha256(payloads[vi]).digest())
        prior = first.setdefault(key, vi)
        if vi != prior and payloads[vi] == payloads[prior]:
            im["bufferView"] = prior
            duplicates.add(vi)
    used = pinned | {index(im["bufferView"]) for im in images}
    remove = duplicates - used
    report = {"source_sha256": hashlib.sha256(raw).hexdigest(),
              "images": len(images), "removed_image_views": len(remove),
              "duplicate_payload_bytes": sum(len(payloads[i]) for i in remove)}
    if not remove:
        return dict(report, status="no_change", saved_bytes=0)
    remap, new_views, data = {}, [], bytearray()
    for i, view in enumerate(views):
        if i in remove:
            continue
        data.extend(b"\0" * ((-len(data)) % 4))
        new = dict(view, byteOffset=len(data))
        remap[i] = len(new_views)
        new_views.append(new)
        data.extend(payloads[i])
    for ref in refs + images:
        ref["bufferView"] = remap[index(ref["bufferView"])]
    j["bufferViews"] = new_views
    g.bin = bytes(data)
    j["buffers"][0]["byteLength"] = len(data)
    encoded = g.to_bytes()
    if len(encoded) >= len(raw):
        return dict(report, status="no_smaller_candidate", saved_bytes=0)
    with out.open("xb") as f:
        f.write(encoded)
    return dict(report, status="candidate", saved_bytes=len(raw)-len(encoded),
                candidate_sha256=hashlib.sha256(encoded).hexdigest())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("src")
    parser.add_argument("-o", "--out", required=True)
    a = parser.parse_args()
    try:
        print(json.dumps(dedupe(a.src, a.out), ensure_ascii=False))
    except (ValueError, OSError, KeyError, IndexError, TypeError) as e:
        parser.exit(1, f"dedupe: {e}\n")


if __name__ == "__main__":
    main()
