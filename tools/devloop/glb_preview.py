#!/usr/bin/env python3
"""GLB 바로 미리보기 (바이브 엔진 v8 · 2026-11-29 오너: "렌더링 … 제작에 도움 … 모두 적용").

Studio 를 기다리지 않고 이 컴퓨터(헤드리스 크로미움 + three.js)에서 바로 그린다.
  sheet <glb> [-o 출력.png]                 앞·옆·뒤·위 네 방향 한 장(바닥 격자 1칸 = 1스터드)
  gif <glb> [--anim 이름|all] [-o 폴더]     동작마다 움직이는 사진(GIF)
  far <glb> [-o 출력.png]                   60스터드 거리 실루엣(검정) + 실제 화면에서의 키(픽셀) → 알아볼 수 있는지
  compare <전.glb> <후.glb> [-o 출력.png]   같은 각도로 찍어 나란히
  all <glb> [-o 폴더]                       sheet + far + 애니 GIF + 검사표(glb_tool inspect) 를 한 폴더에
three.js 는 처음 한 번 npm 으로 캐시 폴더(~/.cache/mare-glb-render)에 받는다(저장소에 안 넣음).
"""
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.environ.get("MARE_THREE_DIR") or os.path.join(os.path.expanduser("~"), ".cache", "mare-glb-render")
THREE_VER = "0.160.0"


def ensure_three():
    mark = os.path.join(CACHE, "node_modules", "three", "package.json")
    if os.path.exists(mark):
        return True
    os.makedirs(CACHE, exist_ok=True)
    r = subprocess.run(["npm", "install", "--no-save", "--no-audit", "--no-fund", "--prefix", CACHE, f"three@{THREE_VER}"], capture_output=True, text=True)
    if r.returncode != 0:
        print("three.js 설치 실패:", (r.stderr or r.stdout)[-300:])
        return False
    return True


def render(glb, out, *args):
    if not ensure_three():
        return None
    env = dict(os.environ, MARE_THREE_DIR=CACHE)
    # playwright 는 전역 설치(require 로 찾음) → NODE_PATH 로 연결
    gp = subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip()
    env["NODE_PATH"] = os.pathsep.join(filter(None, [env.get("NODE_PATH"), gp, os.path.join(CACHE, "node_modules")]))
    r = subprocess.run(["node", os.path.join(HERE, "glb_render.mjs"), glb, out, *args], capture_output=True, text=True, env=env, timeout=600)
    line = (r.stdout.strip().splitlines() or ["{}"])[-1]
    try:
        res = json.loads(line)
    except json.JSONDecodeError:
        print("렌더 실패:", (r.stderr or r.stdout)[-500:])
        return None
    if res.get("errs"):
        print("⚠️ 페이지 오류:", "; ".join(res["errs"])[:300])
    return res


def label(im, text):
    from PIL import ImageDraw, ImageFont
    d = ImageDraw.Draw(im)
    try:
        f = ImageFont.truetype("/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc", 18)
    except Exception:
        try:
            f = ImageFont.truetype("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc", 18)
        except Exception:
            f = ImageFont.load_default()
    d.rectangle([0, 0, im.width, 26], fill=(40, 34, 28))
    d.text((8, 3), text, fill=(240, 230, 210), font=f)
    return im


def sheet(glb, out):
    from PIL import Image
    tmp = tempfile.mkdtemp()
    res = render(glb, tmp, "--views", "front,side,back,top")
    if not res:
        return None
    names = {"front": "앞", "side": "옆", "back": "뒤", "top": "위"}
    ims = [label(Image.open(p).convert("RGB"), names.get(os.path.basename(p)[5:-4], "")) for p in res["views"]]
    w, h = ims[0].size
    S = Image.new("RGB", (w * 2, h * 2 + 30), (30, 26, 22))
    for i, im in enumerate(ims[:4]):
        S.paste(im, ((i % 2) * w, 30 + (i // 2) * h))
    sz = res["info"]["size"]
    label(S, f"{os.path.basename(glb)}  크기 {sz[0] / 0.28:.1f}×{sz[1] / 0.28:.1f}×{sz[2] / 0.28:.1f} 스터드(1m=1/0.28)  애니 {len(res['info']['anims'])}개")
    S.save(out)
    return out


def gifs(glb, outdir, anim="all"):
    from PIL import Image
    os.makedirs(outdir, exist_ok=True)
    res = render(glb, tempfile.mkdtemp(), "--views", "three", "--anim", anim, "--frames", "16", "--size", "320")
    made = []
    for a in (res or {}).get("anim", []):
        fr = [Image.open(p).convert("P", palette=Image.ADAPTIVE) for p in a["frames"]]
        if not fr:
            continue
        dur = next((d for n, d in res["info"]["anims"] if n == a["name"]), 1.0)
        p = os.path.join(outdir, "anim_" + "".join(ch if ch.isalnum() or ch in "-_." else "_" for ch in a["name"]) + ".gif")
        fr[0].save(p, save_all=True, append_images=fr[1:], duration=max(40, int(dur * 1000 / len(fr))), loop=0)
        made.append(p)
    return made


def far(glb, out):
    from PIL import Image
    import numpy as np
    res = render(glb, tempfile.mkdtemp(), "--views", "front", "--far", "--size", "720")
    if not res or not res.get("far"):
        return None, None
    im = Image.open(res["far"]).convert("L")
    a = np.asarray(im) < 128
    ys = np.where(a.any(axis=1))[0]
    xs = np.where(a.any(axis=0))[0]
    px = int(ys.max() - ys.min() + 1) if len(ys) else 0
    pw = int(xs.max() - xs.min() + 1) if len(xs) else 0
    # 실루엣 판정: 화면 720 높이에서 키 24px 미만이면 60스터드에서 알아보기 어렵다(지시서: 60스터드 거리에서 구분)
    verdict = "알아보기 쉬움" if px >= 48 else ("작음(겨우 보임)" if px >= 24 else "너무 작음(구분 어려움)")
    big = Image.open(res["far"]).convert("RGB")
    label(big, f"60스터드 실루엣: 키 {px}px · 폭 {pw}px (720 화면) → {verdict}")
    big.save(out)
    return out, {"px": px, "w": pw, "verdict": verdict}


def compare(a, b, out):
    """12각도 실제 원본·후보 비교. 픽셀 변화량은 참고값, 시각 합격 아님."""
    from PIL import Image
    import numpy as np
    views = "front,side,back,left,frontLeft,frontRight,backLeft,backRight,top,highFront,highBack,lowFront"
    with tempfile.TemporaryDirectory() as da, tempfile.TemporaryDirectory() as db:
        ra = render(a, da, "--views", views, "--size", "384")
        rb = render(b, db, "--views", views, "--size", "384")
        if not (ra and rb) or ra.get("errs") or rb.get("errs") or len(ra.get("views", [])) != 12 or len(rb.get("views", [])) != 12:
            return None
        A = [Image.open(p).convert("RGB") for p in ra["views"]]
        B = [Image.open(p).convert("RGB") for p in rb["views"]]
        w, h = A[0].size
        S = Image.new("RGB", (w * 4, h * 6 + 30), (30, 26, 22))
        metrics = []
        for i, angle in enumerate(views.split(",")):
            pa, pb = np.asarray(A[i], dtype=float), np.asarray(B[i], dtype=float)
            metrics.append({"view": angle, "meanPixelChange": round(float(np.abs(pa - pb).mean() / 255), 5)})
            x, y = (i % 2) * w * 2, 30 + (i // 2) * h
            S.paste(label(A[i], "전 " + angle), (x, y))
            S.paste(label(B[i], "후 " + angle), (x + w, y))
        label(S, "고치기 전 · 후 12각도 / 실제 Studio 검증은 별도")
        S.save(out)
        import hashlib
        with open(str(out) + ".json", "w", encoding="utf-8") as f:
            json.dump({"sourceSha256": hashlib.sha256(open(a, "rb").read()).hexdigest(),
                       "candidateSha256": hashlib.sha256(open(b, "rb").read()).hexdigest(),
                       "views": metrics, "visualQa": "UNVERIFIED", "nativeVisualQa": "UNVERIFIED"}, f, ensure_ascii=False, indent=2)
        return out


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    cmd, glb = argv[0], argv[1]
    o = argv[argv.index("-o") + 1] if "-o" in argv else None
    base = os.path.splitext(os.path.basename(glb))[0]
    if cmd == "sheet":
        print(sheet(glb, o or base + "_sheet.png"))
    elif cmd == "gif":
        print("\n".join(gifs(glb, o or base + "_anim", argv[argv.index("--anim") + 1] if "--anim" in argv else "all")))
    elif cmd == "far":
        p, info = far(glb, o or base + "_far60.png")
        print(p, info)
    elif cmd == "compare":
        result = compare(glb, argv[2], o or "compare.png")
        print(result or "12각도 렌더 실패")
        if not result:
            return 1
    elif cmd == "all":
        d = o or base + "_preview"
        os.makedirs(d, exist_ok=True)
        print(sheet(glb, os.path.join(d, "sheet.png")))
        p, info = far(glb, os.path.join(d, "far60.png"))
        print(p, info)
        for g in gifs(glb, d):
            print(g)
        r = subprocess.run([sys.executable, os.path.join(HERE, "glb_tool.py"), "inspect", glb], capture_output=True, text=True)
        open(os.path.join(d, "검사표.md"), "w", encoding="utf-8").write(r.stdout + (f"\n- 60스터드 실루엣: {info}\n" if info else ""))
        print(os.path.join(d, "검사표.md"))
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
