#!/usr/bin/env python3
"""Append the complete rotation-only Sing animation from the exact project-original siren GLB.

This narrow, optional post-process preserves the existing five legacy clips.
Run after extract_clips.py if the legacy siren module is regenerated.
The source has no audio track. This does not register/approve any asset.
"""
import hashlib
import json
import math
import struct
import sys
from pathlib import Path

SOURCE_SHA = "817dd8b709c6fafb51ca64c2e28af3b9c443170788d67513bf38730975f04b04"
MARKER = "-- Exact original Sing (visual bone motion only): tools/animals/extract_siren_sing.py"
EXPECTED = ("Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6", "Tail7",
            "Spine", "Chest", "Head", "UpperArm_L", "LowerArm_L",
            "UpperArm_R", "LowerArm_R", "Jaw")


def sing_entry(source):
    raw = source.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == SOURCE_SHA, "SIREN_SOURCE_SHA_MISMATCH"
    magic, version, size, json_size, json_tag = struct.unpack_from("<5I", raw)
    assert (magic, version, size, json_tag) == (0x46546C67, 2, len(raw), 0x4E4F534A)
    data = json.loads(raw[20:20 + json_size])
    bin_off = 20 + json_size
    bin_size, bin_tag = struct.unpack_from("<2I", raw, bin_off)
    assert bin_tag == 0x004E4942 and bin_off + 8 + bin_size == len(raw)
    bin_off += 8
    nodes = data["nodes"]
    joints = set(data["skins"][0]["joints"])

    def accessor(i, kind, width):
        a = data["accessors"][i]
        view = data["bufferViews"][a["bufferView"]]
        assert a["type"] == kind and a["componentType"] == 5126
        assert not a.get("normalized") and not a.get("sparse") and view["buffer"] == 0
        step = view.get("byteStride", width * 4)
        rel = a.get("byteOffset", 0)
        begin = bin_off + view.get("byteOffset", 0) + rel
        assert rel + (a["count"] - 1) * step + 4 * width <= view["byteLength"]
        return [struct.unpack_from("<" + "f" * width, raw, begin + step * n)
                for n in range(a["count"])]

    matches = [a for a in data["animations"] if a["name"] == "Sing"]
    assert len(matches) == 1
    channels = {}
    times = None
    for channel in matches[0]["channels"]:
        target = channel["target"]
        node = nodes[target["node"]]
        assert target["path"] == "rotation" and target["node"] in joints
        assert node.get("rotation", [0, 0, 0, 1]) == [0, 0, 0, 1]
        assert "matrix" not in node
        sampler = matches[0]["samplers"][channel["sampler"]]
        assert sampler.get("interpolation", "LINEAR") == "LINEAR"
        sample_t = [v[0] for v in accessor(sampler["input"], "SCALAR", 1)]
        sample_q = accessor(sampler["output"], "VEC4", 4)
        assert len(sample_t) == len(sample_q) == 9 and sample_t[0] == 0
        assert all(math.isfinite(x) for q in sample_q for x in q)
        assert all(abs(sum(x*x for x in q) - 1) < 1e-6 for q in sample_q)
        assert node["name"] not in channels
        channels[node["name"]] = sample_q
        if times is None:
            times = sample_t
        else:
            assert times == sample_t
    assert tuple(channels) == EXPECTED
    dur = times[-1]
    fps = (len(times) - 1) / dur
    # Existing runtime uses uniform sample time. Original float32 rounding is the sole discrepancy.
    assert max(abs(t - k/fps) for k, t in enumerate(times)) < 2e-7

    def fmt(x):
        return format(x, ".9g")

    rows = []
    for k in range(len(times)):
        row = [x for name in EXPECTED for x in channels[name][k]]
        # Every float32 source component roundtrips through the emitted 9-significant-digit decimal.
        assert all(struct.pack("<f", float(fmt(x))) == struct.pack("<f", x) for x in row)
        rows.append("{" + ",".join(map(fmt, row)) + "}")
    bones = ",".join(json.dumps(name) for name in EXPECTED)
    return (f"\t-- {MARKER[3:]} source SHA256 {SOURCE_SHA}\n"
            f"\tsing = {{ dur = {fmt(dur)}, fps = {format(fps,'.12g')}, bones = {{{bones}}}, frames = {{"
            + ",".join(rows) + "} },\n")


def main():
    if len(sys.argv) != 3:
        raise SystemExit("usage: extract_siren_sing.py <original-siren.glb> <existing-siren.luau>")
    source, module = map(Path, sys.argv[1:])
    entry = sing_entry(source)
    text = module.read_text()
    if entry in text:
        print("SIREN_SING_EXACT_ALREADY_CURRENT")
        return
    assert "sing =" not in text and text.endswith("}\n")
    module.write_text(text[:-2] + entry + "}\n")
    print("SIREN_SING_EXACT 15 bones; 9 source samples; rotation-only; no audio")


if __name__ == "__main__":
    main()
