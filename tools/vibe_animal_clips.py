#!/usr/bin/env python3
"""Vibe animal clips -> game: turn the clips inside registered generator GLBs into a Luau data module.

Owner 2026-12-22: "제작기 고도화 아이디어 모두 적용" (#7: 생성기 동물 클립을 게임에서 실제로 쓰기).
Roblox drops glTF animations on upload, so the generator's Idle/Walk/Graze clips never reached the game. This tool reads the
exact registered GLB (same bytes as the uploaded model), and for each bone channel stores the rotation *relative to the
bone's rest pose* (conj(rest) * animated), which is what Roblox `Bone.Transform` expects on an imported skinned mesh.
No Blender, no AI; deterministic. Bones that never move are dropped, values rounded to 3 decimals.

  python3 tools/vibe_animal_clips.py            # writes src/ReplicatedStorage/Shared/AnimalClipData.luau
"""
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "roblox-games" / "mare-essentia"
OUT = GAME / "src" / "ReplicatedStorage" / "Shared" / "AnimalClipData.luau"
DIRS = (("animals", "Animals"), ("monsters", "Monsters"))
# 게임에서 쓰는 클립만(용량): 대기·두리번·풀뜯기·걷기·수영·활공
KEEP = ("Idle", "Idle_Look", "Graze", "Walk", "Swim_Slow", "Fly_Glide", "Fly_Flap")
LOOP = {"Idle": True, "Idle_Look": False, "Graze": True, "Walk": True, "Swim_Slow": True, "Fly_Glide": True, "Fly_Flap": True}
MAX_KEYS = 24


def is_vibe(proof):
    return "vibe_animal" in str(proof.get("tool", "")) or str(proof.get("generatorDirective", "")).startswith("2026-12-21-vibe-animal")


def read_glb(path):
    raw = path.read_bytes()
    n = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + n])
    off = 20 + n
    blen = struct.unpack_from("<I", raw, off)[0]
    return doc, raw[off + 8: off + 8 + blen]


def accessor(doc, binary, idx):
    acc = doc["accessors"][idx]
    view = doc["bufferViews"][acc["bufferView"]]
    comps = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[acc["type"]]
    if acc["componentType"] != 5126:   # float only (Blender exports float keyframes)
        raise ValueError("non-float accessor")
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride") or comps * 4
    return [struct.unpack_from("<" + "f" * comps, binary, start + i * stride) for i in range(acc["count"])]


def qmul(a, b):   # (x, y, z, w)
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz)


def clips_of(path):
    doc, binary = read_glb(path)
    nodes = doc["nodes"]
    out = {}
    for anim in doc.get("animations", []):
        name = anim.get("name", "")
        if name not in KEEP:
            continue
        times, bones = None, {}
        for ch in anim["channels"]:
            if ch["target"].get("path") != "rotation":
                continue
            node = nodes[ch["target"]["node"]]
            smp = anim["samplers"][ch["sampler"]]
            t = [v[0] for v in accessor(doc, binary, smp["input"])]
            q = accessor(doc, binary, smp["output"])
            if smp.get("interpolation", "LINEAR") == "CUBICSPLINE":
                q = q[1::3]
            rest = node.get("rotation", [0, 0, 0, 1])
            inv = (-rest[0], -rest[1], -rest[2], rest[3])
            delta = [qmul(inv, v) for v in q]
            if all(abs(d[3]) > 0.99995 for d in delta):
                continue   # 움직이지 않는 뼈
            step = max(1, -(-len(t) // MAX_KEYS))
            t, delta = t[::step], delta[::step]
            times = times or [round(x - t[0], 3) for x in t]
            if len(delta) != len(times):
                continue
            flat = []
            for d in delta:
                s = 1 if d[3] >= 0 else -1   # w ≥ 0 로 맞춰 보간이 먼 길로 돌지 않게
                flat += [round(s * c, 3) for c in d]
            bones[node["name"]] = flat
        if times and bones:
            out[name] = {"t": times, "loop": LOOP.get(name, True), "b": bones}
    return out


def lua(v, ind=""):
    if isinstance(v, dict):
        items = []
        for k in sorted(v):
            key = k if k.isidentifier() else f'["{k}"]'
            items.append(f"{ind}\t{key} = {lua(v[k], ind + chr(9))},")
        return "{\n" + "\n".join(items) + f"\n{ind}}}"
    if isinstance(v, list):
        return "{" + ",".join(lua(x) for x in v) + "}"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, float):
        return ("%.3f" % v).rstrip("0").rstrip(".").replace("-0", "0") if v else "0"
    return str(v)


def main():
    data, skipped = {}, []
    for folder, _group in DIRS:
        for proof_path in sorted((GAME / "assets" / folder).glob("*.glb.license.json")):
            try:
                proof = json.loads(proof_path.read_text())
            except ValueError:
                continue
            glb = proof_path.with_name(proof_path.name[: -len(".license.json")])
            if not is_vibe(proof) or not glb.exists():
                continue
            try:
                clips = clips_of(glb)
            except (ValueError, KeyError, struct.error) as e:
                skipped.append(f"{glb.name}:{e}")
                continue
            if clips:
                data[glb.name[:-4]] = clips
    body = ("--!strict\n-- 자동 생성: tools/vibe_animal_clips.py (손으로 고치지 않는다). 등록된 바이브 동물 GLB의 클립을\n"
            "-- 뼈 기준 자세 대비 회전(Bone.Transform, 사원수 x,y,z,w)으로 옮긴 것. 재생: Shared/AnimalClips.luau\n"
            "return " + lua(data) + "\n")
    OUT.write_text(body)
    print("VIBE_ANIMAL_CLIPS=" + json.dumps({"species": sorted(data), "clips": sum(len(c) for c in data.values()),
                                              "bytes": len(body), "skipped": skipped}, ensure_ascii=False))


if __name__ == "__main__":
    sys.exit(main())
