#!/usr/bin/env python3
"""자산 등록 앞단 손질 (자산 등록기 확장 · 2026-11-29 오너: "자산등록기 자동등록 확장 … 게속이어서").

기존 등록기(register_asset.py·mare-essentia-upload-assets.mjs)의 합격/거부 기준은 그대로 두고, 그 앞에서
"올린 그대로는 못 받던 것"을 받을 수 있게 바꾸고 고칠 거리를 알려 준다.

  prep <파일|폴더...> -o <출력폴더> [--kind K] [--source URL] [--fix] [--mobile]
      1 묶음 풀기(zip·tar) · 2 형식 바꾸기(glTF+bin+png → GLB 하나로 묶기, OBJ → GLB, FBX 는 변환기 없어 안내)
      3 종류·이름 자동(뼈·크기·모양으로 Animals/Monsters/People/Relics/Naval/Town 추정, 규칙 이름 제안)
      4 라이선스 초안(알려진 무료 사이트 출처면 license.json 초안, 오너 확인 표시)
      5 손질(--fix: 원점 발밑·큰 텍스처 1024·뼈 이름 표준) · 6 휴대폰판(--mobile: 뼈 없는 메쉬)
      7 비슷한 모델 찾기(같은 해시가 아니어도 크기 비율·폴리곤·뼈 수가 거의 같은 기존 자산)
      8 그림·소리(그림: 투명 여백 자르기 / 소리: 앞뒤 무음 자르기·음량 고르기, ffmpeg)
      → 출력폴더에 고친 파일 + <파일>.license.json 초안 + PREP.md
드롭박스 인입(dropbox_inbox.py)은 1·2(묶음·형식)와 이름 정리를 자동으로 쓴다.
"""
import hashlib
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
GAME = os.path.join(ROOT, "roblox-games", "mare-essentia")
sys.path.insert(0, HERE)

MODEL_EXT = (".glb", ".gltf", ".obj", ".fbx")
IMAGE_EXT = (".png", ".jpg", ".jpeg")
AUDIO_EXT = (".mp3", ".ogg", ".wav", ".flac")
ARCHIVE_EXT = (".zip", ".tar", ".tar.gz", ".tgz")

# 알려진 무료(CC0) 출처 → 라이선스 초안. 오너 확인 전에는 confirmedByOwner=false
KNOWN_SOURCES = [
    (r"kenney\.nl", "CC0-1.0", "Kenney"),
    (r"quaternius\.com", "CC0-1.0", "Quaternius"),
    (r"kaylousberg|kaykit", "CC0-1.0", "Kay Lousberg (KayKit)"),
    (r"polyhaven\.com", "CC0-1.0", "Poly Haven"),
    (r"ambientcg\.com", "CC0-1.0", "ambientCG"),
    (r"opengameart\.org.*cc0|cc0.*opengameart", "CC0-1.0", "OpenGameArt (CC0 표시)"),
    (r"commons\.wikimedia\.org", None, "위키미디어 공용(파일마다 라이선스 다름 — 직접 확인)"),
]


# ───────────── 3. 이름 ─────────────
def slug(name):
    """규칙 이름(소문자·숫자·_·-)으로. 영문이 없으면 None(사람이 이름을 정해야 함)."""
    base, ext = os.path.splitext(os.path.basename(name))
    s = re.sub(r"([a-z0-9])([A-Z])", r"\1_\2", base)
    s = re.sub(r"[^A-Za-z0-9_-]+", "_", s).strip("_-").lower()
    s = re.sub(r"_+", "_", s)
    if not re.search(r"[a-z]", s):
        return None
    return s + ext.lower()


# ───────────── 1·2. 묶음·형식 ─────────────
def pack_gltf(gltf_path, missing=None):
    """glTF(+bin+그림 파일)을 GLB 하나로 묶는다(애니·뼈 그대로 — 내용 변환 없이 포장만).
    (v11) 없는 바깥 그림 파일은 죽지 않고 missing 목록에 적고 건너뛴다(그 그림을 쓰던 질감 연결만 끊김)."""
    if missing is None:
        missing = []
    import glb_tool
    j = json.load(open(gltf_path, encoding="utf-8"))
    base = os.path.dirname(gltf_path)
    blob = bytearray()
    view_of_buffer = {}
    # 버퍼들을 하나로 이어 붙이고 bufferView 오프셋을 옮긴다
    shifts = []
    for bi, b in enumerate(j.get("buffers", [])):
        uri = b.get("uri", "")
        if uri.startswith("data:"):
            import base64
            data = base64.b64decode(uri.split(",", 1)[1])
        else:
            data = open(os.path.join(base, uri), "rb").read()
        while len(blob) % 4:
            blob += b"\0"
        shifts.append(len(blob))
        blob += data
    for v in j.get("bufferViews", []):
        v["byteOffset"] = v.get("byteOffset", 0) + shifts[v.get("buffer", 0)]
        v["buffer"] = 0
    # 바깥 그림 파일은 bufferView 로 넣는다. 없는 그림은 빼고 그 질감의 source 연결만 끊는다.
    from urllib.parse import unquote
    dropped = set()
    kept = []
    for ii, im in enumerate(j.get("images", [])):
        uri = im.pop("uri", None)
        if not uri:
            kept.append(im)
            continue
        if uri.startswith("data:"):
            import base64
            data = base64.b64decode(uri.split(",", 1)[1])
            im["mimeType"] = uri.split(";")[0][5:]
        else:
            path = os.path.join(base, unquote(uri))
            if not os.path.exists(path):
                missing.append(uri)
                dropped.add(ii)
                continue
            data = open(path, "rb").read()
            im["mimeType"] = "image/png" if uri.lower().endswith(".png") else "image/jpeg"
        while len(blob) % 4:
            blob += b"\0"
        j.setdefault("bufferViews", []).append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
        im["bufferView"] = len(j["bufferViews"]) - 1
        blob += data
        kept.append(im)
    if dropped:
        remap, n = {}, 0
        for ii in range(len(j.get("images", []))):
            if ii not in dropped:
                remap[ii] = n
                n += 1
        for t in j.get("textures", []):
            if t.get("source") in dropped:
                t.pop("source", None)
            elif "source" in t:
                t["source"] = remap[t["source"]]
        j["images"] = kept
    j["buffers"] = [{"byteLength": len(blob)}]
    g = glb_tool.Glb.__new__(glb_tool.Glb)
    g.j = g.json = j
    g.bin = bytes(blob)
    return g.to_bytes()


def obj_to_glb(path):
    import trimesh
    scene = trimesh.load(path, force="scene")
    return scene.export(file_type="glb")


def to_glb(fn, raw):
    """올린 파일 하나 → [(이름.glb, 바이트, 메모)] 와 거부 이유 목록. 묶음이면 안의 모델을 하나씩."""
    out, why = [], []
    low = fn.lower()
    if low.endswith(".glb"):
        return [(fn, raw, "")], why
    tmp = tempfile.mkdtemp(prefix="asset_prep_")
    try:
        if low.endswith(ARCHIVE_EXT):
            if low.endswith(".zip"):
                with zipfile.ZipFile(io.BytesIO(raw)) as z:
                    for m in z.infolist():
                        # 위험한 경로(../·절대경로) 막기
                        if m.is_dir() or m.filename.startswith("/") or ".." in m.filename.split("/"):
                            continue
                        dest = os.path.join(tmp, m.filename)
                        os.makedirs(os.path.dirname(dest), exist_ok=True)
                        with z.open(m) as src, open(dest, "wb") as dst:
                            shutil.copyfileobj(src, dst)
            else:
                with tarfile.open(fileobj=io.BytesIO(raw)) as t:
                    for m in t.getmembers():
                        if not m.isfile() or m.name.startswith("/") or ".." in m.name.split("/"):
                            continue
                        dest = os.path.join(tmp, m.name)
                        os.makedirs(os.path.dirname(dest), exist_ok=True)
                        with t.extractfile(m) as src, open(dest, "wb") as dst:
                            shutil.copyfileobj(src, dst)
            files = [os.path.join(r, f) for r, _, fs in os.walk(tmp) for f in fs]
            models = [f for f in files if f.lower().endswith((".glb", ".gltf", ".obj", ".fbx")) and "__macosx" not in f.lower()]
            if not models:
                why.append("묶음 안에 모델(glb·gltf·obj)이 없음")
            for f in sorted(models):
                sub, w = convert_file(f)
                out += sub
                why += w
        else:
            p = os.path.join(tmp, os.path.basename(fn))
            open(p, "wb").write(raw)
            out, why = convert_file(p)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    return out, why


def convert_file(path):
    name = slug(path) or os.path.basename(path)
    stem = os.path.splitext(name)[0]
    low = path.lower()
    try:
        if low.endswith(".glb"):
            return [(stem + ".glb", open(path, "rb").read(), "")], []
        if low.endswith(".gltf"):
            miss = []
            data = pack_gltf(path, miss)
            memo = "glTF→GLB 묶음(내용 그대로)"
            if miss:
                memo += f" · 없는 그림 {len(miss)}개 건너뜀: " + ", ".join(miss[:5])
            return [(stem + ".glb", data, memo)], []
        if low.endswith(".obj"):
            return [(stem + ".glb", obj_to_glb(path), "OBJ→GLB(움직임 없음)")], []
        if low.endswith(".fbx"):
            return [], [f"{os.path.basename(path)}: FBX 는 여기서 바꿀 수 없음 → Blender 에서 GLB 로 내보내 다시 올리기"]
    except Exception as e:
        return [], [f"{os.path.basename(path)}: 바꾸기 실패({type(e).__name__}: {str(e)[:80]})"]
    return [], []


# ───────────── 3. 종류 추정 ─────────────
def classify(glb_bytes):
    import glb_tool
    g = glb_tool.Glb(glb_bytes)
    sc = glb_tool.Scene(g)
    V, F, _ = glb_tool.mesh_world_geometry(g, sc)
    joints, names, rig, _ = glb_tool.bone_names_info(g, sc)
    lower = " ".join(n.lower() for n in names)
    size = (V.max(0) - V.min(0)) if len(V) else [0, 0, 0]
    h, big = float(size[1]), float(max(size))
    if joints:
        if rig == "PRIMATE" or re.search(r"upperarm|forearm|spine.*arm|clavicle|lowerarm", lower):
            kind, why = "People", "사람형 뼈(팔·다리)"
        elif re.search(r"leg|paw|tail|wing|beak|fin", lower):
            kind, why = "Animals", "동물형 뼈(다리·꼬리·날개)"
        else:
            kind, why = "Monsters", "뼈 있음(사람·동물형 아님)"
        if re.search(r"tentacle|jaw|horn|claw|serpent|body1[0-9]", lower):
            kind, why = "Monsters", "괴물형 뼈(촉수·턱·뿔)"
    else:
        if big > 25:
            kind, why = "Naval" if size[0] > size[1] * 0.6 or size[2] > size[1] * 0.6 else "Town", f"큰 모델 {big:.1f}m"
        elif big < 2.5:
            kind, why = "Relics", f"작은 모델 {big:.2f}m(손 소품)"
        else:
            kind, why = "Cargo", f"중간 모델 {big:.1f}m"
    return {"kind": kind, "why": why, "tris": int(len(F)), "bones": len(joints), "size": [round(float(x), 3) for x in size]}


# ───────────── 4. 라이선스 ─────────────
def license_draft(source, sha):
    if not source:
        return None
    for pat, lic, who in KNOWN_SOURCES:
        if re.search(pat, source, re.I):
            return {"license": lic or "확인필요", "author": who, "source": source, "sha256": sha,
                    "confirmedByOwner": False,
                    "note": "asset_prep 초안 — 출처 사이트로 추정한 라이선스. 오너가 페이지를 보고 confirmedByOwner=true 로 바꾼 뒤 등록"}
    return {"license": "확인필요", "source": source, "sha256": sha, "confirmedByOwner": False, "note": "모르는 출처 — 라이선스 직접 확인"}


# ───────────── 7. 비슷한 모델 ─────────────
SIG_CACHE = os.path.join(ROOT, ".studio", "asset_sigs.json")


def signature(path_or_bytes):
    import glb_tool
    raw = open(path_or_bytes, "rb").read() if isinstance(path_or_bytes, str) else path_or_bytes
    g = glb_tool.Glb(raw)
    sc = glb_tool.Scene(g)
    V, F, _ = glb_tool.mesh_world_geometry(g, sc)
    joints = {j for s in g.j.get("skins", []) for j in s.get("joints", [])}
    if not len(V):
        return None
    size = sorted(float(x) for x in (V.max(0) - V.min(0)))
    big = max(size[2], 1e-9)
    return {"tris": int(len(F)), "bones": len(joints), "ratio": [round(size[0] / big, 3), round(size[1] / big, 3)], "big": round(big, 3)}


def similar(sig, limit=5):
    if not sig:
        return []
    try:
        cache = json.load(open(SIG_CACHE, encoding="utf-8"))
    except Exception:
        cache = {}
    found, changed = [], False
    for r, _, fs in os.walk(os.path.join(GAME, "assets")):
        if "/inbox" in r.replace("\\", "/"):
            continue
        for f in fs:
            if not f.endswith(".glb") or f.endswith("-mobile.glb"):
                continue
            p = os.path.join(r, f)
            key = f"{os.path.relpath(p, ROOT)}:{os.path.getsize(p)}"
            if key not in cache:
                try:
                    cache[key] = signature(p)
                except Exception:
                    cache[key] = None
                changed = True
            s = cache[key]
            if not s:
                continue
            dt = abs(s["tris"] - sig["tris"]) / max(1, sig["tris"])
            dr = abs(s["ratio"][0] - sig["ratio"][0]) + abs(s["ratio"][1] - sig["ratio"][1])
            if dt <= 0.03 and dr <= 0.03 and s["bones"] == sig["bones"]:
                found.append((round(dt + dr, 4), os.path.relpath(p, GAME)))
    if changed:
        os.makedirs(os.path.dirname(SIG_CACHE), exist_ok=True)
        json.dump(cache, open(SIG_CACHE, "w", encoding="utf-8"))
    return [p for _, p in sorted(found)[:limit]]


# ───────────── 8. 그림·소리 ─────────────
def trim_image(raw, pad=2):
    from PIL import Image
    im = Image.open(io.BytesIO(raw))
    if im.mode not in ("RGBA", "LA") and not (im.mode == "P" and "transparency" in im.info):
        return raw, ""
    rgba = im.convert("RGBA")
    box = rgba.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    if not box:
        return raw, "완전 투명 그림"
    l, t, r, b = box
    l, t, r, b = max(0, l - pad), max(0, t - pad), min(im.width, r + pad), min(im.height, b + pad)
    if (l, t, r, b) == (0, 0, im.width, im.height):
        return raw, ""
    buf = io.BytesIO()
    rgba.crop((l, t, r, b)).save(buf, "PNG", optimize=True)
    return buf.getvalue(), f"투명 여백 자름 {im.width}×{im.height}→{r - l}×{b - t}"


def tidy_audio(src, dst):
    """앞뒤 무음 자르기 + 음량 고르기(EBU R128 -16 LUFS). ffmpeg 없으면 그대로."""
    if not shutil.which("ffmpeg"):
        shutil.copy(src, dst)
        return "ffmpeg 없음 → 그대로"
    af = ("silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.05,"
          "areverse,silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.05,areverse,"
          "loudnorm=I=-16:TP=-1.5:LRA=11")
    r = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-af", af, dst], capture_output=True, text=True)
    if r.returncode != 0:
        shutil.copy(src, dst)
        return "소리 손질 실패 → 그대로: " + r.stderr[-120:]
    return "앞뒤 무음 자름·음량 -16 LUFS"


# ───────────── 묶어서 ─────────────
def prep(paths, out, kind=None, source=None, do_fix=False, do_mobile=False):
    import glb_tool
    os.makedirs(out, exist_ok=True)
    L = ["# 자산 등록 앞단 손질 결과", ""]
    files = []
    for p in paths:
        if os.path.isdir(p):
            files += [os.path.join(r, f) for r, _, fs in os.walk(p) for f in fs]
        else:
            files.append(p)
    for f in sorted(files):
        low = f.lower()
        raw = open(f, "rb").read()
        if low.endswith(MODEL_EXT + ARCHIVE_EXT):
            items, why = to_glb(os.path.basename(f), raw)
            for w in why:
                L.append(f"- ❌ {w}")
            for name, data, memo in items:
                info = classify(data)
                k = kind or info["kind"]
                notes = [memo] if memo else []
                dst = os.path.join(out, name)
                open(dst, "wb").write(data)
                if do_fix:
                    tmp = dst + ".tmp.glb"
                    notes += glb_tool.fix(dst, tmp, k, tex=1024 if k in ("Animals", "Relics", "Cargo", "People") else 2048)
                    os.replace(tmp, dst)
                    if info["bones"]:
                        done, _ = glb_tool.rename_bones(dst, tmp, "r15" if k == "People" else "animal")
                        os.replace(tmp, dst)
                        if done:
                            notes.append(f"뼈 이름 {len(done)}개 표준으로")
                if do_mobile and not info["bones"]:
                    mob = os.path.join(out, os.path.splitext(name)[0] + "-mobile.glb")
                    notes += glb_tool.mobile(dst, mob, 0.5)
                rep = glb_tool.inspect(dst, k)
                sha = hashlib.sha256(open(dst, "rb").read()).hexdigest()
                lic = license_draft(source, sha)
                if lic:
                    json.dump(lic, open(dst + ".license.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
                dup = similar(signature(dst))
                L.append(f"## {name} → {k} ({info['why']})")
                L.append(f"- 삼각형 {info['tris']} · 뼈 {info['bones']} · 크기 {info['size']}m")
                if notes:
                    L.append("- 손질: " + ", ".join(notes))
                if lic:
                    L.append(f"- 라이선스 초안: {lic['license']} ({lic.get('author', '?')}) — 오너 확인 필요")
                if dup:
                    L.append(f"- ⚠️ 비슷한 기존 자산: {', '.join(dup)}")
                for x in rep["fail"]:
                    L.append(f"- ❌ {x}")
                for x in rep["warn"][:6]:
                    L.append(f"- ⚠️ {x}")
                L.append(f"- 넣을 곳: `assets/inbox/{k}/{name}` (+ .license.json)")
                L.append("")
        elif low.endswith(IMAGE_EXT):
            name = slug(f) or os.path.basename(f)
            data, memo = trim_image(raw)
            open(os.path.join(out, name), "wb").write(data)
            L.append(f"## {name} (그림)" + (f"\n- {memo}" if memo else "") + "\n")
        elif low.endswith(AUDIO_EXT):
            name = os.path.splitext(slug(f) or os.path.basename(f))[0] + ".ogg"
            memo = tidy_audio(f, os.path.join(out, name))
            L.append(f"## {name} (소리)\n- {memo}\n")
    open(os.path.join(out, "PREP.md"), "w", encoding="utf-8").write("\n".join(L) + "\n")
    return "\n".join(L)


def main(argv):
    if len(argv) < 2 or argv[0] != "prep":
        print(__doc__)
        return 2
    opt = lambda k: argv[argv.index(k) + 1] if k in argv else None  # noqa: E731
    flagged = {i + 1 for i, a in enumerate(argv) if a in ("-o", "--kind", "--source")}
    paths = [a for i, a in enumerate(argv[1:], 1) if not a.startswith("-") and i not in flagged]
    print(prep(paths, opt("-o") or "asset_prep_out", opt("--kind"), opt("--source"), "--fix" in argv, "--mobile" in argv))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
