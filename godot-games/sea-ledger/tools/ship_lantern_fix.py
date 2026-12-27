#!/usr/bin/env python3
"""고물등이 뱃전 밖 허공에 떠 있던 캐러벨 모형 고치기(오너 2026-12-27 "배 이후 뭔가 이상한데").
고물 좌우 등 둘을 뱃전 안쪽 갑판으로 옮기고 크기를 줄인다. 한 번 고친 파일에는 다시 하지 않는다."""
import json, struct, sys
import numpy as np
P = "assets/ships/caravel.glb"
b = bytearray(open(P, "rb").read())
n = struct.unpack("<I", b[12:16])[0]
j = json.loads(b[20:20 + n])
if j["asset"].get("extras", {}).get("lantern_fix"): sys.exit("이미 고침")
off = 20 + n + 8
moved = 0
for m in j["meshes"]:
    if not any(k in m["name"] for k in ("fittings_iron", "fittings_window", "fittings_gold")): continue
    for p in m["primitives"]:
        a = j["accessors"][p["attributes"]["POSITION"]]
        v = j["bufferViews"][a["bufferView"]]
        st = v.get("byteStride", 12)
        o = off + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        x = np.array([struct.unpack_from("<3f", b, o + i * st) for i in range(a["count"])])
        k = (x[:, 0] < -14.5) & (abs(x[:, 2]) > 2.6) & (x[:, 1] > 1.5)
        s = np.sign(x[k, 2])
        c = np.stack([np.full(k.sum(), -15.84), np.full(k.sum(), 2.1), 3.63 * s], 1)
        t = np.stack([np.full(k.sum(), -14.7), np.full(k.sum(), 1.3), 2.45 * s], 1)
        x[k] = t + (x[k] - c) * 0.62
        moved += int(k.sum())
        for i in range(a["count"]): struct.pack_into("<3f", b, o + i * st, *x[i])
        a["min"], a["max"] = [float(np.float32(q)) for q in x.min(0)], [float(np.float32(q)) for q in x.max(0)]
j["asset"].setdefault("extras", {})["lantern_fix"] = 1
q = json.dumps(j, separators=(",", ":"), ensure_ascii=False).encode()
q += b" " * (-len(q) % 4)
r = b[:12] + struct.pack("<I", len(q)) + b"JSON" + q + b[20 + n:]
struct.pack_into("<I", r, 8, len(r))
open(P, "wb").write(r)
print("옮긴 꼭짓점", moved)
