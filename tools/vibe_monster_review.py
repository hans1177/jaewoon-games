"""Stage exact Vibe monster exports into a private MYBOX-layout review queue only."""
import argparse
import ast
import hashlib
import json
import math
import re
import struct
import subprocess
from pathlib import Path

from vibe_material_audit import color_loss

REPO = Path(__file__).resolve().parents[1]
GAME = REPO / "roblox-games" / "mare-essentia"
MAX_BYTES = 5_000_000
BASE = set("Idle Idle_Look Alert Flee_Start Threat Attack Hit Death Walk Run".split())
HEXA = set("Anticipation Commit Contact Recover Stagger Retreat".split())


def catalog(source):
    """Read only literal entries in the existing Blender source (never import bpy)."""
    result = {}
    for node in ast.walk(ast.parse(source)):
        if not isinstance(node, ast.Dict):
            continue
        for key, call in zip(node.keys, node.values):
            if (not isinstance(key, ast.Constant) or not isinstance(key.value, str)
                    or not re.fullmatch(r"(pred|insect)_[a-z0-9_]+", key.value)
                    or not isinstance(call, ast.Call) or not isinstance(call.func, ast.Name)):
                continue
            sid = key.value
            mode = call.func.id
            kw = {item.arg: item.value for item in call.keywords}
            index = {"_bird": 16, "_quad": 10, "_insect": 15}.get(mode)
            label = call.args[index] if index is not None else kw.get("scientific")
            if mode not in {"_bird", "_quad", "_insect", "dict"} or not isinstance(label, ast.Constant):
                raise ValueError("unrecognized generator identity")
            required = BASE.copy()
            if mode == "_quad":
                required |= {"Graze", "Gallop"}
            elif mode == "_bird":
                required |= {"Peck", "Fly_Flap"}
            elif mode == "dict":
                required |= {"Swim_Slow"}
            else:
                required |= HEXA
                if ast.literal_eval(kw.get("wings", ast.Constant(False))):
                    required |= {"Takeoff", "Flight", "Land"}
                if ast.literal_eval(kw.get("burrow", ast.Constant(False))):
                    required |= {"Emerge", "Withdraw"}
            if sid in result:
                raise ValueError("duplicate generator identity")
            result[sid] = (label.value, required)
    return result


def objects(path, limit):
    if path.resolve() != path or not path.is_file() or not 0 < path.stat().st_size <= limit:
        raise ValueError("unsafe input")
    with path.open("rb") as f:
        data = f.read(limit + 1)
    if not 0 < len(data) <= limit:
        raise ValueError("unsafe input size")
    return data


def check_model(raw, sid, report, identity, required):
    if len(raw) < 28 or struct.unpack_from("<4sII", raw) != (b"glTF", 2, len(raw)):
        raise ValueError("GLB header")
    n, tag = struct.unpack_from("<I4s", raw, 12)
    off = 20 + n
    if off + 8 > len(raw) or (n % 4) or tag != b"JSON":
        raise ValueError("GLB JSON")
    size, tag = struct.unpack_from("<I4s", raw, off)
    binary = memoryview(raw)[off + 8:]
    if tag != b"BIN\0" or size != len(binary):
        raise ValueError("GLB BIN")
    g = json.loads(raw[20:off])
    if (len(g["buffers"]) != 1 or g["buffers"][0]["byteLength"] not in range(size - 3, size + 1)
            or any("uri" in x for key in ("buffers", "images") for x in g[key])):
        raise ValueError("external or invalid GLB buffers")
    views = g["bufferViews"]
    for v in views:
        if v["buffer"] != 0 or not 0 <= v.get("byteOffset", 0) < size or not 0 < v["byteLength"] <= size - v.get("byteOffset", 0):
            raise ValueError("GLB view bounds")

    def acc(i, kind, fmt):
        if type(i) is not int or not 0 <= i < len(g["accessors"]):
            raise ValueError("GLB accessor index")
        a = g["accessors"][i]
        v = views[a["bufferView"]]
        f = "<" + fmt[a["componentType"]]
        w = struct.calcsize(f)
        s = v.get("byteStride", w)
        k = a.get("byteOffset", 0)
        if a["type"] != kind or a.get("sparse") or not 0 < a["count"] <= 250_000 or s < w or k < 0 or k + (a["count"] - 1) * s + w > v["byteLength"]:
            raise ValueError("GLB accessor layout")
        start = v.get("byteOffset", 0) + k
        return a, (struct.unpack_from(f, binary, start + s * b) for b in range(a["count"]))

    meshes = g["meshes"]
    nodes = g["nodes"]
    if (len(meshes) != 1 or len(g["skins"]) != 1
            or not any(node.get("name") == sid and node.get("mesh") == 0 and node.get("skin") == 0 for node in nodes)):
        raise ValueError("expected exact skinned model node")
    joints = g["skins"][0]["joints"]
    if not 1 <= len(joints) <= 50 or len(set(joints)) != len(joints) or any(type(j) is not int or not 0 <= j < len(nodes) for j in joints):
        raise ValueError("GLB rig")
    triangles = 0
    for p in meshes[0]["primitives"]:
        if p.get("mode", 4) != 4:
            raise ValueError("non-triangle geometry")
        attrs = p["attributes"]
        pos, pv = acc(attrs["POSITION"], "VEC3", {5126: "3f"})
        uv, uvv = acc(attrs["TEXCOORD_0"], "VEC2", {5126: "2f"})
        a, idx = acc(p["indices"], "SCALAR", {5121: "B", 5123: "H", 5125: "I"})
        j, js = acc(attrs["JOINTS_0"], "VEC4", {5121: "4B", 5123: "4H"})
        w, ws = acc(attrs["WEIGHTS_0"], "VEC4", {5126: "4f"})
        if (a["count"] % 3 or not pos["count"] == uv["count"] == j["count"] == w["count"]
                or any(i >= pos["count"] for (i,) in idx)
                or not all(math.isfinite(v) for coords in pv for v in coords)
                or not all(math.isfinite(v) for coords in uvv for v in coords)):
            raise ValueError("geometry count")
        for ind, weights in zip(js, ws):
            if any(i >= len(joints) or not math.isfinite(x) or x < 0 for i, x in zip(ind, weights)) or abs(sum(weights) - 1) > .002:
                raise ValueError("skin weights")
        triangles += a["count"] // 3
        m = g["materials"][p["material"]]
        for info in (m["pbrMetallicRoughness"]["baseColorTexture"], m["pbrMetallicRoughness"]["metallicRoughnessTexture"], m["normalTexture"]):
            image = g["images"][g["textures"][info["index"]]["source"]]
            if image["mimeType"] not in {"image/jpeg", "image/png"} or not 0 <= image["bufferView"] < len(views):
                raise ValueError("embedded PBR image")
    animations = g["animations"]
    clips = sorted(clip["name"] for clip in animations)
    if len(clips) != len(set(clips)) or not required <= set(clips):
        raise ValueError("missing or duplicate clip")
    joint_set = set(joints)
    for clip in animations:
        if not clip["channels"] or not clip["samplers"]:
            raise ValueError("empty animation")
        for ch in clip["channels"]:
            samp = clip["samplers"][ch["sampler"]]
            if ch["target"]["node"] not in joint_set:
                raise ValueError("unbound animation")
            times, tv = acc(samp["input"], "SCALAR", {5126: "f"})
            fmt = {"translation": ("VEC3", "3f"), "rotation": ("VEC4", "4f"), "scale": ("VEC3", "3f")}
            kind, typ = fmt[ch["target"]["path"]]
            vals, vv = acc(samp["output"], kind, {5126: typ})
            ts = [x[0] for x in tv]
            if (times["count"] != vals["count"] or not all(math.isfinite(v) for v in ts)
                    or not all(b > a for a, b in zip(ts, ts[1:])) or not all(math.isfinite(v) for row in vv for v in row)):
                raise ValueError("invalid animation samples")
    if (not 1000 <= triangles <= 3000 or report.get("problems") != [] or report.get("species") != sid
            or report.get("scientific") != identity or report.get("bytes") != len(raw)
            or report.get("triangles") != triangles or report.get("bones") != len(joints)
            or sorted(report.get("clips", [])) != clips or report.get("fullyMapped") is not True
            or report.get("images") != len(g["images"]) or report.get("unweightedVertices") != 0 or color_loss(raw)):
        raise ValueError("GLB/report/material mismatch")
    return triangles, len(joints), clips


def stage(input_dir, private_root, run, head):
    if (input_dir.resolve() != input_dir or private_root.resolve() != private_root
            or not input_dir.is_dir() or not private_root.is_dir() or private_root.is_relative_to(REPO)
            or not re.fullmatch(r"[a-f0-9]{40}", head) or not re.fullmatch(r"(local|[0-9]+)", run)):
        raise ValueError("expected private staging root outside the repository and pinned source revision")
    known = catalog((REPO / "tools" / "vibe_animal.py").read_text(encoding="utf-8"))
    reg = json.loads((GAME / "assets-registered.json").read_text(encoding="utf-8"))["assets"]
    prior_hashes = {r.get("sourceSha256") for r in reg.values() if isinstance(r, dict)}
    tracked = set(subprocess.check_output(["git", "-C", str(REPO), "ls-files", "-z", "--",
                                           "roblox-games/mare-essentia/assets"]).decode().split("\0"))
    out = private_root / "production-inbox" / "Monsters"
    for d in (out.parent, out):
        if d.resolve() != d:
            raise ValueError("unsafe private queue path")
        d.mkdir(exist_ok=True)
    counts = dict(staged=0, duplicate=0, rejected=0)
    for path in sorted(input_dir.glob("*.json")):
        sid = path.stem
        if not sid.startswith(("pred_", "insect_")):
            continue
        key, name = f"Monsters/{sid}", f"{sid}.glb"
        target = out / name
        proof = out / (name + ".license.json")
        if sid not in known:
            counts["rejected"] += 1
            continue
        if key in reg or "Animals/" + sid in reg or any(
                p.exists() or p.is_symlink() or (p.is_relative_to(REPO) and p.relative_to(REPO).as_posix() in tracked)
                for p in (target, proof, *(
                    GAME / "assets" / d / f for d in ("monsters", "inbox/Monsters", "inbox-hold/Monsters",
                                                       "animals", "inbox/Animals", "inbox-hold/Animals")
                    for f in (name, name + ".license.json")))):
            counts["duplicate"] += 1
            continue
        try:
            report = json.loads(objects(path, 64 * 1024))
            raw = objects(input_dir / name, MAX_BYTES)
            ident, required = known[sid]
            triangles, bones, clips = check_model(raw, sid, report, ident, required)
            digest = hashlib.sha256(raw).hexdigest()
            if digest in prior_hashes:
                counts["duplicate"] += 1
                continue
        except (ValueError, OSError, IndexError, KeyError, AttributeError, TypeError, struct.error, RecursionError):
            counts["rejected"] += 1
            continue
        payload = dict(targetAssetKey=key, source="vibe-monster-generator-candidate",
                       author="Mare Essentia project / procedural Vibe generator", license="PROJECT_ORIGINAL_ART",
                       tool="tools/vibe_animal.py", scientificIdentity=ident, projectOriginal=True, derived=False,
                       externalInputs=[], generatorCommit=head, workflowRun=run, sha256=digest, sourceSha256=digest,
                       sourceGitBlobSha1=hashlib.sha1(f"blob {len(raw)}\0".encode()+raw).hexdigest(), bytes=len(raw),
                       triangles=triangles, rigBones=bones, animations=clips, automatedQa="PASS",
                       intakeMode="PRIVATE_ARCHIVE_ONLY", registrationStatus="HOLD_VISUAL_FIT_QA",
                       registrationApproved=False, visualQualityApproved=False, nativeRuntimeVerified=False,
                       archiveApproved=False)
        created = []
        try:
            for dst, data in ((target, raw), (proof, (json.dumps(payload, ensure_ascii=False, indent=2)+"\n").encode())):
                with dst.open("xb") as f:
                    created.append(dst)
                    f.write(data)
        except OSError:
            for dst in reversed(created):
                dst.unlink()
            raise
        prior_hashes.add(digest)
        counts["staged"] += 1
    return counts


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("input_dir", type=Path)
    ap.add_argument("private_root", type=Path)
    ap.add_argument("run")
    ap.add_argument("commit")
    args = ap.parse_args()
    result = stage(args.input_dir.absolute(), args.private_root.absolute(), args.run, args.commit)
    print("VIBE_MONSTER_PRIVATE_REVIEW " + json.dumps(result) + " DURABLE_TRANSFER_NOT_PERFORMED")
    if result["rejected"]:
        raise SystemExit(1)
