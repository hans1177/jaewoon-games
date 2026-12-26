#!/usr/bin/env python3
"""GLB 제작 도우미 (바이브 엔진 v8 · 2026-11-29 오너: "렌더링이나 리깅 메쉬 등등 제작에 도움되는 엔진 코드 … 모두 적용").

드롭박스에 올리기 전(또는 올린 뒤) GLB 하나를 숫자로 보고, 고칠 수 있는 건 고친다. 게임 코드는 안 건드린다.
외부 라이브러리 없이 GLB 를 직접 읽고 쓴다(numpy 필요).

  inspect <glb> [--kind Monsters] [--json]   검사표: 폴리곤·재질·텍스처(크기·256색·색 빠짐)·크기·원점·긴 축,
                                               메쉬 고장(뒤집힌 면·구멍·겹친 점·떠 있는 조각·찌그러진 면),
                                               리그(뼈 수·표준 뼈·안 묶인 점·4개 넘게 묶인 점), 애니(표준 이름·길이·
                                               공격 예고 0.45초·걷기 발 미끄럼·관절 반대로 꺾임), 휴대폰 무게
  fix <glb> -o <out> [--kind K] [--yaw 90|180|270] [--height 스터드] [--tex 1024]
                                               원점을 발밑 가운데로(감싸는 뿌리 노드 추가, 메쉬 안 바꿈)·정면 돌리기·
                                               크기 맞추기·큰 텍스처 줄이기
  repair-backdrop-orphans <glb> -o <새후보.glb> --expected-sha256 <해시>
                                               확정된 경관 중복 부모만 로컬 가공(원본·등록·승인 유지)
  mobile <glb> -o <out> [--ratio 0.5] [--skin-safe] [--skin-texture-size 256|512] [--learning-root <기존 학습 저장소>]  휴대폰판: 동일 스킨 정점 병합 또는 텍스처만 경량화
  rename-bones <glb> -o <out> [--to r15|animal]  무료 원본(KayKit·Mixamo·Kenney) 뼈 이름 → 표준 이름(이름만)
  rig <glb> -o <후보.glb> --game <게임폴더> --skeleton <json>  승인 정적 메시의 범용 관절·스킨 가중치 제작
  refine <glb> -o <후보.glb> --game <게임폴더> [--materials 0:steel,1:leather] [--size 256] [--passes 3] [--smooth 0.15] [--sculpt <json>] [--subdivide 1|2] [--preserve-textures] [--project-animal-review]
                                               승인 원본의 미완성 재질만 UV·색·노멀·거칠기·금속성 보완, 원본/등록 보호
  budget <폴더|glb ...>                        종류별 폴리곤·텍스처 메모리 합계 vs 예산
  budget --resident <몸체.glb> <착용물.glb ...>  실제 선택한 주민 구성 전체 40000 삼각형 검사(반복 착용은 반복 입력)
  budget --resident-profiles <게임폴더>        기본 주민 착용표 정적 합산(동적 착용·R15 기본 리그 제외)
종료 코드: inspect 는 '실패'(읽기 불가·뼈에 안 묶인 점)가 있으면 1(경고만이면 0)
"""
import io
import hashlib
from pathlib import Path
import warnings
warnings.filterwarnings("ignore", category=UserWarning)
import json
import math
import os
import re
import struct
import sys

try:
    import numpy as np
except ImportError:  # pragma: no cover
    np = None

HERE = os.path.dirname(os.path.abspath(__file__))
STUD_M = 0.28  # docs/discoveries/ANIMAL_RIG_MOTION.md: 1스터드 ≈ 0.28m

# 종류별 예산(폴리곤=삼각형). Monsters/Animals 는 지시서 숫자(1~3천), 나머지는 임시 기준(보고용)
BUDGET = {
    "Animals": {"tris": 3000, "tex": 1024, "bones": 50, "sure": True},
    "Monsters": {"tris": 3000, "tex": 2048, "bones": 50, "sure": True},
    # 단품 8천 제한 폐지: 주민 전체 권장량을 단품 검사에서 참고만 한다.
    "People": {"tris": 30000, "tex": 1024, "bones": 60, "sure": False},
    "Naval": {"tris": 20000, "tex": 2048, "bones": 0, "sure": False},
    "Relics": {"tris": 1500, "tex": 512, "bones": 0, "sure": False},
    "Cargo": {"tris": 1500, "tex": 512, "bones": 0, "sure": False},
    "Town": {"tris": 12000, "tex": 1024, "bones": 0, "sure": False},
    "Terrain": {"tris": 20000, "tex": 2048, "bones": 0, "sure": False},
}
DEFAULT_BUDGET = {"tris": 10000, "tex": 1024, "bones": 50, "sure": False}
# OUTFIT_SPEC.md 7절: 단일 People 자산이 아니라 몸체와 착용물 전체의 주민 예산.
RESIDENT_TRI_RECOMMENDED = 30000
RESIDENT_TRI_BUDGET = 40000

# 표준 뼈(ANIMAL_RIG_MOTION 1절) — DevChecks.luau RIG_NEED 와 같은 목록
RIG_NEED = {
    "QUAD": ["Root", "Hips", "Spine1", "Neck1", "Head", "FrontLeg_L", "FrontLeg_R", "BackLeg_L", "BackLeg_R"],
    "BIRD": ["Root", "Hips", "Spine1", "Neck1", "Head", "Beak", "Wing_L", "Wing_R", "Leg_L", "Leg_R"],
    "SWIM": ["Root", "Body1", "Head", "Tail1", "TailFin"],
    "SERPENT": ["Root", "Body1", "Body6", "Body12", "Neck", "Head", "Jaw"],
    "ARTHRO": ["Root", "Thorax", "Head", "Abdomen1", "Leg1_L", "Leg1_R"],
    "PRIMATE": ["LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg"],
}
ANIM_NEED = ["Idle", "Walk", "Attack", "Hit", "Death"]

COMP = {5120: ("b", 1), 5121: ("B", 1), 5122: ("h", 2), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
NP = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}


# ───────────────────────── 읽기·쓰기 ─────────────────────────
class Glb:
    def __init__(self, raw: bytes):
        if raw[:4] != b"glTF":
            raise ValueError("GLB 머리(glTF) 아님")
        total = struct.unpack("<I", raw[8:12])[0]
        off, self.json, self.bin = 12, None, b""
        while off < min(total, len(raw)):
            ln, typ = struct.unpack("<II", raw[off:off + 8])
            data = raw[off + 8:off + 8 + ln]
            if typ == 0x4E4F534A:
                self.json = json.loads(data.decode("utf-8").rstrip(" \0"))
            elif typ == 0x004E4942:
                self.bin = bytes(data)
            off += 8 + ln
        if self.json is None:
            raise ValueError("JSON 덩어리 없음")
        self.j = self.json

    @classmethod
    def load(cls, path):
        return cls(open(path, "rb").read())

    def view_bytes(self, vi):
        v = self.j["bufferViews"][vi]
        o = v.get("byteOffset", 0)
        return self.bin[o:o + v["byteLength"]]

    def accessor(self, ai):
        a = self.j["accessors"][ai]
        n, comps = a["count"], NCOMP[a["type"]]
        dt = np.dtype(NP[a["componentType"]])
        if "bufferView" not in a:
            out = np.zeros((n, comps), dtype=np.float32)
        else:
            v = self.j["bufferViews"][a["bufferView"]]
            base = v.get("byteOffset", 0) + a.get("byteOffset", 0)
            stride = v.get("byteStride") or dt.itemsize * comps
            if stride == dt.itemsize * comps:
                out = np.frombuffer(self.bin, dtype=dt, count=n * comps, offset=base).reshape(n, comps)
            else:
                rows = [np.frombuffer(self.bin, dtype=dt, count=comps, offset=base + i * stride) for i in range(n)]
                out = np.array(rows).reshape(n, comps)
        out = out.astype(np.float64)
        if a.get("normalized"):
            mx = {5120: 127, 5121: 255, 5122: 32767, 5123: 65535}.get(a["componentType"], 1)
            out = np.maximum(out / mx, -1.0)
        return out if comps > 1 else out[:, 0]

    def repair_animation_time_bounds(self):
        """애니메이션 SCALAR 시간 경계의 배열 표기만 복구; 실제 버퍼 값은 보존한다."""
        fields = []
        if np is None or len(self.j.get("buffers", [])) != 1 or self.j["buffers"][0].get("byteLength") != len(self.bin):
            return fields
        inputs = {s["input"] for anim in self.j.get("animations", [])
                  for s in anim.get("samplers", []) if type(s.get("input")) is int}
        accessors = self.j.get("accessors", [])
        for i in sorted(inputs):
            if not 0 <= i < len(accessors):
                continue
            a = accessors[i]
            keys = [key for key in ("min", "max") if type(a.get(key)) in (int, float)]
            if (not keys or a.get("type") != "SCALAR" or a.get("componentType") != 5126
                    or a.get("normalized") or a.get("sparse") or a.get("extensions")
                    or type(a.get("count")) is not int or not 1 <= a["count"] <= 100000
                    or type(a.get("bufferView")) is not int
                    or not 0 <= a["bufferView"] < len(self.j.get("bufferViews", []))):
                continue
            view = self.j["bufferViews"][a["bufferView"]]
            base = view.get("byteOffset", 0) + a.get("byteOffset", 0)
            stride = view.get("byteStride", 4)
            end = base + (a["count"]-1)*stride + 4
            if (view.get("buffer") != 0 or stride < 4 or stride % 4 or base < view.get("byteOffset", 0)
                    or end > min(len(self.bin), view.get("byteOffset", 0) + view["byteLength"])):
                continue
            values = self.accessor(i)
            if not np.isfinite(values).all() or np.any(np.diff(values) <= 0) or values[0] < 0:
                continue
            # 관찰된 숫자가 실제 시간의 최솟값/최댓값일 때만 표기 오류로 간주한다.
            for key in keys:
                value = a[key]
                measured = float(values[0] if key == "min" else values[-1])
                if math.isfinite(value) and math.isclose(measured, value, rel_tol=1e-7, abs_tol=1e-7):
                    a[key] = [value]
                    fields.append({"accessor": i, "field": key})
        return fields

    def to_bytes(self):
        js = json.dumps(self.j, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        js += b" " * ((4 - len(js) % 4) % 4)
        bn = self.bin + b"\0" * ((4 - len(self.bin) % 4) % 4)
        if self.j.get("buffers"):
            self.j["buffers"][0]["byteLength"] = len(self.bin)
            js = json.dumps(self.j, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
            js += b" " * ((4 - len(js) % 4) % 4)
        body = struct.pack("<II", len(js), 0x4E4F534A) + js
        if bn:
            body += struct.pack("<II", len(bn), 0x004E4942) + bn
        return b"glTF" + struct.pack("<II", 2, 12 + len(body)) + body

    def repack(self, replace=None):
        """bufferView 내용을 바꾸고(replace={view: bytes}) BIN 을 다시 이어 붙인다(4바이트 정렬)."""
        replace = replace or {}
        out = bytearray()
        for i, v in enumerate(self.j.get("bufferViews", [])):
            data = replace.get(i, self.view_bytes(i))
            while len(out) % 4:
                out += b"\0"
            v["byteOffset"] = len(out)
            v["byteLength"] = len(data)
            v["buffer"] = 0
            out += data
        self.bin = bytes(out)
        if self.j.get("buffers"):
            self.j["buffers"] = [{"byteLength": len(self.bin)}]

    def compact(self):
        """참조 없는 accessor/뷰만 제거한다. 사용 중인 바이트는 하나도 바꾸지 않는다.
        확장 형식의 숨은 참조는 추측하지 않고 그대로 보존한다."""
        j = json.loads(json.dumps(self.j))
        allowed = {"KHR_mesh_quantization"}
        if set(j.get("extensionsUsed", [])) - allowed or set(j.get("extensionsRequired", [])) - allowed:
            return False
        def has_extension(obj):
            if isinstance(obj, dict):
                return bool(obj.get("extensions")) or any(has_extension(v) for k, v in obj.items() if k != "extras")
            if isinstance(obj, list):
                return any(has_extension(v) for v in obj)
            return False
        if has_extension(j) or len(j.get("buffers", [])) != 1 or "uri" in j["buffers"][0]:
            return False
        accessors = j.get("accessors", [])
        views = j.get("bufferViews", [])
        refs = []
        for mesh in j.get("meshes", []):
            for p in mesh.get("primitives", []):
                refs.extend((p["attributes"], k) for k in p["attributes"])
                if "indices" in p:
                    refs.append((p, "indices"))
                for target in p.get("targets", []):
                    refs.extend((target, k) for k in target)
        for skin in j.get("skins", []):
            if "inverseBindMatrices" in skin:
                refs.append((skin, "inverseBindMatrices"))
        for anim in j.get("animations", []):
            for sampler in anim.get("samplers", []):
                refs.extend((sampler, k) for k in ("input", "output"))
        def remap(items, pointers):
            ids = sorted({o[k] for o, k in pointers})
            if any(type(i) is not int or i < 0 or i >= len(items) for i in ids):
                raise ValueError("GLB 참조 범위 오류")
            index = {old: new for new, old in enumerate(ids)}
            for o, k in pointers:
                o[k] = index[o[k]]
            return ids, [items[i] for i in ids]
        keep_a, new_a = remap(accessors, refs)
        vr = []
        for a in new_a:
            if "bufferView" in a:
                vr.append((a, "bufferView"))
            if "sparse" in a:
                vr.extend((a["sparse"][k], "bufferView") for k in ("indices", "values"))
        for im in j.get("images", []):
            if "bufferView" in im:
                vr.append((im, "bufferView"))
        keep_v, new_v = remap(views, vr)
        # 모든 참조 뷰의 길이·버퍼·원본 바이트를 검증하며 재정렬한다.
        data = bytearray()
        for old, view in zip(keep_v, new_v):
            offset, length = view.get("byteOffset", 0), view["byteLength"]
            if view.get("buffer") != 0 or offset < 0 or length <= 0 or offset + length > min(len(self.bin), j["buffers"][0]["byteLength"]):
                raise ValueError("GLB 버퍼 범위 오류")
            raw = self.view_bytes(old)
            data.extend(b"\0" * ((-len(data)) % 4))
            view["byteOffset"] = len(data)
            data.extend(raw)
            if data[view["byteOffset"]:view["byteOffset"] + length] != raw:
                raise ValueError("참조 데이터 변경")
        j["accessors"], j["bufferViews"] = new_a, new_v
        j["buffers"][0]["byteLength"] = len(data)
        self.j = self.json = j
        self.bin = bytes(data)
        return True

    def add_view(self, data: bytes, target=None):
        while len(self.bin) % 4:
            self.bin += b"\0"
        v = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)}
        if target:
            v["target"] = target
        self.bin += data
        self.j.setdefault("bufferViews", []).append(v)
        if not self.j.get("buffers"):
            self.j["buffers"] = [{"byteLength": 0}]
        self.j["buffers"][0]["byteLength"] = len(self.bin)
        return len(self.j["bufferViews"]) - 1

    def add_accessor(self, arr, comp, typ, target=None, minmax=False):
        arr = np.ascontiguousarray(arr.astype(np.dtype(NP[comp])))
        vi = self.add_view(arr.tobytes(), target)
        a = {"bufferView": vi, "componentType": comp, "count": int(arr.shape[0]), "type": typ}
        if minmax:
            flat = arr.reshape(arr.shape[0], -1)
            a["min"] = [float(x) for x in flat.min(axis=0)]
            a["max"] = [float(x) for x in flat.max(axis=0)]
        self.j.setdefault("accessors", []).append(a)
        return len(self.j["accessors"]) - 1


# ───────────────────────── 수학 ─────────────────────────
def quat_mat(q):
    x, y, z, w = q
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
    ])


def trs(t=None, r=None, s=None):
    m = np.eye(4)
    rot = quat_mat(r if r is not None else (0, 0, 0, 1))
    sc = np.array(s if s is not None else (1, 1, 1), dtype=float)
    m[:3, :3] = rot * sc
    m[:3, 3] = t if t is not None else (0, 0, 0)
    return m


def node_local(n, pose=None):
    if pose is not None:
        return trs(pose.get("translation", n.get("translation")), pose.get("rotation", n.get("rotation")), pose.get("scale", n.get("scale")))
    if "matrix" in n:
        return np.array(n["matrix"], dtype=float).reshape(4, 4).T
    return trs(n.get("translation"), n.get("rotation"), n.get("scale"))


def slerp(a, b, t):
    a, b = np.array(a, float), np.array(b, float)
    d = float(np.dot(a, b))
    if d < 0:
        b, d = -b, -d
    if d > 0.9995:
        r = a + t * (b - a)
        return r / np.linalg.norm(r)
    th = math.acos(d)
    return (math.sin((1 - t) * th) * a + math.sin(t * th) * b) / math.sin(th)


class Scene:
    def __init__(self, g: Glb):
        self.g = g
        j = g.j
        self.nodes = j.get("nodes", [])
        self.parent = {}
        for i, n in enumerate(self.nodes):
            for c in n.get("children", []):
                self.parent[c] = i
        sc = j.get("scenes", [{}])[j.get("scene", 0)] if j.get("scenes") else {"nodes": [i for i in range(len(self.nodes)) if i not in self.parent]}
        self.roots = sc.get("nodes", [])

    def world(self, pose=None):
        W = {}

        def walk(i, pm):
            p = pose.get(i) if pose else None
            m = pm @ node_local(self.nodes[i], p)
            W[i] = m
            for c in self.nodes[i].get("children", []):
                walk(c, m)
        for r in self.roots:
            walk(r, np.eye(4))
        return W

    def sample(self, anim, t):
        """애니메이션 시각 t 의 노드별 TRS."""
        pose = {}
        for ch in anim.get("channels", []):
            tgt = ch["target"]
            if "node" not in tgt or tgt.get("path") not in ("translation", "rotation", "scale"):
                continue
            s = anim["samplers"][ch["sampler"]]
            times = self.g.accessor(s["input"])
            vals = self.g.accessor(s["output"])
            if s.get("interpolation") == "CUBICSPLINE":
                vals = vals[1::3]
            if len(times) == 0:
                continue
            k = int(np.searchsorted(times, t, side="right")) - 1
            if k < 0:
                v = vals[0]
            elif k >= len(times) - 1:
                v = vals[-1]
            else:
                f = (t - times[k]) / max(1e-9, times[k + 1] - times[k])
                if s.get("interpolation") == "STEP":
                    v = vals[k]
                elif tgt["path"] == "rotation":
                    v = slerp(vals[k], vals[k + 1], f)
                else:
                    v = vals[k] + (vals[k + 1] - vals[k]) * f
            pose.setdefault(tgt["node"], {})[tgt["path"]] = list(np.atleast_1d(v))
        return pose

    def duration(self, anim):
        d = 0.0
        for s in anim.get("samplers", []):
            a = self.g.j["accessors"][s["input"]]
            if a.get("max"):
                d = max(d, float(a["max"][0]))
            else:
                d = max(d, float(self.g.accessor(s["input"]).max()))
        return d


# ───────────────────────── 검사 ─────────────────────────
def mesh_world_geometry(g: Glb, sc: Scene):
    """모든 삼각형을 월드 좌표로(뼈 있는 메쉬는 기본 자세로)."""
    W = sc.world()
    verts, faces, prims = [], [], []
    base = 0
    for ni, n in enumerate(sc.nodes):
        if "mesh" not in n or ni not in W:
            continue
        m = W[ni]
        for pi, p in enumerate(g.j["meshes"][n["mesh"]].get("primitives", [])):
            if p.get("mode", 4) != 4 or "POSITION" not in p.get("attributes", {}):
                continue
            pos = g.accessor(p["attributes"]["POSITION"])
            idx = g.accessor(p["indices"]).astype(np.int64) if "indices" in p else np.arange(len(pos))
            tri = idx[: len(idx) // 3 * 3].reshape(-1, 3)
            wp = (np.c_[pos, np.ones(len(pos))] @ m.T)[:, :3]
            verts.append(wp)
            faces.append(tri + base)
            prims.append({"node": ni, "mesh": n["mesh"], "prim": pi, "count": len(tri), "skinned": "JOINTS_0" in p["attributes"], "p": p})
            base += len(pos)
    if not verts:
        return np.zeros((0, 3)), np.zeros((0, 3), dtype=np.int64), prims
    return np.vstack(verts), np.vstack(faces), prims


def mesh_faults(V, F):
    out = {}
    if len(F) == 0:
        return {"tris": 0}
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    cross = np.cross(b - a, c - a)
    area = np.linalg.norm(cross, axis=1) * 0.5
    scale = max(1e-9, float(np.linalg.norm(V.max(0) - V.min(0))))
    out["degenerate"] = int((area < (scale * 1e-5) ** 2).sum())
    # 같은 자리 점 묶기(용접): 크기의 1e-5 격자
    q = np.round(V / (scale * 1e-5)).astype(np.int64)
    _, weld = np.unique(q, axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    out["dupVerts"] = int(len(V) - weld.max() - 1) if len(V) else 0
    WF = weld[F]
    # 가장자리(구멍): 한 삼각형에만 쓰인 변
    e = np.sort(np.vstack([WF[:, [0, 1]], WF[:, [1, 2]], WF[:, [2, 0]]]), axis=1)
    _, cnt = np.unique(e, axis=0, return_counts=True)
    out["openEdges"] = int((cnt == 1).sum())
    out["nonManifold"] = int((cnt > 2).sum())
    # 뒤집힌 면: 이웃과 방향이 반대인 변(같은 변을 같은 방향으로 두 번 쓰면 한쪽이 뒤집힘)
    de = np.vstack([WF[:, [0, 1]], WF[:, [1, 2]], WF[:, [2, 0]]])
    _, dcnt = np.unique(de, axis=0, return_counts=True)
    out["flippedEdges"] = int((dcnt > 1).sum())
    # 떠 있는 조각: 용접된 점으로 이은 덩어리
    parent = np.arange(weld.max() + 1)

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x
    for t in WF:
        r0, r1, r2 = find(t[0]), find(t[1]), find(t[2])
        parent[r1] = r0
        parent[find(r2)] = r0
    roots = np.array([find(x) for x in WF[:, 0]])
    ids, sizes = np.unique(roots, return_counts=True)
    out["pieces"] = int(len(ids))
    main = ids[np.argmax(sizes)]
    lo, hi = V.min(0), V.max(0)
    tiny_far = 0
    for rid, sz in zip(ids, sizes):
        if rid == main or sz > max(4, len(F) * 0.01):
            continue
        cen = V[F[roots == rid].reshape(-1)].mean(0)
        mv = V[F[roots == main].reshape(-1)]
        gap = float(np.min(np.linalg.norm(mv - cen, axis=1)))
        if gap > scale * 0.05:
            tiny_far += 1
    out["floatingBits"] = tiny_far
    return out


def textures(g: Glb):
    out = []
    try:
        from PIL import Image
    except ImportError:
        return out
    sys.path.insert(0, HERE)
    try:
        from asset_color_check import color_problem
    except Exception:
        color_problem = None
    for i, im in enumerate(g.j.get("images", [])):
        if "bufferView" not in im:
            out.append({"i": i, "name": im.get("name") or im.get("uri"), "external": True})
            continue
        data = g.view_bytes(im["bufferView"])
        rec = {"i": i, "name": im.get("name") or f"image{i}", "bytes": len(data), "mime": im.get("mimeType")}
        try:
            pic = Image.open(io.BytesIO(data))
            rec["w"], rec["h"], rec["mode"] = pic.size[0], pic.size[1], pic.mode
            small = pic.convert("RGB").resize((64, 64))
            px = np.asarray(small, dtype=np.float64) / 255.0
            rec["bright"] = round(float(px.mean()), 3)
            mx, mn = px.max(axis=2), px.min(axis=2)
            rec["sat"] = round(float(((mx - mn) / np.maximum(mx, 1e-6)).mean()), 3)
            rec["palette"] = pic.mode == "P"
            if color_problem:
                tmp = os.path.join(os.environ.get("TMPDIR", "/tmp"), f"_glbtex_{os.getpid()}_{i}.png")
                pic.save(tmp)
                try:
                    rec["colorProblem"] = color_problem(tmp)
                except Exception:
                    rec["colorProblem"] = None
                finally:
                    os.remove(tmp)
        except Exception as e:
            rec["error"] = str(e)[:80]
        out.append(rec)
    return out


def bone_names_info(g: Glb, sc: Scene):
    skins = g.j.get("skins", [])
    joints = sorted({j for s in skins for j in s.get("joints", [])})
    names = [sc.nodes[j].get("name", f"node{j}") for j in joints]
    has = set()
    for n in names:
        has.add(n)
        m = re.match(r"^([A-Za-z]+\d*_[LR])", n) or re.match(r"^([A-Za-z]+\d*)", n)
        if m:
            has.add(m.group(1))
    kind = "?"
    if "LowerTorso" in has or "UpperTorso" in has:
        kind = "PRIMATE"
    elif "Body12" in has or "Body8" in has:
        kind = "SERPENT"
    elif "TailFin" in has or "Fin_Dorsal" in has:
        kind = "SWIM"
    elif "Thorax" in has:
        kind = "ARTHRO"
    elif "Beak" in has or "Wing_L" in has:
        kind = "BIRD"
    elif "FrontLeg_L" in has or "BackLeg_L" in has:
        kind = "QUAD"
    miss = [b for b in RIG_NEED.get(kind, []) if b not in has]
    return joints, names, kind, miss


def skin_weights(g: Glb, prims):
    unbound, over4, total = 0, 0, 0
    for pr in prims:
        a = pr["p"]["attributes"]
        if "WEIGHTS_0" not in a:
            continue
        w = g.accessor(a["WEIGHTS_0"])
        total += len(w)
        s = w.sum(axis=1)
        unbound += int((s < 1e-4).sum())
        if "WEIGHTS_1" in a:
            w1 = g.accessor(a["WEIGHTS_1"])
            over4 += int(((w1 > 1e-4).sum(axis=1) > 0).sum())
    return {"weightedVerts": total, "unbound": unbound, "over4": over4}


def find_bone(sc, joints, *pats):
    for j in joints:
        n = sc.nodes[j].get("name", "").lower()
        if any(re.search(p, n) for p in pats):
            return j
    return None


def anim_checks(g: Glb, sc: Scene, joints):
    res = []
    anims = g.j.get("animations", [])
    std = {k: [a.get("name", f"anim{i}") for i, a in enumerate(anims) if k.lower() in a.get("name", "").lower()] for k in ANIM_NEED}
    # 팔다리 사슬(위→아래→끝): 아래 뼈 이름에 lower/knee/elbow/forearm/calf/shin 이 들어간 것
    chains = []
    jset = set(joints)
    for j in joints:
        n = sc.nodes[j].get("name", "").lower()
        if re.search(r"lower|knee|elbow|forearm|calf|shin", n) and sc.parent.get(j) in jset:
            kids = [c for c in sc.nodes[j].get("children", []) if c in jset]
            if kids:
                chains.append((sc.parent[j], j, kids[0], sc.nodes[j].get("name", "")))
    for i, a in enumerate(anims):
        name = a.get("name", f"anim{i}")
        dur = sc.duration(a)
        rec = {"name": name, "dur": round(dur, 2)}
        steps = max(8, min(60, int(dur * 30)))
        ts = np.linspace(0, dur, steps) if dur > 0 else np.array([0.0])
        worlds = [sc.world(sc.sample(a, float(t))) for t in ts]
        # 공격 예고: 가장 빨리 움직이는 순간이 0.45초 뒤에 와야 한다(지시서 2절)
        if re.search(r"attack|bite|claw|charge|peck|whip|spit|sting|pinch|chop|slice|stab|punch|kick", name.lower()) and len(ts) > 2:
            ends = [j for j in joints if not any(c in jset for c in sc.nodes[j].get("children", []))] or joints
            P = np.array([[w[j][:3, 3] for j in ends if j in w] for w in worlds])
            if P.size:
                speed = np.linalg.norm(np.diff(P, axis=0), axis=2).max(axis=1) / max(1e-6, ts[1] - ts[0])
                peak = float(ts[1:][int(np.argmax(speed))])
                rec["peakAt"] = round(peak, 2)
                if peak < 0.45:
                    rec["windupShort"] = True
        # 관절 반대로 꺾임: 사슬의 굽힘 방향(외적)이 기본 자세와 반대가 되는 프레임 수
        flips = []
        rest = sc.world()
        for (pj, jj, cj, jn) in chains:
            def bend(w):
                u = w[jj][:3, 3] - w[pj][:3, 3]
                v = w[cj][:3, 3] - w[jj][:3, 3]
                ang = math.degrees(math.acos(max(-1, min(1, float(np.dot(u, v) / max(1e-9, np.linalg.norm(u) * np.linalg.norm(v)))))))
                return np.cross(u, v), ang
            axis0, _ = bend(rest)
            bad = 0
            for w in worlds:
                ax, ang = bend(w)
                if ang > 25 and np.linalg.norm(axis0) > 1e-9 and float(np.dot(ax, axis0)) < 0:
                    bad += 1
            if bad > len(worlds) * 0.2:
                flips.append(jn)
        if flips:
            rec["reversed"] = flips[:4]
        # 걷기 발 미끄럼: 발이 땅에 닿은 동안(가장 낮은 25%) 발 앞뒤 속도가 일정해야 한다 → 흔들림 비율
        if re.search(r"walk|run|gallop|trot", name.lower()) and len(ts) > 4:
            feet = [j for j in joints if re.search(r"foot|toe|ankle|paw", sc.nodes[j].get("name", "").lower())][:4]
            slips, strides = [], []
            for fj in feet:
                P = np.array([w[fj][:3, 3] for w in worlds])
                y = P[:, 1]
                low = y <= y.min() + (y.max() - y.min()) * 0.25
                if low.sum() < 3:
                    continue
                vz = np.gradient(P[:, 2], ts)
                vx = np.gradient(P[:, 0], ts)
                hv = np.hypot(vx, vz)[low]
                strides.append(float(np.ptp(P[low][:, 2])))
                if hv.mean() > 1e-6:
                    slips.append(float(hv.std() / hv.mean()))
            if slips:
                rec["slip"] = round(float(np.mean(slips)), 2)
                if rec["slip"] > 0.6:
                    rec["sliding"] = True
            if strides and dur > 0:
                rec["suggestSpeed"] = round(float(np.mean(strides)) * 2 / dur / STUD_M, 2)
        res.append(rec)
    return std, res


def inspect(path, kind=None):
    raw = open(path, "rb").read()
    g = Glb(raw)
    sc = Scene(g)
    kind = kind or guess_kind(path)
    b = BUDGET.get(kind, DEFAULT_BUDGET)
    V, F, prims = mesh_world_geometry(g, sc)
    rep = {"file": os.path.basename(path), "kind": kind, "bytes": len(raw), "tris": int(len(F)), "verts": int(len(V)),
           "meshes": len(g.j.get("meshes", [])), "materials": len(g.j.get("materials", [])), "fail": [], "warn": []}
    if len(V):
        lo, hi = V.min(0), V.max(0)
        size = hi - lo
        rep["size_m"] = [round(float(x), 3) for x in size]
        rep["size_stud_if_m"] = [round(float(x) / STUD_M, 2) for x in size]
        bottom = np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])
        rep["originOff"] = round(float(np.linalg.norm(bottom)) / max(1e-9, float(np.linalg.norm(size))), 3)
        rep["long"] = "XYZ"[int(np.argmax(size))]
        rep["longH"] = "X" if size[0] > size[2] * 1.15 else ("Z" if size[2] > size[0] * 1.15 else "=")
        if rep["originOff"] > 0.15:
            rep["warn"].append("원점이 발밑 가운데가 아님(fix 로 고침)")
    rep["faults"] = mesh_faults(V, F)
    f = rep["faults"]
    if f.get("floatingBits"):
        rep["warn"].append(f"떠 있는 작은 조각 {f['floatingBits']}개")
    if f.get("flippedEdges", 0) > max(3, rep["tris"] * 0.01):
        rep["warn"].append(f"뒤집힌 면 의심 {f['flippedEdges']}변")
    if f.get("degenerate", 0) > max(5, rep["tris"] * 0.02):
        rep["warn"].append(f"찌그러진 면 {f['degenerate']}개")
    if f.get("dupVerts", 0) > rep["verts"] * 0.5 and rep["verts"] > 100:
        rep["warn"].append(f"겹친 점 많음 {f['dupVerts']}")
    # 폴리곤 예산
    if rep["tris"] > b["tris"] * 3:
        rep["warn"].append(f"폴리곤 {rep['tris']} > 예산 {b['tris']}×3 (휴대폰판 mobile 권장)")
    elif rep["tris"] > b["tris"]:
        rep["warn"].append(f"폴리곤 {rep['tris']} > 예산 {b['tris']}")
    # 텍스처
    rep["textures"] = textures(g)
    texmem = 0
    for t in rep["textures"]:
        if t.get("w"):
            texmem += t["w"] * t["h"] * 4 * 4 // 3
            if max(t["w"], t["h"]) > b["tex"]:
                rep["warn"].append(f"텍스처 {t['name']} {t['w']}px > {b['tex']}(fix --tex 로 줄임)")
            if t.get("palette") or t.get("colorProblem"):
                # READ_FIRST 3-2절 "텍스처는 풀컬러(256색 금지)". 다만 기존 승인 저폴리(KayKit 등) 단색 아틀라스도 색 수가 적어
                # 자동 거부하면 정상 업로드를 막는다 → 경고(사람이 원본인지 확인)
                rep["warn"].append(f"텍스처 {t['name']} 색 수 적음(256색 금지 규칙 확인: {t.get('colorProblem') or '팔레트'})")
            if t.get("bright", 0.5) < 0.06:
                rep["warn"].append(f"텍스처 {t['name']} 너무 어두움")
            if t.get("bright", 0.5) > 0.96 and t.get("sat", 1) < 0.03:
                rep["warn"].append(f"텍스처 {t['name']} 하얗게 빠짐 의심")
    rep["texMemMB"] = round(texmem / 1048576, 2)
    # [모바일 정적 비용] 실제 메시 인스턴스를 포함한 삼각형/프리미티브와
    # 디코딩 가능한 텍스처의 비압축 RGBA 밉맵 추정치만 보고한다.
    # 기존 예산을 유지하며 GPU 드로콜·실측 FPS·실제 메모리 승인으로 사용하지 않는다.
    image_count = len(g.j.get("images", []))
    decoded_count = sum(1 for t in rep["textures"] if t.get("w", 0) > 0 and t.get("h", 0) > 0 and not t.get("error"))
    missing_count = max(0, image_count - decoded_count)
    rep["mobileEstimate"] = {
        "scope": "STATIC_SINGLE_MODEL_ONLY",
        "triangleBudget": b["tris"],
        "triangleBudgetConfirmed": b["sure"],
        "triangleBudgetRatio": round(rep["tris"] / b["tris"], 3),
        "trianglePrimitiveInstances": len(prims),
        "skinnedPrimitiveInstances": sum(1 for p in prims if p["skinned"]),
        "decodedTextureCount": decoded_count,
        "unmeasuredTextureCount": missing_count,
        "estimatedRgbaMipBytes": texmem,
        "textureEstimateComplete": missing_count == 0,
        "runtimeVerified": False,
    }
    if missing_count:
        rep["warn"].append(f"텍스처 {missing_count}장 메모리 미측정 — 모바일 비용 확정 불가")

    # 색 빠짐: 텍스처 없는 재질이 흰색이면(배 색 흰색 빠짐과 같은 종류)
    white = []
    for mi, m in enumerate(g.j.get("materials", [])):
        pbr = m.get("pbrMetallicRoughness", {})
        col = pbr.get("baseColorFactor", [1, 1, 1, 1])
        if "baseColorTexture" not in pbr and min(col[:3]) > 0.97:
            white.append(m.get("name", f"mat{mi}"))
    if white and len(white) >= max(1, rep["materials"] // 2):
        rep["warn"].append(f"색 없는 흰 재질 {len(white)}개({', '.join(white[:4])}) — 원래 색이 빠졌는지 확인")
    # 리그
    joints, names, rig, miss = bone_names_info(g, sc)
    rep["bones"] = len(joints)
    if joints:
        rep["rig"] = rig
        rep["rigMissing"] = miss
        if len(joints) > (b["bones"] or 50):
            rep["warn"].append(f"뼈 {len(joints)}개 > {b['bones'] or 50}")
        if rig == "?":
            rep["warn"].append("뼈 이름이 표준이 아님(rename-bones 로 바꿈)")
        elif miss:
            rep["warn"].append(f"표준 뼈 빠짐: {', '.join(miss[:5])}")
        rep["weights"] = skin_weights(g, prims)
        if rep["weights"]["unbound"]:
            rep["fail"].append(f"뼈에 안 묶인 점 {rep['weights']['unbound']}개(움직일 때 그 자리에 남음)")
        if rep["weights"]["over4"]:
            rep["warn"].append(f"한 점에 뼈 4개 넘게 묶임 {rep['weights']['over4']}개(Roblox 는 4개까지)")
    # 애니
    std, anims = anim_checks(g, sc, joints) if g.j.get("animations") else ({}, [])
    rep["anims"] = anims
    rep["animStd"] = {k: v[:3] for k, v in std.items()}
    if joints and kind in ("Monsters", "Animals"):
        lack = [k for k, v in std.items() if not v]
        if lack:
            rep["warn"].append(f"필수 애니 이름 없음: {', '.join(lack)}")
    for a in anims:
        if a.get("windupShort"):
            rep["warn"].append(f"애니 {a['name']}: 예고 짧음(가장 빠른 순간 {a['peakAt']}초 < 0.45)")
        if a.get("reversed"):
            rep["warn"].append(f"애니 {a['name']}: 관절 반대로 꺾임 {', '.join(a['reversed'])}")
        if a.get("sliding"):
            rep["warn"].append(f"애니 {a['name']}: 발 미끄럼(흔들림 {a['slip']})")
    # [품질 개선 방향] 기존 검사 수치에서 조치 후보만 산출한다.
    # 자동 가공·원본 쓰기·등록 승격은 하지 않는다.
    improvements = []
    if rep["fail"]:
        improvements.append({"priority": "BLOCKER", "action": "REPAIR_MESH_OR_SKIN", "reason": "기존 실패 원인 복구 후 재검사"})
    if f.get("flippedEdges", 0) > max(3, rep["tris"] * 0.01) or f.get("degenerate", 0) > max(5, rep["tris"] * 0.02) or f.get("floatingBits"):
        improvements.append({"priority": "REVIEW", "action": "REVIEW_GEOMETRY", "reason": "면 방향·찌그러진 면·분리 조각 확인"})
    if rep.get("originOff", 0) > 0.15:
        improvements.append({"priority": "REVIEW", "action": "FIX_ORIGIN_CANDIDATE", "reason": "기존 fix 후보에서 발밑 원점 확인"})
    if joints and (rig == "?" or miss or rep.get("weights", {}).get("over4")):
        improvements.append({"priority": "REVIEW", "action": "REVIEW_RIG", "reason": "리그 표준 및 스킨 연결 보존"})
    if rep["tris"] > b["tris"]:
        skin_or_morph = bool(joints) or any("skin" in n for n in g.j.get("nodes", [])) or any(
            p.get("targets") for mesh in g.j.get("meshes", []) for p in mesh.get("primitives", []))
        improvements.append({"priority": "OPTIMIZE", "action": "REVIEW_PROTECTED_GEOMETRY" if skin_or_morph else "MOBILE_STATIC_CANDIDATE",
                             "reason": f"삼각형 {rep['tris']}/{b['tris']} — 보호 구조 유지 및 전후 비교"})
    if any(max(t.get("w", 0), t.get("h", 0)) > b["tex"] for t in rep["textures"]):
        improvements.append({"priority": "OPTIMIZE", "action": "TEXTURE_SIZE_CANDIDATE", "reason": f"기존 텍스처 예산 {b['tex']}px 대비 전후 시각 비교"})
    if any(t.get("palette") or t.get("colorProblem") or t.get("bright", 0.5) < 0.06 for t in rep["textures"]) or white:
        improvements.append({"priority": "REVIEW", "action": "REVIEW_ORIGINAL_MATERIAL", "reason": "원본 색·재질 증빙 확인, 임의 재색칠 금지"})
    if any(a.get("windupShort") or a.get("reversed") or a.get("sliding") for a in anims):
        improvements.append({"priority": "REVIEW", "action": "REVIEW_ANIMATION", "reason": "예고·관절·접지 모션 재검사"})
    rep["improvementPlan"] = {"actions": improvements, "sourceWrite": False,
                              "runtimeVerified": False, "requiresExistingVisualFitReview": True}
    rep["markers"] = "glTF 에는 키프레임 표시(Step·Hit)가 저장되지 않음 → Roblox 애니 편집기에서 넣기"
    return rep


def guess_kind(path):
    p = path.replace("\\", "/").lower()
    for k in BUDGET:
        if f"/{k.lower()}/" in p:
            return k
    return None


def show(rep):
    L = [f"## {rep['file']} ({rep.get('kind') or '종류 모름'})",
         f"- 삼각형 {rep['tris']} · 점 {rep['verts']} · 재질 {rep['materials']} · 텍스처 {len(rep['textures'])}장 {rep['texMemMB']}MB · 뼈 {rep['bones']}",
         f"- 크기 {rep.get('size_m')}m (스터드 {rep.get('size_stud_if_m')}) · 긴 축 {rep.get('long')} · 원점 치우침 {rep.get('originOff')}",
         f"- 메쉬: 조각 {rep['faults'].get('pieces')} · 구멍 변 {rep['faults'].get('openEdges')} · 뒤집힘 의심 {rep['faults'].get('flippedEdges')} · 겹친 점 {rep['faults'].get('dupVerts')}"]
    if rep.get("mobileEstimate"):
        mobile_cost = rep["mobileEstimate"]
        L.append(f"- 모바일 정적 추정: 삼각형 예산 비율 {mobile_cost['triangleBudgetRatio']:.2f}배 · 삼각형 프리미티브 인스턴스 {mobile_cost['trianglePrimitiveInstances']} · 미측정 텍스처 {mobile_cost['unmeasuredTextureCount']}장 · 실제 기기 검증 아님")
    if rep.get("rig"):
        L.append(f"- 리그: {rep['rig']} · 빠진 표준 뼈 {rep.get('rigMissing')} · 묶임 {rep.get('weights')}")
    if rep["anims"]:
        L.append("- 애니: " + ", ".join(f"{a['name']}({a['dur']}s)" for a in rep["anims"][:12]) + (" …" if len(rep["anims"]) > 12 else ""))
    for x in rep["fail"]:
        L.append(f"- ❌ {x}")
    # 애니 경고는 종류별로 묶어서(95개 애니면 줄이 너무 길다)
    groups, other = {}, []
    for x in rep["warn"]:
        m = re.match(r"애니 (.+?): (예고 짧음|관절 반대로 꺾임|발 미끄럼)", x)
        if m:
            groups.setdefault(m.group(2), []).append(m.group(1))
        else:
            other.append(x)
    for x in other:
        L.append(f"- ⚠️ {x}")
    for k, names in groups.items():
        L.append(f"- ⚠️ 애니 {k} {len(names)}개: {', '.join(names[:6])}{' …' if len(names) > 6 else ''}")
    if not rep["fail"] and not rep["warn"]:
        L.append("- ✅ 문제 없음")
    for action in rep.get("improvementPlan", {}).get("actions", []):
        L.append(f"- 개선 후보 [{action['priority']}] {action['reason']}")
    return "\n".join(L)


# ───────────────────────── 고치기 ─────────────────────────
def fix(src, out, kind=None, yaw=0, height=None, tex=None):
    g = Glb.load(src)
    sc = Scene(g)
    V, F, _ = mesh_world_geometry(g, sc)
    notes = []
    repaired = g.repair_animation_time_bounds()
    if repaired:
        notes.append(f"애니메이션 시간 경계 배열 {len(repaired)}필드 복구")
    if len(V):
        lo, hi = V.min(0), V.max(0)
        bottom = np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])
        s = 1.0
        if height:
            s = (float(height) * STUD_M) / max(1e-9, float(hi[1] - lo[1]))
            notes.append(f"높이 {height}스터드로 ×{s:.3f}")
        q = [0, math.sin(math.radians(yaw) / 2), 0, math.cos(math.radians(yaw) / 2)]
        rot = quat_mat(q)
        t = -(rot @ (bottom * s))
        wrap = {"name": "MareRoot", "children": list(sc.roots), "translation": [float(x) for x in t], "scale": [s, s, s]}
        if yaw:
            wrap["rotation"] = q
            notes.append(f"정면 {yaw}도 돌림")
        g.j["nodes"].append(wrap)
        idx = len(g.j["nodes"]) - 1
        scn = g.j.setdefault("scenes", [{"nodes": list(sc.roots)}])[g.j.get("scene", 0)]
        scn["nodes"] = [idx]
        notes.append("원점 → 발밑 가운데")
    if tex:
        from PIL import Image
        rep = {}
        for im in g.j.get("images", []):
            if "bufferView" not in im:
                continue
            pic = Image.open(io.BytesIO(g.view_bytes(im["bufferView"])))
            if max(pic.size) > tex:
                k = tex / max(pic.size)
                pic = pic.resize((max(1, int(pic.size[0] * k)), max(1, int(pic.size[1] * k))), Image.LANCZOS)
                buf = io.BytesIO()
                if im.get("mimeType") == "image/jpeg":
                    pic.convert("RGB").save(buf, "JPEG", quality=90)
                else:
                    pic.save(buf, "PNG", optimize=True)
                rep[im["bufferView"]] = buf.getvalue()
        if rep:
            g.repack(rep)
            notes.append(f"텍스처 {len(rep)}장 {tex}px 이하로")
    open(out, "wb").write(g.to_bytes())
    return notes


def mobile(src, out, ratio=0.5, skin_safe=False, skin_texture_size=None, learning_root=None):
    """UV·외곽·부품 보호. 선택형 스킨 경량화는 동일 관절·가중치의 정점만 병합한다."""
    if not 0 < ratio <= 1 or Path(src).resolve() == Path(out).resolve() or (skin_safe and Path(out).exists()):
        raise ValueError("경량화 비율 오류 또는 원본 덮어쓰기 금지")
    original_bytes = Path(src).read_bytes()
    g = Glb(original_bytes)
    if learning_root is not None and skin_texture_size is None:
        raise ValueError("동물 거리별 텍스처 검수에만 학습 장부 사용")
    if skin_texture_size is not None:
        # 동일한 스킨 원본의 거리별 비공개 검수 후보. 원점·메시·UV·모션은 수정하지 않는다.
        from PIL import Image
        root = Path(__file__).resolve().parents[2]
        dst = Path(out).resolve()
        if (not skin_safe or skin_texture_size not in (256, 512) or dst.exists()
                or root in dst.parents or dst.suffix != ".glb" or dst == Path(src).resolve()
                or not g.j.get("skins") or not g.j.get("animations")
                or len(g.j.get("buffers", [])) != 1 or g.j.get("extensionsUsed") or g.j.get("extensionsRequired")):
            raise ValueError("비공개 스킨 텍스처 거리별 후보만 허용")
        images, textures = g.j.get("images", []), g.j.get("textures", [])
        if not images or any(im.get("mimeType") != "image/png" or "bufferView" not in im for im in images):
            raise ValueError("내장 PNG 텍스처만 지원")
        image_views = {im["bufferView"] for im in images}
        if len(image_views) != len(images) or any("sparse" in a or a.get("bufferView") in image_views for a in g.j.get("accessors", [])):
            raise ValueError("공유 또는 희소 원본 버퍼 보호")
        normal_views, color_views = set(), set()
        for mat in g.j.get("materials", []):
            for entry in (mat, mat.get("pbrMetallicRoughness", {})):
                if entry.get("extensions"):
                    raise ValueError("확장 재질 보호")
                for name, info in entry.items():
                    if not name.endswith("Texture") or not isinstance(info, dict):
                        continue
                    tex = textures[info["index"]]
                    if tex.get("extensions") or info.get("extensions") or "source" not in tex:
                        raise ValueError("확장 텍스처 보호")
                    vi = images[tex["source"]]["bufferView"]
                    (normal_views if name == "normalTexture" else color_views).add(vi)
        if not normal_views or normal_views & color_views or image_views != (normal_views | color_views):
            raise ValueError("노멀·색상 지도 역할 분리 필요")
        before_views = [g.view_bytes(i) for i in range(len(g.j.get("bufferViews", [])))]
        if any(v.get("buffer") != 0 or v.get("extensions") or len(before_views[i]) != v["byteLength"]
               for i, v in enumerate(g.j["bufferViews"])):
            raise ValueError("원본 버퍼 범위 오류")
        preserved = json.dumps({k:v for k,v in g.j.items() if k not in ("bufferViews", "buffers")}, sort_keys=True)
        replaced, errors = {}, []
        for im in images:
            vi = im["bufferView"]
            with Image.open(io.BytesIO(before_views[vi])) as pic:
                if pic.mode != "RGB" or pic.size not in ((512,512),(1024,1024)):
                    raise ValueError("검증된 RGB 정사각형 지도만 지원")
                if pic.width <= skin_texture_size:
                    continue
                if vi in normal_views:
                    rgb = np.asarray(pic)
                    vectors = rgb.astype(np.float32) / 127.5 - 1
                    length = np.linalg.norm(vectors, axis=2)
                    valid = (vectors[:,:,2] >= 0) & (length >= .5)
                    if not valid.any() or not np.all(rgb[~valid] == 0):
                        raise ValueError("검은 여백 외 비정상 노멀 보류")
                    vectors = np.where(valid[:,:,None], vectors / np.maximum(length[:,:,None], 1e-9), 0)
                    n = skin_texture_size
                    k = pic.width // n
                    vectors = vectors.reshape(n,k,n,k,3).mean((1,3))
                    length = np.linalg.norm(vectors, axis=2)
                    active = length > 1e-6
                    result = np.zeros((n,n,3), dtype=np.uint8)
                    result[active] = np.rint(np.clip((vectors[active] / length[active,None] + 1)*127.5,0,255)).astype(np.uint8)
                    err = float(np.max(np.abs(np.linalg.norm(result[active].astype(float)/127.5-1,axis=1)-1)))
                    if err > .007:
                        raise ValueError("노멀 단위 길이 복원 오차 초과")
                    errors.append(err)
                    output = Image.fromarray(result, "RGB")
                else:
                    output = pic.resize((skin_texture_size,skin_texture_size), Image.Resampling.BOX)
                buf = io.BytesIO()
                output.save(buf, "PNG", optimize=True)
                replaced[vi] = buf.getvalue()
        if not replaced:
            raise ValueError("실제 축소할 지도 없음")
        g.repack(replaced)
        if (preserved != json.dumps({k:v for k,v in g.j.items() if k not in ("bufferViews", "buffers")}, sort_keys=True)
                or any(g.view_bytes(i) != payload for i,payload in enumerate(before_views) if i not in replaced)):
            raise ValueError("골격·메시·모션 또는 기존 버퍼 변경")
        data = g.to_bytes()
        if len(data) >= len(original_bytes):
            raise ValueError("텍스처 용량 절감 없음")
        # 기존 검증된 경험 장부만 읽는다. 실제 등록·런타임 없이 XP/성공을 기록하지 않는다.
        learning_note = "학습 장부 미지정; 수치 검수 전용"
        if learning_root is not None:
            import subprocess
            memory_root = Path(learning_root).resolve()
            revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=memory_root, text=True).strip()
            if not re.fullmatch(r"[0-9a-f]{40}", revision):
                raise ValueError("학습 장부 판본 오류")
            memory = json.loads(subprocess.check_output(
                ["git", "show", revision + ":.vibe2/experience.json"], cwd=memory_root))
            source_sha = hashlib.sha256(original_bytes).hexdigest()
            candidate_sha = hashlib.sha256(data).hexdigest()
            relevant, rejected = set(), set()
            for record in memory.get("records", []):
                if (not isinstance(record, dict) or record.get("verified") is not True
                        or record.get("reusable") is not True or record.get("gameId") != "mare-essentia"
                        or str(record.get("engine", "")).lower() != "roblox"
                        or record.get("retrievalEligible") is False or record.get("quarantineReason")
                        or record.get("infrastructureFailure") is True):
                    continue
                ident = record.get("id")
                if not isinstance(ident, str) or not re.fullmatch(r"[A-Za-z0-9_.:-]{1,160}", ident):
                    continue
                evidence = {v for v in record.get("evidence", []) if isinstance(v, str)}
                if ("asset-source-sha256:" + source_sha not in evidence
                        or "asset-sha256:" + candidate_sha not in evidence
                        or any(re.fullmatch(r"(?:infrastructure|infra)[ _-]?failure\s*[:=]\s*(?:true|yes|1)", v, re.I) for v in evidence)):
                    continue
                outcome = str(record.get("outcome", "")).upper()
                if outcome == "FAIL" and (record.get("failureCause") or record.get("avoidPatterns")):
                    rejected.add(ident)
                elif outcome == "PASS":
                    # 관련 기록만 표시. 기존 엔진의 클라우드/실사용 성공 판정을 대체하지 않는다.
                    relevant.add(ident)
            if rejected:
                raise ValueError("동일 원본·후보의 검증 실패 재사용 금지: " + ", ".join(sorted(rejected)[:16]))
            learning_note = f"기존 학습 판본 {revision}; 동일 후보 관련 성공 기록 {len(relevant)}건; 새 경험치 미적립"
        with dst.open("xb") as f:
            f.write(data)
        return [f"거리별 비공개 텍스처 후보 {skin_texture_size}px, {len(replaced)}장",
                f"파일 {len(original_bytes)} → {len(data)}바이트, 노멀 최대 오차 {max(errors, default=0):.6f}",
                "모든 비이미지 버퍼와 메시·스킨·애니메이션 보존; 실제 화면 및 등록 미검증", learning_note]
    notes, before, after, protected, reduced = [], 0, 0, 0, 0
    skinned = {n["mesh"] for n in g.j.get("nodes", []) if "mesh" in n and "skin" in n}
    for mi, mesh in enumerate(g.j.get("meshes", [])):
        for pi, p in enumerate(mesh.get("primitives", [])):
            attrs = p.get("attributes", {})
            if p.get("mode", 4) != 4 or "POSITION" not in attrs:
                continue
            count = g.j["accessors"][p["indices"]]["count"] // 3 if "indices" in p else g.j["accessors"][attrs["POSITION"]]["count"] // 3
            before += count
            after += count
            # 모프·접선·특수 속성은 보존. 스킨은 명시 선택한 동일 영향 정점만 허용.
            is_skin = mi in skinned
            allowed = {"POSITION", "NORMAL", "TEXCOORD_0", "TEXCOORD_1", "COLOR_0"}
            if is_skin and skin_safe:
                allowed |= {"JOINTS_0", "WEIGHTS_0"}
            if count < 150 or (is_skin and not skin_safe) or "indices" not in p or p.get("targets") or p.get("extensions") or set(attrs) - allowed:
                continue
            if is_skin:
                if not {"JOINTS_0", "WEIGHTS_0"} <= set(attrs):
                    continue
                ja, wa = (g.j["accessors"][attrs[k]] for k in ("JOINTS_0", "WEIGHTS_0"))
                if (ja["type"] != "VEC4" or ja["componentType"] not in (5121, 5123) or ja.get("normalized")
                        or wa["type"] != "VEC4" or wa["componentType"] not in (5121, 5123, 5126)
                        or (wa["componentType"] != 5126 and not wa.get("normalized"))):
                    continue
            if g.j["accessors"][attrs["POSITION"]]["componentType"] != 5126 or any(g.j["accessors"][ai].get("sparse") for ai in [*attrs.values(), p["indices"]]):
                continue
            values = {k: g.accessor(ai) for k, ai in attrs.items()}
            pos = values["POSITION"]
            if is_skin:
                joints, weights = values["JOINTS_0"], values["WEIGHTS_0"]
                sizes = [len(g.j["skins"][n["skin"]]["joints"]) for n in g.j["nodes"] if n.get("mesh") == mi and "skin" in n]
                if (not sizes or joints.shape != (len(pos), 4) or weights.shape != joints.shape or not np.isfinite(weights).all()
                        or np.any(joints < 0) or np.any(joints >= min(sizes)) or np.any(weights < 0) or np.any(np.abs(weights.sum(axis=1) - 1) > 0.0001)):
                    continue
            tri = g.accessor(p["indices"]).astype(np.int64).reshape(-1, 3)
            if not len(pos) or not all(np.isfinite(v).all() for v in values.values()) or tri.min() < 0 or tri.max() >= len(pos):
                continue
            lo, hi = pos.min(0), pos.max(0)
            size = float(np.linalg.norm(hi - lo))
            if size <= 1e-9:
                continue
            def cross(v, f):
                q = v[f]
                return np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
            old_vec = cross(pos, tri)
            old_area = np.linalg.norm(old_vec, axis=1)
            if np.any(old_area < size * size * 1e-12):
                continue
            unit = old_vec / old_area[:, None]
            edges = {}
            for fi, f in enumerate(tri):
                for u, v in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0])):
                    edges.setdefault(tuple(sorted((int(u), int(v)))), []).append(fi)
            locked = np.zeros(len(pos), dtype=bool)
            components = np.arange(len(pos))
            def find(parent, i):
                while parent[i] != i:
                    parent[i] = parent[parent[i]]
                    i = parent[i]
                return i
            for (u, v), faces in edges.items():
                components[find(components, v)] = find(components, u)
                if len(faces) != 2 or np.dot(unit[faces[0]], unit[faces[1]]) < math.cos(math.radians(35)):
                    locked[[u, v]] = True
            labels = np.array([find(components, i) for i in range(len(pos))])
            face_count = np.bincount(labels[tri[:, 0]], minlength=len(pos))
            locked |= face_count[labels] < 150
            # 같은 위치에서 갈라진 UV·법선·재질 이음은 모두 잠근다.
            _, ids, nums = np.unique(np.round(pos / (size * 1e-6)).astype(np.int64), axis=0, return_inverse=True, return_counts=True)
            locked |= nums[ids.reshape(-1)] > 1
            for axis in range(3):
                if hi[axis] - lo[axis] > size * 1e-6:
                    locked |= (pos[:, axis] <= lo[axis] + size * 1e-7) | (pos[:, axis] >= hi[axis] - size * 1e-7)
            protected += int(locked.sum())
            # 텍스처 있는 원본은 UV 변화량을 0.004 이하로 제한한다. 기존 색·노멀 급변 경계도 보존.
            eligible = []
            for u, v in sorted(edges):
                if locked[u] or locked[v] or np.linalg.norm(pos[u] - pos[v]) > size * 0.012:
                    continue
                if "NORMAL" in values and np.dot(values["NORMAL"][u], values["NORMAL"][v]) < 0.94:
                    continue
                if any(np.max(np.abs(values[k][u] - values[k][v])) > 0.004 for k in ("TEXCOORD_0", "TEXCOORD_1") if k in values):
                    continue
                if "COLOR_0" in values and not np.array_equal(values["COLOR_0"][u], values["COLOR_0"][v]):
                    continue
                if is_skin and (not np.array_equal(joints[u], joints[v]) or not np.array_equal(weights[u], weights[v])):
                    continue
                eligible.append((u, v))
            if not eligible:
                continue
            old_faults = mesh_faults(pos, tri)
            best = None
            cell = size / 400
            for _ in range(16):
                key = np.floor((pos - lo) / cell).astype(np.int64)
                parent = np.arange(len(pos))
                for u, v in eligible:
                    if np.array_equal(key[u], key[v]):
                        parent[find(parent, v)] = find(parent, u)
                roots = np.array([find(parent, i) for i in range(len(pos))])
                _, first, inv = np.unique(roots, return_index=True, return_inverse=True)
                inv = inv.reshape(-1)
                nt = inv[tri]
                keep = (nt[:, 0] != nt[:, 1]) & (nt[:, 1] != nt[:, 2]) & (nt[:, 0] != nt[:, 2])
                faces = nt[keep]
                if 0 < len(faces) < count and (best is None or len(faces) < len(best[1])):
                    candidate = {}
                    n = np.bincount(inv, minlength=len(first)).reshape(-1, 1)
                    for k, arr in values.items():
                        arr = arr.reshape(len(pos), -1)
                        sums = np.zeros((len(first), arr.shape[1]))
                        np.add.at(sums, inv, arr)
                        sub = sums / n
                        if k == "NORMAL":
                            sub /= np.maximum(np.linalg.norm(sub, axis=1, keepdims=True), 1e-9)
                        # 단독 보호 정점과 색상은 원본 값 그대로.
                        sub[n[:, 0] == 1] = arr[first[n[:, 0] == 1]]
                        if k in ("COLOR_0", "JOINTS_0", "WEIGHTS_0"):
                            sub = arr[first]
                        candidate[k] = sub
                    v = candidate["POSITION"]
                    moved = np.linalg.norm(v[inv] - pos, axis=1).max()
                    uv_safe = all(np.max(np.abs(candidate[k][inv] - values[k])) <= 0.00401 for k in ("TEXCOORD_0", "TEXCOORD_1") if k in values)
                    vec = cross(v, faces)
                    area = np.linalg.norm(vec, axis=1)
                    orient = np.sum(vec * old_vec[keep], axis=1) / np.maximum(area * old_area[keep], 1e-30)
                    # 면 중복·뒤집힘·부품 소실·과도한 좌표 이동은 후보 탈락.
                    if moved <= size * 0.01 and uv_safe and np.all(area >= old_area[keep] * 0.1) and np.all(orient >= 0.9) and len(np.unique(np.sort(faces, axis=1), axis=0)) == len(faces):
                        faults = mesh_faults(v, faces)
                        if all(faults.get(k, 0) <= old_faults.get(k, 0) for k in ("degenerate", "openEdges", "nonManifold", "flippedEdges", "floatingBits")) and faults.get("pieces") == old_faults.get("pieces") and np.allclose(v.min(0), lo, rtol=0, atol=size * 1e-7) and np.allclose(v.max(0), hi, rtol=0, atol=size * 1e-7):
                            best = (candidate, faces)
                if best is not None and len(best[1]) <= count * ratio or cell * 1.3 > size / 30:
                    break
                cell *= 1.3
            if best is None:
                continue
            candidate, faces = best
            # 실제 사용되는 정점만 남긴다. 원본 accessor/BIN은 다른 메시 참조 보호를 위해 유지.
            used, remap = np.unique(faces.reshape(-1), return_inverse=True)
            new_attrs = {}
            for k, ai in attrs.items():
                acc = g.j["accessors"][ai]
                comp = acc["componentType"]
                sub = candidate[k][used]
                if acc.get("normalized") and comp != 5126:
                    mx = {5120: 127, 5121: 255, 5122: 32767, 5123: 65535}[comp]
                    sub = np.round(np.clip(sub, -1 if comp in (5120, 5122) else 0, 1) * mx)
                na = g.add_accessor(sub, comp, acc["type"], 34962, minmax=(k == "POSITION"))
                if acc.get("normalized"):
                    g.j["accessors"][na]["normalized"] = True
                new_attrs[k] = na
            p["attributes"] = new_attrs
            p["indices"] = g.add_accessor(remap.reshape(-1), 5125 if len(used) > 65535 else 5123, "SCALAR", 34963)
            after += len(faces) - count
            reduced += 1
    # 참조가 끊긴 데이터만 정리한다. 확장 GLB는 원본 참조 보호 우선.
    raw = g.to_bytes()
    compacted = g.compact()
    packed = g.to_bytes() if compacted else raw
    data = packed if len(packed) < len(raw) else raw
    if not reduced and len(data) >= len(original_bytes):
        data = original_bytes
    Path(out).write_bytes(data)
    notes.append(f"파일 {len(original_bytes)} → {len(data)}바이트 · 미사용 데이터 정리 {'지원' if compacted else '보류(확장 형식)'}")
    if len(data) >= len(original_bytes):
        notes.append("파일 용량 감소 없음 — 실제 런타임 메모리·속도는 별도 검사")
    if before:
        notes.append(f"삼각형 {before} → {after} ({after / before:.0%})")
        notes.append(f"보호 정점 {protected}개 · 경량화 메시 {reduced}개 · 목표 {ratio:.0%}")
        if after > before * ratio:
            notes.append("보존 조건 때문에 목표 비율 미달 — 무리한 축소 안 함")
    else:
        notes.append("줄일 수 있는 뼈 없는 메쉬 없음")
    return notes


# KayKit·Mixamo → R15, Kenney·Quaternius 동물 → 표준(ANIMAL_RIG_MOTION)
R15_MAP = {
    "hips": "LowerTorso", "pelvis": "LowerTorso", "spine2": "UpperTorso", "chest": "UpperTorso", "spine": "Waist", "head": "Head", "neck": "Neck",
    "upperarm.l": "LeftUpperArm", "lowerarm.l": "LeftLowerArm", "hand.l": "LeftHand", "upperarm.r": "RightUpperArm", "lowerarm.r": "RightLowerArm", "hand.r": "RightHand",
    "upperleg.l": "LeftUpperLeg", "lowerleg.l": "LeftLowerLeg", "foot.l": "LeftFoot", "upperleg.r": "RightUpperLeg", "lowerleg.r": "RightLowerLeg", "foot.r": "RightFoot",
    "leftarm": "LeftUpperArm", "leftforearm": "LeftLowerArm", "lefthand": "LeftHand", "rightarm": "RightUpperArm", "rightforearm": "RightLowerArm", "righthand": "RightHand",
    "leftupleg": "LeftUpperLeg", "leftleg": "LeftLowerLeg", "leftfoot": "LeftFoot", "rightupleg": "RightUpperLeg", "rightleg": "RightLowerLeg", "rightfoot": "RightFoot",
}
ANIMAL_MAP = {
    "root": "Root", "hips": "Hips", "pelvis": "Hips", "body": "Spine1", "spine": "Spine1", "spine1": "Spine1", "spine2": "Spine2", "spine3": "Spine3",
    "neck": "Neck1", "head": "Head", "jaw": "Jaw", "tail": "Tail1",
    "leg-front-left": "FrontLeg_L", "leg-front-right": "FrontLeg_R", "leg-back-left": "BackLeg_L", "leg-back-right": "BackLeg_R",
    "frontleg.l": "FrontLeg_L", "frontleg.r": "FrontLeg_R", "backleg.l": "BackLeg_L", "backleg.r": "BackLeg_R",
}


def norm_name(n):
    n = re.sub(r"^(mixamorig\d*[:_]|armature[|_]|def[-_]|bip\d*[ _])", "", n.strip(), flags=re.I)
    n = re.sub(r"[ _]?(left)$", ".l", n, flags=re.I)
    n = re.sub(r"[ _]?(right)$", ".r", n, flags=re.I)
    n = re.sub(r"[._](l|L)$", ".l", n)
    n = re.sub(r"[._](r|R)$", ".r", n)
    return n.lower()


def rename_bones(src, out, to="r15"):
    g = Glb.load(src)
    table = R15_MAP if to == "r15" else ANIMAL_MAP
    joints = sorted({j for s in g.j.get("skins", []) for j in s.get("joints", [])}) or range(len(g.j.get("nodes", [])))
    done, left = [], []
    used = set()
    for j in joints:
        n = g.j["nodes"][j]
        old = n.get("name", "")
        key = norm_name(old)
        new = table.get(old.strip().lower()) or table.get(key)
        # 숫자 꼬리(spine.001 → spine)
        if not new:
            new = table.get(re.sub(r"[.\-_]?0*\d+$", "", key))
        if new and new not in used:
            n.setdefault("extras", {})["originalName"] = old
            n["name"] = new
            used.add(new)
            done.append(f"{old}→{new}")
        else:
            left.append(old)
    open(out, "wb").write(g.to_bytes())
    return done, left


def texture_workload(paths):
    """Estimate source texture work for one explicitly listed batch, not a Roblox request quota."""
    from PIL import Image

    if not paths or any(not p.lower().endswith(".glb") or not os.path.isfile(p) for p in paths):
        raise ValueError("텍스처 계획에는 실제 GLB 파일을 명시해야 함(폴더·누락 금지)")
    unique_images, all_sets, reports = {}, set(), []
    for file in dict.fromkeys(paths):
        g = Glb.load(file)
        images, tex = g.j.get("images", []), g.j.get("textures", [])
        cache, unresolved, sets, used = {}, set(), set(), set()
        reference_count = 0

        def texture_refs(obj, prefix=""):
            if not isinstance(obj, dict):
                return
            for name, value in obj.items():
                slot = f"{prefix}.{name}" if prefix else name
                if name.endswith("Texture") and isinstance(value, dict) and "index" in value:
                    yield slot, value["index"]
                elif name != "extras" and isinstance(value, dict):
                    yield from texture_refs(value, slot)

        for material in g.j.get("materials", []):
            signature = []
            for slot, index in texture_refs(material):
                reference_count += 1
                if type(index) is not int or not 0 <= index < len(tex):
                    unresolved.add(slot)
                    continue
                texture = tex[index]
                # Alternate encoder extensions can select a different source. Do not guess.
                if texture.get("extensions") or type(texture.get("source")) is not int:
                    unresolved.add(slot)
                    continue
                source = texture["source"]
                if source not in cache:
                    cache[source] = None
                    if 0 <= source < len(images):
                        image = images[source]
                        vi = image.get("bufferView")
                        views = g.j.get("bufferViews", [])
                        if (type(vi) is int and 0 <= vi < len(views)
                                and views[vi].get("buffer", 0) == 0 and "uri" not in image):
                            data = g.view_bytes(vi)
                            try:
                                with Image.open(io.BytesIO(data)) as im:
                                    w, h = im.size
                                digest = hashlib.sha256(data).hexdigest()
                                unique_images[digest] = (len(data), (w * h * 16 + 2) // 3)
                                cache[source] = digest
                            except (OSError, ValueError):
                                pass
                digest = cache[source]
                if digest is None:
                    unresolved.add(slot)
                    continue
                used.add(digest)
                signature.append((slot, digest))
            if signature:
                sets.add(tuple(sorted(signature)))
        all_sets.update(sets)
        reports.append({
            "file": file, "mapReferences": reference_count,
            "uniqueEmbeddedImages": len(used), "distinctKnownMapSets": len(sets),
            "unresolvedSlots": sorted(unresolved),
        })
    return {
        "files": reports, "uniqueEmbeddedImages": len(unique_images),
        "uniqueEncodedBytes": sum(v[0] for v in unique_images.values()),
        "estimatedRgbaMipBytes": sum(v[1] for v in unique_images.values()),
        "distinctKnownMapSets": len(all_sets),
        "incomplete": any(r["unresolvedSlots"] for r in reports),
        "robloxQuota": "not_measured",
    }


def budget(paths, resident=False):
    rows = {}
    files = []
    resident_parts = []
    if resident and (len(paths) < 2 or any(not p.lower().endswith(".glb") or not os.path.isfile(p) for p in paths)):
        raise ValueError("주민 구성 검사에는 몸체 GLB와 실제 착용 GLB를 명시해야 함(폴더·누락 금지)")
    for p in paths:
        if os.path.isdir(p):
            for r, _, fs in os.walk(p):
                files += [os.path.join(r, f) for f in fs if f.endswith(".glb")]
        elif p.endswith(".glb"):
            files.append(p)
    for f in sorted(files):
        try:
            g = Glb.load(f)
            sc = Scene(g)
            V, F, _ = mesh_world_geometry(g, sc)
            tex = sum(t.get("w", 0) * t.get("h", 0) * 4 * 4 // 3 for t in textures(g))
        except Exception as e:
            if resident:
                raise ValueError(f"주민 구성 읽기 실패: {f}: {e}") from e
            print(f"⚠️ {f}: {e}")
            continue
        if resident:
            if not len(F) or not len(V) or not np.isfinite(V).all():
                raise ValueError(f"주민 구성 메시 없음 또는 비정상: {f}")
            resident_parts.append((os.path.basename(f), len(F)))
        k = guess_kind(f) or "기타"
        r = rows.setdefault(k, {"n": 0, "tris": 0, "tex": 0, "over": [], "axis": {}})
        if len(V):
            sz = V.max(0) - V.min(0)
            ax = "X" if sz[0] > sz[2] * 1.15 else ("Z" if sz[2] > sz[0] * 1.15 else "=")
            r["axis"].setdefault(ax, []).append(os.path.basename(f))
        r["n"] += 1
        r["tris"] += len(F)
        r["tex"] += tex
        b = BUDGET.get(k, DEFAULT_BUDGET)
        if len(F) > b["tris"]:
            r["over"].append(f"{os.path.basename(f)}({len(F)})")
    L = ["| 종류 | 모델 | 삼각형 합 | 평균 | 텍스처 MB | 예산 넘는 모델 | 예산(삼각형) |", "|---|---|---|---|---|---|---|"]
    for k, r in sorted(rows.items()):
        b = BUDGET.get(k, DEFAULT_BUDGET)
        L.append(f"| {k} | {r['n']} | {r['tris']} | {r['tris'] // max(1, r['n'])} | {r['tex'] / 1048576:.1f} | {len(r['over'])} {', '.join(r['over'][:4])} | {b['tris']}{'' if b['sure'] else ' (임시)'} |")
    if resident:
        total = sum(count for _, count in resident_parts)
        detail = ", ".join(f"{name}({count})" for name, count in resident_parts)
        report = f"주민 지정 구성 삼각형 {total}/{RESIDENT_TRI_BUDGET}: {detail}"
        if total > RESIDENT_TRI_BUDGET:
            raise ValueError(report + " — 전체 예산 초과")
        L.extend(["", report])
        if total > RESIDENT_TRI_RECOMMENDED:
            L.append(f"주민 권장 제작량 {RESIDENT_TRI_RECOMMENDED} 초과 — 모바일 실측 필요")
        L.append("명시한 파일의 정적 합계만 확인(실제 착용·모바일 성능 검증 아님)")
    # 정면(긴 축) 방향 일관성: 같은 종류 대부분과 다른 모델 → 돌아가 있을 수 있음(fix --yaw 90)
    L.append("")
    for k, r in sorted(rows.items()):
        ax = {a: v for a, v in r["axis"].items() if a != "="}
        if len(ax) > 1:
            major = max(ax, key=lambda a: len(ax[a]))
            minor = [n for a, v in ax.items() if a != major for n in v]
            L.append(f"- {k}: 긴 축 대부분 {major}({len(ax[major])}) · 다른 방향 {len(minor)}: {', '.join(minor[:8])}{' …' if len(minor) > 8 else ''}")
    return "\n".join(L)



# [주민 정적 구성] 실제 Pose 기본 착용표에서 슬롯을 읽고 기존 GLB 기하 계산을 재사용한다.
# 동적 문화권·직업·거리·R15 기본 리그는 포함하지 않으므로 실제 화면 승인으로 사용할 수 없다.
def resident_profile_budget(game):
    game = Path(game)
    pose = (game / "src/ReplicatedStorage/Shared/Pose.luau").read_text(encoding="utf-8")
    registered = json.loads((game / "assets-registered.json").read_text(encoding="utf-8"))["assets"]
    tables = {}
    for table in ("MOB_OUTFIT_PARTS", "NPC_REGISTERED_ACCESSORY"):
        match = re.search(r"^local " + table + r" = \{\n(.*?)^\}", pose, re.M | re.S)
        if not match:
            raise ValueError("주민 착용표 없음: " + table)
        tables[table] = match.group(1)
    profiles = re.findall(r'^\t((?:citizen|companion)_\w+) = \{\n(.*?)^\t\},', tables["MOB_OUTFIT_PARTS"], re.M | re.S)
    defaults = dict(re.findall(r'^\t(\w+) = \{ "([a-z0-9_]+)",', tables["NPC_REGISTERED_ACCESSORY"], re.M))
    if not profiles or not defaults:
        raise ValueError("주민 기본 구성 추출 실패")
    # 후보 원본은 기본 착용 합계와 분리한다. 서로 교체되는 헤어를 모두 착용한 것으로 세지 않는다.
    candidate_names = set()
    for table in ("NPC_REGISTERED_HAIR", "NPC_SHARED_CULTURE_HAIR"):
        match = re.search(r"^local " + table + r" = \{\n(.*?)^\}", pose, re.M | re.S)
        if not match:
            raise ValueError("주민 헤어 후보표 없음: " + table)
        candidate_names.update(re.findall(r'"(hair_[a-z0-9_]+)"', match.group(1)))
    candidate_names.update(key.split("/", 1)[1] for key in registered
                           if key.startswith("People/hair_"))
    # 등록된 사람 머리/몸체 조각은 별도 원본 재고이며 R15 기본 몸체의 증거가 아니다.
    candidate_names.update(key.split("/", 1)[1] for key in registered
                           if re.fullmatch(r"People/(?:head_[fm]|(?:male|female)_(?:peasant|ranger)_[a-z0-9_]+)", key))
    profile_names = {}
    for profile, block in profiles:
        names = re.findall(r'^\t\t\{ "([a-z0-9_]+)", "\w+",', block, re.M)
        if not names:
            raise ValueError("빈 주민 착용표: " + profile)
        if profile in defaults:
            names.append(defaults[profile])
        profile_names[profile] = names
        candidate_names.update(names)

    cache = {}
    for name in sorted(candidate_names):
        key = "People/" + name
        source = game / "assets/people" / (name + ".glb")
        record = registered.get(key, {})
        try:
            if not record.get("assetId") or record.get("usePermissionGranted") is not True:
                raise ValueError("등록 또는 권한 미확인")
            if not source.is_file():
                raise ValueError("로컬 원본 없음")
            digest = hashlib.sha256(source.read_bytes()).hexdigest()
            if digest != record.get("sourceSha256"):
                raise ValueError("등록 원본 해시 미확인")
            g = Glb.load(str(source))
            V, F, _ = mesh_world_geometry(g, Scene(g))
            if not len(F) or not len(V) or not np.isfinite(V).all():
                raise ValueError("빈 메시 또는 비정상 기하")
            cache[name] = (len(F), None)
        except (ValueError, OSError, KeyError, TypeError, IndexError, struct.error) as exc:
            cache[name] = (None, str(exc)[:120])

    report = []
    for profile, names in profile_names.items():
        parts, unknown = [], []
        for name in names:
            count, error = cache[name]
            if count is None:
                unknown.append({"asset": name, "reason": error})
            else:
                parts.append({"asset": name, "triangles": count})
        total = sum(p["triangles"] for p in parts)
        state = "STATIC_BASELINE_OVER_BUDGET" if total > RESIDENT_TRI_BUDGET else (
            "INCOMPLETE_SOURCE_EVIDENCE" if unknown else "STATIC_BASELINE_WITHIN_BUDGET")
        report.append({"profile": profile, "knownTriangles": total, "slots": len(names),
                       "parts": parts, "unknown": unknown, "state": state,
                       "knownRecommendedExceeded": total > RESIDENT_TRI_RECOMMENDED})
    return {"scope": "DEFAULT_POSE_PROFILE_BASELINE_NOT_RUNTIME", "budget": RESIDENT_TRI_BUDGET,
            "recommendedBudget": RESIDENT_TRI_RECOMMENDED,
            "runtimeVerified": False, "profiles": report,
            "fullResidentBudgetVerified": False,
            "baseRigTriangles": None,
            "candidateSourceInventory": [
                {"asset": name, "triangles": count, "reason": error}
                for name, (count, error) in cache.items()
            ],
            "excludes": ["R15 base rig", "dynamic hair/culture/profession", "LOD", "job gear"]}


# ───────────────────────── 승인 원본 정밀 가공 ─────────────────────────
# 소재 선택은 오너/작업자가 명시한다. 이름으로 문화권·피부·금속을 추측하지 않는다.
# 거칠기, 금속성, 결 강도, 표면 종류별 색상 편차(원래 색상 계수는 유지).
SURFACE_PROFILES = {
    "steel": (0.60, 0.90, 0.20, 0.085),
    "brass": (0.48, 0.85, 0.15, 0.065),
    "wood": (0.77, 0.0, 0.28, 0.12),
    "leather": (0.76, 0.0, 0.26, 0.085),
    "fabric": (0.88, 0.0, 0.16, 0.055),
    "skin": (0.67, 0.0, 0.09, 0.035),
    "stone": (0.89, 0.0, 0.30, 0.10),
    "fur": (0.87, 0.0, 0.20, 0.07),
    "feather": (0.78, 0.0, 0.19, 0.085),
    "scale": (0.52, 0.0, 0.23, 0.07),
    "ceramic": (0.35, 0.0, 0.14, 0.065),
    "bone": (0.73, 0.0, 0.23, 0.09),
    "bark": (0.92, 0.0, 0.33, 0.12),
    "sand": (0.92, 0.0, 0.27, 0.085),
    "ice": (0.28, 0.0, 0.18, 0.075),
}


def approved_original(src, game):
    """등록표·실제 파일·중앙 차단 해시를 모두 대조한다. 원본 없이 제작 금지."""
    game = Path(game).resolve()
    root = Path(__file__).resolve().parents[2]
    src = Path(src).resolve()
    rows = json.loads((game / "assets-registered.json").read_text(encoding="utf-8"))["assets"]
    raw = src.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    policy = json.loads((root / "company-learning/platform-release-roadmap.json").read_text(encoding="utf-8"))
    blocked = {h for row in policy["livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]["blockedAssets"] for h in row.get("sha256", [])}
    if digest in blocked or src.stat().st_size > 20_000_000:
        raise ValueError("차단 원본 또는 파일 크기 초과")
    for key, row in rows.items():
        if row.get("source") and (root / row["source"]).resolve() == src:
            if row.get("license") != "CC0-1.0" or row.get("usePermissionGranted") is not True or row.get("assetType") != "Model" or not str(row.get("assetId", "")).isdigit() or int(row["assetId"]) <= 0:
                raise ValueError("승인된 CC0 모델 아님")
            if row.get("sourceSha256") and row["sourceSha256"] != digest:
                raise ValueError("등록 원본 해시 불일치")
            proof_path = Path(str(src) + ".license.json")
            if not proof_path.is_file():
                raise ValueError("원본 개별 라이선스·해시 증빙 없음")
            proof = json.loads(proof_path.read_text(encoding="utf-8"))
            if proof.get("license") != "CC0-1.0" or proof.get("sourceSha256") != digest or not str(proof.get("source", "")).startswith("https://") or not proof.get("author"):
                raise ValueError("원본 라이선스·해시 증빙 불일치")
            return raw, {"repositoryPath": str(src.relative_to(root)), "assetKey": key, "license": "CC0-1.0", "originalUrl": proof["source"], "sha256": digest, "gitBlobSha1": hashlib.sha1(("blob %d\0" % len(raw)).encode() + raw).hexdigest()}, proof
    raise ValueError("등록된 원본 경로 없음")


def rig(src, out, game, skeleton):
    """승인 정적 원본에 명시 관절 배치를 적용한다. 종별 도형 제작 없이 기존 메시를 스킨으로 변환한다."""
    raw, original, proof = approved_original(src, game)
    src, out = Path(src).resolve(), Path(out).resolve()
    hold = (Path(game).resolve() / "assets/inbox-hold").resolve()
    sidecar = Path(str(out) + ".license.json")
    if hold not in out.parents or out == src or out.suffix != ".glb" or out.exists() or sidecar.exists():
        raise ValueError("새 검증 보관 경로만 허용")
    g = Glb(raw)
    j = g.j
    if (len(raw) < 20 or struct.unpack_from("<II", raw, 4) != (2, len(raw))
            or len(j.get("buffers", [])) != 1 or j["buffers"][0].get("uri")
            or j.get("skins") or j.get("animations") or j.get("extensionsUsed")
            or j.get("extensionsRequired") or j.get("extensions")
            or any("bufferView" not in im for im in j.get("images", []))):
        raise ValueError("내장 정적 원본만 지원, 기존 리그·확장 보호")
    if not isinstance(skeleton, dict):
        raise ValueError("리그 설정 형식 오류")
    auto_chain=skeleton.get("autoChain")
    auto_branches=skeleton.get("autoBranches")
    if sum((auto_chain is not None,auto_branches is not None,"joints" in skeleton))!=1:
        raise ValueError("명시 관절·자동 사슬·자동 분기 중 하나만 선택")
    sc = Scene(g)
    world = sc.world()
    nodes = j.get("nodes", [])
    mesh_nodes = [i for i, n in enumerate(nodes) if "mesh" in n]
    # 메시별 원본 변환을 유지하고 월드 좌표에서 하나의 골격을 계산한다.
    # 인스턴스 공유 메시만 가중치 덮어쓰기 방지를 위해 제외한다.
    mesh_ids=[nodes[i]["mesh"] for i in mesh_nodes]
    if (not 1<=len(mesh_nodes)<=12 or len(set(mesh_ids))!=len(mesh_ids)
            or set(mesh_ids)!=set(range(len(j.get("meshes",[]))))
            or any("skin" in n or n.get("extensions") for n in nodes)):
        raise ValueError("다중 메시 노드 범위·인스턴스·기존 스킨 보호")
    ni=mesh_nodes[0]
    mesh_world={}
    for i in mesh_nodes:
        m=world.get(i)
        if m is None or m.shape!=(4,4) or not np.isfinite(m).all() or not np.allclose(m[3],[0,0,0,1],atol=1e-9,rtol=0):
            raise ValueError("원본 메시 변환 오류")
        scales=np.linalg.svd(m[:3,:3],compute_uv=False)
        if scales[-1]<1e-8 or scales[0]/scales[-1]>1e6 or np.linalg.det(m[:3,:3])<=0:
            raise ValueError("원본 메시 반전·특이·과도한 스케일 보호")
        mesh_world[i]=m.copy()
    normalized=all(np.array_equal(m,np.eye(4)) for m in mesh_world.values())
    # 다른 장면의 노드를 건드리지 않고 현재 장면에 있는 고유 메시만 처리.
    if (len(mesh_nodes)>1 or not normalized) and len(j.get("scenes",[]))>1:
        raise ValueError("다중 장면의 통합 스킨은 명시 제작 필요")
    prims=[]
    prim_nodes=[]
    for i in mesh_nodes:
        part=j["meshes"][nodes[i]["mesh"]].get("primitives",[])
        if not part:
            raise ValueError("빈 메시")
        prims.extend(part)
        prim_nodes.extend([i]*len(part))
    positions = []
    for p,i in zip(prims,prim_nodes):
        attrs = p.get("attributes", {})
        if (p.get("mode", 4) != 4 or p.get("targets") or p.get("extensions")
                or "POSITION" not in attrs or any(k.startswith(("JOINTS_", "WEIGHTS_")) for k in attrs)
                or any(j["accessors"][k].get("sparse") for k in attrs.values())):
            raise ValueError("복합 메시·모프·기존 가중치 보호")
        pos = g.accessor(attrs["POSITION"])
        if pos.ndim != 2 or pos.shape[1] != 3 or not len(pos) or not np.isfinite(pos).all():
            raise ValueError("정점 좌표 오류")
        wp=(np.c_[pos,np.ones(len(pos))]@mesh_world[i].T)[:,:3]
        if not np.isfinite(wp).all():
            raise ValueError("월드 정점 좌표 오류")
        positions.append(wp)
    all_pos = np.concatenate(positions)
    lo, hi = all_pos.min(0), all_pos.max(0)
    extent = float(np.linalg.norm(hi - lo))
    auto_info=None
    virtual_seams=[]
    if auto_chain is not None:
        if not isinstance(auto_chain,dict):
            raise ValueError("자동 사슬 설정 형식 오류")
        count=auto_chain.get("count",6)
        direction=auto_chain.get("direction")
        prefix=auto_chain.get("prefix","Joint")
        if (type(count) is not int or not 2<=count<=24 or not isinstance(prefix,str)
                or not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,48}",prefix)):
            raise ValueError("자동 사슬 관절 수·이름 범위 오류")
        verts, faces0, _=mesh_world_geometry(g,sc)
        if (not len(faces0) or len(faces0)>40000 or len(verts)>80000 or extent<=1e-9
                or mesh_faults(verts,faces0).get("pieces")!=1):
            raise ValueError("자동 사슬은 단일 연결 메시만 지원")
        triangles=verts[faces0].astype(float)
        areas=np.linalg.norm(np.cross(triangles[:,1]-triangles[:,0],triangles[:,2]-triangles[:,0]),axis=1)
        if np.any(areas<=extent**2*1e-12):
            raise ValueError("퇴화 면의 자동 체형 분석 보류")
        # 삼각형 면적으로 가중한 표면 공분산: 정점 밀도에 따른 주축 편향 완화.
        weights0=areas/areas.sum()
        center=np.sum(triangles.mean(1)*weights0[:,None],axis=0)
        local=triangles-center
        centroid=local.mean(1)
        covariance=(np.einsum("n,nki,nkj->ij",weights0,local,local)
                    +9*np.einsum("n,ni,nj->ij",weights0,centroid,centroid))/12
        eigen,basis=np.linalg.eigh(covariance)
        ratio=float(eigen[-1]/max(eigen[-2],extent**2*1e-12))
        if ratio<2.5:
            raise ValueError("주축이 불명확한 체형: 명시 관절 필요")
        axis=basis[:,-1]
        if direction is None:
            if axis[np.argmax(np.abs(axis))]<0:
                axis=-axis
        else:
            hint=np.asarray(direction,float)
            if hint.shape!=(3,) or not np.isfinite(hint).all() or np.linalg.norm(hint)<1e-8:
                raise ValueError("자동 사슬 방향 오류")
            dot=float(axis@hint/np.linalg.norm(hint))
            if abs(dot)<.7:
                raise ValueError("지정 방향과 실제 주축 불일치")
            if dot<0:
                axis=-axis
        projection=local@axis
        low,high=float(projection.min()),float(projection.max())
        span=high-low
        centers=[]
        sections=[]
        # 단면을 가로지르는 실제 삼각형 변의 교점을 구한다.
        # 교차 선분 길이로 가중해 불균일한 정점 배치에서도 중심을 추론한다.
        for frac in np.linspace(.08,.92,count):
            height=low+frac*span+span*1e-9
            segments=np.zeros((len(triangles),2,3))
            hits=np.zeros(len(triangles),dtype=np.int32)
            for u,v in ((0,1),(1,2),(2,0)):
                a0,b0=projection[:,u]-height,projection[:,v]-height
                mask=(a0<0)!=(b0<0)
                ids0=np.flatnonzero(mask)
                t=-a0[ids0]/(b0[ids0]-a0[ids0])
                segments[ids0,hits[ids0]]=triangles[ids0,u]+t[:,None]*(triangles[ids0,v]-triangles[ids0,u])
                hits[ids0]+=1
            cut=segments[hits==2]
            lengths=np.linalg.norm(cut[:,1]-cut[:,0],axis=1)
            valid=lengths>extent*1e-9
            cut,lengths=cut[valid],lengths[valid]
            if len(cut)<3 or lengths.sum()<=extent*1e-6:
                raise ValueError("자동 관절 단면 교차 표본 부족")
            # 서로 떨어진 단면 루프를 합쳐 허공에 관절을 놓지 않는다.
            quant=np.round((cut.reshape(-1,3)-center)/(extent*1e-6)).astype(np.int64)
            _,ix=np.unique(quant,axis=0,return_inverse=True)
            ix=ix.reshape(-1,2)
            links={}
            for u,v in ix:
                if u==v:
                    continue
                links.setdefault(int(u),set()).add(int(v))
                links.setdefault(int(v),set()).add(int(u))
            if len(links)<3:
                raise ValueError("자동 단면 연결 표본 부족")
            seen=set(); queue=[next(iter(links))]
            while queue:
                u=queue.pop()
                if u in seen:
                    continue
                seen.add(u)
                queue.extend(links[u]-seen)
            if len(seen)!=len(links) or any(len(v)!=2 for v in links.values()):
                raise ValueError("분기·열린 단면 자동 사슬 보류")
            c=np.average(cut.mean(1),axis=0,weights=lengths)
            radius=float(np.max(np.linalg.norm(cut.reshape(-1,3)-c,axis=1)))
            if radius>span*.45:
                raise ValueError("단면 폭이 너무 넓어 자동 사슬 부적합")
            centers.append(c)
            sections.append({"fraction":float(frac),"segments":len(cut),"radius":radius})
        labels=["Root"]+[f"{prefix}{i:02d}" for i in range(1,count)]
        rows=[{"name":name,"parent":None if i==0 else labels[i-1],"position":centers[i].tolist()}
              for i,name in enumerate(labels)]
        auto_info={"method":"AREA_WEIGHTED_PCA_SECTION_CENTER","axis":axis.tolist(),
                   "axisVarianceRatio":ratio,"sections":sections,"jointNames":labels}
    elif auto_branches is not None:
        # 공용 전신 분기 리그: 표면 연결과 거리장으로 중심과 가지를 추론.
        # 명시 루트가 있으면 기존 경로를 보존한다. 종족·해부학 의미는 단정하지 않는다.
        import heapq
        if not isinstance(auto_branches,dict):
            raise ValueError("자동 분기 설정 형식 오류")
        infer_root="rootRelativePosition" not in auto_branches
        root_hint=None if infer_root else np.asarray(auto_branches["rootRelativePosition"],float)
        levels=auto_branches.get("levels",8)
        join_parts=auto_branches.get("joinNearbyParts",infer_root)
        if type(join_parts) is not bool:
            raise ValueError("분리 표면 연결 설정 오류")
        if ((not infer_root and (root_hint.shape!=(3,) or not np.isfinite(root_hint).all()
                or np.any(root_hint<0) or np.any(root_hint>1)))
                or type(levels) is not int or not 3<=levels<=16
                or extent<=1e-9 or len(all_pos)>40000):
            raise ValueError("자동 분기 루트·거리 단계 범위 오류")
        verts, faces0, _=mesh_world_geometry(g,sc)
        if not len(faces0) or len(faces0)>40000:
            raise ValueError("자동 분기 메시 예산 초과")
        vertices,weld=np.unique(verts,axis=0,return_inverse=True)
        tri=weld.reshape(-1)[faces0]
        edges=np.unique(np.sort(np.concatenate((tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]])),axis=1),axis=0)
        graph=[[] for _ in vertices]
        max_edge=0.
        for u,v in edges:
            if u==v:
                raise ValueError("자동 분기 원본에 축퇴 변 존재")
            cost=float(np.linalg.norm(vertices[u]-vertices[v]))
            max_edge=max(max_edge,cost)
            graph[u].append((int(v),cost))
            graph[v].append((int(u),cost))
        # 실제 정점/삼각형은 변경하지 않고 아주 가까운 분리 표면 사이의
        # 충분한 접촉 표본만 가상 연결로 사용한다. 모호한 순환은 거부한다.
        part_ids=np.full(len(vertices),-1,dtype=int)
        part_sizes=[]
        for i in range(len(vertices)):
            if part_ids[i]>=0:
                continue
            pid=len(part_sizes)
            part_ids[i]=pid
            stack=[i]
            size0=0
            while stack:
                u=stack.pop(); size0+=1
                for v,_ in graph[u]:
                    if part_ids[v]<0:
                        part_ids[v]=pid
                        stack.append(v)
            part_sizes.append(size0)
        if len(part_sizes)>1:
            if not join_parts or len(part_sizes)>12:
                raise ValueError("자동 분기 분리 표면 연결 범위 초과")
            gap=min(extent*.012,max_edge*.35)
            if gap<=extent*1e-8:
                raise ValueError("자동 분기 접촉 거리 해상도 부족")
            cells=np.floor((vertices-lo)/gap).astype(np.int64)
            buckets={}
            for i,cell in enumerate(cells):
                buckets.setdefault(tuple(cell),[]).append(i)
            contacts={}
            comparisons=0
            for i,cell in enumerate(cells):
                for dx in (-1,0,1):
                    for dy in (-1,0,1):
                        for dz in (-1,0,1):
                            key=(int(cell[0]+dx),int(cell[1]+dy),int(cell[2]+dz))
                            for k in buckets.get(key,()):
                                if k<=i or part_ids[k]==part_ids[i]:
                                    continue
                                comparisons+=1
                                if comparisons>250000:
                                    raise ValueError("자동 분리 표면 접촉 작업량 초과")
                                d=float(np.linalg.norm(vertices[i]-vertices[k]))
                                if d>gap:
                                    continue
                                a,b=int(part_ids[i]),int(part_ids[k])
                                u,v=i,k
                                if a>b:
                                    a,b=b,a; u,v=v,u
                                row=contacts.setdefault((a,b),{"left":set(),"right":set(),"best":None})
                                row["left"].add(u); row["right"].add(v)
                                if row["best"] is None or (d,u,v)<row["best"]:
                                    row["best"]=(d,u,v)
            links=[(a,b,row) for (a,b),row in sorted(contacts.items())
                   if len(row["left"])>=2 and len(row["right"])>=2]
            if len(links)!=len(part_sizes)-1:
                raise ValueError("자동 분리 표면 접합 누락 또는 다중 연결 모호")
            roots=list(range(len(part_sizes)))
            def representative(i):
                while roots[i]!=i:
                    i=roots[i]
                return i
            for a,b,row in links:
                pa,pb=representative(a),representative(b)
                if pa==pb:
                    raise ValueError("자동 분리 표면 연결 순환")
                roots[pb]=pa
                d,u,v=row["best"]
                cost=max(d,extent*1e-8)
                graph[u].append((v,cost))
                graph[v].append((u,cost))
                virtual_seams.append({"a":vertices[u].tolist(),"b":vertices[v].tolist(),
                                      "gap":d,"partA":a,"partB":b,
                                      "contactSamples":[len(row["left"]),len(row["right"])]})
            if len({representative(i) for i in range(len(part_sizes))})!=1:
                raise ValueError("자동 분리 표면 연결 불완전")
        def distances_from(seed):
            distance=np.full(len(vertices),np.inf)
            distance[seed]=0.
            queue=[(0.,seed)]
            while queue:
                d,u=heapq.heappop(queue)
                if d>distance[u]:
                    continue
                for v,cost in graph[u]:
                    nd=d+cost
                    if nd<distance[v]:
                        distance[v]=nd
                        heapq.heappush(queue,(nd,v))
            if not np.isfinite(distance).all():
                raise ValueError("자동 분기는 단일 연결 메시만 지원")
            return distance
        def component_tree(distance, steps):
            far=float(distance.max())
            width=max(far/steps,max_edge*1.05)
            if far/width<2:
                raise ValueError("자동 분기 표면 표본 부족: 정밀한 메시 필요")
            bands=np.floor(distance/width).astype(int)
            labels=np.full(len(vertices),-1,dtype=np.int64)
            components=[]
            for band in range(int(bands.max())+1):
                for u in np.flatnonzero(bands==band):
                    if labels[u]>=0:
                        continue
                    cid=len(components)
                    stack=[int(u)]
                    labels[u]=cid
                    members=[]
                    while stack:
                        v=stack.pop()
                        members.append(v)
                        for w,_ in graph[v]:
                            if bands[w]==band and labels[w]<0:
                                labels[w]=cid
                                stack.append(w)
                    parents0={int(labels[w]) for v in members for w,_ in graph[v] if bands[w]<band}
                    if (cid==0 and parents0) or (cid>0 and (len(parents0)!=1 or min(parents0)<0)):
                        raise ValueError("자동 분기 병합·순환·불명확한 부모: 명시 관절 필요")
                    parent=-1 if cid==0 else next(iter(parents0))
                    if infer_root:
                        weight=vertex_area[members]
                        if not np.any(weight>0):
                            raise ValueError("자동 전신 단면 면적 부족")
                        position=np.average(vertices[members],axis=0,weights=weight).tolist()
                    else:
                        position=vertices[members].mean(0).tolist()
                    components.append({"band":band,"members":members,"parent":parent,"position":position})
                    if len(components)>50:
                        raise ValueError("자동 분기 최대 관절 수 초과")
            child_counts=np.zeros(len(components),dtype=int)
            for i,c0 in enumerate(components):
                if c0["parent"]>=0:
                    child_counts[c0["parent"]]+=1
                    if np.linalg.norm(np.asarray(c0["position"])-components[c0["parent"]]["position"])<extent*1e-6:
                        raise ValueError("자동 분기 길이 없는 관절")
            if len(components)<3 or not np.any(child_counts>1):
                raise ValueError("분기 없는 표면은 자동 사슬 또는 명시 관절 사용")
            return components,child_counts,width
        if infer_root:
            # 면적 가중 중심과 최대 4개 표면 거리 극점을 사용한다.
            # 중앙 후보를 제한 탐색하고 순환/병합은 기존 규칙으로 거부한다.
            triangles=vertices[tri]
            area=np.linalg.norm(np.cross(triangles[:,1]-triangles[:,0],triangles[:,2]-triangles[:,0]),axis=1)*.5
            if not np.isfinite(area).all() or np.any(area<=extent**2*1e-12):
                raise ValueError("자동 전신 퇴화 삼각형")
            vertex_area=np.zeros(len(vertices))
            np.add.at(vertex_area,tri.reshape(-1),np.repeat(area/3,3))
            center=np.average(vertices,axis=0,weights=vertex_area)
            center_seed=int(np.argmin(np.linalg.norm(vertices-center,axis=1)))
            nearest=distances_from(center_seed)
            extremes=[]
            landmark_dist=[]
            for _ in range(4):
                landmark=int(np.argmax(nearest))
                if landmark in extremes or landmark==center_seed:
                    break
                extremes.append(landmark)
                d0=distances_from(landmark)
                landmark_dist.append(d0)
                nearest=np.minimum(nearest,d0)
            if len(landmark_dist)<2:
                raise ValueError("자동 전신 중심 추론 표본 부족")
            eccentricity=np.max(np.asarray(landmark_dist),axis=0)
            radius=max(float(eccentricity.min()),extent*1e-8)
            rank=eccentricity/radius+.25*np.linalg.norm(vertices-center,axis=1)/extent
            seeds=[int(np.argmin(rank)),center_seed]
            # 넓은 몸통에서 약간 다른 표면 위치도 시도하되 작업량은 고정한다.
            for axis in range(3):
                for sign in (-1,1):
                    hint=center.copy()
                    hint[axis]+=sign*.10*(hi[axis]-lo[axis])
                    seeds.append(int(np.argmin(np.linalg.norm(vertices-hint,axis=1))))
            seeds=list(dict.fromkeys(seeds))[:8]
            options=[]
            for candidate in seeds:
                d0=distances_from(candidate)
                for steps in dict.fromkeys((levels,max(3,levels-2))):
                    try:
                        parts,counts,band_width=component_tree(d0,steps)
                    except ValueError:
                        continue
                    # 미세한 끝 조각으로 가지 수를 부풀리지 않는다.
                    leaves=np.flatnonzero(counts==0)
                    substantial=0
                    for leaf in leaves:
                        length=0.; cursor=int(leaf)
                        while parts[cursor]["parent"]>=0:
                            parent=parts[cursor]["parent"]
                            length+=float(np.linalg.norm(np.asarray(parts[cursor]["position"])-parts[parent]["position"]))
                            if counts[parent]>1:
                                break
                            cursor=parent
                        substantial+=int(length>=extent*.10)
                    if substantial<2:
                        continue
                    score=float(rank[candidate])+.08*(len(leaves)-substantial)+.04*abs(steps-levels)
                    options.append((score,candidate,steps,parts,counts,band_width))
            if not options:
                raise ValueError("자동 전신 중심·분기 추론 불명확: 명시 관절 필요")
            options.sort(key=lambda x:(x[0],x[1],x[2]))
            _,seed,selected_levels,components,child_counts,width=options[0]
            root_evidence={"method":"AREA_CENTROID_GEODESIC_LANDMARK_CORE",
                           "landmarkVertices":extremes,"candidateSeeds":len(seeds),
                           "validCandidates":len(options),"selectedLevels":selected_levels,
                           "estimatedEccentricity":float(eccentricity[seed]),"surfaceCentroid":center.tolist()}
        else:
            root_pos=lo+root_hint*(hi-lo)
            seed=int(np.argmin(np.linalg.norm(vertices-root_pos,axis=1)))
            components,child_counts,width=component_tree(distances_from(seed),levels)
            root_evidence={"method":"EXPLICIT_RELATIVE_POSITION"}
        labels0=["Root"]+[f"Branch{i:02d}" for i in range(1,len(components))]
        rows=[{"name":labels0[i],"parent":None if c0["parent"]<0 else labels0[c0["parent"]],
               "position":c0["position"]} for i,c0 in enumerate(components)]
        # 끝점까지 이어지는 실제 가지를 구조적으로 분류한다. 방향·길이 및
        # 분기 기점은 기록하되 머리/발/날개 등 의미를 검증 없이 확정하지 않는다.
        appendages=[]
        for leaf in np.flatnonzero(child_counts==0):
            chain=[int(leaf)]
            length=0.
            cursor=int(leaf)
            while components[cursor]["parent"]>=0:
                parent=components[cursor]["parent"]
                length+=float(np.linalg.norm(np.asarray(components[cursor]["position"])-components[parent]["position"]))
                if child_counts[parent]>1:
                    break
                chain.append(parent)
                cursor=parent
            origin=components[cursor]["parent"]
            origin=0 if origin<0 else origin
            delta=np.asarray(components[leaf]["position"])-components[origin]["position"]
            norm=float(np.linalg.norm(delta))
            appendages.append({"tip":labels0[leaf],"attachment":labels0[origin],
                               "joints":[labels0[i] for i in reversed(chain) if i!=origin],
                               "relativeLength":length/extent,
                               "direction":(delta/max(norm,1e-12)).tolist(),
                               "role":"UNCLASSIFIED"})
        # 각 가지의 실제 표면 단면 두께, 폭, 점감 및 사슬 굽힘을 추론한다.
        # 외형만으로 날개/꼬리/촉수의 생물학적 의미를 확정하지 않는다.
        for row in appendages:
            chain_ids=[labels0.index(name) for name in row["joints"]]
            origin=labels0.index(row["attachment"])
            chain_points=np.asarray([components[i]["position"] for i in [origin]+chain_ids])
            lengths=np.linalg.norm(np.diff(chain_points,axis=0),axis=1)
            total=float(lengths.sum())
            sections0=[]
            for k,ci in enumerate(chain_ids):
                direction=chain_points[k+1]-chain_points[k]
                direction=direction/max(float(np.linalg.norm(direction)),1e-12)
                members=vertices[components[ci]["members"]]
                if len(members)<6:
                    continue
                local=members-members.mean(0)
                cross=local-np.outer(local@direction,direction)
                eigen=np.maximum(np.linalg.eigvalsh(cross.T@cross/len(cross)),0)
                broad=float(np.sqrt(eigen[-1]))
                thin=float(np.sqrt(eigen[-2]))
                if broad<=extent*1e-6:
                    continue
                sections0.append((broad,thin))
            shape0={"sectionSamples":len(sections0),"shape":"UNKNOWN",
                    "straightness":float(np.linalg.norm(chain_points[-1]-chain_points[0])/max(total,1e-12))}
            if len(sections0)>=2 and total>extent*.08:
                widths=np.asarray([w for w,_ in sections0])
                thickness=np.asarray([t for _,t in sections0])
                flatness=float(np.median(thickness/widths))
                slenderness=total/max(2*float(np.median(widths)),extent*1e-8)
                taper=float(widths[-1]/widths[0])
                shape0.update({"sectionFlatness":flatness,"slenderness":slenderness,"tipToBaseWidth":taper})
                if flatness<=.28 and slenderness<=5:
                    shape0["shape"]="FLAT_BROAD"
                elif slenderness>=4 and taper<=.8:
                    shape0["shape"]="SLENDER_TAPERED"
                elif slenderness>=4:
                    shape0["shape"]="SLENDER_CHAIN"
            row["shapeEvidence"]=shape0
        # glTF Y-up 기준에서 수평 대칭면을 실제 표면으로 검증한다.
        # 대칭만으로 앞/뒤 또는 생물의 진짜 해부학을 단정하지 않는다.
        # 정점 표본은 최대 512개, 최근접 계산은 16개씩 제한한다.
        anatomy={"method":"SURFACE_REFLECTION_AND_BRANCH_ROLE_CANDIDATES",
                 "upAxis":"Y","symmetryPlane":None,"pairs":[],"bodyPlan":"UNKNOWN",
                 "semanticVerified":False,"frontBackKnown":False}
        skeleton_points=np.asarray([part["position"] for part in components])
        center0=(lo+hi)*.5
        sample_ids=np.unique(np.linspace(0,len(vertices)-1,min(512,len(vertices)),dtype=int))
        sample=vertices[sample_ids]
        symmetry=[]
        for axis in (0,2):
            if hi[axis]-lo[axis]<extent*.12:
                continue
            reflected=sample.copy()
            reflected[:,axis]=2*center0[axis]-reflected[:,axis]
            errors=[]
            for start in range(0,len(reflected),16):
                delta=reflected[start:start+16,None,:]-vertices[None,:,:]
                errors.extend(np.sqrt(np.min(np.einsum("nki,nki->nk",delta,delta),axis=1))/extent)
            mean=float(np.mean(errors))
            p90=float(np.quantile(errors,.9))
            if mean<=.025 and p90<=.05:
                symmetry.append((mean+p90,axis,mean,p90))
        symmetry.sort()
        if symmetry and (len(symmetry)==1 or symmetry[1][0]-symmetry[0][0]>.015):
            _,axis,mean,p90=symmetry[0]
            longitudinal=2 if axis==0 else 0
            anatomy["symmetryPlane"]={"normalAxis":"XYZ"[axis],"offset":float(center0[axis]),
                                      "meanError":mean,"p90Error":p90,"samples":len(sample)}
            for row in appendages:
                tip=skeleton_points[labels0.index(row["tip"])]
                side=float((tip[axis]-center0[axis])/extent)
                row["side"]="POSITIVE" if side>.06 else "NEGATIVE" if side<-.06 else "MIDLINE"
                row["candidateRole"]="UNKNOWN"
            candidate_pairs={}
            for i,row in enumerate(appendages):
                if row["side"]=="MIDLINE" or row["relativeLength"]<.08:
                    continue
                tip=skeleton_points[labels0.index(row["tip"])].copy()
                base=skeleton_points[labels0.index(row["attachment"])].copy()
                tip[axis]=2*center0[axis]-tip[axis]
                base[axis]=2*center0[axis]-base[axis]
                candidates=[]
                for k,other in enumerate(appendages):
                    if other["side"] in (row["side"],"MIDLINE") or other["relativeLength"]<.08:
                        continue
                    ratio=row["relativeLength"]/other["relativeLength"]
                    tip_error=float(np.linalg.norm(tip-skeleton_points[labels0.index(other["tip"])])/extent)
                    base_error=float(np.linalg.norm(base-skeleton_points[labels0.index(other["attachment"])])/extent)
                    if .55<=ratio<=1.8 and tip_error<=.13 and base_error<=.13:
                        score=tip_error+.5*base_error+.05*abs(math.log(ratio))
                        candidates.append((score,k,tip_error,base_error))
                candidates.sort()
                if candidates and (len(candidates)==1 or candidates[1][0]-candidates[0][0]>.035):
                    candidate_pairs[i]=candidates[0]
            for i,(score,k,tip_error,base_error) in sorted(candidate_pairs.items()):
                if k<=i or k not in candidate_pairs or candidate_pairs[k][1]!=i:
                    continue
                rows0=[appendages[i],appendages[k]]
                tips=skeleton_points[[labels0.index(row["tip"]) for row in rows0]]
                bases=skeleton_points[[labels0.index(row["attachment"]) for row in rows0]]
                direction=(tips-bases)/extent
                downward=bool(np.all(direction[:,1]<-.10) and
                              np.all(tips[:,1]<lo[1]+.30*(hi[1]-lo[1])))
                lateral=bool(np.all(np.abs(direction[:,axis])>.12) and
                             np.all(np.abs(direction[:,axis])>np.abs(direction[:,1])))
                role="LOWER_LIMB_CANDIDATE" if downward else "LATERAL_LIMB_CANDIDATE" if lateral else "PAIRED_APPENDAGE"
                for row in rows0:
                    row["candidateRole"]=role
                anatomy["pairs"].append({"tips":[row["tip"] for row in rows0],"role":role,
                                         "tipReflectionError":tip_error,"attachmentReflectionError":base_error,
                                         "longitudinalAttachment":float(bases[:,longitudinal].mean())})
            lower=[pair for pair in anatomy["pairs"] if pair["role"]=="LOWER_LIMB_CANDIDATE"]
            lateral=[pair for pair in anatomy["pairs"] if pair["role"]=="LATERAL_LIMB_CANDIDATE"]
            if len(lower)==1 and len(lateral)==1:
                anatomy["bodyPlan"]="BIPED_LIKE_CANDIDATE"
            elif len(lower)>=2:
                span=max(pair["longitudinalAttachment"] for pair in lower)-min(pair["longitudinalAttachment"] for pair in lower)
                if span>extent*.12:
                    anatomy["bodyPlan"]="QUADRUPED_LIKE_CANDIDATE" if len(lower)==2 else "MULTILEGGED_LIKE_CANDIDATE"
            for row in appendages:
                if row["side"]!="MIDLINE" or row["relativeLength"]<.08:
                    continue
                tip=skeleton_points[labels0.index(row["tip"])]
                base=skeleton_points[labels0.index(row["attachment"])]
                delta=(tip-base)/extent
                if (anatomy["bodyPlan"]=="BIPED_LIKE_CANDIDATE" and delta[1]>.10
                        and tip[1]>lo[1]+.75*(hi[1]-lo[1])):
                    row["candidateRole"]="HEAD_REGION_CANDIDATE"
                elif abs(delta[longitudinal])>.12 and abs(delta[longitudinal])>abs(delta[1]):
                    row["candidateRole"]="AXIAL_EXTENSION_CANDIDATE"
        for row in appendages:
            row.setdefault("side","UNKNOWN")
            row.setdefault("candidateRole","UNKNOWN")
            shape0=row["shapeEvidence"]["shape"]
            role=row["candidateRole"]
            if role=="LATERAL_LIMB_CANDIDATE" and shape0=="FLAT_BROAD":
                row["candidateRole"]="WING_LIKE_CANDIDATE"
            elif role=="AXIAL_EXTENSION_CANDIDATE" and shape0 in ("SLENDER_TAPERED","SLENDER_CHAIN"):
                row["candidateRole"]="TAIL_LIKE_CANDIDATE"
            elif role in ("UNKNOWN","PAIRED_APPENDAGE") and shape0=="SLENDER_TAPERED" and len(row["joints"])>=3:
                row["candidateRole"]="TENTACLE_LIKE_CANDIDATE"
        for pair in anatomy["pairs"]:
            roles={row["candidateRole"] for row in appendages if row["tip"] in pair["tips"]}
            if roles=={"WING_LIKE_CANDIDATE"}:
                pair["role"]="WING_LIKE_CANDIDATE"
        auto_info={"method":"GEODESIC_BAND_COMPONENT_TREE","rootSeed":seed,
                   "rootInference":root_evidence,"appendages":appendages,"semanticRecognition":False,
                   "anatomyCandidates":anatomy,
                   "surfaceParts":len(part_sizes),"virtualSeams":virtual_seams,
                   "bandWidth":width,"jointNames":labels0,"branchJoints":int((child_counts>1).sum()),
                   "sections":[{"band":c0["band"],"samples":len(c0["members"]),"parent":c0["parent"]}
                               for c0 in components]}
    else:
        rows=skeleton.get("joints")
    if not isinstance(rows, list) or not 2 <= len(rows) <= 50:
        raise ValueError("관절 2~50개 필요")
    names, points, parents = [], [], []
    for i, row in enumerate(rows):
        name, parent = row.get("name"), row.get("parent")
        if ("position" in row) == ("relativePosition" in row):
            raise ValueError("관절 절대 위치 또는 외형 비율 위치 중 하나 필요")
        point = np.asarray(row.get("position", row.get("relativePosition")), dtype=np.float64)
        if "relativePosition" in row and (np.any(point < 0) or np.any(point > 1)):
            raise ValueError("외형 비율 위치는 0~1")
        if (not isinstance(name, str) or not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,63}", name)
                or name in names or point.shape != (3,) or not np.isfinite(point).all()
                or (i == 0 and (name != "Root" or parent is not None))
                or (i > 0 and parent not in names)):
            raise ValueError("관절 이름·부모·메시 로컬 위치 오류")
        names.append(name)
        points.append(point)
        parents.append(-1 if i == 0 else names.index(parent))
    points = np.asarray(points)
    # 선택형 외형 맞춤: 의미/부모는 명시된 공용 리그 템플릿을 따르고,
    # 실제 메시의 지정 단면에서 중심을 추론한다. 종족을 이름으로 추측하지 않는다.
    fitted = []
    unique_pos = np.unique(all_pos, axis=0)
    for i, row in enumerate(rows):
        if "relativePosition" in row:
            points[i] = lo + points[i] * (hi - lo)
        fit = row.get("fit")
        if fit is not None:
            if "relativePosition" not in row or not isinstance(fit, dict):
                raise ValueError("외형 맞춤은 상대 위치 관절에만 지원")
            axis = fit.get("axis")
            band = float(fit.get("band", .08))
            radius = float(fit.get("radius", .20))
            if axis not in ("X", "Y", "Z") or not .01 <= band <= .25 or not .03 <= radius <= .5:
                raise ValueError("외형 단면 맞춤 범위 오류")
            ax = "XYZ".index(axis)
            other = [k for k in range(3) if k != ax]
            base = points[i].copy()
            delta = unique_pos - base
            region = unique_pos[(np.abs(delta[:, ax]) <= band * max(hi[ax]-lo[ax], extent * .01))
                                & (np.linalg.norm(delta[:, other], axis=1) <= radius * extent)]
            if len(region) < 4:
                raise ValueError("관절 주변 단면 표본 부족: 임의 위치 생성 안 함")
            center = np.median(region[:, other], axis=0)
            points[i, other] = center
            fitted.append({"joint": names[i], "axis": axis, "samples": len(region),
                           "offset": float(np.linalg.norm(points[i]-base))})
    if extent <= 1e-9 or np.any(points < lo - extent * .1) or np.any(points > hi + extent * .1):
        raise ValueError("관절 위치가 원본 외형 범위를 벗어남")
    for i, parent in enumerate(parents):
        if parent >= 0 and np.linalg.norm(points[i] - points[parent]) < extent * 1e-6:
            raise ValueError("길이 없는 관절 연결")
    before, faces, _ = mesh_world_geometry(g, sc)
    if not len(faces):
        raise ValueError("삼각형 없음")
    before_bin = g.bin
    joint_start = len(nodes)
    for i, name in enumerate(names):
        parent = parents[i]
        translation = points[i] if parent < 0 else points[i] - points[parent]
        node = {"name": name, "translation": translation.tolist()}
        children = [joint_start + k for k, p in enumerate(parents) if p == i]
        if children:
            node["children"] = children
        nodes.append(node)
    if len(mesh_nodes)==1 and normalized:
        nodes[ni].setdefault("children", []).append(joint_start)
    else:
        # 공용 뼈대를 장면 루트로 배치해 각 메시 노드와 분리한다.
        # 기존 메시/부모 계층과 원본 접근자는 변경하지 않는다.
        if j.get("scenes"):
            j["scenes"][j.get("scene",0)].setdefault("nodes",[]).append(joint_start)
        # 장면이 없는 입력에서는 Scene이 부모 없는 골격 루트를 자동 포함한다.
    inverse = np.tile(np.eye(4), (len(names), 1, 1))
    inverse[:, :3, 3] = -points
    # 각 메시의 로컬 정점을 공용 골격의 기본 자세에 연결한다.
    # IBM = inverse(JointWorldRest) @ MeshWorldRest. 동일 변환은 스킨을 공유.
    j["skins"]=[]
    skin_by_transform={}
    for i in mesh_nodes:
        m=mesh_world[i]
        key=tuple(m.reshape(-1))
        if key not in skin_by_transform:
            matrices=inverse@m
            ib=g.add_accessor(matrices.transpose(0,2,1).reshape(-1,16),5126,"MAT4")
            skin_by_transform[key]=len(j["skins"])
            j["skins"].append({"name":"VibeArticulatedRig","joints":list(range(joint_start,joint_start+len(names))),
                               "skeleton":joint_start,"inverseBindMatrices":ib})
        nodes[i]["skin"]=skin_by_transform[key]
    # 선택형 표면 거리 리깅: 실제 삼각형 연결을 따라 관절 영향이 전달된다.
    # 떨어진 부품이 공간상 가까워도 연결되지 않은 면으로 영향이 새지 않는다.
    weight_mode = skeleton.get("weightMode", "surface" if auto_branches is not None else "distance")
    if weight_mode not in ("distance", "surface"):
        raise ValueError("지원하지 않는 스킨 가중치 방식")
    surface_distances = None
    surface_info = None
    if weight_mode == "surface":
        import heapq
        if len(all_pos) > 40000 or len(faces) > 40000:
            raise ValueError("표면 거리 리깅 작업량 초과")
        vertices, weld = np.unique(all_pos, axis=0, return_inverse=True)
        weld = weld.reshape(-1)
        triangles, offset = [], 0
        for p, pos in zip(prims, positions):
            ix = g.accessor(p["indices"]).astype(np.int64) if "indices" in p else np.arange(len(pos))
            if not len(ix) or len(ix)%3 or ix.min()<0 or ix.max()>=len(pos):
                raise ValueError("표면 거리 삼각형 인덱스 오류")
            triangles.append(weld[offset+ix.reshape(-1,3)])
            offset += len(pos)
        tri = np.concatenate(triangles)
        edges = np.unique(np.sort(np.concatenate((tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]])),axis=1),axis=0)
        graph = [[] for _ in vertices]
        for u,v in edges:
            if u==v:
                continue
            cost=float(np.linalg.norm(vertices[u]-vertices[v]))
            graph[u].append((int(v),cost))
            graph[v].append((int(u),cost))
        # 검증된 근접 접합만 같은 스킨 거리장에 전달한다. 원본 면/정점은 불변.
        if virtual_seams:
            vertex_lookup={tuple(v):i for i,v in enumerate(vertices)}
            for seam in virtual_seams:
                u=vertex_lookup.get(tuple(seam["a"])); v=vertex_lookup.get(tuple(seam["b"]))
                if u is None or v is None:
                    raise ValueError("자동 분리 표면 접합 좌표 불일치")
                cost=max(float(seam["gap"]),extent*1e-8)
                graph[u].append((v,cost)); graph[v].append((u,cost))
        # 관절마다 가장 가까운 표면 정점을 시작점으로 지정하고 최단 표면 거리를 계산.
        # UV/재질 이음의 동일 좌표는 같은 정점으로 취급해 가중치 불연속을 방지한다.
        distances=np.full((len(vertices),len(names)),np.inf)
        seeds=[]
        for i,point in enumerate(points):
            direct=np.linalg.norm(vertices-point,axis=1)
            seed=int(np.argmin(direct))
            seeds.append(seed)
            dist=distances[:,i]
            dist[seed]=direct[seed]
            queue=[(float(dist[seed]),seed)]
            while queue:
                d,u=heapq.heappop(queue)
                if d>dist[u]:
                    continue
                for v,cost in graph[u]:
                    nd=d+cost
                    if nd<dist[v]:
                        dist[v]=nd
                        heapq.heappush(queue,(nd,v))
        if not np.isfinite(distances).any(axis=1).all():
            raise ValueError("관절 시작점이 없는 분리 메시: 관절 배치 필요")
        surface_distances=distances[weld]
        surface_info={"surfaceVertices":len(vertices),"surfaceEdges":len(edges),
                      "jointSeedVertices":seeds,"unreachableJointVertexPairs":int(np.isinf(distances).sum()),
                      "exactPositionWeld":True,"virtualSeamCount":len(virtual_seams)}
    influences = np.zeros(len(names), dtype=np.int64)
    multi = 0
    vertex_offset=0
    for p, pos in zip(prims, positions):
        # 연속 거리장 기반 상위 4개 관절 가중치. 메시/UV/재질의 원본 접근자는 그대로 유지.
        # 종별 의미와 접지는 명시 관절 위치 및 후속 실제 동작 검사에서 확인한다.
        # 최대 50개 관절이므로 8비트 인덱스가 손실 없이 충분하다.
        ids = np.zeros((len(pos), 4), dtype=np.uint8)
        weights = np.zeros((len(pos), 4), dtype=np.float64)
        k = min(4, len(names))
        for start in range(0, len(pos), 8192):
            stop = min(start + 8192, len(pos))
            if surface_distances is None:
                dist = np.linalg.norm(pos[start:stop, None, :] - points[None, :, :], axis=2)
            else:
                dist = surface_distances[vertex_offset+start:vertex_offset+stop]
            order = np.argsort(dist, axis=1, kind="stable")[:, :k]
            near = np.take_along_axis(dist, order, axis=1)
            w = 1.0 / np.maximum(near, extent * .015) ** 4
            w /= w.sum(axis=1, keepdims=True)
            w[w < .005] = 0
            w /= w.sum(axis=1, keepdims=True)
            ids[start:stop, :k], weights[start:stop, :k] = order, w
        if not np.isfinite(weights).all() or not np.allclose(weights.sum(axis=1), 1.0, atol=1e-6):
            raise ValueError("가중치 정규화 실패")
        vertex_offset += len(pos)
        active = weights > .005
        multi += int((active.sum(axis=1) > 1).sum())
        np.add.at(influences, ids[active], 1)
        p["attributes"]["JOINTS_0"] = g.add_accessor(ids, 5121, "VEC4", 34962)
        p["attributes"]["WEIGHTS_0"] = g.add_accessor(weights, 5126, "VEC4", 34962)
    if np.count_nonzero(influences) < 2 or (not multi and weight_mode != "surface"):
        raise ValueError("다관절 변형에 필요한 가중치 부족")
    # 범용 모션 제작: 명시된 관절 축·각도·타이밍에서 실제 회전 키프레임 생성.
    # 게임 이동, 피해, 루트 이동 권한은 생성하지 않는다.
    specs = skeleton.get("motions", [])
    if not isinstance(specs, list) or len(specs) > 24:
        raise ValueError("모션 24개 이하 필요")
    if specs and len(all_pos) * len(specs) > 750_000:
        raise ValueError("모션 변형 검사 작업량 초과: 원본 경량화 필요")
    motion_evidence, clip_names = [], set()
    authored = {}
    motion_originals = {}
    for clip in specs:
        name = clip.get("name")
        sequence = clip.get("sequence")
        retarget = clip.get("retarget")
        gait=clip.get("gait")
        combat=clip.get("combat")
        if combat is not None and (not isinstance(combat,dict) or clip.get("loop",False) is not False
                or retarget is not None or sequence is not None or clip.get("tracks") or clip.get("generators")
                or clip.get("contacts") or clip.get("autoGroundContact") or clip.get("collisionPairs")
                or clip.get("secondaryMotion") or clip.get("strandPhysics")):
            raise ValueError("자동 전투 자세는 비반복 독립 모션 또는 단발 이동 자세와만 결합")
        if combat is not None:
            required_gait={"airStrike":"jump","knockdownGetup":"knockdownGetup"}.get(combat.get("mode"))
            if required_gait is not None:
                if gait is None:
                    gait={"mode":required_gait,"forward":combat.get("forward",[0,0,1])}
                elif not isinstance(gait,dict) or gait.get("mode")!=required_gait:
                    raise ValueError("전투 자세와 하체 동작 단계 불일치")
        if gait is not None and (not isinstance(gait,dict) or retarget is not None or sequence is not None
                or clip.get("tracks") or clip.get("generators") or clip.get("contacts")
                or clip.get("autoGroundContact") or clip.get("collisionPairs")
                or clip.get("secondaryMotion") or clip.get("strandPhysics")):
            raise ValueError("자동 이동 자세는 독립 모션으로 제작")
        transferred = []
        transfer_info = None
        segments = []
        duration = float(clip.get("duration", 0))
        tracks = clip.get("tracks", {})
        generators = clip.get("generators", [])
        if not isinstance(tracks, dict) or not isinstance(generators, list) or len(generators) > 12:
            raise ValueError("동작 생성 그룹 범위 오류")
        tracks = dict(tracks)
        generated = {}
        for group in generators:
            if not isinstance(group, dict):
                raise ValueError("동작 생성 그룹 형식 오류")
            chain = group.get("joints")
            axis = np.asarray(group.get("axis"), dtype=float)
            mode = group.get("mode", "wave")
            amplitude = float(group.get("amplitudeDegrees", 25))
            bias = float(group.get("biasDegrees", 0))
            phase = float(group.get("phaseCycles", 0))
            step = float(group.get("phaseStepCycles", .125))
            cycles = float(group.get("cycles", 1))
            taper = float(group.get("taper", 0))
            limit = float(group.get("limitDegrees", 90))
            if (not isinstance(chain, list) or not 1 <= len(chain) <= 49 or len(set(chain)) != len(chain)
                    or any(n not in names or n == "Root" or n in tracks or n in generated for n in chain)
                    or axis.shape != (3,) or not np.isfinite(axis).all() or np.linalg.norm(axis) < 1e-8
                    or mode not in ("wave", "pulse")
                    or not all(math.isfinite(x) for x in (amplitude,bias,phase,step,cycles,taper,limit))
                    or not 0 < amplitude <= 170 or not 0 < limit <= 170 or abs(bias)+amplitude > limit
                    or not -4 <= phase <= 4 or not -.5 <= step <= .5 or not .25 <= cycles <= 4 or not 0 <= taper <= .95
                    or (clip.get("loop") is True and mode == "wave" and cycles != round(cycles))):
                raise ValueError("동작 생성 관절·진폭·위상·제한 오류")
            for i, joint in enumerate(chain):
                local_amp = amplitude * (1-taper*i/max(1,len(chain)-1))
                generated[joint] = {"axis":axis.tolist(),"mode":mode,"amplitude":local_amp,"bias":bias,
                                    "phase":phase+i*step,"cycles":cycles,"limitDegrees":limit}
        if retarget is not None:
            # 기존 승인 GLB의 관절 회전만 가져온다. 원본 메시/루트 이동/
            # 게임 이동 권한을 복사하지 않고 명시 대응표로 새 관절에 적용한다.
            if (not isinstance(retarget,dict) or tracks or generated or sequence is not None
                    or "duration" in clip):
                raise ValueError("모션 재사용은 원본·대응 관절·속도만 지정")
            source=retarget.get("source")
            source_clip=retarget.get("clip")
            mapping=retarget.get("mapping")
            automatic=retarget.get("autoMap",mapping is None)
            adapt_branches=retarget.get("adaptBranches",False)
            if (type(automatic) is not bool or type(adapt_branches) is not bool
                    or (automatic and mapping is not None) or (adapt_branches and not automatic)):
                raise ValueError("자동 대응·분기 적응과 수동 대응표 동시 지정 금지")
            speed=float(retarget.get("speed",1.))
            if (not isinstance(source,str) or not source or not isinstance(source_clip,str)
                    or (not automatic and (not isinstance(mapping,dict) or not 1<=len(mapping)<=49
                        or set(mapping)-set(names) or "Root" in mapping))
                    or not math.isfinite(speed) or not .5<=speed<=2):
                raise ValueError("재사용 원본·대응 관절·속도 범위 오류")
            source_path=Path(source)
            if not source_path.is_absolute():
                source_path=Path(__file__).resolve().parents[2]/source_path
            donor_raw,donor_original,donor_proof=approved_original(source_path,game)
            donor=Glb(donor_raw)
            dj=donor.j
            if (len(donor_raw)<20 or struct.unpack_from("<II",donor_raw,4)!=(2,len(donor_raw))
                    or len(dj.get("buffers",[]))!=1 or dj["buffers"][0].get("uri")
                    or dj.get("extensionsUsed") or dj.get("extensionsRequired") or dj.get("extensions")
                    or not 1<=len(dj.get("skins",[]))<=12 or len(dj.get("nodes",[]))>512):
                raise ValueError("내장 공용 골격 원본만 모션 재사용 지원")
            donor_nodes=dj.get("nodes",[])
            joint_ids=dj["skins"][0]["joints"]
            if any(s.get("joints")!=joint_ids or s.get("skeleton")!=dj["skins"][0].get("skeleton") for s in dj["skins"]):
                raise ValueError("서로 다른 원본 골격의 혼합 모션 재사용 보류")
            by_name={}
            for ji in joint_ids:
                label=donor_nodes[ji].get("name")
                if not isinstance(label,str) or label in by_name:
                    raise ValueError("원본 관절 이름 중복 또는 누락")
                by_name[label]=ji
            matching=[a0 for a0 in dj.get("animations",[]) if a0.get("name")==source_clip]
            if len(matching)!=1:
                raise ValueError("원본 동작 이름 누락 또는 중복")
            da=matching[0]
            automatic_evidence=None
            if automatic:
                # 이름에 의존하지 않는 자동 대응: 관절 트리 또는 축약된 가지
                # 구조, 실제 뼈 방향, 상대 길이를 함께 비교한다.
                if not 2<=len(joint_ids)<=50 or len(set(joint_ids))!=len(joint_ids):
                    raise ValueError("자동 대응 원본 관절 수 또는 중복 오류")
                joint_set=set(joint_ids)
                source_parent={}
                for i,node in enumerate(donor_nodes):
                    for child in node.get("children",[]):
                        if child in joint_set:
                            if child in source_parent:
                                raise ValueError("원본 관절 부모 중복")
                            source_parent[child]=i
                roots=[i for i in joint_ids if source_parent.get(i) not in joint_set]
                if len(roots)!=1:
                    raise ValueError("자동 대응 원본 루트 불명확")
                root=roots[0]
                # 기존 엔진이 제작한 단일 메시 리그도 자동 재사용한다.
                # 비관절 상위 노드는 단위 변환이고 애니메이션되지 않을 때만 허용.
                ancestor=root
                ancestor_seen=set()
                animated_nodes={ch.get("target",{}).get("node") for ch in da.get("channels",[])}
                while True:
                    owner=[i for i,node in enumerate(donor_nodes) if ancestor in node.get("children",[])]
                    if not owner:
                        break
                    if len(owner)!=1 or owner[0] in ancestor_seen or owner[0] in joint_set:
                        raise ValueError("자동 대응 원본 상위 계층 모호")
                    ancestor=owner[0]
                    ancestor_seen.add(ancestor)
                    if (ancestor in animated_nodes or donor_nodes[ancestor].get("extensions")
                            or not np.allclose(node_local(donor_nodes[ancestor]),np.eye(4),rtol=0,atol=1e-7)):
                        raise ValueError("자동 대응 원본 상위 변환 정규화 필요")
                sc_children={i:[] for i in joint_ids}
                for i in joint_ids:
                    if i!=root:
                        sc_children[source_parent[i]].append(i)
                tc_children={i:[] for i in range(len(names))}
                for i in range(1,len(names)):
                    tc_children[parents[i]].append(i)
                def mulq(a,b):
                    return np.r_[a[3]*b[:3]+b[3]*a[:3]+np.cross(a[:3],b[:3]),a[3]*b[3]-a[:3]@b[:3]]
                sworld={}
                squats={}
                sig_s={}
                visiting=set()
                def walk_source(i,parent_q,parent_pos):
                    if i in visiting or i in sworld:
                        raise ValueError("원본 관절 순환 또는 중복")
                    visiting.add(i)
                    node=donor_nodes[i]
                    q=np.asarray(node.get("rotation",[0.,0.,0.,1.]),float)
                    t=np.asarray(node.get("translation",[0.,0.,0.]),float)
                    if ("matrix" in node or node.get("extensions") or q.shape!=(4,) or t.shape!=(3,)
                            or not np.isfinite(q).all() or not np.isfinite(t).all()
                            or abs(np.linalg.norm(q)-1)>.001 or not np.allclose(node.get("scale",[1,1,1]),[1,1,1])):
                        raise ValueError("자동 대응 원본 기본 변환 오류")
                    squats[i]=mulq(parent_q,q/np.linalg.norm(q))
                    sworld[i]=parent_pos+quat_mat(parent_q)@t
                    sig_s[i]=tuple(sorted(walk_source(c,squats[i],sworld[i]) for c in sc_children[i]))
                    visiting.remove(i)
                    return sig_s[i]
                sig_t={}
                def walk_target(i):
                    sig_t[i]=tuple(sorted(walk_target(c) for c in tc_children[i]))
                    return sig_t[i]
                same_tree=walk_source(root,np.array([0.,0.,0.,1.]),np.zeros(3))==walk_target(0)
                if len(sworld)!=len(joint_ids):
                    raise ValueError("자동 대응 원본 관절 연결 누락")
                slens=[np.linalg.norm(sworld[i]-sworld[source_parent[i]]) for i in joint_ids if i!=root]
                tlens=[np.linalg.norm(points[i]-points[parents[i]]) for i in range(1,len(names))]
                if min(slens+tlens)<1e-8:
                    raise ValueError("자동 대응 길이 없는 뼈")
                scale_s=float(sum(slens)); scale_t=float(sum(tlens))
                if same_tree:
                    pairs={0:root}
                    evidence=[]
                    pending=[0]
                    while pending:
                        ti=pending.pop(0); si=pairs[ti]
                        remaining=set(sc_children[si])
                        for child in tc_children[ti]:
                            tv=points[child]-points[ti]
                            tl=float(np.linalg.norm(tv))
                            candidates=[]
                            for sj in remaining:
                                if sig_s[sj]!=sig_t[child]:
                                    continue
                                sv=sworld[sj]-sworld[si]
                                sl=float(np.linalg.norm(sv))
                                cosine=float(np.clip((sv/sl)@(tv/tl),-1,1))
                                ratio=(sl/scale_s)/(tl/scale_t)
                                if cosine<.3 or not .2<=ratio<=5:
                                    continue
                                score=cosine-.18*abs(math.log(ratio))
                                candidates.append((score,sj,cosine,ratio))
                            candidates.sort(reverse=True)
                            if not candidates or (len(candidates)>1 and candidates[0][0]-candidates[1][0]<.12):
                                raise ValueError("자동 대응 불명확한 분기: 명시 관절 대응 필요")
                            score,sj,cosine,ratio=candidates[0]
                            pairs[child]=sj
                            remaining.remove(sj)
                            pending.append(child)
                            evidence.append({"target":names[child],"source":donor_nodes[sj]["name"],
                                             "directionCosine":cosine,"relativeLengthRatio":ratio,
                                             "margin":None if len(candidates)==1 else score-candidates[1][0]})
                    animated={ch.get("target",{}).get("node") for ch in da.get("channels",[])
                              if ch.get("target",{}).get("path")=="rotation"}
                    mapping={}
                    for ti,si in pairs.items():
                        if ti==0 or si not in animated:
                            continue
                        # 기존 기본 회전의 로컬 축을 모델 좌표로 옮긴 뒤
                        # 대응하는 뼈 방향을 최소 회전으로 맞춘다.
                        if len(tc_children[ti])==1:
                            tc=tc_children[ti][0]; sj=pairs[tc]
                            u=sworld[sj]-sworld[si]; v=points[tc]-points[ti]
                        else:
                            u=sworld[si]-sworld[source_parent[si]]
                            v=points[ti]-points[parents[ti]]
                        u=u/np.linalg.norm(u); v=v/np.linalg.norm(v)
                        d=float(np.clip(u@v,-1,1))
                        if d<-.95:
                            raise ValueError("자동 대응 회전축 반전: 명시 기준축 필요")
                        align=np.r_[np.cross(u,v),1+d]
                        align/=np.linalg.norm(align)
                        basis=mulq(align,squats[si])
                        mapping[names[ti]]={"joint":donor_nodes[si]["name"],"basis":(basis/np.linalg.norm(basis)).tolist()}
                    if not mapping:
                        raise ValueError("자동 대응에 재사용 가능한 비루트 회전 없음")
                    automatic_evidence={"method":"TREE_DIRECTION_LENGTH_MATCH",
                                        "matchedJoints":len(pairs),"rotationChannels":len(mapping),
                                        "pairs":evidence,"semanticRecognition":False}
                else:
                    # 가지의 연결 관계는 유지하면서 사슬별 관절 밀도 차이를 허용한다.
                    # 이름 대신 분기 구조, 실제 방향, 정규화 길이로 전신 가지를 대응한다.
                    def chains(i, children):
                        result=[]
                        for child in children[i]:
                            chain=[child]
                            while len(children[chain[-1]])==1:
                                chain.append(children[chain[-1]][0])
                            result.append(chain)
                        return result
                    def branch_signature(i, children):
                        return tuple(sorted(branch_signature(ch[-1],children) for ch in chains(i,children)))
                    different_branches=branch_signature(root,sc_children)!=branch_signature(0,tc_children)
                    if different_branches and not adapt_branches:
                        raise ValueError("자동 대응 분기 구조 불일치")
                    animated={ch.get("target",{}).get("node") for ch in da.get("channels",[])
                              if ch.get("target",{}).get("path")=="rotation"}
                    # 분기 적응은 원본의 모든 비루트 회전 채널 보존이 조건.
                    # 원본의 정적인 말단 및 대상의 여분 사지는 강제로 대응하지 않는다.
                    required=set(animated & joint_set)-{root}
                    for sj in list(required):
                        cursor=sj
                        while cursor!=root:
                            required.add(cursor)
                            cursor=source_parent[cursor]
                    matched_source=set()
                    matched_target=set()
                    span_s=max(float(np.linalg.norm(sworld[i]-sworld[root])) for i in joint_ids)
                    span_t=max(float(np.linalg.norm(points[i]-points[0])) for i in range(len(names)))
                    mapping={}
                    evidence=[]
                    covered=set()
                    pending=[(0,root)]
                    def intervals(origin,chain,positions):
                        lengths=np.array([np.linalg.norm(positions[y]-positions[x])
                                          for x,y in zip([origin]+chain[:-1],chain)])
                        return np.r_[0.,np.cumsum(lengths)/sum(lengths)]
                    while pending:
                        ti,si=pending.pop(0)
                        target_chains=chains(ti,tc_children)
                        remaining=chains(si,sc_children)
                        chain_pairs=[]
                        if different_branches:
                            # 원본 활성 사슬을 기준으로 대응 후보를 만든 뒤 상호 유일성을 확인.
                            # 여분 사지 때문에 전체 뼈 길이 합이 달라져도 비교가 흔들리지 않도록
                            # 루트에서 가장 먼 관절 거리로 비율을 정규화한다.
                            candidates_by_source={}
                            candidates_by_target={}
                            for sx,sc0 in enumerate(remaining):
                                if not any(j in required for j in sc0):
                                    continue
                                sv=sworld[sc0[-1]]-sworld[si]
                                sl=float(np.linalg.norm(sv))
                                for tx,tc in enumerate(target_chains):
                                    tv=points[tc[-1]]-points[ti]
                                    tl=float(np.linalg.norm(tv))
                                    if min(tl,sl,span_s,span_t)<1e-8:
                                        continue
                                    cosine=float(np.clip(tv@sv/(tl*sl),-1,1))
                                    ratio=(sl/span_s)/(tl/span_t)
                                    needed_children=sum(any(j in required for j in branch) for branch in chains(sc0[-1],sc_children))
                                    if needed_children>len(tc_children[tc[-1]]) or cosine<.80 or not .40<=ratio<=2.5:
                                        continue
                                    score=cosine-.22*abs(math.log(ratio))
                                    candidates_by_source.setdefault(sx,[]).append((score,tx,cosine,ratio))
                                    candidates_by_target.setdefault(tx,[]).append((score,sx))
                            for sx,sc0 in enumerate(remaining):
                                if not any(j in required for j in sc0):
                                    continue
                                options=sorted(candidates_by_source.get(sx,[]),reverse=True)
                                if not options or (len(options)>1 and options[0][0]-options[1][0]<.15):
                                    raise ValueError("분기 적응 활성 사슬 대응 불명확")
                                score,tx,cosine,ratio=options[0]
                                reverse=sorted(candidates_by_target[tx],reverse=True)
                                if reverse[0][1]!=sx or (len(reverse)>1 and reverse[0][0]-reverse[1][0]<.15):
                                    raise ValueError("분기 적응 상호 유일 대응 실패")
                                chain_pairs.append((target_chains[tx],sc0,cosine,ratio))
                        else:
                            for tc in target_chains:
                                tv=points[tc[-1]]-points[ti]
                                tl=float(np.linalg.norm(tv))
                                candidates=[]
                                for sc0 in remaining:
                                    if branch_signature(tc[-1],tc_children)!=branch_signature(sc0[-1],sc_children):
                                        continue
                                    sv=sworld[sc0[-1]]-sworld[si]
                                    sl=float(np.linalg.norm(sv))
                                    if min(tl,sl)<1e-8:
                                        continue
                                    cosine=float(np.clip(tv@sv/(tl*sl),-1,1))
                                    ratio=(sl/scale_s)/(tl/scale_t)
                                    if cosine>=.3 and .2<=ratio<=5:
                                        candidates.append((cosine-.18*abs(math.log(ratio)),sc0,cosine,ratio))
                                candidates.sort(key=lambda row:row[0],reverse=True)
                                if not candidates or (len(candidates)>1 and candidates[0][0]-candidates[1][0]<.12):
                                    raise ValueError("자동 대응 사슬 분기 불명확")
                                score,sc0,cosine,ratio=candidates[0]
                                remaining.remove(sc0)
                                chain_pairs.append((tc,sc0,cosine,ratio))
                        for tc,sc0,cosine,ratio in chain_pairs:
                            matched_source.update(sc0)
                            matched_target.update(tc)
                            pending.append((tc[-1],sc0[-1]))
                            sb=intervals(si,sc0,sworld)
                            tb=intervals(ti,tc,points)
                            for k,sj in enumerate(sc0):
                                if sj not in animated:
                                    continue
                                weight_sum=0.
                                for h,tj in enumerate(tc):
                                    overlap=min(sb[k+1],tb[h+1])-max(sb[k],tb[h])
                                    if overlap<=1e-9:
                                        continue
                                    weight=float(overlap/(sb[k+1]-sb[k]))
                                    u=sworld[sj]-sworld[source_parent[sj]]
                                    v=points[tj]-points[parents[tj]]
                                    u=u/np.linalg.norm(u); v=v/np.linalg.norm(v)
                                    d=float(np.clip(u@v,-1,1))
                                    if d<(.65 if different_branches else .3):
                                        raise ValueError("자동 대응 사슬 회전축 불일치")
                                    align=np.r_[np.cross(u,v),1+d]
                                    align/=np.linalg.norm(align)
                                    basis=mulq(align,squats[sj])
                                    mapping.setdefault(names[tj],{"components":[]})["components"].append({
                                        "joint":donor_nodes[sj]["name"],
                                        "basis":(basis/np.linalg.norm(basis)).tolist(),"weight":weight})
                                    weight_sum+=weight
                                if abs(weight_sum-1.)>1e-6:
                                    raise ValueError("자동 대응 회전 배분 누락")
                                covered.add(sj)
                            evidence.append({"targetChain":[names[i] for i in tc],
                                             "sourceChain":[donor_nodes[i]["name"] for i in sc0],
                                             "directionCosine":cosine,"relativeLengthRatio":ratio})
                    if not mapping or covered!=(animated & joint_set)-{root}:
                        raise ValueError("자동 대응 회전 채널 연결 누락")
                    automatic_evidence={"method":"ACTIVE_BRANCH_ADAPTATION" if different_branches else "BRANCH_CHAIN_ARCLENGTH_MATCH",
                                        "matchedJoints":1+sum(len(e["targetChain"]) for e in evidence),
                                        "rotationChannels":len(mapping),"pairs":evidence,
                                        "sourceJoints":len(joint_ids),"targetJoints":len(names),
                                        "unmappedSourceJoints":[donor_nodes[i]["name"] for i in joint_ids if i!=root and i not in matched_source],
                                        "unmappedTargetJoints":[names[i] for i in range(1,len(names)) if i not in matched_target],
                                        "sourceAnimatedRotationCoverage":len(covered),
                                        "unmappedTargetLocalPose":"REST","semanticRecognition":False}
            used=set()
            end=0.
            entries=[]
            for target,entry in mapping.items():
                if automatic and isinstance(entry,dict) and "components" in entry:
                    entries.extend((target,part) for part in entry["components"])
                else:
                    entries.append((target,entry))
            for target,entry in entries:
                if isinstance(entry,str):
                    entry={"joint":entry}
                if not isinstance(entry,dict):
                    raise ValueError("모션 재사용 관절 대응 형식 오류")
                source_joint=entry.get("joint")
                basis_q=np.asarray(entry.get("basis",[0.,0.,0.,1.]),float)
                limit=float(entry.get("limitDegrees",170))
                weight=float(entry.get("weight",1.)) if automatic else 1.
                pair=(target,source_joint)
                distributed=automatic and not same_tree
                if (source_joint not in by_name or pair in used
                        or (not distributed and any(s==source_joint for _,s in used))
                        or not math.isfinite(weight) or not 0<weight<=1.000001
                        or basis_q.shape!=(4,) or not np.isfinite(basis_q).all()
                        or abs(np.linalg.norm(basis_q)-1)>.001
                        or not math.isfinite(limit) or not 0<limit<=170):
                    raise ValueError("원본 관절·기준 회전·제한 오류")
                used.add(pair)
                ji=by_name[source_joint]
                dn=donor_nodes[ji]
                if "matrix" in dn or dn.get("extensions") or not np.allclose(dn.get("scale",[1,1,1]),[1,1,1]):
                    raise ValueError("원본 관절 행렬/비정규 스케일은 수동 변환 필요")
                rest_q=np.asarray(dn.get("rotation",[0.,0.,0.,1.]),float)
                if rest_q.shape!=(4,) or not np.isfinite(rest_q).all() or abs(np.linalg.norm(rest_q)-1)>.001:
                    raise ValueError("원본 기본 회전 오류")
                channels=[ch for ch in da.get("channels",[]) if ch.get("target",{}).get("node")==ji
                          and ch.get("target",{}).get("path")=="rotation"]
                if len(channels)!=1:
                    raise ValueError("대응 원본 관절 회전 채널 누락 또는 중복")
                sampler=da["samplers"][channels[0]["sampler"]]
                interpolation=sampler.get("interpolation","LINEAR")
                if interpolation not in ("LINEAR","STEP"):
                    raise ValueError("원본 삼차 보간 회전은 수동 변환 필요")
                for ai in (sampler["input"],sampler["output"]):
                    acc=dj["accessors"][ai]
                    if acc.get("componentType")!=5126 or acc.get("sparse") or acc.get("extensions") or acc["count"]>18000:
                        raise ValueError("원본 회전 접근자 형식 또는 작업량 초과")
                t0=donor.accessor(sampler["input"]).reshape(-1)
                q0=donor.accessor(sampler["output"])
                if (len(t0)<2 or q0.shape!=(len(t0),4) or not np.isfinite(t0).all()
                        or not np.isfinite(q0).all() or t0[0]<0 or t0[-1]>30
                        or np.any(np.diff(t0)<=0) or np.max(np.abs(np.linalg.norm(q0,axis=1)-1))>.001):
                    raise ValueError("원본 회전 키프레임 오류")
                end=max(end,float(t0[-1]))
                transferred.append((target,t0,q0,rest_q/np.linalg.norm(rest_q),
                                    basis_q/np.linalg.norm(basis_q),limit,interpolation,min(1.,weight)))
            duration=end/speed
            motion_originals[donor_original["sha256"]]=donor_original
            transfer_info={"source":donor_original,"clip":source_clip,"speed":speed,
                           "mapping":mapping,"automaticMapping":automatic_evidence,"method":"LOCAL_REST_DELTA_ROTATION",
                           "translationCopied":False,"scaleCopied":False}
        if sequence is not None:
            if (not isinstance(sequence, list) or not 2 <= len(sequence) <= 8
                    or tracks or generated or clip.get("contacts") or "duration" in clip):
                raise ValueError("연결 모션은 기존 클립 2~8개와 속도·전환만 지정")
            duration = 0.
            for part in sequence:
                if not isinstance(part, dict) or part.get("clip") not in authored:
                    raise ValueError("앞에서 제작한 동작만 연결 가능")
                source = authored[part["clip"]]
                speed = float(part.get("speed", 1.0))
                overlap = float(part.get("blendSeconds", 0.))
                if not math.isfinite(speed) or not .5 <= speed <= 2 or not math.isfinite(overlap):
                    raise ValueError("연결 속도·전환 시간 오류")
                length = source["duration"] / speed
                if (not segments and overlap != 0) or (segments and not .05 <= overlap <= .4 * min(length, segments[-1]["length"])):
                    raise ValueError("연결 전환은 양쪽 동작 길이의 40% 이내")
                start = duration - overlap
                duration = start + length
                segments.append({"clip": part["clip"], "start": start, "end": duration,
                                 "length": length, "speed": speed, "overlap": overlap,
                                 "sourceDuration": source["duration"]})
        if (not isinstance(name, str) or not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,63}", name)
                or name in clip_names or not math.isfinite(duration) or not .25 <= duration <= 15
                or not isinstance(tracks, dict) or (not tracks and not generated and not segments and not transferred and gait is None and combat is None) or "Root" in tracks or set(tracks) - set(names)):
            raise ValueError("모션 이름·시간·관절 범위 오류")
        clip_names.add(name)
        times = np.linspace(0, duration, math.ceil(duration * 30) + 1)
        time_id = g.add_accessor(times, 5126, "SCALAR", minmax=True)
        anim = {"name": name, "samplers": [], "channels": []}
        moving = 0
        for joint, track in generated.items():
            # 관절 그룹의 위상차·진폭만으로 30Hz 실제 회전값을 제작한다.
            # 파동: 주기 반복. 펄스: 준비-발동-복귀, 양끝은 중립 자세.
            phase = times / duration
            if track["mode"] == "wave":
                degrees = track["bias"] + track["amplitude"] * np.sin(2*np.pi*(phase*track["cycles"]-track["phase"]))
            else:
                envelope = np.sin(np.pi*phase)**2
                degrees = track["bias"] + track["amplitude"] * envelope * np.sin(2*np.pi*(phase*track["cycles"]-track["phase"]))
            if clip.get("loop") is True:
                degrees[-1]=degrees[0]
            axis=np.asarray(track["axis"],float)
            axis/=np.linalg.norm(axis)
            angle=np.deg2rad(degrees)/2
            vals=np.c_[np.sin(angle)[:,None]*axis,np.cos(angle)]
            if np.ptp(degrees)>.001 and influences[names.index(joint)]:
                moving+=1
            oi=g.add_accessor(vals,5126,"VEC4")
            si=len(anim["samplers"])
            anim["samplers"].append({"input":time_id,"output":oi,"interpolation":"LINEAR"})
            anim["channels"].append({"sampler":si,"target":{"node":joint_start+names.index(joint),"path":"rotation"}})
        for joint, track in tracks.items():
            axis = np.asarray(track.get("axis"), dtype=float)
            keys = np.asarray(track.get("keys"), dtype=float)
            limit = float(track.get("limitDegrees", 90))
            if (axis.shape != (3,) or not np.isfinite(axis).all() or np.linalg.norm(axis) < 1e-8
                    or keys.ndim != 2 or keys.shape[1] != 2 or not 2 <= len(keys) <= 64
                    or not np.isfinite(keys).all() or keys[0, 0] != 0 or keys[-1, 0] != 1
                    or np.any(np.diff(keys[:, 0]) <= 0) or not 0 < limit <= 170
                    or np.max(np.abs(keys[:, 1])) > limit):
                raise ValueError("모션 축·키프레임·관절 한계 오류")
            if clip.get("loop") is True and keys[0, 1] != keys[-1, 1]:
                raise ValueError("반복 모션의 시작·끝 자세 불일치")
            axis /= np.linalg.norm(axis)
            phase = times / duration
            k = np.clip(np.searchsorted(keys[:, 0], phase, side="right") - 1, 0, len(keys) - 2)
            blend = (phase - keys[k, 0]) / (keys[k + 1, 0] - keys[k, 0])
            # 부드러운 가속·감속. 과도한 오버슈트 없이 관절 제한 내 유지.
            blend = blend * blend * (3 - 2 * blend)
            angle = np.deg2rad(keys[k, 1] + blend * (keys[k + 1, 1] - keys[k, 1])) / 2
            vals = np.c_[np.sin(angle)[:, None] * axis, np.cos(angle)]
            if np.ptp(keys[:, 1]) > .001 and influences[names.index(joint)]:
                moving += 1
            oi = g.add_accessor(vals, 5126, "VEC4")
            si = len(anim["samplers"])
            anim["samplers"].append({"input": time_id, "output": oi, "interpolation": "LINEAR"})
            anim["channels"].append({"sampler": si, "target": {"node": joint_start + names.index(joint), "path": "rotation"}})
        if segments:
            # 기존 실제 키프레임을 다시 샘플링한다. 전환에서는 관절별 최단 회전
            # 보간을 사용하며, 명시된 재생 속도 외 임의 게임 속도/권한은 바꾸지 않는다.
            scene = Scene(g)
            channels = sorted({ch["target"]["node"] for part in segments
                               for ch in authored[part["clip"]]["animation"]["channels"]
                               if ch["target"]["path"] == "rotation"})
            if not channels or joint_start in channels:
                raise ValueError("연결 가능한 비루트 회전 관절 없음")
            frames = {node: [] for node in channels}
            identity = [0., 0., 0., 1.]
            for tt in times:
                active = [part for part in segments if part["start"]-1e-8 <= tt <= part["end"]+1e-8]
                if not 1 <= len(active) <= 2:
                    raise ValueError("연결 모션 시간 범위 오류")
                poses = []
                for part in active:
                    local = float(np.clip((tt-part["start"])*part["speed"], 0, part["sourceDuration"]))
                    poses.append(scene.sample(authored[part["clip"]]["animation"], local))
                fraction = 0.
                if len(active) == 2:
                    fraction = float(np.clip((tt-active[1]["start"])/active[1]["overlap"],0,1))
                    fraction = fraction*fraction*(3-2*fraction)
                for node in channels:
                    q = np.asarray(poses[0].get(node,{}).get("rotation",identity),float)
                    if len(poses)==2:
                        q = slerp(q,np.asarray(poses[1].get(node,{}).get("rotation",identity),float),fraction)
                    q /= np.linalg.norm(q)
                    if frames[node] and np.dot(frames[node][-1],q)<0:
                        q=-q
                    frames[node].append(q)
            for node in channels:
                vals=np.asarray(frames[node])
                if not np.isfinite(vals).all():
                    raise ValueError("연결 모션 회전 오류")
                if clip.get("loop") is True and abs(float(vals[0]@vals[-1]))<.99999:
                    raise ValueError("연결 반복 모션 시작·끝 자세 불일치")
                if np.min(np.abs(vals@vals[0]))<.999999 and influences[node-joint_start]:
                    moving+=1
                oi=g.add_accessor(vals,5126,"VEC4")
                si=len(anim["samplers"])
                anim["samplers"].append({"input":time_id,"output":oi,"interpolation":"LINEAR"})
                anim["channels"].append({"sampler":si,"target":{"node":node,"path":"rotation"}})
        transfer_values={}
        transfer_limits={}
        for target,t0,q0,rest_q,basis_q,limit,interpolation,weight in transferred:
            # 원본 기본 자세의 회전을 제거한 후 지정 기준축으로 변환.
            # 사원수 합성은 원본과 대상 관절의 로컬 회전 차이만 전달한다.
            inv_rest=np.r_[-rest_q[:3],rest_q[3]]
            inv_basis=np.r_[-basis_q[:3],basis_q[3]]
            def compose(a0,b0):
                return np.r_[a0[3]*b0[:3]+b0[3]*a0[:3]+np.cross(a0[:3],b0[:3]),
                             a0[3]*b0[3]-a0[:3]@b0[:3]]
            values=[]
            for tt in times:
                ts=float(np.clip(tt*transfer_info["speed"],t0[0],t0[-1]))
                k=int(np.clip(np.searchsorted(t0,ts,side="right")-1,0,len(t0)-2))
                f=(ts-t0[k])/(t0[k+1]-t0[k])
                if interpolation=="STEP":
                    q=q0[-1] if ts>=t0[-1] else q0[k]
                else:
                    q=slerp(q0[k]/np.linalg.norm(q0[k]),q0[k+1]/np.linalg.norm(q0[k+1]),float(f))
                q=compose(compose(basis_q,compose(inv_rest,q)),inv_basis)
                q/=np.linalg.norm(q)
                if q[3]<0:
                    q=-q
                angle=2*math.acos(float(np.clip(q[3],-1,1)))
                if angle>math.radians(limit):
                    q=slerp([0.,0.,0.,1.],q,math.radians(limit)/angle)
                if weight<1.:
                    q=slerp([0.,0.,0.,1.],q,weight)
                if values and values[-1]@q<0:
                    q=-q
                values.append(q)
            vals=np.asarray(values)
            if target in transfer_values:
                vals=np.asarray([compose(a,b) for a,b in zip(transfer_values[target],vals)])
            transfer_values[target]=vals
            transfer_limits[target]=min(limit,transfer_limits.get(target,limit))
        for target,vals in transfer_values.items():
            vals=vals/np.linalg.norm(vals,axis=1)[:,None]
            limit=math.radians(transfer_limits[target])
            for k,q in enumerate(vals):
                if q[3]<0:
                    q=-q
                angle=2*math.acos(float(np.clip(q[3],-1,1)))
                if angle>limit:
                    q=slerp([0.,0.,0.,1.],q,limit/angle)
                if k and vals[k-1]@q<0:
                    q=-q
                vals[k]=q
            if clip.get("loop") is True and abs(float(vals[0]@vals[-1]))<.99999:
                raise ValueError("재사용 반복 동작 시작·끝 자세 불일치")
            if np.min(np.abs(vals@vals[0]))<.999999 and influences[names.index(target)]:
                moving+=1
            si=len(anim["samplers"])
            anim["samplers"].append({"input":time_id,"output":g.add_accessor(vals,5126,"VEC4"),"interpolation":"LINEAR"})
            anim["channels"].append({"sampler":si,"target":{"node":joint_start+names.index(target),"path":"rotation"}})
        # 보조 관절의 관성·탄성: 이미 제작된 구동 관절 회전으로부터
        # 감쇠 진동 방정식을 시간 적분해 실제 GLB 회전 키를 만든다.
        secondary=clip.get("secondaryMotion",[])
        if not isinstance(secondary,list) or len(secondary)>12:
            raise ValueError("보조 물리 동작 최대 12개")
        secondary_info=[]
        occupied={ch["target"]["node"] for ch in anim["channels"]}
        for entry in secondary:
            driver=entry.get("driver")
            follower=entry.get("joint")
            axis=np.asarray(entry.get("axis"),float)
            frequency=float(entry.get("frequency",2.5))
            damping=float(entry.get("damping",.65))
            gain=float(entry.get("gain",.6))
            limit=float(entry.get("limitDegrees",45))
            gravity_strength=float(entry.get("gravityStrength",0.))
            inertia_strength=float(entry.get("inertiaStrength",0.))
            gravity_direction=np.asarray(entry.get("gravityDirection",[0.,-1.,0.]),float)
            rest_direction=np.asarray(entry.get("restDirection",[0.,1.,0.]),float)
            if (not math.isfinite(gravity_strength) or not 0<=gravity_strength<=2
                    or not math.isfinite(inertia_strength) or not 0<=inertia_strength<=2
                    or gravity_direction.shape!=(3,) or rest_direction.shape!=(3,)
                    or not np.isfinite(gravity_direction).all() or not np.isfinite(rest_direction).all()
                    or min(np.linalg.norm(gravity_direction),np.linalg.norm(rest_direction))<1e-8):
                raise ValueError("중력·관성 방향 또는 강도 범위 오류")
            if (driver not in names or follower not in names or follower=="Root" or follower==driver
                    or axis.shape!=(3,) or not np.isfinite(axis).all() or np.linalg.norm(axis)<1e-8
                    or not all(math.isfinite(v) for v in (frequency,damping,gain,limit))
                    or not .5<=frequency<=8 or not .15<=damping<=1.5 or not -2<=gain<=2
                    or abs(gain)<.01 or not 0<limit<=90):
                raise ValueError("보조 관절·탄성·감쇠·각도 범위 오류")
            di,fi=names.index(driver),names.index(follower)
            dn,fn=joint_start+di,joint_start+fi
            if dn not in occupied or fn in occupied:
                raise ValueError("구동 관절 트랙 누락 또는 보조 관절 중복")
            ancestor=parents[fi]
            while ancestor>=0 and ancestor!=di:
                ancestor=parents[ancestor]
            if ancestor!=di:
                raise ValueError("보조 관절은 구동 관절의 하위 계층이어야 함")
            axis/=np.linalg.norm(axis)
            scene=Scene(g)
            drive=np.asarray([scene.sample(anim,float(t))[dn]["rotation"] for t in times])
            # 동일 축의 회전 성분을 추출하고 연속 각으로 변환.
            drive=drive/np.linalg.norm(drive,axis=1)[:,None]
            angle=np.unwrap(2*np.arctan2(drive[:,:3]@axis,drive[:,3]))
            target=angle*gain
            cap=math.radians(limit)
            gravity_bias=np.zeros(len(times))
            inertia_bias=np.zeros(len(times))
            if gravity_strength or inertia_strength:
                # 부모 좌표계의 움직임을 월드 중력 및 피벗 가속도와 비교한다.
                # 중력 강도는 정규화된 제작용 계수이며 로블록스 실시간 질량/중력값이 아니다.
                gravity_direction/=np.linalg.norm(gravity_direction)
                rest_direction-=axis*(axis@rest_direction)
                if np.linalg.norm(rest_direction)<1e-8:
                    raise ValueError("보조 물리 기준 방향과 회전축 평행")
                rest_direction/=np.linalg.norm(rest_direction)
                parent_node=joint_start+parents[fi]
                worlds=[scene.world(scene.sample(anim,float(t))) for t in times]
                rotations=np.asarray([w[parent_node][:3,:3] for w in worlds])
                pivots=np.asarray([w[fn][:3,3] for w in worlds])
                dt=float(times[1]-times[0])
                if clip.get("loop") is True:
                    core=pivots[:-1]
                    acc=(np.roll(core,-1,axis=0)-2*core+np.roll(core,1,axis=0))/(dt*dt)
                    acc=np.vstack((acc,acc[0]))
                else:
                    acc=np.gradient(np.gradient(pivots,dt,axis=0),dt,axis=0)
                # 외형 크기로 정규화한 가속도 반대 방향의 관성 지연.
                gravity_local=np.einsum("nji,j->ni",rotations,gravity_direction)
                inertia_local=np.einsum("nji,nj->ni",rotations,-acc/max(extent,1e-8))
                gravity_bias=gravity_strength*np.cross(rest_direction,gravity_local)@axis
                inertia_bias=inertia_strength*np.cross(rest_direction,np.clip(inertia_local,-4,4))@axis
                # 과도한 목표 회전을 제한하고 원래 스프링 적분 경로를 그대로 사용.
                target+=np.clip(gravity_bias,-cap,cap)+np.clip(inertia_bias,-cap,cap)
            target=np.clip(target,-cap,cap)
            omega=2*np.pi*frequency
            def advance(x,v,a,b,dt):
                # 고정 최대 240Hz 내부 단계로 감쇠 스프링을 적분.
                steps=max(1,math.ceil(dt*240))
                h=dt/steps
                for k0 in range(steps):
                    goal=a+(b-a)*(k0+1)/steps
                    v+=h*(omega**2*(goal-x)-2*damping*omega*v)
                    x+=h*v
                    if x>cap or x< -cap:
                        x=float(np.clip(x,-cap,cap))
                        v=0.
                return x,v
            x,v=float(target[0]),0.
            looping=clip.get("loop") is True
            # 반복 클립은 주기 정상상태에 접근시켜 끝/시작 급변을 줄인다.
            if looping:
                for _ in range(40):
                    prev=(x,v)
                    for i in range(1,len(times)):
                        x,v=advance(x,v,target[i-1],target[i],float(times[i]-times[i-1]))
                    if abs(x-prev[0])<1e-6 and abs(v-prev[1])<1e-5:
                        break
            values=[x]
            for i in range(1,len(times)):
                x,v=advance(x,v,target[i-1],target[i],float(times[i]-times[i-1]))
                values.append(x)
            values=np.asarray(values)
            if looping:
                residual=values[-1]-values[0]
                if abs(residual)>math.radians(.25):
                    raise ValueError("반복 보조 모션의 정상상태 수렴 부족")
                values=np.clip(values-np.linspace(0,residual,len(values)),-cap,cap)
                values[-1]=values[0]
            if not np.isfinite(values).all():
                raise ValueError("보조 모션 적분 실패")
            half=values/2
            vals=np.c_[np.sin(half)[:,None]*axis,np.cos(half)]
            si=len(anim["samplers"])
            anim["samplers"].append({"input":time_id,"output":g.add_accessor(vals,5126,"VEC4"),"interpolation":"LINEAR"})
            anim["channels"].append({"sampler":si,"target":{"node":fn,"path":"rotation"}})
            occupied.add(fn)
            if np.ptp(values)>.0001 and influences[fi]:
                moving+=1
            secondary_info.append({"driver":driver,"joint":follower,"frequency":frequency,
                                   "damping":damping,"gain":gain,"peakDegrees":float(np.rad2deg(np.max(np.abs(values)))),
                                   "meanLagDegrees":float(np.rad2deg(np.mean(np.abs(values-target)))),
                                   "gravityStrength":gravity_strength,"inertiaStrength":inertia_strength,
                                   "peakGravityBiasDegrees":float(np.rad2deg(np.max(np.abs(gravity_bias)))),
                                   "peakInertiaBiasDegrees":float(np.rad2deg(np.max(np.abs(inertia_bias)))),
                                   "method":"DAMPED_ANGULAR_SPRING","runtimeVerified":False})
        # 천자락·헤어·끈 등에 재사용하는 위치 기반 관절 사슬 물리.
        # 실제 정점 천 솔버가 아니라 길이 제약을 가진 3차원 입자 사슬을
        # 기존 관절 회전 키로 굽는 제작 기능이다.
        strands=clip.get("strandPhysics",[])
        if not isinstance(strands,list) or len(strands)>4:
            raise ValueError("물리 사슬 최대 4개")
        strand_info=[]
        reserved=set()
        for strand in strands:
            chain=strand.get("chain")
            gravity=np.asarray(strand.get("gravity",[0.,-1.,0.]),float)
            wind=np.asarray(strand.get("wind",[0.,0.,0.]),float)
            damping=float(strand.get("damping",.12))
            stiffness=float(strand.get("stiffness",.35))
            limit=float(strand.get("limitDegrees",60))
            if (not isinstance(chain,list) or not 3<=len(chain)<=12 or len(set(chain))!=len(chain)
                    or any(n not in names for n in chain) or gravity.shape!=(3,) or wind.shape!=(3,)
                    or not np.isfinite(gravity).all() or not np.isfinite(wind).all()
                    or np.linalg.norm(gravity)>4 or np.linalg.norm(wind)>4
                    or not all(math.isfinite(x) for x in (damping,stiffness,limit))
                    or not .02<=damping<=.5 or not .05<=stiffness<=.95 or not 5<=limit<=90):
                raise ValueError("물리 사슬·외력·감쇠 범위 오류")
            ci=[names.index(n) for n in chain]
            if any(parents[b]!=a for a,b in zip(ci,ci[1:])) or ci[0]==0:
                raise ValueError("물리 사슬은 루트 이외의 직계 관절 연결만 지원")
            cn=[joint_start+i for i in ci]
            if set(cn)&reserved or set(cn)&occupied:
                raise ValueError("물리 사슬과 기존 동작 채널 중복")
            reserved.update(cn)
            scene=Scene(g)
            ref=np.asarray([points[i] for i in ci],float)
            offsets=np.diff(ref,axis=0)
            lengths=np.linalg.norm(offsets,axis=1)
            if np.any(lengths<=extent*1e-6):
                raise ValueError("물리 사슬 길이 오류")
            baseposes=[scene.sample(anim,float(t)) for t in times]
            worlds=[scene.world(p) for p in baseposes]
            anchors=np.asarray([w[cn[0]][:3,3] for w in worlds])
            rest_rot=np.asarray([w[cn[0]][:3,:3] for w in worlds])
            targets=np.asarray([anchors[i]+(ref-ref[0])@rest_rot[i].T for i in range(len(times))])
            particles=targets[0].copy()
            previous=particles.copy()
            force=extent*(gravity+wind)
            looping=clip.get("loop") is True
            def step_strand(i):
                nonlocal particles,previous
                dt=float(times[i]-times[i-1])
                steps=max(1,math.ceil(dt*120))
                h=dt/steps
                for k0 in range(steps):
                    blend=(k0+1)/steps
                    goal=targets[i-1]*(1-blend)+targets[i]*blend
                    old=particles.copy()
                    particles[1:]+=(particles[1:]-previous[1:])*(1-damping)+force*h*h
                    particles[1:]+=(goal[1:]-particles[1:])*stiffness*h*6
                    previous=old
                    particles[0]=goal[0]
                    # 순차 투영: 고정 시작점, 길이 유지, 끝 관절까지 전파.
                    for j0,length in enumerate(lengths):
                        delta=particles[j0+1]-particles[j0]
                        norm=float(np.linalg.norm(delta))
                        if norm<extent*1e-9:
                            delta=goal[j0+1]-goal[j0]
                            norm=float(np.linalg.norm(delta))
                        particles[j0+1]=particles[j0]+delta*(length/norm)
            if looping:
                for _ in range(16):
                    old=particles.copy()
                    for i in range(1,len(times)):
                        step_strand(i)
                    if np.max(np.linalg.norm(particles-old,axis=1))<extent*1e-5:
                        break
            samples=[particles.copy()]
            for i in range(1,len(times)):
                step_strand(i)
                samples.append(particles.copy())
            samples=np.asarray(samples)
            if not np.isfinite(samples).all():
                raise ValueError("물리 사슬 적분 실패")
            closure=float(np.max(np.linalg.norm(samples[-1]-samples[0],axis=1)))
            if looping and closure>extent*.02:
                raise ValueError("물리 사슬 반복 수렴 부족")
            if looping:
                samples[-1]=samples[0]
            keys=[[] for _ in cn[:-1]]
            max_error=0.
            max_rotation=0.
            for i,(base,sample) in enumerate(zip(baseposes,samples)):
                pose={node:dict(prop) for node,prop in base.items()}
                for k0,node in enumerate(cn[:-1]):
                    w=scene.world(pose)
                    parent=joint_start+parents[ci[k0]]
                    origin=w[node][:3,3]
                    target=sample[k0+1]-origin
                    local=w[parent][:3,:3].T@target
                    norm=np.linalg.norm(local)
                    u=offsets[k0]/lengths[k0]
                    v=local/norm if norm>extent*1e-9 else u
                    cross=np.cross(u,v)
                    angle=math.acos(float(np.clip(u@v,-1,1)))
                    nrm=np.linalg.norm(cross)
                    if nrm<1e-8:
                        cross=np.cross(u,np.eye(3)[int(np.argmin(np.abs(u)))])
                        nrm=np.linalg.norm(cross)
                    angle=min(angle,math.radians(limit))
                    q=np.r_[cross/nrm*math.sin(angle/2),math.cos(angle/2)]
                    if keys[k0] and keys[k0][-1]@q<0:
                        q=-q
                    keys[k0].append(q)
                    pose[node]={"rotation":q}
                    max_rotation=max(max_rotation,angle)
                w=scene.world(pose)
                max_error=max(max_error,float(np.max([np.linalg.norm(w[n][:3,3]-p) for n,p in zip(cn,sample)])))
            for node,values in zip(cn[:-1],keys):
                vals=np.asarray(values)
                if looping:
                    vals[-1]=vals[0] if vals[-2]@vals[0]>=0 else -vals[0]
                si=len(anim["samplers"])
                anim["samplers"].append({"input":time_id,"output":g.add_accessor(vals,5126,"VEC4"),"interpolation":"LINEAR"})
                anim["channels"].append({"sampler":si,"target":{"node":node,"path":"rotation"}})
                occupied.add(node)
                if np.min(np.abs(vals@vals[0]))<.999999 and influences[node-joint_start]:
                    moving+=1
            strand_info.append({"chain":chain,"method":"POSITION_CONSTRAINED_STRAND",
                                "maxRotationDegrees":math.degrees(max_rotation),
                                "maxBakeError":max_error,"loopClosureError":closure,
                                "maxLengthError":float(np.max(np.abs(np.linalg.norm(np.diff(samples,axis=1),axis=2)-lengths))),
                                "runtimeVerified":False})
        if not moving and gait is None and combat is None:
            raise ValueError("실제 스킨 관절 움직임 없는 모션")
        # 선택형 접촉 역운동학: 사용자 지정 2관절 사슬의 목표 위치에 대한
        # 반복 좌표 하강. 루트 이동/게임 물리 권한을 건드리지 않는다.
        contacts = clip.get("contacts", [])
        auto_ground=clip.get("autoGroundContact",False)
        if (not isinstance(contacts,list) or len(contacts)>4 or type(auto_ground) is not bool
                or (auto_ground and (retarget is None or contacts))):
            raise ValueError("접촉 목표 최대 4개, 자동 접지는 재사용 모션 단독 지원")
        contacts=list(contacts)
        ground_evidence=None
        gait_evidence=None
        if gait is not None:
            forward=np.asarray(gait.get("forward",[0,0,1]),float)
            mode=gait.get("mode","walk")
            profiles={"walk":(.15,.10,.65),"run":(.23,.14,.43),"sprint":(.30,.18,.34),
                      "turn":(.12,.09,.68),"jump":(.12,.16,.65),"land":(.10,.14,.65),
                      "dodge":(.25,.12,.65),"brake":(.20,.08,.65),"knockdownGetup":(.16,.17,.65)}
            if not isinstance(mode,str) or mode not in profiles:
                raise ValueError("이동 자세 모드 오류")
            action=mode in ("jump","land","dodge","brake","knockdownGetup")
            if (action and clip.get("loop",False) is not False) or (not action and clip.get("loop") is not True):
                raise ValueError("점프·착지·회피·급정지는 비반복, 보행은 반복 모션 필요")
            dodge_side=gait.get("dodgeSide",1)
            if type(dodge_side) is not int or dodge_side not in (-1,1) or ("dodgeSide" in gait and mode!="dodge"):
                raise ValueError("회피 방향 오류")
            defaults=profiles[mode]
            stride=float(gait.get("strideRatio",defaults[0]))
            lift=float(gait.get("liftRatio",defaults[1]))
            duty=float(gait.get("stanceRatio",defaults[2]))
            turn=float(gait.get("turnDegrees",0.))
            pattern=gait.get("pattern","auto")
            if (forward.shape!=(3,) or not np.isfinite(forward).all() or abs(forward[1])>1e-8
                    or np.linalg.norm(forward)<1e-8 or not .05<=stride<=.35 or not .03<=lift<=.20
                    or not (.28 if mode in ("run","sprint") else .5)<=duty<=.8
                    or not math.isfinite(turn) or abs(turn)>60
                    or (mode=="turn" and abs(turn)<5) or (mode!="turn" and turn!=0.)
                    or pattern not in ("auto","walk","trot","alternating","bound")):
                raise ValueError("보행 방향·걸음 길이·높이·위상 설정 오류")
            forward=forward/np.linalg.norm(forward)
            lateral=np.cross([0.,1.,0.],forward)
            legs=[]
            for tip in range(1,len(names)):
                if tip in parents or points[tip,1]>lo[1]+.20*(hi[1]-lo[1]):
                    continue
                lower=parents[tip]
                upper=parents[lower] if lower>0 else -1
                if upper<=0 or points[upper,1]-points[tip,1]<extent*.10:
                    continue
                if any(parents.count(i)!=1 for i in (upper,lower)):
                    continue
                legs.append((upper,lower,tip))
            if len(legs) not in (2,4,6,8) or len({i for chain in legs for i in chain})!=3*len(legs):
                raise ValueError("자동 보행은 2·4·6·8개의 독립 하향 2단 사슬 필요")
            sides=[[],[]]
            for chain in legs:
                side=float((points[chain[-1]]-points[0])@lateral)
                if abs(side)<extent*.025:
                    raise ValueError("자동 보행 좌우 사지 구분 불명확")
                sides[int(side>0)].append(chain)
            if len(sides[0])!=len(sides[1]):
                raise ValueError("자동 보행 좌우 사지 수 불일치")
            for side in sides:
                side.sort(key=lambda chain:float(points[chain[-1]]@forward),reverse=True)
            if action:
                if pattern!="auto":
                    raise ValueError("단발 이동 자세는 자동 사지 위상 사용")
                pattern="synchronous" if mode in ("jump","land","knockdownGetup") else "staggered"
            elif pattern=="auto":
                pattern=("bound" if mode=="sprint" else "trot") if len(legs)==4 else "alternating"
            if pattern in ("trot","bound") and len(legs)!=4:
                raise ValueError("대각선·앞뒤 묶음 보행은 4족만 지원")
            details=[]
            planned_support=np.zeros(len(times),dtype=int)
            # 구간별 부드러운 목표 궤적. 실제 도약/낙하/충격/무적은 게임 물리 책임.
            action_curves={
                "jump":((0,0,0),(.18,0,.40),(.34,0,0),(.62,.20,1),(.84,0,.12),(1,0,0)),
                "land":((0,0,.70),(.22,0,0),(.44,-.12,.45),(.72,0,.12),(1,0,0)),
                "dodge":((0,0,0),(.18,-.20,.15),(.48,1.,1.),(.72,.50,0),(1,0,0)),
                "brake":((0,1.,0),(.24,.35,.48),(.48,-.45,0),(.76,-.12,.20),(1,0,0)),
                "knockdownGetup":((0,0,0),(.18,-.2,.45),(.36,.12,.9),(.55,.12,.9),(.78,-.15,.45),(1,0,0))}
            def action_sample(curve,phase):
                for (a,x0,y0),(b,x1,y1) in zip(curve,curve[1:]):
                    if phase<=b:
                        u=float(np.clip((phase-a)/(b-a),0,1));u=u*u*(3-2*u)
                        return x0+(x1-x0)*u,y0+(y1-y0)*u
                return curve[-1][1:]
            for side_id,side in enumerate(sides):
                for rank,(upper,lower,tip) in enumerate(side):
                    phase_offset=((rank+side_id)%2)*.5
                    if pattern=="walk":
                        phase_offset=(rank/len(legs)+side_id*.5)%1.
                    elif pattern=="bound":
                        phase_offset=rank*.5
                    elif action:
                        phase_offset=0. if mode in ("jump","land","knockdownGetup") else (
                            .12*int(side_id!=int(dodge_side>0)) if mode=="dodge" else .10*((rank+side_id)%2))
                    lengths=[float(np.linalg.norm(points[lower]-points[upper])),
                             float(np.linalg.norm(points[tip]-points[lower]))]
                    reach=sum(lengths)
                    base=points[tip].copy()
                    # 전환 보행은 루트의 수평 중심 둘레에서 발마다 다른 원호를 사용한다.
                    # 실제 게임 방향이나 루트 이동은 바꾸지 않는다.
                    center=points[0].copy();center[1]=base[1]
                    radial=base-center
                    half=reach*stride*.5
                    half_angle=math.radians(turn)*.5
                    for _ in range(12):
                        goals=[]
                        for t in times:
                            phase=(float(t/duration)+phase_offset)%1.
                            if action:
                                phase=float(np.clip((t/duration-phase_offset)/(1.-phase_offset),0,1))
                                progress,height=action_sample(action_curves[mode],phase)
                                y=reach*lift*height
                            elif phase<duty:
                                progress=1.-2.*phase/duty
                                y=0.
                            else:
                                u=(phase-duty)/(1.-duty)
                                progress=-1.+2.*u*u*(3.-2.*u)
                                y=reach*lift*math.sin(math.pi*u)**2
                            if mode=="turn":
                                angle=half_angle*progress
                                cs,sn=math.cos(angle),math.sin(angle)
                                offset=np.array([radial[0]*cs+radial[2]*sn,0.,radial[2]*cs-radial[0]*sn])
                                goal=center+offset+[0.,y,0.]
                            else:
                                direction=lateral*dodge_side if mode=="dodge" else forward
                                goal=base+direction*half*progress+[0.,y,0.]
                            dist=float(np.linalg.norm(goal-points[upper]))
                            if not abs(lengths[0]-lengths[1])+reach*.005<=dist<=reach*.999:
                                break
                            goals.append(goal)
                        if len(goals)==len(times):
                            break
                        half*=.75
                        half_angle*=.75
                    else:
                        raise ValueError("보행 사슬 기본 자세에 도달 여유 없음")
                    if (mode=="turn" and abs(half_angle)<math.radians(1.)) or (mode!="turn" and half<reach*.01):
                        raise ValueError("보행 사슬 유효 보폭 부족")
                    if not action:
                        goals[-1]=goals[0].copy()
                    else:
                        # 단발 모션은 끝 자세를 시작 자세로 강제하지 않는다.
                        goals[-1]=base.copy()
                        planned_support+=np.asarray([abs(goal[1]-base[1])<=reach*.005 for goal in goals],dtype=int)
                    chain=[names[i] for i in (upper,lower,tip)]
                    contacts.append({"chain":chain,"target":base.tolist(),"window":[0,1],"limitDegrees":120,
                                     "_gaitGoals":goals})
                    details.append({"chain":chain,"phase":phase_offset,
                                    "stride":2*abs(half_angle)*float(np.linalg.norm(radial)) if mode=="turn" else 2*half,
                                    "turnArcDegrees":math.degrees(2*half_angle) if mode=="turn" else 0.,
                                    "lift":reach*lift})
            stance_counts=planned_support[:-1].tolist() if action else [sum(((float(t/duration)+row["phase"])%1.)<duty for row in details) for t in times[:-1]]
            gait_evidence={"method":"PHASED_TERMINAL_GAIT_IK","legCount":len(legs),"pattern":pattern,
                           "mode":mode,"requestedTurnDegrees":turn,"forward":forward.tolist(),"stanceRatio":None if action else duty,"legs":details,
                           "minStanceLegs":min(stance_counts),"maxStanceLegs":max(stance_counts),
                           "aerialPhaseFraction":sum(n==0 for n in stance_counts)/len(stance_counts),
                           "loop":not action,"dodgeSide":dodge_side if mode=="dodge" else None,
                           "poseOnly":True,"inPlace":True,"groundCollisionVerified":False}
        if auto_ground:
            # 대상 골격의 낮은 말단·하향 사슬 및 실제 재사용 자세를 분석.
            # 관절 끝점의 정지 후보만 고정하며 발바닥 메시 접촉은 단정하지 않는다.
            scene=Scene(g)
            sampled=[scene.world(scene.sample(anim,float(t))) for t in times]
            active_nodes={ch["target"]["node"] for ch in anim["channels"]}
            proposals=[]
            for tip in range(1,len(names)):
                if tip in parents or points[tip,1]>lo[1]+.22*(hi[1]-lo[1]):
                    continue
                lower=parents[tip]
                upper=parents[lower] if lower>0 else -1
                if upper<=0 or not ({joint_start+upper,joint_start+lower}&active_nodes):
                    continue
                if points[upper,1]-points[tip,1]<extent*.10:
                    continue
                if any(parents.count(i)!=1 for i in (upper,lower)):
                    continue
                trajectory=np.asarray([w[joint_start+tip][:3,3] for w in sampled])
                # 수평 미끄러짐이 적고 낮은 구간만 발 고정 후보로 삼는다.
                speed0=np.linalg.norm(np.gradient(trajectory, times,axis=0),axis=1)
                floor=float(trajectory[:,1].min())
                valid=(trajectory[:,1]<=floor+extent*.035)&(speed0<=extent*.35)
                if floor>lo[1]+extent*.15:
                    continue
                spans=[]
                start=None
                for f,ok in enumerate(np.r_[valid,False]):
                    if ok and start is None:
                        start=f
                    elif not ok and start is not None:
                        if f-start>=max(5,int(math.ceil(len(times)*.18))):
                            spans.append((start,f-1))
                        start=None
                if not spans:
                    continue
                first,last=max(spans,key=lambda x:x[1]-x[0])
                target=np.median(trajectory[first:last+1],axis=0)
                # 목표 높이는 기본 말단 높이보다 과도하게 낮추지 않는다.
                target[1]=max(float(target[1]),float(lo[1]))
                proposals.append((last-first,tip,{"chain":[names[upper],names[lower],names[tip]],
                      "target":target.tolist(),"window":[float(times[first]/duration),float(times[last]/duration)],
                      "limitDegrees":120,"preserveMotion":True,"automaticGround":True}))
            selected=set()
            for _,_,proposal in sorted(proposals,key=lambda x:(-x[0],x[1])):
                if set(proposal["chain"])&selected:
                    continue
                selected.update(proposal["chain"])
                contacts.append(proposal)
                if len(contacts)==4:
                    break
            ground_evidence={"method":"LOW_TERMINAL_STANCE_WINDOW","candidateCount":len(proposals),
                             "selectedCount":len(contacts),"footSurfaceVerified":False,
                             "rootMotionCopied":False}
        combat_evidence=None
        if combat is not None:
            style=combat.get("mode","strike")
            chain_attack=style in ("combo","wuxia")
            count=combat.get("hits",3 if chain_attack else 1)
            profile=combat.get("profile","unarmed")
            if profile not in ("unarmed","sword","heavy","claw"):
                raise ValueError("게임 전투 모션 외형 종류 오류")
            forward=np.asarray(combat.get("forward",[0,0,1]),float)
            strength=float(combat.get("reachRatio",.85))
            if (style not in ("strike","combo","parry","counter","hitReact","stagger","wuxia","airStrike","spinStrike","knockdownGetup") or type(count) is not int
                    or not 1<=count<=4 or (not chain_attack and count!=1)
                    or duration/count<.25 or forward.shape!=(3,) or not np.isfinite(forward).all()
                    or abs(forward[1])>1e-8 or np.linalg.norm(forward)<1e-8 or not .55<=strength<=.95):
                raise ValueError("전투 자세 종류·횟수·방향·도달 범위 오류")
            forward/=np.linalg.norm(forward)
            lateral=np.cross([0.,1.,0.],forward)
            used_legs={name for row in contacts for name in row["chain"]}
            selected=combat.get("chains")
            if selected is None:
                selected=[]
                # 높은 말단의 수평 사슬만 팔/전방 부속지 후보로 선택한다.
                for tip in range(1,len(names)):
                    if tip in parents or points[tip,1]<lo[1]+.48*(hi[1]-lo[1]):
                        continue
                    lower=parents[tip];upper=parents[lower] if lower>0 else -1
                    if upper<=0 or any(parents.count(i)!=1 for i in (upper,lower)):
                        continue
                    delta=points[tip]-points[upper]
                    if abs(delta@lateral)<extent*.10 or abs(delta[1])>np.linalg.norm(delta)*.65:
                        continue
                    selected.append([names[i] for i in (upper,lower,tip)])
            if (not isinstance(selected,list) or not 1<=len(selected)<=2
                    or any(not isinstance(chain,list) or len(chain)!=3 or len(set(chain))!=3
                           or any(n not in names or n=="Root" or n in used_legs for n in chain) for chain in selected)):
                raise ValueError("전투 자세 사지 후보 불명확: 직접 사슬 지정 필요")
            if len({n for chain in selected for n in chain})!=3*len(selected):
                raise ValueError("전투 자세 사슬 겹침")
            events=[];details=[]
            body=combat.get("bodyMotion",style in ("wuxia","airStrike","spinStrike","knockdownGetup"))
            body_evidence=None
            if type(body) is not bool or (style in ("spinStrike","knockdownGetup") and not body):
                raise ValueError("전신 연동 설정 형식 오류")
            if body:
                # 양쪽 상지 공통 조상 중 골반/다리에는 영향을 주지 않는 축성 관절만 선택.
                # 실제 질량 이동 대신 골격 회전 및 표면 중심의 이동을 기록한다.
                forbidden=set(used_legs)
                for tip0 in range(1,len(names)):
                    if tip0 not in parents and points[tip0,1]<=lo[1]+.20*(hi[1]-lo[1]):
                        cursor=tip0
                        while cursor>0:
                            forbidden.add(names[cursor]);cursor=parents[cursor]
                ancestors=[]
                for chain in selected:
                    cursor=parents[names.index(chain[0])]
                    row=[]
                    while cursor>0:
                        row.append(cursor);cursor=parents[cursor]
                    ancestors.append(row)
                shared=[i for i in ancestors[0] if all(i in row for row in ancestors)
                        and names[i] not in forbidden
                        and points[i,1]>=lo[1]+.32*(hi[1]-lo[1])]
                if not shared:
                    raise ValueError("전신 연동의 독립 상체 관절 후보 없음")
                body_joints=shared[:3][::-1]
                body_angles={"unarmed":(22.,10.),"sword":(30.,12.),"heavy":(24.,18.),"claw":(26.,14.)}
                yaw_amp,pitch_amp=body_angles[profile]
                if style=="spinStrike":yaw_amp,pitch_amp=80.,14.
                elif style=="knockdownGetup":yaw_amp,pitch_amp=12.,78.
                vals_by_joint={i:[] for i in body_joints}
                for t in times:
                    phase=float(t/duration)*count
                    hit=min(count-1,int(phase));u=min(1.,phase-hit)
                    active=selected[hit%len(selected)]
                    hand_delta=points[names.index(active[-1])]-points[names.index(active[0])]
                    sign=1. if hand_delta@lateral>=0 else -1.
                    if style in ("hitReact","stagger"):
                        knots=[(0,0,0),(.14,0,-1),(.36,0,-.7),(.75,0,.12),(1,0,0)]
                    elif style=="wuxia":
                        knots=[(0,0,0),(.18,-.7,-.25),(.47,1,.55),(.76,.45,.1),(1,0,0)]
                    elif style=="airStrike":
                        knots=[(0,0,0),(.32,-.55,-.2),(.62,1,.65),(.83,.3,.2),(1,0,0)]
                    elif style=="spinStrike":
                        knots=[(0,0,0),(.22,-.7,-.2),(.58,1,.3),(.8,.55,.1),(1,0,0)]
                    elif style=="knockdownGetup":
                        knots=[(0,0,0),(.15,.2,-.2),(.36,.35,1),(.55,.35,1),(.78,-.1,.45),(1,0,0)]
                    elif style=="parry":
                        knots=[(0,0,0),(.23,-.3,.1),(.44,.65,.3),(.72,.2,.1),(1,0,0)]
                    elif style=="counter":
                        knots=[(0,0,0),(.36,-.4,-.1),(.48,-.8,-.2),(.64,1,.65),(.82,.4,.2),(1,0,0)]
                    else:
                        prep,pk,rec={"unarmed":(.24,.53,.71),"sword":(.28,.49,.76),
                                     "heavy":(.42,.58,.85),"claw":(.18,.43,.65)}[profile]
                        knots=[(0,0,0),(prep,-.75,-.3),(pk,1,.65),(rec,.35,.28),(1,0,0)]
                    yaw=pitch=0.
                    for (a,y0,p0),(b,y1,p1) in zip(knots,knots[1:]):
                        if u<=b:
                            f=float(np.clip((u-a)/(b-a),0,1));f=f*f*(3-2*f)
                            yaw=y0+(y1-y0)*f;pitch=p0+(p1-p0)*f
                            break
                    for j0,joint in enumerate(body_joints):
                        weight=(j0+1)/sum(range(1,len(body_joints)+1))
                        # 기본 자세의 축을 그대로 유지하며 계층별 회전량만 분산.
                        ya=math.radians(yaw*yaw_amp*sign*weight)*.5
                        pa=math.radians(pitch*pitch_amp*weight)*.5
                        qy=np.array([0.,math.sin(ya),0.,math.cos(ya)])
                        qp=np.r_[lateral*math.sin(pa),math.cos(pa)]
                        q=np.r_[qy[3]*qp[:3]+qp[3]*qy[:3]+np.cross(qy[:3],qp[:3]),qy[3]*qp[3]-qy[:3]@qp[:3]]
                        vals_by_joint[joint].append(q/np.linalg.norm(q))
                for joint,vals in vals_by_joint.items():
                    vals=np.asarray(vals)
                    oi=g.add_accessor(vals,5126,"VEC4")
                    si=len(anim["samplers"])
                    anim["samplers"].append({"input":time_id,"output":oi,"interpolation":"LINEAR"})
                    anim["channels"].append({"sampler":si,"target":{"node":joint_start+joint,"path":"rotation"}})
                    if np.min(np.abs(vals@vals[0]))<.999999 and influences[joint]:
                        moving+=1
                body_evidence={"method":"AXIAL_PHASED_ROTATION","joints":[names[i] for i in body_joints],
                               "yawLimitDegrees":yaw_amp,"pitchLimitDegrees":pitch_amp,
                               "lowerBodyAncestorsExcluded":True,"physicalMassVerified":False}
            # 시각 동작용 준비/발동/회수 시간 배분. 게임 판정 시간은 생성하지 않는다.
            timing={"unarmed":(.24,.53,.71),"sword":(.28,.49,.76),
                    "heavy":(.42,.58,.85),"claw":(.18,.43,.65)}[profile]
            for index,chain in enumerate(selected):
                upper,lower,tip=[names.index(n) for n in chain]
                if parents[lower]!=upper or parents[tip]!=lower or any(parents.count(i)!=1 for i in (upper,lower)):
                    raise ValueError("전투 자세 독립 2단 사슬 필요")
                origin=points[upper];base=points[tip];rest=base-origin
                l1=float(np.linalg.norm(points[lower]-origin));l2=float(np.linalg.norm(base-points[lower]));reach=l1+l2
                minimum=abs(l1-l2)+reach*.005;maximum=reach*.999
                if not minimum<=np.linalg.norm(rest)<=maximum:
                    raise ValueError("전투 자세 기본 사슬 굽힘 여유 부족")
                sign=1. if rest@lateral>=0 else -1.
                guard=reach*(forward*.45+lateral*sign*.24+np.array([0.,.20,0.]))
                windup=reach*(-forward*.22+lateral*sign*.50+np.array([0.,.16,0.]))
                strike=reach*(forward*strength+lateral*sign*.08)
                follow=reach*(forward*.48-lateral*sign*.23+np.array([0.,-.10,0.]))
                parry=reach*(forward*.48+lateral*sign*.40+np.array([0.,.28,0.]))
                if profile=="sword":
                    windup=reach*(-forward*.16+lateral*sign*.57+np.array([0.,.30,0.]))
                    strike=reach*(forward*strength+lateral*sign*.12+np.array([0.,.08,0.]))
                    follow=reach*(forward*.53-lateral*sign*.18+np.array([0.,-.16,0.]))
                elif profile=="heavy":
                    windup=reach*(-forward*.10+lateral*sign*.36+np.array([0.,.53,0.]))
                    strike=reach*(forward*strength+np.array([0.,-.18,0.]))
                    follow=reach*(forward*.35+lateral*sign*.20+np.array([0.,-.32,0.]))
                elif profile=="claw":
                    windup=reach*(forward*.10+lateral*sign*.56+np.array([0.,.25,0.]))
                    strike=reach*(forward*strength+lateral*sign*.15)
                    follow=reach*(forward*.45-lateral*sign*.12+np.array([0.,-.24,0.]))
                if style=="parry":
                    curve=[(0,rest),(.23,guard),(.44,parry),(.64,guard),(1,rest)]
                    peak=.44
                elif style=="counter":
                    curve=[(0,rest),(.19,guard),(.36,parry),(.48,windup),(.64,strike),(.78,follow),(1,rest)]
                    peak=.64
                elif style=="wuxia":
                    # 연타 사이에 대기 자세를 유지해 각 동작의 기본 자세 왕복을 줄인다.
                    curve=[(0,guard),(.18,windup),(.47,strike),(.76,follow),(1,guard)]
                    peak=.47
                elif style=="airStrike":
                    high=reach*(forward*.70+lateral*sign*.12+np.array([0.,.36,0.]))
                    curve=[(0,rest),(.32,windup),(.62,high),(.83,follow),(1,rest)]
                    peak=.62
                elif style=="spinStrike":
                    wide=reach*(forward*.28+lateral*sign*.78+np.array([0.,.10,0.]))
                    curve=[(0,rest),(.22,windup),(.58,wide),(.8,follow),(1,rest)]
                    peak=.58
                elif style=="knockdownGetup":
                    brace=reach*(forward*.48+lateral*sign*.36+np.array([0.,-.28,0.]))
                    curve=[(0,rest),(.15,guard),(.36,brace),(.55,brace),(.78,guard),(1,rest)]
                    peak=.36
                elif style in ("hitReact","stagger"):
                    recoil=reach*(lateral*sign*.48-forward*.15+np.array([0.,.12,0.]))
                    recover=reach*(lateral*sign*.50+forward*.15+np.array([0.,-.12,0.]))
                    curve=[(0,rest),(.14,recoil),(.36,guard if style=="hitReact" else recoil),
                           (.68,recover),(1,rest)]
                    peak=.14
                else:
                    prepare,peak,recovery=timing
                    curve=[(0,rest),(prepare,windup),(peak,strike),(recovery,follow),(1,rest)]
                goals=[]
                for t in times:
                    phase=float(t/duration)*count
                    hit=min(count-1,int(phase));u=min(1.,phase-hit)
                    v=rest.copy()
                    if style=="wuxia":
                        v=guard.copy()
                    if not chain_attack or hit%len(selected)==index:
                        for (a,v0),(b,v1) in zip(curve,curve[1:]):
                            if u<=b:
                                f=float(np.clip((u-a)/(b-a),0,1));f=f*f*(3-2*f)
                                v=v0+(v1-v0)*f
                                break
                    if style=="wuxia":
                        edge=float(np.clip(min(float(t/duration),1-float(t/duration))*count/.18,0,1))
                        edge=edge*edge*(3-2*edge)
                        v=rest+(v-rest)*edge
                    d=float(np.linalg.norm(v))
                    if d<1e-8:
                        raise ValueError("전투 자세 목표 방향 모호")
                    v*=float(np.clip(d,minimum,maximum))/d
                    goals.append(origin+v)
                goals[0]=base.copy();goals[-1]=base.copy()
                contacts.append({"chain":chain,"target":base.tolist(),"window":[0,1],"limitDegrees":120,
                                 "_combatGoals":goals,"_relativeCombatGoals":body})
                details.append({"chain":chain,"reach":reach,"maxGoalDistance":max(float(np.linalg.norm(v-origin)) for v in goals)})
                for hit in range(count):
                    if chain_attack and hit%len(selected)!=index:
                        continue
                    events.append({"chain":chain,"phase":(hit+peak)/count,
                                   "kind":"GUARD_POSE" if style=="parry" else "RECOIL_POSE" if style in ("hitReact","stagger") else "BRACE_POSE" if style=="knockdownGetup" else "REACH_POSE"})
                    if style=="knockdownGetup":
                        events.append({"chain":chain,"phase":.78,"kind":"RECOVERY_POSE"})
            marker=combat.get("visualMarker")
            if marker is not None:
                if not isinstance(marker,dict) or marker.get("joint") not in {chain[-1] for chain in selected}:
                    raise ValueError("시각 궤적 표식은 선택한 말단 관절만 지원")
                offset=np.asarray(marker.get("offset"),float)
                if offset.shape!=(3,) or not np.isfinite(offset).all() or not extent*.005<=np.linalg.norm(offset)<=extent*.6:
                    raise ValueError("시각 궤적 표식 위치 범위 오류")
            combat_evidence={"method":"PHASED_APPENDAGE_REACH_IK","mode":style,"profile":profile,
                             "hits":count,"chains":details,"bodyMotion":body_evidence,
                             "poseEvents":sorted(events,key=lambda row:row["phase"]),
                             "weaponGeometryVerified":False,"damageAuthority":False,"runtimeVerified":False,
                             "rootMotionGenerated":False,"physicalFallVerified":False,
                             "fullBodySpinGenerated":False}
        contact_evidence = []
        touched = set()
        for contact in contacts:
            if not isinstance(contact,dict):
                raise ValueError("접촉 설정 형식 오류")
            goals=contact.get("_gaitGoals") if gait is not None else None
            if goals is None and combat is not None:
                goals=contact.get("_combatGoals")
            preserve=contact.get("preserveMotion",False)
            if type(preserve) is not bool or (preserve and retarget is None):
                raise ValueError("기존 회전 합성 접촉은 재사용 모션만 지원")
            chain = contact.get("chain")
            target = np.asarray(contact.get("target"), dtype=float)
            window = np.asarray(contact.get("window", [0, 1]), dtype=float)
            limit = float(contact.get("limitDegrees", 75))
            if (not isinstance(chain, list) or len(chain) != 3 or len(set(chain)) != 3
                    or any(n not in names for n in chain) or "Root" in chain
                    or set(chain) & touched or target.shape != (3,) or not np.isfinite(target).all()
                    or window.shape != (2,) or not np.isfinite(window).all()
                    or not 0 <= window[0] < window[1] <= 1 or not 0 < limit <= 120):
                raise ValueError("접촉 사슬·목표·관절 제한 오류")
            upper, lower, tip = [names.index(n) for n in chain]
            if parents[lower] != upper or parents[tip] != lower:
                raise ValueError("접촉 관절은 직접 연결된 2단 사슬만 지원")
            touched.update(chain)
            existing={ch["target"]["node"]:ch for ch in anim["channels"]
                      if ch["target"]["node"] in (joint_start+upper,joint_start+lower)}
            if existing and not preserve:
                raise ValueError("접촉 보정 관절과 직접 회전 트랙 충돌")
            scene = Scene(g)
            base_poses=[scene.sample(anim,float(t)) for t in times]
            frames=[np.asarray([pose.get(joint_start+i,{}).get("rotation",[0.,0.,0.,1.])
                                for pose in base_poses],dtype=float) for i in (upper,lower)]
            before_err, after_err, active_count = [], [], 0
            for frame, tt in enumerate(times):
                phase = tt / duration
                if phase < window[0] or phase > window[1]:
                    continue
                # 창 가장자리에서 0으로 부드럽게 혼합한다.
                ramp=min(.08,float(window[1]-window[0])*.25)
                fade = min(1., (phase-window[0])/ramp, (window[1]-phase)/ramp)
                fade = 1. if goals is not None else fade*fade*(3-2*fade)
                if fade <= 0:
                    continue
                pose={node:dict(props) for node,props in base_poses[frame].items()}
                W = scene.world(pose)
                start_tip = W[joint_start+tip][:3,3]
                goal = np.asarray(goals[frame]) if goals is not None else start_tip + (target-start_tip)*fade
                if combat is not None and contact.get("_relativeCombatGoals"):
                    # 회전한 상체 기준으로 공격 목표를 같이 옮긴다. 부모 변환 적용 후
                    # 기본 사슬의 도달 거리가 그대로 보존되어 팔 길이 증가를 막는다.
                    parent_world=W[joint_start+parents[upper]]
                    goal=(parent_world@np.r_[goal-points[parents[upper]],1.])[:3]
                old = float(np.linalg.norm(start_tip-goal))
                if goals is not None:
                    # 독립 2단 사슬은 길이 제약을 해석적으로 풀고 기본 무릎 굽힘면을 보존한다.
                    origin=W[joint_start+upper][:3,3]
                    knee=W[joint_start+lower][:3,3]
                    end0=W[joint_start+tip][:3,3]
                    l1=float(np.linalg.norm(knee-origin)); l2=float(np.linalg.norm(end0-knee))
                    axis=(goal-origin); distance=float(np.linalg.norm(axis)); axis/=distance
                    bend=knee-origin-axis*float((knee-origin)@axis)
                    if np.linalg.norm(bend)<1e-8:
                        bend=np.eye(3)[int(np.argmin(np.abs(axis)))]
                        bend-=axis*float(bend@axis)
                    bend/=np.linalg.norm(bend)
                    along=(l1*l1-l2*l2+distance*distance)/(2*distance)
                    knee_goal=origin+along*axis+math.sqrt(max(0.,l1*l1-along*along))*bend
                    for joint,child,desired in ((upper,lower,knee_goal),(lower,tip,goal)):
                        W=scene.world(pose)
                        node=joint_start+joint
                        parent_world=W[joint_start+parents[joint]][:3,:3]
                        u=parent_world.T@(W[joint_start+child][:3,3]-W[node][:3,3])
                        v=parent_world.T@(desired-W[node][:3,3])
                        u/=np.linalg.norm(u);v/=np.linalg.norm(v)
                        dot=float(np.clip(u@v,-1,1))
                        q=np.r_[np.cross(u,v),1.+dot]
                        if np.linalg.norm(q)<1e-8:
                            axis0=np.cross(u,np.eye(3)[int(np.argmin(np.abs(u)))])
                            q=np.r_[axis0/np.linalg.norm(axis0),0.]
                        q/=np.linalg.norm(q)
                        if 2*math.acos(float(np.clip(abs(q[3]),0,1)))>math.radians(limit):
                            raise ValueError("보행 관절 회전 제한 초과")
                        pose.setdefault(node,{})["rotation"]=q.tolist()
                for _ in range(0 if goals is not None else 10):
                    for joint in (lower, upper):
                        node = joint_start+joint
                        W = scene.world(pose)
                        origin = W[node][:3,3]
                        u, v = W[joint_start+tip][:3,3]-origin, goal-origin
                        parent_world = W[joint_start+parents[joint]][:3,:3]
                        u, v = parent_world.T@u, parent_world.T@v
                        un, vn = np.linalg.norm(u), np.linalg.norm(v)
                        if min(un,vn)<1e-9:
                            continue
                        u, v = u/un, v/vn
                        angle = math.acos(float(np.clip(u@v,-1,1)))
                        axis = np.cross(u,v)
                        length = np.linalg.norm(axis)
                        if length<1e-9:
                            if angle<1e-6:
                                continue
                            axis=np.cross(u,np.eye(3)[np.argmin(np.abs(u))])
                            length=np.linalg.norm(axis)
                        axis/=length
                        delta=np.r_[axis*math.sin(angle/2),math.cos(angle/2)]
                        q=np.asarray(pose.get(node,{}).get("rotation",[0.,0.,0.,1.]))
                        dq=np.r_[delta[3]*q[:3]+q[3]*delta[:3]+np.cross(delta[:3],q[:3]),
                                 delta[3]*q[3]-delta[:3]@q[:3]]
                        dq/=np.linalg.norm(dq)
                        if dq[3]<0:
                            dq=-dq
                        total=2*math.acos(float(np.clip(dq[3],-1,1)))
                        if preserve:
                            # 제한은 원본 자세에 대한 보정량이며 원본 회전을 잘라내지 않는다.
                            original_q=frames[0 if joint==upper else 1][frame]
                            correction=2*math.acos(float(np.clip(abs(original_q@dq),0,1)))
                            if correction>math.radians(limit):
                                dq=slerp(original_q,dq,math.radians(limit)/correction)
                        elif total>math.radians(limit):
                            dq=slerp(np.array([0.,0.,0.,1.]),dq,math.radians(limit)/total)
                        pose.setdefault(node,{})["rotation"]=dq.tolist()
                W=scene.world(pose)
                error=float(np.linalg.norm(W[joint_start+tip][:3,3]-goal))
                # 보정이 오히려 나빠지면 원래 자세 유지.
                if error<=old+1e-9:
                    for k,joint in enumerate((upper,lower)):
                        frames[k][frame]=pose.get(joint_start+joint,{}).get("rotation",[0.,0.,0.,1.])
                else:
                    error=old
                if fade>.99:
                    active_count+=1
                    before_err.append(old)
                    after_err.append(error)
            if not active_count or sum(after_err)>sum(before_err)+1e-8:
                raise ValueError("접촉 보정 증빙 부족")
            if goals is not None:
                if max(after_err)>extent*.035 or sum(after_err)>sum(before_err)*.45+1e-8:
                    raise ValueError("보행 목표 추적 오차 초과")
                if clip.get("loop") is True:
                    for vals in frames:
                        vals[-1]=vals[0]
            for k,joint in enumerate((upper,lower)):
                vals=frames[k]
                for f in range(1,len(vals)):
                    if vals[f-1]@vals[f]<0:
                        vals[f]*=-1
                if goals is not None and np.min(np.abs(vals@vals[0]))<.999999 and influences[joint]:
                    moving+=1
                oi=g.add_accessor(vals,5126,"VEC4")
                si=len(anim["samplers"])
                anim["samplers"].append({"input":time_id,"output":oi,"interpolation":"LINEAR"})
                node=joint_start+joint
                if node in existing:
                    existing[node]["sampler"]=si
                else:
                    anim["channels"].append({"sampler":si,"target":{"node":node,"path":"rotation"}})
            contact_evidence.append({"chain":chain,"target":target.tolist(),"samples":active_count,
                                     "preservedBaseMotion":preserve,"automaticGround":bool(contact.get("automaticGround",False)),
                                     "meanErrorBefore":float(np.mean(before_err)),
                                     "meanErrorAfter":float(np.mean(after_err)),"runtimeVerified":False})
        if not moving:
            raise ValueError("실제 스킨 관절 움직임 없는 보행")
        # 명시된 비인접 관절 충돌 구체 사이의 침투를 제작 단계에서 보정.
        # 구체 반경은 원본 외형 대각선 대비 비율이다. 전체 메시 충돌이나 게임 물리는 아니다.
        collisions=clip.get("collisionPairs",[])
        collision_info=None
        if not isinstance(collisions,list) or len(collisions)>16:
            raise ValueError("충돌 구체 쌍 최대 16개")
        if collisions:
            if contacts:
                raise ValueError("접촉 IK와 충돌 보정 동시 사용은 아직 지원하지 않음")
            pairs=[]
            for pair in collisions:
                js=pair.get("joints")
                radii=np.asarray(pair.get("radii"),float)
                if (not isinstance(js,list) or len(js)!=2 or js[0]==js[1]
                        or any(n not in names for n in js) or radii.shape!=(2,)
                        or not np.isfinite(radii).all() or np.any(radii<.005) or np.any(radii>.2)):
                    raise ValueError("충돌 구체 관절·반경 오류")
                u,v=[names.index(n) for n in js]
                if parents[u]==v or parents[v]==u:
                    raise ValueError("직접 인접 관절 충돌 구체 금지")
                pairs.append((joint_start+u,joint_start+v,float(radii.sum()*extent)))
            scene=Scene(g)
            def penetration(pose):
                w=scene.world(pose)
                return max(0.,max(radius-float(np.linalg.norm(w[u][:3,3]-w[v][:3,3])) for u,v,radius in pairs))
            tolerance=extent*1e-6
            if penetration({})>tolerance:
                raise ValueError("기본 자세 충돌 구체 겹침: 반경·관절 위치 수정 필요")
            original_poses=[scene.sample(anim,float(t)) for t in times]
            def scaled_pose(pose,factor):
                return {node:{"rotation":slerp([0.,0.,0.,1.],props["rotation"],factor)}
                        for node,props in pose.items()}
            factors=[]
            before_depths=[]
            for pose in original_poses:
                depth=penetration(pose)
                before_depths.append(depth)
                factor=1.
                if depth>tolerance:
                    # 비단조 충돌에도 대응하도록 큰 진폭부터 직접 안전한 후보 탐색.
                    for candidate in np.linspace(.95,0,20):
                        if penetration(scaled_pose(pose,float(candidate)))<=tolerance:
                            factor=float(candidate)
                            break
                    else:
                        raise ValueError("충돌 없는 후보 자세 없음")
                factors.append(factor)
            # 충돌 구간 앞뒤에서 급격한 진폭 변화 완화. 보간된 후보도 실제로 재평가.
            raw_factors=np.asarray(factors)
            smooth_factors=raw_factors.copy()
            for i in range(len(times)):
                for j0 in range(max(0,i-4),min(len(times),i+5)):
                    smooth_factors[i]=min(smooth_factors[i],raw_factors[j0]+abs(j0-i)*.15)
            corrected=[]
            for pose,factor in zip(original_poses,smooth_factors):
                trial=scaled_pose(pose,float(factor))
                if penetration(trial)>tolerance:
                    for candidate in np.linspace(factor,0,21):
                        trial=scaled_pose(pose,float(candidate))
                        if penetration(trial)<=tolerance:
                            break
                corrected.append(trial)
            if clip.get("loop") is True:
                corrected[-1]=corrected[0]
            for channel in anim["channels"]:
                node=channel["target"]["node"]
                vals=np.asarray([pose[node]["rotation"] for pose in corrected])
                for i in range(1,len(vals)):
                    if vals[i-1]@vals[i]<0:
                        vals[i]*=-1
                anim["samplers"][channel["sampler"]]["output"]=g.add_accessor(vals,5126,"VEC4")
            # 프레임 사이의 중간 자세도 측정한다. 구체 침투가 남으면 결과를 내보내지 않는다.
            after_depths=[penetration(scene.sample(anim,float(t))) for t in np.sort(np.r_[times,(times[:-1]+times[1:])/2])]
            if max(after_depths)>tolerance:
                raise ValueError("충돌 보정 후 프레임 사이 침투 잔존")
            collision_info={"method":"JOINT_SPHERE_AMPLITUDE_PROJECTION","pairs":collisions,
                            "correctedFrames":int(np.count_nonzero(np.asarray(before_depths)>tolerance)),
                            "maxDepthBefore":max(before_depths),"maxDepthAfter":max(after_depths),
                            "runtimeVerified":False}
        if combat_evidence is not None:
            # 실제 생성한 키프레임에서 말단과 선택형 가상 표식의 시각 경로를 측정한다.
            # 충돌 판정/무기 형상/타격 프레임을 승인하는 데이터가 아니다.
            scene=Scene(g)
            worlds=[scene.world(scene.sample(anim,float(t))) for t in times]
            for row in combat_evidence["chains"]:
                node=joint_start+names.index(row["chain"][-1])
                trajectory=np.asarray([w[node][:3,3] for w in worlds])
                distances=np.linalg.norm(np.diff(trajectory,axis=0),axis=1)
                row["terminalPathLength"]=float(distances.sum())
                row["terminalPeakSpeed"]=float(np.max(distances/np.diff(times)))
                if marker is not None and marker["joint"]==row["chain"][-1]:
                    trace=np.asarray([(w[node]@np.r_[offset,1.])[:3] for w in worlds])
                    steps=np.linalg.norm(np.diff(trace,axis=0),axis=1)
                    combat_evidence["visualMarker"]={"joint":marker["joint"],"offset":offset.tolist(),
                         "pathLength":float(steps.sum()),"peakSpeed":float(np.max(steps/np.diff(times))),
                         "bounds":[trace.min(0).tolist(),trace.max(0).tolist()],"collisionVerified":False}
        g.j.setdefault("animations", []).append(anim)
        # 스킨 정점의 실제 변형을 표본 검사. 바닥은 입력한 원본 로컬 높이 기준으로만 측정.
        # 수치 측정은 충돌/접지/시각 승인이나 실제 게임 물리 결과가 아니다.
        scene = Scene(g)
        bind = inverse
        max_move, max_stretch, min_y = 0., 1., float("inf")
        # 면적 가중 표면 중심과 지면 접촉 후보 범위. 질량/밀도 정보가 없는
        # 원본이므로 실제 무게중심이나 안정성 판정으로 부르지 않는다.
        mass_parts=[]
        for p,pos in zip(prims,positions):
            ix=g.accessor(p["indices"]).astype(np.int64) if "indices" in p else np.arange(len(pos))
            tri=ix[:len(ix)//3*3].reshape(-1,3)
            areas=np.linalg.norm(np.cross(pos[tri[:,1]]-pos[tri[:,0]],pos[tri[:,2]]-pos[tri[:,0]]),axis=1)/2
            mass=np.zeros(len(pos))
            np.add.at(mass,tri.reshape(-1),np.repeat(areas/3,3))
            mass_parts.append(mass)
        total_mass=sum(float(m.sum()) for m in mass_parts)
        if total_mass<=extent**2*1e-12:
            raise ValueError("표면 중심 계산 면적 부족")
        rest_center=sum(np.sum(pos*m[:,None],axis=0) for pos,m in zip(positions,mass_parts))/total_mass
        max_center_shift=0.
        max_support_offset=0.
        supported_samples=0
        for tt in np.linspace(0, duration, min(31, len(times))):
            worlds = scene.world(scene.sample(anim, float(tt)))
            transforms = np.asarray([worlds[joint_start + i] @ bind[i] for i in range(len(names))])
            pose_center=np.zeros(3)
            support=[]
            for p, pos, mass in zip(prims, positions, mass_parts):
                attrs = p["attributes"]
                ids = g.accessor(attrs["JOINTS_0"]).astype(np.int64)
                weights = g.accessor(attrs["WEIGHTS_0"])
                h = np.c_[pos, np.ones(len(pos))]
                moved = np.zeros((len(pos), 3))
                for k in range(4):
                    moved += np.einsum("nij,nj->ni", transforms[ids[:, k]], h)[:, :3] * weights[:, k, None]
                if not np.isfinite(moved).all():
                    raise ValueError("비정상 스킨 변형")
                pose_center+=np.sum(moved*mass[:,None],axis=0)
                near_ground=moved[np.abs(moved[:,1]-lo[1])<=extent*.02]
                if len(near_ground):
                    support.append(near_ground[:,[0,2]])
                min_y = min(min_y, float(moved[:, 1].min()))
                max_move = max(max_move, float(np.linalg.norm(moved - pos, axis=1).max()))
                idx = g.accessor(p["indices"]).astype(np.int64) if "indices" in p else np.arange(len(pos))
                tri = idx[:len(idx)//3*3].reshape(-1, 3)
                for l, r in ((0, 1), (1, 2), (2, 0)):
                    base_len = np.linalg.norm(pos[tri[:, l]] - pos[tri[:, r]], axis=1)
                    new_len = np.linalg.norm(moved[tri[:, l]] - moved[tri[:, r]], axis=1)
                    valid = base_len > extent * 1e-6
                    if valid.any():
                        max_stretch = max(max_stretch, float((new_len[valid] / base_len[valid]).max()))
            pose_center/=total_mass
            max_center_shift=max(max_center_shift,float(np.linalg.norm(pose_center-rest_center)))
            if support:
                footprint=np.concatenate(support)
                center2=pose_center[[0,2]]
                outside=np.maximum(0,np.maximum(footprint.min(0)-center2,center2-footprint.max(0)))
                max_support_offset=max(max_support_offset,float(np.linalg.norm(outside)))
                supported_samples+=1
        if max_move <= extent * 1e-6:
            raise ValueError("모션에 실제 메시 변형 없음")
        authored[name] = {"duration": duration, "animation": anim}
        motion_evidence.append({"name": name, "duration": duration, "movingWeightedJoints": moving,
                                "sequence": segments, "generatedTracks": generated,"retarget":transfer_info,"secondaryMotion":secondary_info,"strandPhysics":strand_info,
                                "maxVertexDisplacement": max_move, "maxEdgeStretchRatio": max_stretch,
                                "groundPenetration": max(0., float(lo[1]) - min_y), "contactCorrection": contact_evidence,
                                "automaticGroundContact":ground_evidence,"proceduralGait":gait_evidence,
                                "proceduralCombat":combat_evidence,
                                "collisionCorrection":collision_info,"surfaceCenter":{"rest":rest_center.tolist(),
                                    "maxDisplacement":max_center_shift,"maxSupportBoundsOffset":max_support_offset,
                                    "groundContactSamples":supported_samples,"physicalMassVerified":False},
                                "visualQa": "UNVERIFIED", "runtimeVerified": False})
    data = g.to_bytes()
    check = Glb(data)
    after, af, _ = mesh_world_geometry(check, Scene(check))
    if (not np.array_equal(before, after) or not np.array_equal(faces, af)
            or not g.bin.startswith(before_bin) or len(data) > 20_000_000):
        raise ValueError("원본 형상·버퍼 보존 또는 용량 검사 실패")
    rest = Scene(check).world()
    for node_id in mesh_nodes:
        skin=check.j["skins"][check.j["nodes"][node_id]["skin"]]
        matrices=check.accessor(skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
        if (not np.array_equal(rest[node_id],mesh_world[node_id])
                or any(not np.allclose(rest[joint_start+i]@matrices[i],mesh_world[node_id],
                                       atol=extent*1e-6+1e-7,rtol=1e-6) for i in range(len(names)))):
            raise ValueError("기본 자세 메시별 역바인딩 오류")
    meta = {"license": "CC0-1.0", "author": proof["author"], "source": proof["source"],
            "derived": True, "originalFiles": [original]+[v for k,v in motion_originals.items() if k!=original["sha256"]], "sourceSha256": hashlib.sha256(data).hexdigest(),
            "sourceSizeBytes": len(data), "triangles": len(af), "modification": "Original mesh retained; bounded skeletal landmarks, normalized multi-joint skin weights and optional authored motion",
            "rigAuthoring": {"joints": names, "parents": parents, "meshLocalPositions": points.tolist(),
                             "influencedVertices": influences.tolist(), "multiWeightedVertices": multi,
                             "meshBinding":{"meshNodes":mesh_nodes,"meshCount":len(mesh_nodes),
                                            "sharedSkin":0 if len(j["skins"])==1 else None,
                                            "skinCount":len(j["skins"]),
                                            "nodeSkins":[{"node":i,"skin":nodes[i]["skin"]} for i in mesh_nodes],
                                            "coordinateSystem":"COMMON_NORMALIZED" if normalized else "WORLD_REST_BIND",
                                            "originalMeshHierarchyRetained":True},
                             "animationCount": len(motion_evidence), "motions": motion_evidence, "fittedLandmarks": fitted,
                             "method": "SURFACE_GEODESIC_LANDMARKS" if weight_mode=="surface" else "DISTANCE_WEIGHTED_EXPLICIT_OR_RELATIVE_LANDMARKS",
                             "surfaceBinding":surface_info,"automaticChain":auto_info if auto_chain is not None else None,
                             "automaticBranches":auto_info if auto_branches is not None else None},
            "registrationStatus": "HOLD_VISUAL_FIT_QA", "nativeVisualQa": "UNVERIFIED",
            "motionQa": "UNVERIFIED", "productionVerified": False}
    out.parent.mkdir(parents=True, exist_ok=True)
    with out.open("xb") as f:
        f.write(data)
    try:
        with sidecar.open("x", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False, indent=2)
    except Exception:
        out.unlink()
        raise
    return meta


def surface_maps(role, size, strength, seed):
    """표면별 실제 RGB 지도. 작은 요철은 메시가 아닌 노멀로 표현한다."""
    from PIL import Image
    rough, metal, relief, tint = SURFACE_PROFILES[role]
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[:size, :size] / size
    fine = rng.uniform(-1, 1, (size, size))
    phase = np.sin(2 * np.pi * (x * 3 + y * 2))
    organic = role in ("skin", "fur", "feather", "scale")
    if organic:
        # 주기적 격자 보간: 해상도와 관계없이 같은 시드·UV에서 같은 큰 표면 구조.
        def field(nx, ny):
            grid = rng.uniform(-1, 1, (ny, nx))
            gx, gy = x * nx, y * ny
            ix, iy = gx.astype(int), gy.astype(int)
            u, v = gx - ix, gy - iy
            u, v = u*u*(3-2*u), v*v*(3-2*v)
            a = grid[iy % ny, ix % nx]*(1-u) + grid[iy % ny, (ix+1) % nx]*u
            b = grid[(iy+1) % ny, ix % nx]*(1-u) + grid[(iy+1) % ny, (ix+1) % nx]*u
            return a*(1-v) + b*v
        # 픽셀 수에 따른 난수 소비량 차이로 거시 형태가 달라지지 않게 한다.
        rng = np.random.default_rng(seed)
        macro, meso, grain = field(5, 5), field(17, 19), field(79, 83)
        if role == "skin":
            u, v = x*32+.32*meso, y*36+.32*meso
            pores = np.exp(-5*((np.sin(np.pi*u))**2+(np.sin(np.pi*v))**2))
            folds = np.exp(-9*np.sin(2*np.pi*(y*5+.24*macro+.08*meso))**2)
            h = .24*macro + .12*meso - .30*pores - .20*folds + .09*grain
            pigment = .55*macro + .24*meso - .14*folds
            chroma = np.array([.024, -.010, -.022])
        elif role == "fur":
            # 주기적 방향장·밀도장과 털 성장 길이. 같은 시드의 거시 배열은 해상도에 무관하다.
            bend = .65*field(7,4) + .20*macro
            locks = field(15,5)
            density = field(9,7)
            growth = field(5,11)
            phase = 54*x + bend + .36*locks + .42*density
            fibers = np.sin(2*np.pi*phase)
            guard = np.sin(2*np.pi*(87*x+.65*bend+.23*meso+.24*growth))
            taper = .65+.35*(.5+.5*np.sin(2*np.pi*(y*7+.30*growth)))
            fine_gain = min(1.,size/384.)
            h = .29*locks+.23*fibers*taper+.10*guard*fine_gain+.10*grain+.07*density
            pigment = .52*locks+.24*macro+.13*fibers*taper+.08*density
            chroma = np.array([.022, .006, -.020])
        elif role == "feather":
            # 행마다 반 칸씩 엇갈린 덮깃. 깃대·깃가지와 겹침 경계의 높이를 부드럽게 연결한다.
            row = y*8+.15*macro
            v = row%1
            stagger = .5*(np.floor(row)%2)
            u = (x*10+stagger+.18*meso+.13*field(7,5))%1-.5
            taper = np.sin(np.pi*v)**2
            shaft = np.exp(-135*u*u)*taper
            barb_phase = v*9-5*np.abs(u)+.13*meso
            barbs = np.sin(2*np.pi*barb_phase)
            rim = .16+.62*u*u
            edge = np.exp(-65*np.sin(np.pi*(v-rim))**2)
            overlap = taper*(1-.8*np.abs(u))
            h = .28*shaft+.22*barbs*overlap-.23*edge*taper+.08*grain+.09*macro
            pigment = .39*macro+.22*shaft-.19*edge*taper+.10*meso
            chroma = np.array([.026, .006, -.024])
        else:
            row = y*14+.15*macro
            v = row%1
            u = (x*18+.5*(np.floor(row)%2)+.15*meso)%1-.5
            rim = .16+.64*u*u
            plate = np.exp(-5*u*u-3*np.sin(np.pi*(v-.55))**2)
            edge = np.exp(-75*np.sin(np.pi*(v-rim))**2)
            h = .40*plate - .29*edge + .12*macro + .07*grain
            pigment = .42*macro + .20*plate - .20*edge + .10*meso
            chroma = np.array([-.018, .018, .008])
    elif role in ("steel", "brass"):
        h = 0.32 * fine + 0.24 * np.sin(2 * np.pi * (x * 42 + phase * 0.3))
        # 국소 긁힘: 방향과 길이가 다른 얕은 선, 화면 전체 반복 줄무늬 방지.
        for _ in range(24):
            cx, cy, length, sl = rng.uniform(0, 1), rng.uniform(0, 1), rng.uniform(0.02, 0.13), rng.uniform(-0.6, 0.6)
            dx, dy = x - cx, y - cy
            h -= 0.38 * np.exp(-((dy - sl * dx) * size / 1.2) ** 2) * np.maximum(0, 1 - np.abs(dx) / length)
    elif role == "wood":
        h = 0.48 * np.sin(2 * np.pi * (x * 15 + 0.8 * np.sin(y * 7) + phase * 0.25)) + 0.14 * fine
    elif role == "leather":
        h = 0.26 * np.sin(x * 155 + np.sin(y * 95)) * np.sin(y * 139 + phase) + 0.18 * fine
        h -= 0.18 * np.exp(-(np.sin(2 * np.pi * (y * 2 + 0.12 * np.sin(x * 6))) * 9) ** 2)
    elif role == "fabric":
        h = 0.22 * (np.sin(2 * np.pi * x * 48) + np.sin(2 * np.pi * y * 48)) + 0.10 * fine
    elif role == "stone":
        h = 0.28 * fine + 0.26 * np.sin(x * 73 + phase) * np.sin(y * 65 + phase)
    elif role == "ceramic":
        # 유약의 미세한 오렌지필과 완만한 표면 굴곡.
        h = .22 * np.sin(2*np.pi*(x*19+y*11+.3*phase)) * np.sin(2*np.pi*(y*23-x*7)) + .12*fine
    elif role == "bone":
        # 세로 섬유와 작은 다공질 표면.
        h = .30*np.sin(2*np.pi*(x*25+.3*np.sin(2*np.pi*y*3))) + .17*fine
        h -= .18*np.maximum(0,np.sin(2*np.pi*x*37)*np.sin(2*np.pi*y*41))**5
    elif role == "bark":
        # 넓고 깊은 수직 골과 가느다란 나뭇결의 복합 층.
        ridges = np.sin(2*np.pi*(x*9+.4*np.sin(2*np.pi*y*2)))
        h = .37*ridges + .19*np.sin(2*np.pi*(x*31+.5*ridges)) + .12*fine
    elif role == "sand":
        # 모래 결의 거시 파동과 개별 알갱이.
        h = .29*np.sin(2*np.pi*(y*9+x*2+.2*phase))+.27*fine
    elif role == "ice":
        # 저주파 굴곡과 교차하는 미세 결정선. 투명/굴절 속성은 변경하지 않는다.
        u=np.sin(2*np.pi*(x*8+y*5+.17*phase))
        v=np.sin(2*np.pi*(x*5-y*11+.12*phase))
        h=.27*u*v-.14*np.exp(-(u*12)**2)-.14*np.exp(-(v*12)**2)+.10*fine
    else:
        h = 0.28 * np.cos(2 * np.pi * (x * 12 + 0.25 * np.cos(2 * np.pi * y * 10))) * np.cos(2 * np.pi * y * 10) + 0.12 * fine
    h *= strength
    gradient_scale = size / 256 if organic else 1.0
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * relief * gradient_scale
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * relief * gradient_scale
    normal = np.stack((-dx, -dy, np.ones_like(h)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    # 색상 지도는 기존 baseColorFactor와 곱해지므로 소재 고유색을 바꾸지 않는다.
    if organic:
        color = np.clip(.91 + tint*h + .055*pigment, .68, 1.0)
        base = np.clip(color[:, :, None] + pigment[:, :, None]*chroma, .68, 1.0)
        rough_map = np.clip(rough + .075*h - .045*pigment, .25, .99)
    else:
        color = np.clip(0.92 + tint * h + 0.012 * fine, 0.68, 1.0)
        base = np.repeat(color[:, :, None], 3, axis=2)
        rough_map = np.clip(rough + h * 0.06, 0.25, 0.99)
    mr = np.stack((np.ones_like(h), rough_map, np.full_like(h, metal)), axis=2)
    arrays = [base, (normal + 1) / 2, mr]
    metrics = {"normalDetail": float(np.mean(np.abs(normal[:, :, :2]))), "baseContrast": float(np.std(color)), "roughness": rough, "metallic": metal}
    encoded = []
    for arr in arrays:
        out = io.BytesIO()
        Image.fromarray(np.rint(np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGB").save(out, "PNG", optimize=True)
        encoded.append(out.getvalue())
    return encoded, metrics



def smooth_surface(pos, normals, tri, strength, passes):
    """기존 정점만 제한 이동. 경계·날카로운 모서리·UV 이음·외곽 크기 보호."""
    pos = np.asarray(pos, dtype=float)
    normals = np.asarray(normals, dtype=float)
    tri = np.asarray(tri, dtype=np.int64)
    if not 0 < strength <= 0.25 or not 1 <= passes <= 5 or not len(tri):
        raise ValueError("형상 보정 범위 오류")
    if not np.isfinite(pos).all() or not np.isfinite(normals).all() or np.min(tri) < 0 or np.max(tri) >= len(pos):
        raise ValueError("비정상 정점·인덱스")
    lo, hi = pos.min(0), pos.max(0)
    scale = float(np.linalg.norm(hi - lo))
    if scale <= 1e-9:
        raise ValueError("형상 크기 없음")
    limit = scale * 0.005
    def face_vectors(v):
        p = v[tri]
        return np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    initial = face_vectors(pos)
    area = np.linalg.norm(initial, axis=1)
    if np.any(area <= scale * scale * 1e-12):
        raise ValueError("퇴화 면 자동 조각 금지")
    unit = initial / area[:, None]
    neighbors = [set() for _ in pos]
    edges = {}
    for fi, f in enumerate(tri):
        for a, b in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0])):
            a, b = int(a), int(b)
            neighbors[a].add(b)
            neighbors[b].add(a)
            edges.setdefault(tuple(sorted((a, b))), []).append(fi)
    locked = np.zeros(len(pos), dtype=bool)
    for (a, b), faces in edges.items():
        if len(faces) != 2 or np.dot(unit[faces[0]], unit[faces[1]]) < math.cos(math.radians(35)):
            locked[[a, b]] = True
    _, groups, counts = np.unique(np.round(pos / (scale * 1e-6)).astype(np.int64), axis=0, return_inverse=True, return_counts=True)
    locked |= counts[groups.reshape(-1)] > 1
    # 평면 축 전체가 고정되는 것을 피하면서 외곽 극값은 보존한다.
    for axis in range(3):
        if hi[axis] - lo[axis] > scale * 1e-6:
            locked |= (pos[:, axis] <= lo[axis] + scale * 1e-7) | (pos[:, axis] >= hi[axis] - scale * 1e-7)
    locked |= np.array([len(n) < 3 for n in neighbors])
    movable = np.flatnonzero(~locked)
    adjacent = {i: np.array(sorted(neighbors[i]), dtype=np.int64) for i in movable}
    current = pos.copy()
    def energy(v):
        return float(sum(np.linalg.norm(v[i] - v[adjacent[i]].mean(0)) ** 2 for i in movable))
    initial_energy = energy(current)
    accepted = []
    for step in range(passes):
        prior = energy(current)
        trial_strength = strength
        for retry in range(4):
            trial = current.copy()
            for i in movable:
                trial[i] += (current[adjacent[i]].mean(0) - current[i]) * trial_strength
            displacement = trial - pos
            distance = np.linalg.norm(displacement, axis=1)
            trial = pos + displacement * np.minimum(1, limit / np.maximum(distance, 1e-15))[:, None]
            vec = face_vectors(trial)
            newarea = np.linalg.norm(vec, axis=1)
            orient = np.sum(vec * initial, axis=1) / np.maximum(newarea * area, 1e-30)
            score = energy(trial)
            if np.all(newarea >= area * 0.8) and np.all(orient >= 0.98) and score < prior - max(1e-24, prior * 1e-7):
                current = trial
                accepted.append({"pass": step + 1, "strength": trial_strength, "energy": score})
                break
            trial_strength *= 0.5
        else:
            break
    moved = np.linalg.norm(current - pos, axis=1) > scale * 1e-9
    updated = normals.copy()
    if moved.any():
        affected = np.unique(tri[moved[tri].any(1)])
        # 잠긴 모서리 법선은 그대로, 움직인 부드러운 내부의 면적가중 법선만 갱신.
        affected = affected[~locked[affected]]
        accum = np.zeros_like(pos)
        vec = face_vectors(current)
        for k in range(3):
            np.add.at(accum, tri[:, k], vec)
        ln = np.linalg.norm(accum[affected], axis=1)
        valid = affected[ln > 1e-15]
        updated[valid] = accum[valid] / np.linalg.norm(accum[valid], axis=1)[:, None]
    return current, updated, {"protectedVertices": int(locked.sum()), "movedVertices": int(moved.sum()),
                               "maxRelativeDisplacement": float(np.linalg.norm(current - pos, axis=1).max() / scale),
                               "energyBefore": initial_energy, "energyAfter": energy(current), "acceptedPasses": accepted}


def sculpt_surface(pos, normals, tri, controls):
    """승인 정적 메시의 명시 국소 조형. C2 연속 거리장 및 역전치 법선 변환."""
    pos, normals, tri = np.asarray(pos, float), np.asarray(normals, float), np.asarray(tri, np.int64)
    if (pos.ndim != 2 or pos.shape[1] != 3 or normals.shape != pos.shape
            or not len(pos) or not len(tri) or not np.isfinite(pos).all() or not np.isfinite(normals).all()
            or tri.min() < 0 or tri.max() >= len(pos) or not isinstance(controls, list) or not 1 <= len(controls) <= 8):
        raise ValueError("국소 조형 입력 오류")
    lo, span = pos.min(0), np.ptp(pos, axis=0)
    scale = float(np.linalg.norm(span))
    if scale <= 1e-9 or np.any(np.linalg.norm(normals, axis=1) <= 1e-9):
        raise ValueError("원본 크기 또는 법선 오류")
    displacement = np.zeros_like(pos)
    jacobian = np.broadcast_to(np.eye(3), (len(pos), 3, 3)).copy()
    for control in controls:
        center = np.asarray(control.get("center"), float)
        delta = np.asarray(control.get("delta"), float)
        radius = float(control.get("radius", .2))
        if (center.shape != (3,) or delta.shape != (3,) or not np.isfinite(center).all() or not np.isfinite(delta).all()
                or np.any(center < 0) or np.any(center > 1) or not .05 <= radius <= .6
                or np.linalg.norm(delta) > .08):
            raise ValueError("조형 중심·반경·이동 한계 오류")
        offset = pos - (lo + center * span)
        delta = delta * scale
        radius *= scale
        u = np.sum(offset * offset, axis=1) / radius**2
        mask = u < 1
        if not mask.any():
            raise ValueError("조형 범위 내 원본 정점 없음")
        v = 1-u[mask]
        displacement[mask] += v[:, None]**3 * delta
        grad = (-6/radius**2) * v[:, None]**2 * offset[mask]
        jacobian[mask] += delta[None,:,None] * grad[:,None,:]
    moved = np.linalg.norm(displacement, axis=1)
    if moved.max() > scale*.080001 or moved.max() <= scale*1e-9:
        raise ValueError("누적 조형 이동 한계 또는 형상 변화 없음")
    determinants = np.linalg.det(jacobian)
    if determinants.min() < .3 or not np.isfinite(determinants).all():
        raise ValueError("국소 조형 접힘 위험")
    result = pos + displacement
    old = np.cross(pos[tri[:,1]]-pos[tri[:,0]], pos[tri[:,2]]-pos[tri[:,0]])
    new = np.cross(result[tri[:,1]]-result[tri[:,0]], result[tri[:,2]]-result[tri[:,0]])
    a,b = np.linalg.norm(old,axis=1),np.linalg.norm(new,axis=1)
    if np.any(a <= scale**2*1e-12) or np.any(b < .4*a) or np.any(b > 2.5*a):
        raise ValueError("원본 퇴화 면 또는 면적 변화 초과")
    orient = np.sum(old*new,axis=1)/(a*b)
    if orient.min() < .65:
        raise ValueError("조형 면 방향 변화 초과")
    changed = moved > scale*1e-9
    updated = normals.copy()
    n = np.linalg.solve(jacobian[changed].transpose(0,2,1), normals[changed,:,None])[:,:,0]
    updated[changed] = n / np.linalg.norm(n, axis=1)[:,None]
    return result, updated, {"method":"LOCAL_C2_SCULPT", "controls":controls,
                             "movedVertices":int(changed.sum()), "maxRelativeDisplacement":float(moved.max()/scale),
                             "minJacobianDeterminant":float(determinants.min()),"minFaceDirectionCosine":float(orient.min())}


def refine(src, out, game, materials, size=256, passes=3, shape=0.0, surface_strength=0.7, sculpt=None, subdivide=0, preserve_textures=False, project_animal_review=False):
    """승인 원본 또는 명시적 비공개 자체 동물 검수 후보만 가공한다. 승인·등록 권한은 없다."""
    src, out = Path(src).resolve(), Path(out).resolve()
    root = Path(__file__).resolve().parents[2]
    hold = (Path(game).resolve() / "assets/inbox-hold").resolve()
    if out == src or out.suffix != ".glb" or out.exists() or Path(str(out) + ".license.json").exists():
        raise ValueError("새 검증 보관 경로만 허용, 원본/기존 후보 덮어쓰기 금지")
    if project_animal_review:
        # 비공개 보관 원본의 국소 가공만 허용. 등록 원본 승인 함수/정책은 변경하지 않는다.
        if (Path(game).resolve() != root / "roblox-games/mare-essentia" or root in src.parents
                or root in out.parents or src.parent != out.parent or src.suffix != ".glb"
                or not re.fullmatch(r"[a-z0-9_-]+", src.stem) or not preserve_textures
                or shape or sculpt is not None or subdivide or not materials):
            raise ValueError("마레 비공개 동물 재질 검수만 허용")
        policy = json.loads((root / "company-learning/platform-release-roadmap.json").read_text(encoding="utf-8"))
        exception = policy["ownerCanonicalRules"]["rule5"]["ownerMareOriginalProductionException"]
        if exception.get("enabled") is not True or exception.get("scope", {}).get("gameId") != "mare-essentia" or exception.get("productionAssetsOnly") is not True:
            raise ValueError("자체 제작 예외 비활성")
        if not 20 <= src.stat().st_size <= 20_000_000:
            raise ValueError("원본 크기 범위 오류")
        raw = src.read_bytes()
        digest = hashlib.sha256(raw).hexdigest()
        blob = hashlib.sha1(("blob %d\0" % len(raw)).encode() + raw).hexdigest()
        blocked = {h for row in policy["livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]["blockedAssets"] for h in row.get("sha256", [])}
        proof = json.loads(Path(str(src) + ".license.json").read_text(encoding="utf-8"))
        if (digest in blocked or proof.get("license") != "PROJECT_ORIGINAL_ART"
                or proof.get("targetAssetKey") != "Animals/" + src.stem or proof.get("intakeMode") != "PRIVATE_ARCHIVE_ONLY"
                or proof.get("source") != "owner-directed-original-production" or proof.get("projectOriginal") is not True
                or proof.get("derived") is not False or proof.get("externalInputs") != [] or proof.get("archiveApproved") is not True
                or proof.get("registrationStatus") != "HOLD_VISUAL_FIT_QA" or proof.get("registrationApproved") is not False
                or proof.get("sourceSha256") != digest or proof.get("sourceGitBlobSha1") != blob or proof.get("bytes") != len(raw)
                or not all(isinstance(proof.get(k), str) and proof[k].strip() for k in ("author", "date", "tool", "provenanceNote"))):
            raise ValueError("비공개 자체 동물 원본 증빙 불일치")
        original = {"assetKey": proof["targetAssetKey"], "license": proof["license"], "sha256": digest,
                    "gitBlobSha1": blob, "source": proof["source"], "author": proof["author"],
                    "date": proof["date"], "tool": proof["tool"], "provenanceNote": proof["provenanceNote"]}
    else:
        if hold not in out.parents:
            raise ValueError("기존 검증 보관 경로만 허용")
        raw, original, proof = approved_original(src, game)
    if size not in (128, 256, 512, 1024) or not 1 <= passes <= 5 or (not materials and not shape and sculpt is None and not subdivide) or any(role not in SURFACE_PROFILES for role in materials.values()):
        raise ValueError("소재·해상도·반복 횟수 범위 오류")
    if not 0.5 <= surface_strength <= 1.3:
        raise ValueError("표면 강도는 0.5~1.3")
    if not 0 <= shape <= 0.25 or (shape and sculpt is not None):
        raise ValueError("형상 보정 강도는 0~0.25, 국소 조형과 동시 사용 금지")
    g = Glb(raw)
    if len(raw) < 20 or struct.unpack_from("<II", raw, 4) != (2, len(raw)) or len(g.j.get("buffers", [])) != 1:
        raise ValueError("GLB v2 단일 내장 버퍼만 가공")
    if any("uri" in row for row in g.j.get("buffers", [])) or any("bufferView" not in row for row in g.j.get("images", [])):
        raise ValueError("외부 참조 원본은 보류")
    before_bin = g.bin
    before_scene = json.dumps([g.j.get(k) for k in ("nodes", "skins", "animations", "scenes")], sort_keys=True)
    before = inspect(str(src), "Animals" if project_animal_review else None)
    if before["fail"] or not before["tris"]:
        raise ValueError("원본 메시·관절 검사 실패")
    prims = [p for mesh in g.j.get("meshes", []) for p in mesh.get("primitives", [])]
    changes, trials, uv_added, shape_report = [], [], 0, []
    skin_uv_added = 0
    if type(subdivide) is not int or not 0 <= subdivide <= 2:
        raise ValueError("메시 세분화는 최대 2단계")
    geometry_edit = bool(shape or sculpt is not None or subdivide)
    subdivision_report = []
    if geometry_edit:
        # 부품 경계·리그·애니·모프·복잡한 정점 속성 보존이 우선이다.
        if len(prims) != 1 or len(g.j.get("meshes", [])) != 1 or g.j.get("skins") or g.j.get("animations") or any(n.get("skin") is not None for n in g.j.get("nodes", [])):
            raise ValueError("형상 보정은 단일 정적 메시만 허용")
        p = prims[0]
        attrs = p.get("attributes", {})
        if (materials and p.get("material") not in materials) or p.get("targets") or p.get("extensions") or p.get("mode", 4) != 4 or "indices" not in p or set(attrs) - {"POSITION", "NORMAL", "TEXCOORD_0"} or not {"POSITION", "NORMAL"} <= set(attrs):
            raise ValueError("복합·미선택 메시 형상 보정 보류")
        if any(g.j["accessors"][attrs[k]]["componentType"] != 5126 or g.j["accessors"][attrs[k]].get("sparse") for k in ("POSITION", "NORMAL")):
            raise ValueError("양자화·희소 정점 형상 보정 보류")
        pos, normals = g.accessor(attrs["POSITION"]), g.accessor(attrs["NORMAL"])
        tri = g.accessor(p["indices"]).astype(np.int64).reshape(-1, 3)
        if subdivide:
            # 공유 변의 중점을 한 번만 생성한다. UV 이음은 원본 인덱스별로 유지한다.
            # 원본 삼각형 표면을 그대로 분할한 뒤 조형하므로 더 세밀한 변형이 가능하다.
            if (len(tri) * 4**subdivide > 40000 or len(pos) > 100000
                    or not len(tri) or tri.min() < 0 or tri.max() >= len(pos)
                    or not np.isfinite(pos).all() or not np.isfinite(normals).all()
                    or any(g.j["accessors"][ai].get("sparse") or g.j["accessors"][ai].get("extensions")
                           or g.j["accessors"][ai]["componentType"] != 5126 for ai in attrs.values())):
                raise ValueError("세분화 예산 또는 지원 원본 범위 초과")
            uv = g.accessor(attrs["TEXCOORD_0"]) if "TEXCOORD_0" in attrs else None
            if uv is not None and (uv.shape != (len(pos),2) or not np.isfinite(uv).all()):
                raise ValueError("원본 UV 오류")
            for level in range(subdivide):
                old_count, old_vertices = len(tri), len(pos)
                edges = np.stack((tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]),axis=1)
                unique, inv = np.unique(np.sort(edges.reshape(-1,2),axis=1),axis=0,return_inverse=True)
                mid = inv.reshape(-1,3)+old_vertices
                a,b,c=tri.T
                ab,bc,ca=mid.T
                tri=np.stack((np.stack((a,ab,ca),axis=1),np.stack((ab,b,bc),axis=1),
                              np.stack((ca,bc,c),axis=1),np.stack((ab,bc,ca),axis=1)),axis=1).reshape(-1,3)
                mid_norm=normals[unique].mean(1)
                norm_len=np.linalg.norm(mid_norm,axis=1)
                if np.any(norm_len<1e-8):
                    raise ValueError("서로 반대인 원본 법선의 세분화 보류")
                pos=np.concatenate((pos,pos[unique].mean(1)))
                normals=np.concatenate((normals,mid_norm/norm_len[:,None]))
                if uv is not None:
                    uv=np.concatenate((uv,uv[unique].mean(1)))
                subdivision_report.append({"level":level+1,"trianglesBefore":old_count,"trianglesAfter":len(tri),
                                           "verticesBefore":old_vertices,"verticesAfter":len(pos)})
            p["indices"]=g.add_accessor(tri.reshape(-1),5125 if len(pos)>65535 else 5123,"SCALAR",34963)
            if uv is not None:
                attrs["TEXCOORD_0"]=g.add_accessor(uv,5126,"VEC2",34962)
        result=None
        if sculpt is not None:
            pos, normals, result = sculpt_surface(pos, normals, tri, sculpt)
        elif shape:
            pos, normals, result = smooth_surface(pos, normals, tri, shape, passes)
        if result is not None:
            shape_report.append(result)
        if subdivide or (result is not None and result["movedVertices"]):
            attrs["POSITION"] = g.add_accessor(pos, 5126, "VEC3", 34962, True)
            attrs["NORMAL"] = g.add_accessor(normals, 5126, "VEC3", 34962)
    for mi, role in sorted(materials.items()):
        if not 0 <= mi < len(g.j.get("materials", [])):
            raise ValueError("재질 번호 없음")
        mat = g.j["materials"][mi]
        pbr = mat.setdefault("pbrMetallicRoughness", {})
        existing_textures = any(k.endswith("Texture") for k in pbr) or any(k.endswith("Texture") for k in mat)
        if project_animal_review and (role not in ("skin", "fur", "feather", "scale") or "baseColorTexture" not in pbr):
            raise ValueError("자체 동물 검수는 기존 색상 지도와 유기 소재만 허용")
        blend_normal = bool(project_animal_review and "baseColorTexture" in pbr and "normalTexture" in mat)
        normal_only = bool(preserve_textures and existing_textures and "baseColorTexture" in pbr and ("normalTexture" not in mat or blend_normal))
        if mat.get("extensions") or mat.get("alphaMode", "OPAQUE") != "OPAQUE" or (existing_textures and not normal_only):
            raise ValueError("정상 원본 텍스처·확장 재질·투명 재질 보호")
        if normal_only:
            # 원색/금속성/거칠기/발광/기존 맵을 그대로 두고 비어 있는 노멀만 생성.
            base_info=pbr["baseColorTexture"]
            if base_info.get("extensions") or base_info.get("texCoord",0)!=0:
                raise ValueError("원본 UV 변환 또는 보조 UV의 노멀 자동 보완 보류")
            source_texture=g.j["textures"][base_info["index"]]
            if blend_normal:
                normal_info = dict(mat["normalTexture"])
                if normal_info.get("extensions") or normal_info.get("texCoord", 0) != 0:
                    raise ValueError("원본 노멀 UV 변환 보호")
                source_texture = g.j["textures"][normal_info["index"]]
            if source_texture.get("extensions") or "source" not in source_texture:
                raise ValueError("확장 텍스처 형식 보호")
        targets = [p for p in prims if p.get("material") == mi]
        if not targets:
            raise ValueError("사용하지 않는 재질")
        for p in targets:
            a = p["attributes"]
            if "TEXCOORD_0" in a:
                coords = g.accessor(a["TEXCOORD_0"])
                if not np.isfinite(coords).all() or np.ptp(coords, axis=0).min() <= 1e-8:
                    raise ValueError("잘못된 원본 UV: 수동 정밀 가공 필요")
                continue
            if normal_only:
                raise ValueError("기존 색상 텍스처의 UV 누락: 원본 배치 보존")
            # 리그가 있는 승인 원본도 면별 UV 이음 정점을 복제할 수 있다.
            # 정점별 원본 속성의 바이트를 그대로 복제하고 관절/동작/모프의 의미는 바꾸지 않는다.
            skinned = "JOINTS_0" in a or "WEIGHTS_0" in a
            supported = {"POSITION", "NORMAL", "COLOR_0", "JOINTS_0", "WEIGHTS_0"}
            if (p.get("targets") or p.get("extensions") or p.get("mode", 4) != 4
                    or "indices" not in p or set(a) - supported or not {"POSITION", "NORMAL"} <= set(a)
                    or (skinned and not {"JOINTS_0", "WEIGHTS_0"} <= set(a))):
                raise ValueError("UV 없는 리그·특수 메시: 수동 가공 필요")
            if skinned:
                ja, wa = (g.j["accessors"][a[k]] for k in ("JOINTS_0", "WEIGHTS_0"))
                if (ja["type"] != "VEC4" or ja["componentType"] not in (5121, 5123) or ja.get("normalized")
                        or wa["type"] != "VEC4" or wa["componentType"] not in (5121, 5123, 5126)
                        or (wa["componentType"] != 5126 and wa.get("normalized") is not True)):
                    raise ValueError("지원하지 않는 관절 가중치 형식")
                weights = g.accessor(a["WEIGHTS_0"])
                if not np.isfinite(weights).all() or np.any(weights < 0) or np.any(np.abs(weights.sum(axis=1) - 1) > 0.01):
                    raise ValueError("원본 관절 가중치 불량: 먼저 수리")
            if any(g.j["accessors"][i].get("sparse") or g.j["accessors"][i].get("extensions")
                   or "bufferView" not in g.j["accessors"][i] for i in [*a.values(), p["indices"]]):
                raise ValueError("희소·압축 원본 UV 자동 변경 보류")
            pos, normals = g.accessor(a["POSITION"]), g.accessor(a["NORMAL"])
            idx = g.accessor(p["indices"]).astype(np.int64).reshape(-1, 3)
            face = pos[idx]
            cross = np.cross(face[:, 1] - face[:, 0], face[:, 2] - face[:, 0])
            axis = np.argmax(np.abs(cross), axis=1)
            if not np.isfinite(pos).all() or np.any(np.linalg.norm(cross, axis=1) <= 1e-15):
                raise ValueError("퇴화 면 또는 비정상 정점: 먼저 수동 수리")
            sign = (cross[np.arange(len(axis)), axis] < 0).astype(np.int64)
            keys = np.stack((idx.reshape(-1), np.repeat(axis, 3), np.repeat(sign, 3)), axis=1)
            unique, inv = np.unique(keys, axis=0, return_inverse=True)
            ids, axes, signs = unique.T
            new_pos, new_norm = pos[ids], normals[ids]
            uv = np.zeros((len(ids), 2))
            lo, span = pos.min(0), np.maximum(np.ptp(pos, axis=0), 1e-9)
            for ax, pair in enumerate(((2, 1), (0, 2), (0, 1))):
                mask = axes == ax
                uv[mask] = ((new_pos[mask] - lo) / span)[:, pair]
            uv[signs == 1, 0] = 1 - uv[signs == 1, 0]
            uv[:, 1] = 1 - uv[:, 1]
            inv = inv.reshape(-1)
            if not np.array_equal(new_pos[inv], pos[idx.reshape(-1)]) or not np.array_equal(new_norm[inv], normals[idx.reshape(-1)]):
                raise ValueError("원본 형상·법선 변경")
            # 정량화 원본을 임의 float 변환하지 않는다.
            if any(g.j["accessors"][a[k]]["componentType"] != 5126 for k in ("POSITION", "NORMAL")):
                raise ValueError("양자화 메시 UV 자동 변경 보류")
            # UV 이음에서 같은 정점을 나눌 때 정규화된 정수 가중치/색도 원시 바이트 단위로 보존한다.
            copied = {}
            for name, ai in a.items():
                acc = g.j["accessors"][ai]
                view = g.j["bufferViews"][acc["bufferView"]]
                item = COMP[acc["componentType"]][1] * NCOMP[acc["type"]]
                stride = view.get("byteStride", item)
                offset = acc.get("byteOffset", 0)
                if (acc["count"] != len(pos) or view.get("buffer") != 0 or view.get("extensions")
                        or stride < item or offset < 0 or offset + (len(pos)-1)*stride + item > view["byteLength"]):
                    raise ValueError("원본 정점 속성 범위 오류")
                raw_view = g.view_bytes(acc["bufferView"])
                rows = np.ndarray((len(pos), item), dtype=np.uint8, buffer=raw_view, offset=offset, strides=(stride, 1))
                selected_rows = np.ascontiguousarray(rows[ids])
                if not np.array_equal(selected_rows[inv], rows[idx.reshape(-1)]):
                    raise ValueError("UV 이음 정점 속성 보존 실패")
                new_acc = dict(acc)
                new_acc.pop("byteOffset", None)
                new_acc["bufferView"] = g.add_view(selected_rows.tobytes(), 34962)
                new_acc["count"] = len(ids)
                if "min" in acc or "max" in acc:
                    values = np.frombuffer(selected_rows.tobytes(), dtype=NP[acc["componentType"]]).reshape(len(ids), -1)
                    if "min" in acc:
                        new_acc["min"] = values.min(axis=0).tolist()
                    if "max" in acc:
                        new_acc["max"] = values.max(axis=0).tolist()
                g.j["accessors"].append(new_acc)
                copied[name] = len(g.j["accessors"]) - 1
            copied["TEXCOORD_0"] = g.add_accessor(uv, 5126, "VEC2", 34962)
            p["attributes"] = copied
            p["indices"] = g.add_accessor(inv, 5125 if len(ids) > 65535 else 5123, "SCALAR", 34963)
            uv_added += 1
            skin_uv_added += int(skinned)
        selected = None
        # 수치 목표 미달만 강도를 조절한다. 최고 점수/시각 합격을 가장하지 않는다.
        for step in range(passes):
            strength = min(1.5, surface_strength + step * 0.2)
            maps, metrics = surface_maps(role, size, strength, int(original["sha256"][:8], 16) + mi)
            ok = 0.001 <= metrics["normalDetail"] <= 0.18 and 0.005 <= metrics["baseContrast"] <= 0.14
            trials.append({"material": mi, "pass": step + 1, "strength": strength, **metrics, "numericPass": ok})
            if ok:
                selected = maps
                break
        if selected is None:
            raise ValueError("정밀 표면 수치 검사 실패: 후보 미생성")
        ids = []
        selected_maps = [("normal", selected[1])] if normal_only else list(zip(("color", "normal", "roughmetal"), selected))
        if blend_normal:
            from PIL import Image
            image = g.j["images"][source_texture["source"]]
            if image.get("mimeType") != "image/png" or "bufferView" not in image:
                raise ValueError("내장 PNG 노멀만 합성")
            with Image.open(io.BytesIO(g.view_bytes(image["bufferView"]))) as base, Image.open(io.BytesIO(selected[1])) as detail:
                if base.mode != "RGB" or max(base.size) > 1024 or min(base.size) < 128:
                    raise ValueError("원본 노멀 형식·크기 보류")
                rgb = np.array(base, dtype=np.uint8)
                n = rgb.astype(np.float64) / 127.5 - 1
                d = np.asarray(detail.resize(base.size, Image.Resampling.BILINEAR), dtype=np.float64) / 127.5 - 1
                length = np.linalg.norm(n, axis=2)
                invalid = (n[:, :, 2] < 0) | (length < 0.5)
                if np.any(invalid):
                    # 실제 아틀라스의 검은 미사용 영역만 예외. UV 범위와 여유 4픽셀까지 보수적으로 보호.
                    if not np.all(rgb[invalid] == 0):
                        raise ValueError("검은 여백 외 비정상 노멀 보류")
                    from PIL import ImageDraw
                    width, height = base.size
                    coverage = Image.new("1", base.size)
                    draw = ImageDraw.Draw(coverage)
                    for target in targets:
                        uv = g.accessor(target["attributes"]["TEXCOORD_0"])
                        if not np.isfinite(uv).all() or np.any(uv < 0) or np.any(uv > 1) or target.get("mode", 4) != 4:
                            raise ValueError("반복 UV 또는 비삼각형 노멀 여백 보류")
                        indices = (g.accessor(target["indices"]).astype(np.int64).reshape(-1)
                                   if "indices" in target else np.arange(len(uv)))
                        if not len(indices) or len(indices) % 3 or indices.min() < 0 or indices.max() >= len(uv):
                            raise ValueError("UV 삼각형 범위 오류")
                        for face in uv[indices.reshape(-1, 3)]:
                            draw.polygon([tuple(point * [width-1, height-1]) for point in face], fill=1)
                    mask = np.asarray(coverage, dtype=bool)
                    if not mask.any():
                        raise ValueError("UV 사용 영역 없음")
                    # 4픽셀 여유, 반복 경계까지 보수적으로 포함. 원본의 미사용 타일은 그대로 유지한다.
                    wide = np.logical_or.reduce([np.roll(mask, i, axis=1) for i in range(-4, 5)])
                    guarded = np.logical_or.reduce([np.roll(wide, i, axis=0) for i in range(-4, 5)])
                    if (invalid & guarded).any():
                        raise ValueError("사용 UV 또는 경계 여유에 비정상 노멀 존재")
                valid = ~invalid
                if not valid.any():
                    raise ValueError("유효 노멀 없음")
                # 기존 색상 아틀라스의 얼굴·눈·무늬 경계와 기존 거칠기를 보존한다.
                # 섬유/깃털/비늘은 명시된 재질 역할만 사용하며 종·해부학을 색으로 추측하지 않는다.
                gain = np.full(length.shape, 0.15, dtype=np.float64)
                color_texture = g.j["textures"][base_info["index"]]
                if not color_texture.get("extensions") and "source" in color_texture:
                    color_image = g.j["images"][color_texture["source"]]
                    with Image.open(io.BytesIO(g.view_bytes(color_image["bufferView"]))) as authored:
                        if min(authored.size) >= 1 and max(authored.size) <= 2048:
                            colors = np.asarray(authored.convert("RGB").resize(base.size, Image.Resampling.BILINEAR),
                                                dtype=np.float64) / 255.
                            # 양쪽 경계 모두 보존: 고대비 픽셀에는 새 결을 거의 추가하지 않는다.
                            edge = np.maximum.reduce([np.max(np.abs(colors - np.roll(colors, shift, axis=axis)), axis=2)
                                                      for axis in (0, 1) for shift in (-1, 1)])
                            gain *= 1.0 - 0.95 * np.clip(edge / 0.12, 0., 1.)
                roughness = np.full(length.shape, float(pbr.get("roughnessFactor", 1.0)))
                rough_info = pbr.get("metallicRoughnessTexture", {})
                if rough_info and not rough_info.get("extensions") and rough_info.get("texCoord", 0) == 0:
                    rough_texture = g.j["textures"][rough_info["index"]]
                    if not rough_texture.get("extensions") and "source" in rough_texture:
                        rough_image = g.j["images"][rough_texture["source"]]
                        with Image.open(io.BytesIO(g.view_bytes(rough_image["bufferView"]))) as authored:
                            if min(authored.size) >= 1 and max(authored.size) <= 2048:
                                roughness *= np.asarray(authored.convert("RGB").resize(base.size, Image.Resampling.BILINEAR),
                                                        dtype=np.float64)[:, :, 1] / 255.
                # 반짝이는 눈·젖은 피부 등 원본이 지정한 매끈한 영역의 결을 줄인다.
                lo, hi = {"fur": (.48, .80), "feather": (.35, .72),
                          "scale": (.25, .58), "skin": (.25, .60)}[role]
                t = np.clip((roughness - lo) / (hi - lo), 0., 1.)
                gain *= t*t*(3.-2.*t)
                # 이미 가파른 원본 노멀은 미세결을 덜 더해 얼굴 굴곡과 기존 요철을 보존한다.
                gain *= np.clip((n[:, :, 2] / np.maximum(length, 1e-9) - .35) / .65, 0., 1.)
                active = valid & (gain > 1e-8)
                nv = n[active] / length[active, None]
                nv[:, :2] += gain[active, None] * d[active, :2]
                nv /= np.maximum(np.linalg.norm(nv, axis=1, keepdims=True), 1e-9)
                rgb[active] = np.rint(np.clip((nv + 1) * 127.5, 0, 255)).astype(np.uint8)
                normal_protected = int(np.count_nonzero(valid & (gain <= .015)))
                normal_mean_gain = float(gain[valid].mean())
                buf = io.BytesIO()
                Image.fromarray(rgb, "RGB").save(buf, format="PNG")
            selected_maps = [("normal", buf.getvalue())]
        for label, data in selected_maps:
            vi = g.add_view(data)
            images = g.j.setdefault("images", [])
            images.append({"name": f"{role}_{mi}_{label}", "mimeType": "image/png", "bufferView": vi})
            textures = g.j.setdefault("textures", [])
            texture={"source":len(images)-1}
            if normal_only and "sampler" in source_texture:
                texture["sampler"]=source_texture["sampler"]
            textures.append(texture)
            ids.append(len(textures) - 1)
        if normal_only:
            mat["normalTexture"] = {**normal_info, "index": ids[0]} if blend_normal else {"index": ids[0], "scale": .65}
            changes.append({"material":mi,"role":role,"maps":1,"originalTexturesPreserved":True,"normalDetailBlended":blend_normal})
            if blend_normal:
                changes[-1].update(normalDetailProtectedPixels=normal_protected, normalDetailMeanGain=normal_mean_gain)
        else:
            pbr.update({"baseColorTexture": {"index": ids[0]}, "metallicRoughnessTexture": {"index": ids[2]}, "roughnessFactor": 1.0, "metallicFactor": 1.0})
            mat["normalTexture"] = {"index": ids[1]}
            changes.append({"material": mi, "role": role, "maps": 3})
    data = g.to_bytes()
    if len(data) > 20_000_000 or not g.bin.startswith(before_bin) or before_scene != json.dumps([g.j.get(k) for k in ("nodes", "skins", "animations", "scenes")], sort_keys=True):
        raise ValueError("원본 버퍼·관절·크기 보호 실패")
    # 원본 파일과 동일한 세계 좌표/삼각형 순서를 대조한다(등록 전 실제 로블록스 확인 별도).
    a, b = Glb(raw), Glb(data)
    va, fa, _ = mesh_world_geometry(a, Scene(a))
    vb, fb, _ = mesh_world_geometry(b, Scene(b))
    reference = va[fa]
    for _ in range(subdivide):
        a0,b0,c0 = reference.transpose(1,0,2)
        ab,bc,ca=(a0+b0)/2,(b0+c0)/2,(c0+a0)/2
        reference=np.stack((np.stack((a0,ab,ca),axis=1),np.stack((ab,b0,bc),axis=1),
                            np.stack((ca,bc,c0),axis=1),np.stack((ab,bc,ca),axis=1)),axis=1).reshape(-1,3,3)
    if reference.shape != vb[fb].shape:
        raise ValueError("예상 삼각형 수 불일치")
    moved_world = float(np.linalg.norm(reference - vb[fb], axis=2).max())
    world_scale = float(np.linalg.norm(np.ptp(va, axis=0)))
    if not shape and sculpt is None and not np.allclose(reference, vb[fb], rtol=0, atol=world_scale*1e-7+1e-7):
        raise ValueError("원본 세계 좌표 형상 변경")
    if geometry_edit and moved_world > world_scale * (0.08001 if sculpt is not None else 0.00501) + 1e-8:
        raise ValueError("세계 좌표 형상 허용 이동 초과")
    if geometry_edit:
        old_faults = mesh_faults(reference.reshape(-1,3),np.arange(reference.size//3).reshape(-1,3)) if subdivide else mesh_faults(va, fa)
        new_faults = mesh_faults(vb, fb)
        if any(new_faults.get(k, 0) > old_faults.get(k, 0) for k in ("degenerate", "openEdges", "nonManifold", "flippedEdges", "floatingBits", "pieces")):
            raise ValueError("형상 보정 후 메시 결함 증가")
    out.parent.mkdir(parents=True, exist_ok=True)
    meta = {"license": "CC0-1.0", "author": proof["author"], "source": proof["source"], "derived": True, "refinementVersion": 1,
            "originalFiles": [original], "sourceSha256": hashlib.sha256(data).hexdigest(), "sourceSizeBytes": len(data),
            "originalGeometrySha256": hashlib.sha256(before_bin).hexdigest(), "triangles": len(fb), "textureSize": size,
            "modification": ("Approved original indexed surface subdivision; optional bounded sculpt and material refinement; original buffer retained" if subdivide else "") or ("Approved original localized sculpt; triangle topology, UV, transforms and original buffer preserved" if sculpt is not None else ("Approved original material-slot PBR and bounded static surface smoothing; triangles, boundaries, transforms and original buffer preserved" if shape_report and shape_report[0]["movedVertices"] else "Approved original material-slot PBR detail; existing geometry, transforms, rig and animations preserved")),
            "shapeRefinement": shape_report, "subdivision": subdivision_report, "maxWorldDisplacement": moved_world,
            "materials": changes, "uvAddedPrimitives": uv_added, "skinUvPreservedPrimitives": skin_uv_added, "trials": trials, "surfaceStrength": surface_strength,
            "registrationStatus": "HOLD_VISUAL_FIT_QA", "nativeVisualQa": "UNVERIFIED", "r15FitQa": "UNVERIFIED"}
    if project_animal_review:
        meta.update({"license": "PROJECT_ORIGINAL_ART", "source": proof["source"], "projectOriginal": True,
                     "intakeMode": "PRIVATE_ARCHIVE_ONLY", "targetAssetKey": proof["targetAssetKey"],
                     "registrationApproved": False, "visualQualityApproved": False, "nativeRuntimeVerified": False,
                     "archiveApproved": False, "externalInputs": [], "productionVerified": False,
                     "sourceGitBlobSha1": hashlib.sha1(("blob %d\0" % len(data)).encode() + data).hexdigest(),
                     "bytes": len(data), "date": proof["date"], "tool": proof["tool"],
                     "modification": "Private review only: original color, geometry, skin and animation preserved; bounded normal detail candidate"})
    with out.open("xb") as f:
        f.write(data)
    try:
        with Path(str(out) + ".license.json").open("x", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False, indent=2)
    except Exception:
        out.unlink()
        raise
    return meta



# [자체 제작 헤어] 기존 승인 원본 가공과 구분한 미등록 장식 채널 보완.
def refine_resident_trim(src, out, game, geometry=False):
    import copy
    from PIL import Image
    src, out, game = Path(src).resolve(), Path(out).resolve(), Path(game).resolve()
    root = Path(__file__).resolve().parents[2]
    targets = {
        "hair_china_female": {"hair_trim_0_jade_tip": "jade", "hair_trim_1_hairpin": "wood"},
        "hair_china_male": {"hair_trim_1_braid_tie": "fabric"},
        "hair_korea_female": {"hair_trim_0_wood_binyeo": "wood"},
        "hair_colonial_female": {"hair_trim_hair_colonial_female": "fabric"},
        "hair_nordic_female": {"hair_trim_hair_nordic_female": "wool"},
        "hair_nordic_male": {"hair_trim_hair_nordic_male": "wool"},
    }
    eligible = {"outfit_italy_vest_female", "outfit_italy_vest_male"} if geometry else targets
    hold = (game / "assets/inbox-hold/People").resolve()
    if game != (root / "roblox-games/mare-essentia").resolve() or src.parent != (game / "assets/people").resolve() or src.stem not in eligible or src.suffix != ".glb":
        raise ValueError("지정된 자체 제작 주민 원본만 허용")
    if hold not in out.parents or out.name != src.name or out.exists() or Path(str(out)+".license.json").exists():
        raise ValueError("검수 보관 후보만 허용, 덮어쓰기 금지")
    registry = json.loads((game / "assets-registered.json").read_text(encoding="utf-8"))["assets"]
    raw = src.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    blob = hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()
    policy = json.loads((root / "company-learning/platform-release-roadmap.json").read_text(encoding="utf-8"))
    blocked = {h for row in policy["livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]["blockedAssets"] for h in row.get("sha256", [])}
    original = json.loads(Path(str(src)+".license.json").read_text(encoding="utf-8"))
    proof = original.get("dropboxOriginalProof", {})
    if (f"People/{src.stem}" in registry or digest in blocked or len(raw)>20_000_000
            or original.get("sha256") != digest or original.get("license") != "PROJECT_ORIGINAL_ART"
            or original.get("source") != f"dropbox:/Vibe2Transfer/inbox/People/{src.name}"
            or proof.get("license") != "PROJECT_ORIGINAL_ART"
            or proof.get("source") != "owner-directed-original-resident-appearance"
            or proof.get("ownerDirective") != "2026-11-30" or proof.get("projectOriginal") is not True
            or proof.get("sourceSha256") != digest or proof.get("sourceGitBlobSha1") != blob
            or proof.get("bytes") != len(raw)):
        raise ValueError("미등록 자체 원본 출처·해시 불일치 또는 차단")
    if len(raw)<28 or struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):
        raise ValueError("GLB v2 원본 형식 오류")
    g = Glb(raw)
    if len(g.j.get("buffers", []))!=1 or any("uri" in v for v in g.j["buffers"]) or any("bufferView" not in v for v in g.j.get("images", [])):
        raise ValueError("단일 내장 버퍼만 가공")
    if geometry:
        # [자체 의상] 실제 원본의 정규 UV 격자만 축소한다. 둘레·장식·재질·노드와 원본은 보존한다.
        if proof.get("reviewStatus") != "HOLD_PENDING_VISUAL_AND_R15_QA" or g.j.get("skins") or g.j.get("animations") or g.j.get("extensionsUsed"):
            raise ValueError("미검수 정적 원본만 가공")
        old = copy.deepcopy(g.j)
        old_textures = [g.view_bytes(im["bufferView"]) for im in old["images"]]
        before_count = sum(g.j["accessors"][p["indices"]]["count"]//3 for mesh in g.j["meshes"] for p in mesh["primitives"])
        if before_count != proof.get("triangles") or before_count <= 10000:
            raise ValueError("원본 삼각형 증빙 불일치 또는 이미 예산 충족")
        targets_grid = {f"{name}_{side}" for name in ("linen","back","cut_velvet","embroidered_edge") for side in (-1,1)}
        changes = []
        for mesh in g.j["meshes"]:
            name = mesh.get("name")
            if name not in targets_grid:
                continue
            tube = name.startswith("embroidered_edge")
            w,h = (10,82) if tube else (25,23)
            if len(mesh["primitives"]) != 1:
                raise ValueError("원본 격자 프리미티브 변경")
            p = mesh["primitives"][0]
            attrs = p["attributes"]
            if p.get("mode",4)!=4 or p.get("targets") or p.get("extensions") or set(attrs)!={"POSITION","TEXCOORD_0"}:
                raise ValueError("정규 정적 UV 격자만 허용")
            pos, uv = g.accessor(attrs["POSITION"]), g.accessor(attrs["TEXCOORD_0"])
            if pos.shape!=(w*h,3) or uv.shape!=(w*h,2) or not np.isfinite(pos).all() or not np.isfinite(uv).all():
                raise ValueError("원본 격자 크기/좌표 불일치")
            grid = uv.reshape(h,w,2)
            if not np.allclose(grid[:,:,0],grid[0,:,0],atol=1e-6,rtol=0) or not np.allclose(grid[:,:,1],grid[:,0,1,None],atol=1e-6,rtol=0) or not np.all(np.diff(grid[0,:,0])>0) or not np.all(np.diff(grid[:,0,1])<0):
                raise ValueError("원본 UV 격자 불일치")
            def grid_faces(width,height):
                faces=[]
                for y in range(height-1):
                    for x in range(width if tube else width-1):
                        a=y*width+x; b=y*width+(x+1)%width; c=b+width; d=a+width
                        faces.extend(((a,b,c),(a,c,d)))
                return np.asarray(faces,dtype=np.int64)
            faces = g.accessor(p["indices"]).astype(np.int64).reshape(-1,3)
            expected = grid_faces(w,h)
            reverse = np.array_equal(faces,expected[:,::-1])
            if not reverse and not np.array_equal(faces,expected):
                raise ValueError("원본 면 연결 불일치")
            cols = list(range(w)) if tube else sorted(set(range(0,w,2))|{w-1})
            rows = sorted(set(range(0,h,2))|{h-1})
            selected = np.array([y*w+x for y in rows for x in cols])
            new_faces = grid_faces(len(cols),len(rows))
            if reverse:
                new_faces = new_faces[:,::-1]
            # [의상 윤곽] 열린 천 패널의 기존 경계 정점을 모두 보존한다.
            # 각 경계 삼각면만 원본 중간 정점으로 분할해 내부 경량화와 면 방향은 유지한다.
            boundary_extra = 0
            if not tube:
                source_faces = [tuple(map(int, selected[f])) for f in new_faces]
                refined_faces = []
                for tri in source_faces:
                    pieces = [tri]
                    for a,b in zip(tri,tri[1:]+tri[:1]):
                        ay,ax=divmod(a,w)
                        by,bx=divmod(b,w)
                        on_boundary = ((ay==by and ay in (0,h-1) and abs(ax-bx)==2)
                                       or (ax==bx and ax in (0,w-1) and abs(ay-by)==2))
                        if not on_boundary:
                            continue
                        mid=(a+b)//2
                        for k,face in enumerate(pieces):
                            for i in range(3):
                                if face[i]==a and face[(i+1)%3]==b:
                                    c=face[(i+2)%3]
                                    pieces[k:k+1]=[(a,mid,c),(mid,b,c)]
                                    boundary_extra+=1
                                    break
                            else:
                                continue
                            break
                        else:
                            raise ValueError("의상 원본 경계 분할 실패: "+name)
                    refined_faces.extend(pieces)
                selected=np.array(sorted({v for f in refined_faces for v in f}),dtype=np.int64)
                index={v:i for i,v in enumerate(selected)}
                new_faces=np.asarray([[index[v] for v in f] for f in refined_faces],dtype=np.int64)
                boundary={y*w+x for y in range(h) for x in range(w) if y in (0,h-1) or x in (0,w-1)}
                if not boundary.issubset(index) or boundary_extra!=w+h-2:
                    raise ValueError("의상 원본 경계 누락: "+name)
            new_pos,new_uv = pos[selected],uv[selected]
            max_error=0.
            # 기존 모든 정점에서 새 삼각면의 같은 UV 좌표를 보간해 형상 오차를 직접 측정.
            for yi in range(len(rows)-1):
                y0,y1=rows[yi:yi+2]
                for xi in range(len(cols)-1):
                    x0,x1=cols[xi:xi+2]
                    a,b,c,d=pos[[y0*w+x0,y0*w+x1,y1*w+x1,y1*w+x0]]
                    for y in range(y0,y1+1):
                        v=(y-y0)/(y1-y0)
                        for x in range(x0,x1+1):
                            u=(x-x0)/(x1-x0)
                            q=(1-u)*a+(u-v)*b+v*c if u>=v else (1-v)*a+u*c+(v-u)*d
                            max_error=max(max_error,float(np.linalg.norm(q-pos[y*w+x])))
            # 경계 분할 이후 실제 UV 삼각면에서 원본 정점 위치 오차도 다시 측정한다.
            if not tube:
                covered=set()
                for face in selected[new_faces]:
                    a,b,c=map(int,face)
                    ay,ax=divmod(a,w); by,bx=divmod(b,w); cy,cx=divmod(c,w)
                    den=(bx-ax)*(cy-ay)-(by-ay)*(cx-ax)
                    if not den:
                        raise ValueError("의상 UV 퇴화면: "+name)
                    for y in range(min(ay,by,cy),max(ay,by,cy)+1):
                        for x in range(min(ax,bx,cx),max(ax,bx,cx)+1):
                            u=((x-ax)*(cy-ay)-(y-ay)*(cx-ax))/den
                            v=((bx-ax)*(y-ay)-(by-ay)*(x-ax))/den
                            if min(u,v,1-u-v)<-1e-8:
                                continue
                            idx=y*w+x
                            covered.add(idx)
                            q=(1-u-v)*pos[a]+u*pos[b]+v*pos[c]
                            max_error=max(max_error,float(np.linalg.norm(q-pos[idx])))
                if len(covered)!=w*h:
                    raise ValueError("의상 UV 영역 누락: "+name)
            # 튜브 둘레는 모든 정점을 유지하므로 이음새도 동일한 열을 사용한다.
            old_faults,new_faults=mesh_faults(pos,faces),mesh_faults(new_pos,new_faces)
            if (max_error>0.025 or new_faults["pieces"]!=old_faults["pieces"]
                or any(new_faults[k]>old_faults[k] for k in ("degenerate","openEdges","nonManifold","flippedEdges","floatingBits"))
                or np.max(np.abs(new_pos.min(0)-pos.min(0)))>0.025 or np.max(np.abs(new_pos.max(0)-pos.max(0)))>0.025):
                raise ValueError("의상 격자 형상 보존 실패: "+name)
            p["attributes"]={"POSITION":g.add_accessor(new_pos,5126,"VEC3",34962,minmax=True),"TEXCOORD_0":g.add_accessor(new_uv,5126,"VEC2",34962)}
            p["indices"]=g.add_accessor(new_faces.reshape(-1),5123,"SCALAR",34963)
            changes.append({"mesh":name,"before":len(faces),"after":len(new_faces),"maxSourceUnitDeviation":max_error,"preservedBoundaryTriangles":boundary_extra})
        if {x["mesh"] for x in changes}!=targets_grid or len(changes)!=len(targets_grid):
            raise ValueError("지정된 의상 원본 부품 누락")
        if not g.compact():
            raise ValueError("미사용 원본 메시 정리 실패")
        data=g.to_bytes()
        new=Glb(data)
        triangles=sum(new.j["accessors"][p["indices"]]["count"]//3 for mesh in new.j["meshes"] for p in mesh["primitives"])
        if (not 0<triangles<=10000 or triangles!=before_count-sum(x["before"]-x["after"] for x in changes)
            or new.j["materials"]!=old["materials"] or new.j["textures"]!=old["textures"]
            or new.j["nodes"]!=old["nodes"] or new.j["scenes"]!=old["scenes"]
            or [new.view_bytes(im["bufferView"]) for im in new.j["images"]]!=old_textures
            or len(data)>20_000_000):
            raise ValueError("의상 예산/재질/원본 장착 노드 보존 실패")
        # [이탈리아 원단] 실제 원본 색·문양 위에 소재별 직조/털결/금속 표면을 합성한다.
        # 원본 GLB는 그대로 두며 색상 지도와 노멀/거칠기 지도만 개별 슬롯에 다시 기록한다.
        roles = {"ivory linen":"linen", "green woven wool":"wool", "wine velvet":"velvet",
                 "ochre braid":"braid", "brass clasp":"brass"}
        expected_roles = {"linen","braid", "wool" if src.stem.endswith("_female") else "velvet"}
        if src.stem.endswith("_male"):
            expected_roles.add("brass")
        if {roles.get(m.get("name")) for m in new.j["materials"]} != expected_roles:
            raise ValueError("의상 원본 소재 슬롯 변경")
        material_changes = []
        for mi, material in enumerate(g.j["materials"]):
            role = roles[material["name"]]
            pbr = material["pbrMetallicRoughness"]
            slots = (pbr["baseColorTexture"], material["normalTexture"], pbr["metallicRoughnessTexture"])
            images = [g.j["images"][g.j["textures"][s["index"]]["source"]] for s in slots]
            if len({id(im) for im in images}) != 3:
                raise ValueError("의상 채널 슬롯 충돌")
            originals = [Image.open(io.BytesIO(g.view_bytes(im["bufferView"]))) for im in images]
            if any(im.mode != "RGB" or im.size != (512,512) for im in originals):
                raise ValueError("예상 원본 RGB 재질 규격 불일치")
            color, normal, mr = [np.asarray(im, dtype=np.float64) for im in originals]
            y,x = np.mgrid[:512,:512]/512
            tau = 2*np.pi
            # 저주파 실 굵기 변화와 교차 직조를 결합하며 색상별 미세한 실의 반사 차이를 유지한다.
            if role == "linen":
                warp = np.sin(tau*(x*72+.10*np.sin(tau*y*5)))
                weft = np.sin(tau*(y*64+.08*np.sin(tau*x*4)))
                relief, amplitude, rough_variation = .28, 8., 10.
            elif role == "wool":
                warp = np.sin(tau*(x*44+.22*np.sin(tau*y*13)))
                weft = np.sin(tau*(y*48+.18*np.sin(tau*x*11)))
                relief, amplitude, rough_variation = .34, 9., 12.
            elif role == "velvet":
                warp = np.sin(tau*(x*84+.25*np.sin(tau*y*7)))
                weft = np.cos(tau*(y*31+x*5+.15*np.sin(tau*x*9)))
                relief, amplitude, rough_variation = .19, 10., 14.
            elif role == "braid":
                warp = np.sin(tau*(x*38+y*48))
                weft = np.sin(tau*(x*38-y*48))
                relief, amplitude, rough_variation = .37, 9., 11.
            else:
                warp = np.sin(tau*(x*93+.12*np.sin(tau*y*4)))
                weft = np.sin(tau*(y*9+x*2))
                relief, amplitude, rough_variation = .12, 6., 13.
            weave = .48*warp+.32*weft+.20*warp*weft
            yarn = np.sin(tau*(x*7+y*3))*.5 + np.cos(tau*(y*11-x*2))*.5
            # 채도와 원래 자수/문양을 보존하는 제한적 광학 반사·실 색상 변화.
            shift = amplitude*np.stack((weave+.24*yarn, weave-.18*yarn+.13*weft, weave+.19*warp-.21*yarn),axis=2)
            colored = np.rint(np.clip(color+shift,0,255)).astype(np.uint8)
            old_rgb = color.astype(np.uint8)
            old_colors = len(np.unique(old_rgb.reshape(-1,3),axis=0))
            new_colors = len(np.unique(colored.reshape(-1,3),axis=0))
            mean_shift = float(np.max(np.abs(colored.mean(axis=(0,1))-color.mean(axis=(0,1)))))
            max_shift = int(np.max(np.abs(colored.astype(float)-color)))
            if new_colors <= 256 or mean_shift > 2.0 or max_shift > 16:
                raise ValueError("의상 풀컬러/원본 색 보존 실패: "+role)
            vector = normal/127.5-1
            vector[:,:,0] -= relief*(np.roll(weave,-1,1)-np.roll(weave,1,1))
            vector[:,:,1] -= relief*(np.roll(weave,-1,0)-np.roll(weave,1,0))
            vector /= np.linalg.norm(vector,axis=2,keepdims=True)
            if not np.isfinite(vector).all() or (vector[:,:,2]<=0).any():
                raise ValueError("의상 노멀 방향 오류")
            normals = np.rint(np.clip((vector+1)*127.5,0,255)).astype(np.uint8)
            rough = mr.copy()
            rough[:,:,1] = np.clip(mr[:,:,1]+rough_variation*(.7*weave+.3*yarn),0,255)
            rough = np.rint(rough).astype(np.uint8)
            if not np.array_equal(rough[:,:,[0,2]],mr[:,:,[0,2]]) or np.ptp(rough[:,:,1])==0:
                raise ValueError("의상 금속성 보존 또는 거칠기 변화 실패")
            for image,array in zip(images,(colored,normals,rough)):
                png = io.BytesIO()
                Image.fromarray(array,"RGB").save(png,"PNG",optimize=True)
                image["bufferView"] = g.add_view(png.getvalue())
            material_changes.append({"role":role,"originalColors":old_colors,"colors":new_colors,
                                     "meanColorDelta":mean_shift,"maxColorDelta":max_shift,
                                     "roughnessRange":int(np.ptp(rough[:,:,1])),
                                     "metallicPreserved":True,"resolution":512})
        if not g.compact():
            raise ValueError("의상 사용하지 않는 재질 정리 실패")
        data = g.to_bytes()
        improved = Glb(data)
        if (len(data)>20_000_000 or improved.j["materials"]!=new.j["materials"]
            or improved.j["nodes"]!=new.j["nodes"] or improved.j["scenes"]!=new.j["scenes"]
            or improved.j["textures"]!=new.j["textures"]):
            raise ValueError("의상 재질 개선 중 구조 변경")
        for before_mesh,after_mesh in zip(new.j["meshes"],improved.j["meshes"]):
            for bp,ap in zip(before_mesh["primitives"],after_mesh["primitives"]):
                for key in bp["attributes"]:
                    if not np.array_equal(new.accessor(bp["attributes"][key]),improved.accessor(ap["attributes"][key])):
                        raise ValueError("의상 재질 개선 중 정점/UV 변경")
                if not np.array_equal(new.accessor(bp["indices"]),improved.accessor(ap["indices"])):
                    raise ValueError("의상 재질 개선 중 면 변경")
        new = improved
        candidate_hash=hashlib.sha256(data).hexdigest()
        if candidate_hash in blocked:
            raise ValueError("차단 후보")
        meta={"license":"PROJECT_ORIGINAL_ART","source":"owner-directed-original-resident-appearance","author":"ChatGPT",
              "tool":"Local original GLB structured garment grid reduction and material reauthoring","date":"2026-12-03","ownerDirective":"2026-11-30",
              "projectOriginal":True,"derived":True,"parentSourceSha256":digest,"parentSourceGitBlobSha1":blob,
              "sourceSha256":candidate_hash,"sourceGitBlobSha1":hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),
              "bytes":len(data),"triangles":triangles,"parentTriangles":before_count,"geometryChanges":changes,
              "originalTextureBytesPreserved":False,"originalSourcePreserved":True,"attachmentNodesPreserved":True,
              "materialChanges":material_changes,"geometryAndUvPreservedDuringMaterialRepair":True,
              "reviewStatus":"HOLD_PENDING_VISUAL_AND_R15_QA","registrationStatus":"HOLD_VISUAL_FIT_QA",
              "visualQualityApproved":False,"historicalFitVerified":False,"nativeVisualQa":"UNVERIFIED","r15FitQa":"UNVERIFIED"}
    else:
        old, old_bin = copy.deepcopy(g.j), g.bin
        prims = [p for mesh in g.j["meshes"] for p in mesh["primitives"]]
        roles = {}
        for mesh in g.j["meshes"]:
            name = mesh.get("name")
            if name in targets[src.stem]:
                for p in mesh["primitives"]:
                    mi = p["material"]
                    if mi in roles and roles[mi]!=targets[src.stem][name]:
                        raise ValueError("공유 장식 소재 충돌")
                    roles[mi] = targets[src.stem][name]
        if len(roles)!=len(targets[src.stem]):
            raise ValueError("원본 지정 장식 슬롯 불일치")
        # [헤어 본체] 장식만 보완하면 과도하게 밝은 모발이 그대로 남는다.
        # 원본 텍스처 바이트와 형상은 보존하고, 후보의 선형 색상 계수만 조정한다.
        fiber_tints = {
            "hair_china_female": (0.48, 0.43, 0.38),
            "hair_china_male": (0.48, 0.43, 0.38),
            # 후면 디테일 손실을 줄이기 위해 한국 모발만 색상 감쇠를 완화한다.
            "hair_korea_female": (0.65, 0.60, 0.54),
            "hair_colonial_female": (0.58, 0.51, 0.44),
            "hair_nordic_female": (0.64, 0.57, 0.48),
            "hair_nordic_male": (0.64, 0.57, 0.48),
        }
        fiber_changes = {}
        for mesh in g.j["meshes"]:
            if not mesh.get("name", "").startswith("hair_fiber_"):
                continue
            for p in mesh["primitives"]:
                mi = p["material"]
                if mi in fiber_changes:
                    continue
                mat = g.j["materials"][mi]
                pbr = mat["pbrMetallicRoughness"]
                if (mi in roles or not mat.get("name", "").startswith("hair_fiber_")
                        or pbr.get("baseColorFactor") != [1.0, 1.0, 1.0, 1.0]
                        or pbr.get("metallicFactor") not in (0, 1)
                        or not all(k in pbr for k in ("baseColorTexture", "metallicRoughnessTexture"))
                        or "normalTexture" not in mat or mat.get("extensions")
                        or mat.get("alphaMode", "OPAQUE") != "OPAQUE"):
                    raise ValueError("원본 모발 소재 슬롯 불일치")
                tint = [*fiber_tints[src.stem], 1.0]
                fiber_changes[mi] = {"material": mi, "name": mat["name"],
                    "beforeColorFactor": list(pbr["baseColorFactor"]), "afterColorFactor": tint,
                    "beforeMetallicFactor": pbr["metallicFactor"], "afterMetallicFactor": 0.0}
                pbr["baseColorFactor"] = tint
                pbr["metallicFactor"] = 0.0
                # 한국 여성 모발만 뒤/뒤좌/뒤우 촬영에서 세부 결 손실.
                # 원본 노멀 맵을 재사용하고 후보의 요철 강도만 제한적으로 보완한다.
                if src.stem == "hair_korea_female":
                    original_normal = copy.deepcopy(mat["normalTexture"])
                    if original_normal.get("scale", 1.0) != 1.0:
                        raise ValueError("한국 모발 원본 노멀 강도 불일치")
                    # 1.65 시험의 후면 개선 폭이 작아 결 강도를 한 단계 더 높인다.
                    mat["normalTexture"]["scale"] = 2.5
                    fiber_changes[mi]["beforeNormalTexture"] = original_normal
                    fiber_changes[mi]["afterNormalTexture"] = copy.deepcopy(mat["normalTexture"])
        if not fiber_changes or any(p["material"] in fiber_changes and not mesh.get("name", "").startswith("hair_fiber_")
                for mesh in g.j["meshes"] for p in mesh["primitives"]):
            raise ValueError("모발 전용 재질 범위 불일치")
        changes = []
        new_trim_materials = set()
        for mi, role in sorted(roles.items()):
            mat = g.j["materials"][mi]
            pbr = mat["pbrMetallicRoughness"]
            selected = [p for p in prims if p["material"]==mi]
            if (not mat.get("name","").startswith("hair_trim_") or not selected
                    or any("TEXCOORD_0" not in p["attributes"] for p in selected)
                    or "baseColorTexture" not in pbr
                    or pbr.get("metallicFactor")!=0 or mat.get("alphaMode","OPAQUE")!="OPAQUE" or mat.get("extensions")):
                raise ValueError("정상 채널 또는 다른 소재 수정 금지")
            if "normalTexture" in mat or "metallicRoughnessTexture" in pbr:
                if "normalTexture" not in mat or "metallicRoughnessTexture" not in pbr:
                    raise ValueError("장식 재질 채널 쌍 불일치")
                # PR candidates may already contain both maps. Preserve their bytes and keep the existing render/fit gate.
                for slot in (mat["normalTexture"], pbr["metallicRoughnessTexture"]):
                    texture = g.j["textures"][slot["index"]]
                    image = g.j["images"][texture["source"]]
                    with Image.open(io.BytesIO(g.view_bytes(image["bufferView"]))) as decoded:
                        decoded.load()
                        if decoded.width < 64 or decoded.height < 64:
                            raise ValueError("기존 장식 재질 해상도 부족")
                changes.append({"material":mi,"name":mat["name"],"role":role,"primitives":len(selected),"maps":2,"preserved":True})
                continue
            new_trim_materials.add(mi)
            # 기존 색/거칠기 계수 보존, 비금속 미세 노멀 및 거칠기 배율만 추가.
            size = 512
            y,x = np.mgrid[:size,:size]/size
            fine = np.random.default_rng(int(digest[:8],16)+mi).uniform(-1,1,(size,size))
            # [장식 소재] 옥·나무·직조 리본·모직은 동일한 격자 무늬로 만들지 않는다.
            # 원본 컬러맵과 계수는 보존하며 UV에 이어지는 미세 표면만 제작한다.
            phase = np.sin(2*np.pi*(x*3+y*2))
            if role=="jade":
                # 광택을 유지하는 완만한 광물 결. 원본 녹색 문양은 손대지 않는다.
                h=.12*np.sin(2*np.pi*(x*9+y*5)+phase)+.035*fine
                relief,variation=.12,.022
            elif role=="wood":
                # 나뭇결의 굵은 성장선과 그 사이 미세 결을 분리한다.
                grain=2*np.pi*(x*19+.6*np.sin(2*np.pi*y*2)+phase*.18)
                h=.38*np.sin(grain)+.14*np.sin(grain*3)+.045*fine
                relief,variation=.28,.048
            elif role=="fabric":
                # 리본과 머리끈은 경사/위사의 교차가 보이는 평직으로 만든다.
                warp=np.sin(2*np.pi*x*48)
                weft=np.sin(2*np.pi*y*36)
                h=.20*(warp+weft)+.16*warp*weft+.04*fine
                relief,variation=.25,.045
            elif role=="wool":
                # 모직 장식은 평직과 구분되는 사선 능직과 짧은 섬유 결.
                twill=np.sin(2*np.pi*(x*36+y*36))
                yarn=np.sin(2*np.pi*(x*54-y*18))
                h=.29*twill+.14*yarn+.065*fine
                relief,variation=.33,.065
            else:
                raise ValueError("주민 장식 소재 미정의: "+role)
            dx=(np.roll(h,-1,1)-np.roll(h,1,1))*relief
            dy=(np.roll(h,-1,0)-np.roll(h,1,0))*relief
            normal=np.stack((-dx,-dy,np.ones_like(h)),axis=2)
            normal/=np.linalg.norm(normal,axis=2,keepdims=True)
            mr=np.stack((np.ones_like(h),np.clip(1-variation*(.5+.5*h),.93,1),np.zeros_like(h)),axis=2)
            # 실제 8비트 인코딩 뒤에도 두 표면 채널에 변화가 남아야 한다.
            normal8=np.rint(np.clip((normal+1)/2,0,1)*255).astype(np.uint8)
            rough8=np.rint(mr[:,:,1]*255).astype(np.uint8)
            if max(int(np.ptp(normal8[:,:,0])),int(np.ptp(normal8[:,:,1]))) < 3 or int(np.ptp(rough8)) < 1:
                raise ValueError("장식 재질의 실제 픽셀 변화 부족: "+role)
            ids=[]
            for label,arr in zip(("normal","roughmetal"),((normal+1)/2,mr)):
                png=io.BytesIO()
                Image.fromarray(np.rint(np.clip(arr,0,1)*255).astype(np.uint8),"RGB").save(png,"PNG",optimize=True)
                vi=g.add_view(png.getvalue())
                g.j["images"].append({"name":f"hair_trim_{mi}_{role}_{label}","mimeType":"image/png","bufferView":vi})
                g.j["textures"].append({"source":len(g.j["images"])-1})
                ids.append(len(g.j["textures"])-1)
            mat["normalTexture"]={"index":ids[0]}
            pbr["metallicRoughnessTexture"]={"index":ids[1]}
            changes.append({"material":mi,"name":mat["name"],"role":role,"primitives":len(selected),"maps":2})
        data=g.to_bytes()
        new=Glb(data)
        if not new.bin.startswith(old_bin) or len(data)>20_000_000:
            raise ValueError("원본 바이너리 보존 실패")
        for key in old:
            if key not in ("buffers","bufferViews","images","textures","materials") and new.j[key]!=old[key]:
                raise ValueError("원본 메시·UV·관절 변경")
        for key in ("bufferViews","images","textures"):
            if new.j[key][:len(old[key])]!=old[key]:
                raise ValueError("정상 원본 텍스처 변경")
        for i,material in enumerate(new.j["materials"]):
            check=copy.deepcopy(material)
            if i in new_trim_materials:
                check.pop("normalTexture")
                check["pbrMetallicRoughness"].pop("metallicRoughnessTexture")
            if i in fiber_changes:
                pbr = check["pbrMetallicRoughness"]
                change = fiber_changes[i]
                if pbr["baseColorFactor"] != change["afterColorFactor"] or pbr["metallicFactor"] != 0.0:
                    raise ValueError("모발 색상 계수 증빙 불일치")
                pbr["baseColorFactor"] = change["beforeColorFactor"]
                pbr["metallicFactor"] = change["beforeMetallicFactor"]
                if "afterNormalTexture" in change:
                    if check["normalTexture"] != change["afterNormalTexture"]:
                        raise ValueError("모발 노멀 강도 증빙 불일치")
                    check["normalTexture"] = change["beforeNormalTexture"]
            if check!=old["materials"][i]:
                raise ValueError("허용된 모발 계수 외 원본 재질 변경")
        for p in prims:
            m=new.j["materials"][p["material"]]
            if not ("TEXCOORD_0" in p["attributes"] and "baseColorTexture" in m["pbrMetallicRoughness"] and "metallicRoughnessTexture" in m["pbrMetallicRoughness"] and "normalTexture" in m):
                raise ValueError("재질 누락 잔존")
        before=Glb(raw)
        va,fa,_=mesh_world_geometry(before,Scene(before))
        vb,fb,_=mesh_world_geometry(new,Scene(new))
        if not len(fb) or not np.array_equal(va,vb) or not np.array_equal(fa,fb):
            raise ValueError("원본 형상·삼각형 검증 실패")
        candidate_hash=hashlib.sha256(data).hexdigest()
        if candidate_hash in blocked:
            raise ValueError("차단 후보")
        meta={"license":"PROJECT_ORIGINAL_ART","source":"owner-directed-original-resident-appearance","author":"ChatGPT",
              "tool":"Local original GLB material-channel repair","date":"2026-12-02","ownerDirective":"2026-11-30","projectOriginal":True,"derived":True,
              "parentSourceSha256":digest,"parentSourceGitBlobSha1":blob,"sourceSha256":candidate_hash,
              "sourceGitBlobSha1":hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),
              "bytes":len(data),"triangles":len(fb),"materials":changes,"hairFiberMaterials":list(fiber_changes.values()),
              "originalGeometryAndTextureBytesPreserved":True,
              "reviewStatus":"HOLD_PENDING_VISUAL_AND_R15_QA","registrationStatus":"HOLD_VISUAL_FIT_QA",
              "visualQualityApproved":False,"historicalFitVerified":False,"nativeVisualQa":"UNVERIFIED","r15FitQa":"UNVERIFIED"}
    # [주민 후보 공통 증빙] 경량화·재질 복구 모두 실제 내장 맵을 확인한다. 착용 승인은 별개.
    embedded = {key: set() for key in ("pbrColorMap", "pbrNormalMap", "pbrRoughnessMetallicMap")}
    for mesh in new.j["meshes"]:
        for primitive in mesh["primitives"]:
            material = new.j["materials"][primitive["material"]]
            pbr = material["pbrMetallicRoughness"]
            for key, texture in (("pbrColorMap", pbr["baseColorTexture"]),
                                 ("pbrNormalMap", material["normalTexture"]),
                                 ("pbrRoughnessMetallicMap", pbr["metallicRoughnessTexture"])):
                image = new.j["images"][new.j["textures"][texture["index"]]["source"]]
                raw_map = new.view_bytes(image["bufferView"])
                if not (raw_map.startswith(b"\x89PNG\r\n\x1a\n") or raw_map.startswith(b"\xff\xd8\xff")):
                    raise ValueError("내장 재질 이미지 형식 오류")
                embedded[key].add(hashlib.sha256(raw_map).hexdigest())
    if not all(embedded.values()):
        raise ValueError("내장 재질 증빙 누락")
    meta.update({key: sorted(values) for key, values in embedded.items()})
    out.parent.mkdir(parents=True,exist_ok=True)
    with out.open("xb") as f:
        f.write(data)
    try:
        with Path(str(out)+".license.json").open("x",encoding="utf-8") as f:
            json.dump(meta,f,ensure_ascii=False,indent=2)
    except Exception:
        out.unlink()
        raise
    return meta


def repair_backdrop_orphans(src, out, expected_sha256):
    """Prepare a new local scenery GLB from proven duplicate identity wrappers only."""
    src, out = Path(src), Path(out)
    if not re.fullmatch(r"(?:field_[a-z0-9_]+|sea_[a-z0-9_]+_(?:near|mid|far))\.glb", src.name):
        raise ValueError("BACKDROP_CANONICAL_SOURCE_NAME_REQUIRED")
    if out.suffix != ".glb" or not re.fullmatch(r"[0-9a-f]{64}", expected_sha256):
        raise ValueError("BACKDROP_PINNED_SHA_AND_NEW_GLB_OUTPUT_REQUIRED")
    with src.open("rb") as handle:
        raw = handle.read(20_000_001)
    digest = hashlib.sha256(raw).hexdigest()
    if digest != expected_sha256 or not 28 <= len(raw) <= 20_000_000:
        raise ValueError("BACKDROP_SOURCE_SHA_OR_SIZE")
    magic, version, total, json_size, tag = struct.unpack_from("<4sIII4s", raw)
    end = 20 + json_size
    if ((magic, version, total, tag) != (b"glTF", 2, len(raw), b"JSON")
            or not json_size or json_size % 4 or end + 8 > len(raw)):
        raise ValueError("BACKDROP_GLB_HEADER")
    bin_size, bin_tag = struct.unpack_from("<I4s", raw, end)
    if bin_tag != b"BIN\x00" or not bin_size or bin_size % 4 or end + 8 + bin_size != len(raw):
        raise ValueError("BACKDROP_GLB_BIN_CHUNK")
    binary_chunk = raw[end:]

    def unique(pairs):
        result = {}
        for k, value in pairs:
            if k in result:
                raise ValueError("BACKDROP_DUPLICATE_JSON_KEY")
            result[k] = value
        return result

    data = json.loads(raw[20:end], object_pairs_hook=unique)
    # Only the observed static composer is in scope. Unknown features could reference nodes.
    allowed = {"asset", "scene", "scenes", "nodes", "meshes", "materials", "accessors",
               "bufferViews", "buffers", "images", "samplers", "textures", "extensionsUsed",
               "extensionsRequired"}
    if (set(data) - allowed or data["asset"].get("version") != "2.0"
            or data["asset"].get("generator") != "Mare approved CC0 mesh adaptation"
            or any(set(data.get(k, [])) - {"KHR_materials_unlit", "KHR_texture_transform"} for k in ("extensionsUsed", "extensionsRequired"))
            or len(data["scenes"]) != 1 or data.get("scene", 0) != 0
            or set(data["scenes"][0]) - {"name", "nodes"}
            or len(data["buffers"]) != 1 or any("uri" in obj for group in ("buffers", "images")
                                                 for obj in data.get(group, []))):
        raise ValueError("BACKDROP_UNRECOGNIZED_STATIC_COMPOSER")
    nodes = data["nodes"]
    roots = data["scenes"][0]["nodes"]
    if not isinstance(nodes, list) or not 1 <= len(nodes) <= 4096 or not isinstance(roots, list) or not roots:
        raise ValueError("BACKDROP_NODE_LIST")
    for node in nodes:
        if (set(node) - {"name", "children", "mesh", "translation", "rotation", "scale", "matrix"}
                or not isinstance(node.get("children", []), list)
                or ("mesh" in node and (type(node["mesh"]) is not int or not 0 <= node["mesh"] < len(data["meshes"])))):
            raise ValueError("BACKDROP_UNSUPPORTED_NODE_REFERENCES")
    visible, todo = set(), roots.copy()
    while todo:
        i = todo.pop()
        if type(i) is not int or not 0 <= i < len(nodes) or i in visible:
            raise ValueError("BACKDROP_REACHABLE_GRAPH_NOT_A_TREE")
        visible.add(i)
        todo.extend(nodes[i].get("children", []))

    orphans = set(range(len(nodes))) - visible
    if not orphans:
        raise ValueError("BACKDROP_NO_PROVEN_ORPHAN_WRAPPER")
    identity = {"translation": [0, 0, 0], "rotation": [0, 0, 0, 1], "scale": [1, 1, 1]}
    for i in orphans:
        node = nodes[i]
        kids = node.get("children", [])
        if (node.get("name") != "tmpParent" or set(node) - {"name", "children", *identity}
                or any(node.get(k, v) != v for k, v in identity.items()) or len(kids) != 1
                or type(kids[0]) is not int or kids[0] not in visible):
            raise ValueError("BACKDROP_ORPHAN_NOT_PROVEN_IDENTITY_WRAPPER")

    retained = sorted(visible)
    renumber = {old: new for new, old in enumerate(retained)}
    rebuilt = []
    for i in retained:
        node = dict(nodes[i])
        if "children" in node:
            node["children"] = [renumber[c] for c in node["children"]]
        rebuilt.append(node)
        restored = dict(node)
        if "children" in restored:
            restored["children"] = [retained[c] for c in restored["children"]]
        if restored != nodes[i]:
            raise ValueError("BACKDROP_VISIBLE_GRAPH_CHANGED")
    data["nodes"] = rebuilt
    data["scenes"][0]["nodes"] = [renumber[i] for i in roots]

    encoded = json.dumps(data, ensure_ascii=False, allow_nan=False, separators=(",", ":")).encode("utf-8")
    encoded += b" " * (-len(encoded) % 4)
    candidate = (struct.pack("<4sII", b"glTF", 2, 20 + len(encoded) + len(binary_chunk))
                 + struct.pack("<I4s", len(encoded), b"JSON") + encoded + binary_chunk)
    # No in-place operation, overwrite, sidecar rewrite, or approval.
    with out.open("xb") as handle:
        handle.write(candidate)
    return {"state": "LOCAL_CANDIDATE_REVIEW_REQUIRED", "sourceSha256": digest,
            "candidateSha256": hashlib.sha256(candidate).hexdigest(),
            "candidateGitBlobSha1": hashlib.sha1(f"blob {len(candidate)}\0".encode("ascii") + candidate).hexdigest(),
            "binChunkSha256": hashlib.sha256(binary_chunk).hexdigest(),
            "removedDuplicateOrphanWrappers": len(orphans), "retainedSceneNodes": len(retained)}


def main(argv):
    if argv and argv[0] == "repair-backdrop-orphans":
        try:
            if len(argv) != 6 or argv[2] != "-o" or argv[4] != "--expected-sha256":
                raise ValueError("repair-backdrop-orphans <glb> -o <새후보.glb> --expected-sha256 <해시>")
            print(json.dumps(repair_backdrop_orphans(argv[1], argv[3], argv[5]), ensure_ascii=False))
            return 0
        except (ValueError, OSError, KeyError, TypeError, IndexError, AttributeError) as e:
            print("경관 구조 복구 보류:", e, file=sys.stderr)
            return 1
    if np is None:
        print("numpy 필요: pip install numpy")
        return 2
    if not argv:
        print(__doc__)
        return 2
    cmd = argv[0]
    opt = lambda k, d=None: argv[argv.index(k) + 1] if k in argv else d  # noqa: E731
    if cmd == "inspect":
        rep = inspect(argv[1], opt("--kind"))
        print(json.dumps(rep, ensure_ascii=False, indent=1) if "--json" in argv else show(rep))
        return 1 if rep["fail"] else 0
    if cmd == "fix":
        notes = fix(argv[1], opt("-o"), opt("--kind"), int(opt("--yaw", 0)), opt("--height"), int(opt("--tex")) if opt("--tex") else None)
        print("고침:", ", ".join(notes) or "없음")
        return 0
    if cmd == "mobile":
        try:
            print("휴대폰판:", ", ".join(mobile(argv[1], opt("-o"), float(opt("--ratio", 0.5)), "--skin-safe" in argv, int(opt("--skin-texture-size")) if opt("--skin-texture-size") else None, opt("--learning-root"))))
            return 0
        except (ValueError, OSError, TypeError, KeyError, IndexError, RuntimeError) as e:
            print("경량화 보류:", e, file=sys.stderr)
            return 1
    if cmd == "rename-bones":
        done, left = rename_bones(argv[1], opt("-o"), opt("--to", "r15"))
        print(f"바꿈 {len(done)}: {', '.join(done[:20])}")
        print(f"그대로 {len(left)}: {', '.join(left[:20])}")
        return 0
    if cmd == "rig":
        try:
            skeleton = json.loads(Path(opt("--skeleton")).read_text(encoding="utf-8"))
            report = rig(argv[1], opt("-o"), opt("--game", "roblox-games/mare-essentia"), skeleton)
            print(json.dumps(report, ensure_ascii=False, indent=2))
            return 0
        except (ValueError, OSError, KeyError, TypeError, IndexError, AttributeError) as e:
            print("리깅 가공 보류:", e, file=sys.stderr)
            return 1
    if cmd == "refine":
        try:
            if "--resident-trim" in argv or "--resident-budget" in argv:
                if "--resident-trim" in argv and "--resident-budget" in argv:
                    raise ValueError("주민 가공 모드 중복")
                rep = refine_resident_trim(argv[1], opt("-o"), opt("--game", "roblox-games/mare-essentia"), geometry="--resident-budget" in argv)
                print(json.dumps(rep, ensure_ascii=False, indent=2))
                return 0
            materials = {int(k): v for k, v in (x.split(":", 1) for x in opt("--materials", "").split(",") if x)}
            sculpt = json.loads(Path(opt("--sculpt")).read_text(encoding="utf-8")) if opt("--sculpt") else None
            rep = refine(argv[1], opt("-o"), opt("--game", "roblox-games/mare-essentia"), materials, int(opt("--size", 256)), int(opt("--passes", 3)), float(opt("--smooth", 0)), float(opt("--strength", 0.7)), sculpt, int(opt("--subdivide", 0)), "--preserve-textures" in argv, "--project-animal-review" in argv)
            print(json.dumps(rep, ensure_ascii=False, indent=2))
            return 0
        except (ValueError, OSError, KeyError, TypeError, IndexError) as e:
            print("정밀 가공 보류:", e, file=sys.stderr)
            return 1
    if cmd == "budget":
        if len(argv) > 1 and argv[1] == "--texture-plan":
            try:
                report = texture_workload(argv[2:])
                print(json.dumps(report, ensure_ascii=False, indent=2))
                return 1 if report["incomplete"] else 0
            except (ValueError, OSError, ImportError) as e:
                print("텍스처 계획 보류:", e, file=sys.stderr)
                return 1
        resident = len(argv) > 1 and argv[1] == "--resident"
        try:
            if len(argv) > 1 and argv[1] == "--resident-profiles":
                if len(argv) != 3:
                    raise ValueError("게임폴더를 명시해야 함")
                print(json.dumps(resident_profile_budget(argv[2]), ensure_ascii=False, indent=2))
                return 0
            print(budget(argv[2:] if resident else argv[1:], resident=resident))
            return 0
        except (ValueError, OSError) as e:
            print("예산 검사 보류:", e, file=sys.stderr)
            return 1
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
