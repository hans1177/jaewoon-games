#!/usr/bin/env python3
"""Studio 실행 한 번 → 화면 검수 보고서 한 장 (바이브 엔진 시각 검수 · 2026-11-29).

오너: "스튜디오 스샷 한 번 찍을 때 많이·자세히", "항구가 다 비슷", "검증 안 된 결과 완료 처리 금지".
이 도구가 하는 일:
  1. 프레임(jpg/png)과 STUDIO_STEP_OUT 숫자를 모은다 (GitHub 실행 번호 또는 로컬 폴더).
  2. 항구(장면)마다 12각도 묶음 시트를 만든다 (studio_shots.py 각도 이름 기준).
  3. 이상 화면(너무 어두움/밝음/단색/빈 화면)을 표시한다.
  4. **항구끼리 같은 각도 사진이 너무 비슷하면 경고**한다(색 분포+구도 유사도). "다 똑같다"를 숫자로 잡는다.
  5. --prev 를 주면 같은 이름 사진을 전/후로 나란히 붙인다.
  6. REPORT.md 에 표로 정리한다 → PR 본문 "검증" 칸에 그대로 붙인다.
  7. (v3) 단계 출력의 "CHECK 이름=PASS|FAIL 내용"(DevChecks.luau)을 합격/불합격 표로 모은다. FAIL 이 있으면 종료 코드 1.
  9. (v4) 실행 번호로 부르면 Studio 오류 기록(report.json consoleCapture)을 읽어, console_noise.txt(로블록스 쪽 잡음)를 뺀
     '새 오류'를 CHECK console 로 판정한다.
  8. (v3) 모든 사진을 한 장에 모은 검토판(review_sheet.png)과, 스크립트 capture 단계의 "expect"(눈으로 볼 것)를
     모은 REVIEW.md 를 만든다 → 사람 또는 인공지능이 사진마다 "그렇게 보이나?"만 답하면 된다.

사용:
  studio_report.py <실행번호|프레임폴더> [--prev <실행번호|폴더>] [--out <폴더>] [--repo owner/name]
종료 코드: 이상 화면이 있으면 1 (비슷함 경고는 0, 보고서에만 적음)
"""
import glob
import json
import os
import re
import subprocess
import sys

from PIL import Image, ImageChops, ImageDraw, ImageStat

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "roblox-games", "mare-essentia", "tools", "devloop"))
try:
    from studio_shots import ANGLES  # noqa: E402
    ANGLE_NAMES = [a[0] for a in ANGLES]
except Exception:  # 다른 게임에서도 쓸 수 있게
    ANGLE_NAMES = []

SIMILAR = 0.93  # 이 이상이면 "너무 비슷"


def font(size=14):
    """한글 라벨용 글꼴(없으면 기본). GitHub 러너·로컬 어디서든 깨지지 않게 후보를 차례로 찾는다."""
    from PIL import ImageFont
    for p in ("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc", "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
              "/usr/share/fonts/truetype/nanum/NanumGothic.ttf", "C:/Windows/Fonts/malgun.ttf"):
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def arg(name, default=None):
    if name in sys.argv:
        i = sys.argv.index(name)
        return sys.argv[i + 1]
    return default


def fetch(src, out, repo):
    """실행 번호면 내려받고, 폴더면 그대로. (프레임 폴더, 단계 출력 목록)"""
    if os.path.isdir(src):
        steps = []
        p = os.path.join(src, "steps.txt")
        if os.path.exists(p):
            steps = open(p, encoding="utf-8").read().splitlines()
        return src, steps
    d = os.path.join(out, "frames_" + src)
    os.makedirs(d, exist_ok=True)
    subprocess.run(["gh", "run", "download", src, "-R", repo, "-D", d], check=False, capture_output=True)
    log = subprocess.run(["gh", "run", "view", src, "-R", repo, "--log"], capture_output=True, text=True).stdout
    steps = sorted(set(m.group(1) for m in re.finditer(r"STUDIO_STEP_OUT=(\d+:[^\r\n]*)", log)),
                   key=lambda s: int(s.split(":", 1)[0]))
    open(os.path.join(d, "steps.txt"), "w", encoding="utf-8").write("\n".join(steps))
    return d, steps


def frames_of(d):
    fs = [f for ext in ("jpg", "jpeg", "png") for f in glob.glob(os.path.join(d, "**", "*." + ext), recursive=True)]
    return sorted(f for f in fs if not os.path.basename(f).startswith(("sheet_", "compare_", "review_sheet", "timeline_")))


def split_name(path):
    """'.../xxx_london_animal_side.jpg' → ('london', 'animal_side')"""
    stem = re.sub(r"-\d+$", "", os.path.splitext(os.path.basename(path))[0])
    for a in sorted(ANGLE_NAMES, key=len, reverse=True):
        if stem.endswith("_" + a):
            head = stem[: -len(a) - 1]
            return head or "scene", a
    parts = stem.rsplit("_", 1)
    return (parts[0], parts[1]) if len(parts) == 2 else (stem, "shot")


def health(im, metrics=None):
    g = im.convert("L")
    st = ImageStat.Stat(g)
    mean, std = st.mean[0], st.stddev[0]
    small = g.resize((320, 180))
    flat = sum(1 for ty in range(9) for tx in range(16)
               if ImageStat.Stat(small.crop((tx * 20, ty * 20, tx * 20 + 20, ty * 20 + 20))).stddev[0] < 4) / 144
    flag = "너무 어두움" if mean < 25 else "너무 밝음" if mean > 235 else "단색(장면 없음?)" if std < 12 else ""
    if metrics is not None:
        metrics.update(mean=round(mean, 3), contrast=round(std, 3), flat=round(flat, 4), flag=flag)
    return flag, flat


# [바이브 자체 분석] 기존 health 기준을 기계 판독용으로 재사용한다.
# 원본 SHA 확인, 픽셀 측정만 수행. 의미·카메라 일치·수정 승인 판정은 하지 않는다.
def metrics_report(directory, manifest):
    import hashlib
    import io
    from pathlib import Path
    rows, errors = {}, []
    cache = {}
    root = Path(directory)
    for item in manifest:
        name, sha = item.get("name"), item.get("sha256")
        if not isinstance(name, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,100}-[0-9]+\.(?:jpg|png)", name):
            errors.append("INVALID_FRAME_NAME")
            continue
        if name in rows or not isinstance(sha, str) or not re.fullmatch(r"[a-f0-9]{64}", sha):
            errors.append("INVALID_FRAME_IDENTITY:" + name)
            continue
        try:
            file = root / name
            if file.is_symlink() or not file.is_file() or not 0 < file.stat().st_size <= 2 * 1024 * 1024:
                raise ValueError("FRAME_FILE_INVALID")
            data = file.read_bytes()
            if hashlib.sha256(data).hexdigest() != sha:
                raise ValueError("FRAME_HASH_MISMATCH")
            if sha not in cache:
                with Image.open(io.BytesIO(data)) as raw:
                    if raw.format not in ("JPEG", "PNG") or raw.width * raw.height > 16000000:
                        raise ValueError("FRAME_FORMAT_OR_SIZE_INVALID")
                    im = raw.convert("RGB")
                    row = {"width": im.width, "height": im.height}
                    health(im, row)
                    gray = im.convert("L")
                    row["layout"] = gray.resize((32, 18)).tobytes().hex()
                    row["rgb"] = [round(v, 3) for v in ImageStat.Stat(im).mean]
                    # 가장자리의 평탄도는 잘림 의심 신호일 뿐 실제 객체 잘림 판정이 아니다.
                    w, h = gray.size
                    x, y = max(1, w // 20), max(1, h // 20)
                    borders = [(0, 0, w, y), (0, h-y, w, h), (0, 0, x, h), (w-x, 0, w, h)]
                    row["flatBorders"] = sum(ImageStat.Stat(gray.crop(box)).stddev[0] < 4 for box in borders)
                    cache[sha] = row
            row = cache[sha]
            if row["width"] != item.get("width") or row["height"] != item.get("height"):
                raise ValueError("FRAME_DIMENSION_MISMATCH")
            rows[name] = {"sha256": sha, **row}
        except Exception as exc:
            errors.append(name + ":" + str(exc)[:120])
    return {"status": "MEASURED_NOT_SEMANTIC" if rows and not errors else "INCOMPLETE",
            "frames": rows, "errors": errors, "uniqueImages": len({r["sha256"] for r in rows.values()})}


def signature(im):
    """색 분포(32칸×3) + 32×18 밝기 구도(평균 뺀 값). 0~1 유사도 비교용."""
    rgb = im.convert("RGB").resize((96, 54))
    hist = []
    for ch in rgb.split():
        h = ch.histogram()
        bins = [sum(h[i:i + 8]) for i in range(0, 256, 8)]
        tot = float(sum(bins)) or 1.0
        hist += [b / tot for b in bins]
    layout = list(rgb.convert("L").resize((32, 18)).tobytes())
    m = sum(layout) / len(layout)
    layout = [v - m for v in layout]
    return hist, layout


def similarity(a, b):
    """색이 같아도 건물·길 배치가 다르면 낮게: 색 40% + 구도 상관계수 60%."""
    ha, la = a
    hb, lb = b
    color = 1 - 0.5 * sum(abs(x - y) for x, y in zip(ha, hb)) / 3
    na = sum(x * x for x in la) ** 0.5
    nb = sum(y * y for y in lb) ** 0.5
    corr = sum(x * y for x, y in zip(la, lb)) / (na * nb) if na > 0 and nb > 0 else (1.0 if na == nb else 0.0)
    return 0.4 * color + 0.6 * max(0.0, corr)


# [배경 자체 시각 비교] 같은 각도의 실제 색·구도 특징만 비교한다.
# 정체·문화권·안전·등록 여부를 추정하거나 승인하지 않는다.
def scene_visual_similarity(current, reference):
    import math
    scores = []
    angles = ("front.png", "rear.png", "side.png")
    for angle in angles:
        pair = []
        for frames in (current, reference):
            if not isinstance(frames, list) or len(frames) != 3:
                return None
            matches = [f for f in frames if isinstance(f, dict) and f.get("name") == angle]
            if len(matches) != 1:
                return None
            row = matches[0]
            color, layout = row.get("colorSignature"), row.get("layoutSignature")
            if (not re.fullmatch(r"[a-f0-9]{64}", str(row.get("sha256", "")))
                    or not isinstance(color, str) or not re.fullmatch(r"[a-f0-9]{192}", color)
                    or not isinstance(layout, str) or not re.fullmatch(r"[a-f0-9]{1152}", layout)
                    or not isinstance(row.get("contrast"), (int, float))
                    or not math.isfinite(row["contrast"]) or row["contrast"] < 1):
                return None
            hist = [x / 255 for x in bytes.fromhex(color)]
            levels = list(bytes.fromhex(layout))
            mean = sum(levels) / len(levels)
            if any(not 0.95 <= sum(hist[i:i + 32]) <= 1.05 for i in (0, 32, 64)):
                return None
            pair.append((hist, [v - mean for v in levels]))
        scores.append(max(0.0, min(1.0, similarity(*pair))))
    return round(sum(scores) / 3, 4)


def sheet(paths, out, title):
    W, H, COLS = 400, 225, 4
    rows = (len(paths) + COLS - 1) // COLS
    img = Image.new("RGB", (W * COLS, (H + 18) * rows + 24), (20, 20, 24))
    d = ImageDraw.Draw(img)
    d.text((6, 3), title, fill=(255, 230, 160), font=font(16))
    for i, (label, p, flag) in enumerate(paths):
        x, y = (i % COLS) * W, 24 + (i // COLS) * (H + 18)
        img.paste(Image.open(p).convert("RGB").resize((W, H)), (x, y + 18))
        d.text((x + 4, y + 3), label + (" ⚠ " + flag if flag else ""), fill=(255, 120, 120) if flag else (220, 220, 220), font=font(13))
    img.save(out)


def console_check(src, repo):
    """실행 번호면 오류 기록을 읽어 (CHECK 줄 하나, 새 오류 목록)을 돌려준다. 폴더면 None."""
    if not str(src).isdigit():
        return None, []
    r = subprocess.run(["gh", "api", f"repos/{repo}/contents/runs/{src}/report.json?ref=mare-essentia-studio-frames",
                        "-H", "Accept: application/vnd.github.raw"], capture_output=True, text=True)
    try:
        import json
        cap = json.loads(r.stdout).get("consoleCapture") or {}
    except Exception:
        return None, []
    noise_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "console_noise.txt")
    pats = [l.strip() for l in open(noise_path, encoding="utf-8") if l.strip() and not l.startswith("#")] if os.path.exists(noise_path) else []
    errs = cap.get("errors") or []
    new = []
    for e in errs:
        text = e if isinstance(e, str) else (e.get("message") or e.get("text") or str(e))
        if not any(re.search(p, text) for p in pats):
            new.append(text[:200])
    ok = len(new) == 0
    return f"console:CHECK console={'PASS' if ok else 'FAIL'} errors={len(errs)} new={len(new)} warnings={cap.get('warningCount', 0)} [{' / '.join(new[:3])}]", new


FAIL_KEYS = ("STUDIO_SCRIPT_ABORT_STEP", "STUDIO_SCRIPT_FAILURE_DETAIL", "STUDIO_SCRIPT_RESULT", "STUDIO_QA_STEP_FAILURE",
             "STUDIO_QA_FAILURE_STAGE", "STUDIO_QA_FAILURE_SIGNATURE", "STUDIO_QA_CHECKLIST_STEPS")


def failure_reason(src, repo):
    """(v5) 실행이 실패면 기록에서 실패 이유 줄만 뽑는다. 성공·폴더면 []."""
    if not str(src).isdigit():
        return []
    st = subprocess.run(["gh", "run", "view", str(src), "-R", repo, "--json", "conclusion"], capture_output=True, text=True).stdout
    if '"failure"' not in st:
        return []
    log = subprocess.run(["gh", "run", "view", str(src), "-R", repo, "--log-failed"], capture_output=True, text=True).stdout
    out = []
    for l in log.splitlines():
        m = re.search(r"(" + "|".join(FAIL_KEYS) + r")=(.*)$", l)
        if m and ("$" in m.group(2) or "\x1b" in m.group(2)):
            continue  # 실행기 스크립트 원문 줄(값이 아님)
        if m and (m.group(1), m.group(2)) not in [tuple(x.split("=", 1)) for x in out]:
            out.append(f"{m.group(1)}={m.group(2)[:200]}")
    return out


def review_sheet(paths, out, cols=6, w=320, h=180):
    """모든 사진을 한 장에(이름 붙임)."""
    if not paths:
        return
    rows = (len(paths) + cols - 1) // cols
    im = Image.new("RGB", (cols * w, rows * (h + 18)), (18, 18, 22))
    d = ImageDraw.Draw(im)
    for i, p in enumerate(paths):
        try:
            t = Image.open(p).convert("RGB").resize((w, h))
        except Exception:
            continue
        x, y = (i % cols) * w, (i // cols) * (h + 18)
        im.paste(t, (x, y + 18))
        d.text((x + 4, y + 2), os.path.splitext(os.path.basename(p))[0][:40], fill=(255, 230, 160), font=font(12))
    im.save(out)


def expectations(script_path):
    """스크립트 capture 단계의 "expect" 를 사진 이름 → 볼 것 으로."""
    if not script_path:
        return {}
    try:
        import json
        steps = json.load(open(script_path, encoding="utf-8"))
    except Exception:
        return {}
    return {s["name"]: s["expect"] for s in steps if s.get("type") == "capture" and s.get("expect")}


HISTORY = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), ".studio", "abort_history.jsonl")


def script_of_step(script_path, step):
    """합친 스크립트에서 n번째 단계가 어느 원래 스크립트의 몇 번째 단계인지('BATCH i/n 이름' 표시로 찾는다)."""
    try:
        steps = json.load(open(script_path, encoding="utf-8"))
    except Exception:
        return None, step
    name, start = "?", 0
    for i, st in enumerate(steps[: step + 1]):
        m = re.search(r"BATCH \d+/\d+ ([\w.-]+)", str(st.get("code", "")))
        if m:
            name, start = m.group(1), i
    if name == "?":
        return None, step
    return name, step - start


def script_of_step_out(steps, step):
    """스크립트 파일이 없을 때: 단계 출력의 'n:BATCH i/k 이름' 표시로 찾는다."""
    name, start = None, 0
    for st in steps or []:
        m = re.match(r"(\d+):BATCH \d+/\d+ ([\w.-]+)", st)
        if m and int(m.group(1)) <= step and int(m.group(1)) >= start:
            name, start = m.group(2), int(m.group(1))
    return name, step - start


def repeated_abort(reasons, script_path, run_id, steps=None):
    """(v10) 이번 실패 단계를 기록하고, 같은 스크립트 같은 단계가 전에도 멈췄으면 알린다."""
    ab = next((r for r in reasons or [] if r.startswith("STUDIO_SCRIPT_ABORT_STEP=")), None)
    if not ab:
        return []
    m = re.search(r"=(\d+)", ab)
    if not m:
        return []
    step = int(m.group(1))
    name, local = script_of_step(script_path, step) if script_path else (None, step)
    if not name:
        name, local = script_of_step_out(steps, step)
    detail = next((r.split("=", 1)[1] for r in reasons if r.startswith("STUDIO_SCRIPT_FAILURE_DETAIL=")), "")
    key = f"{name or '?'}#{local}"
    hist = []
    if os.path.exists(HISTORY):
        for line in open(HISTORY, encoding="utf-8"):
            try:
                hist.append(json.loads(line))
            except json.JSONDecodeError:
                pass
    same = [h for h in hist if h.get("key") == key and str(h.get("run")) != str(run_id)]
    if not any(str(h.get("run")) == str(run_id) for h in hist):
        os.makedirs(os.path.dirname(HISTORY), exist_ok=True)
        with open(HISTORY, "a", encoding="utf-8") as f:
            f.write(json.dumps({"key": key, "run": str(run_id), "detail": detail[:120]}, ensure_ascii=False) + "\n")
    if not same:
        return []
    return [f"`{name}` 의 {local}번째 단계가 {len(same) + 1}번째 같은 곳에서 멈춤({detail[:80]}). 이전 실행: {', '.join(str(h['run']) for h in same[-3:])}",
            "다시 돌리기보다 그 단계 코드를 고친다(무거운 반복·한글 바이트 자르기·yield 대기 등)."]


def main():
    if len(sys.argv) == 3 and sys.argv[1] == '--metrics-json':
        print(json.dumps(metrics_report(sys.argv[2], json.load(sys.stdin)), ensure_ascii=False))
        return 0
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    repo = arg("--repo", "hans1177/jaewoon-games")
    out = arg("--out", os.path.join(os.getcwd(), "studio_report"))
    os.makedirs(out, exist_ok=True)
    cur, steps = fetch(sys.argv[1], out, repo)
    prev_dir = None
    if arg("--prev"):
        prev_dir, _ = fetch(arg("--prev"), out, repo)
    files = frames_of(cur)
    if not files:
        print("프레임 없음")
        return 1
    ports, sigs, bad, warns = {}, {}, [], []
    for f in files:
        port, angle = split_name(f)
        im = Image.open(f)
        flag, flat = health(im)
        if flag:
            bad.append((port, angle, flag))
        elif flat >= 0.3 and angle not in ("top",):
            warns.append((port, angle, f"빈 영역 {flat:.0%}"))
        ports.setdefault(port, []).append((angle, f, flag))
        sigs.setdefault(angle, {})[port] = signature(im)
    for port, items in ports.items():
        order = {a: i for i, a in enumerate(ANGLE_NAMES)}
        items.sort(key=lambda t: order.get(t[0], 99))
        sheet(items, os.path.join(out, f"sheet_{port}.png"), f"{port} · {len(items)}장")
    # 항구끼리 비슷함
    similar = []
    pairs = []
    angle_avg = {}
    for angle, by in sigs.items():
        names = sorted(by)
        vals = []
        for i in range(len(names)):
            for j in range(i + 1, len(names)):
                s = similarity(by[names[i]], by[names[j]])
                vals.append(s)
                pairs.append((angle, names[i], names[j], s))
                if s >= SIMILAR:
                    similar.append((angle, names[i], names[j], s))
        if vals:
            angle_avg[angle] = sum(vals) / len(vals)
    # 전/후
    compared = 0
    comparison_skipped = []
    if prev_dir:
        # 이름과 촬영 번호가 같은 유일한 원본만 비교한다. JPG/PNG 변경은 허용한다.
        before, after = {}, {}
        for index, paths in ((before, frames_of(prev_dir)), (after, files)):
            for p in paths:
                index.setdefault(os.path.splitext(os.path.basename(p))[0], []).append(p)
        for key in sorted(set(before) | set(after)):
            if len(before.get(key, [])) != 1 or len(after.get(key, [])) != 1:
                comparison_skipped.append(key + ": 원본 누락 또는 중복")
                continue
            b, f = before[key][0], after[key][0]
            with Image.open(b) as old, Image.open(f) as new:
                if old.width * new.height != new.width * old.height:
                    comparison_skipped.append(key + ": 화면 비율 불일치")
                    continue
                a_im, b_im = old.convert("RGB"), new.convert("RGB")
            # 비율 유지 및 같은 크기 중앙 배치. 픽셀 변화는 개선 판정이 아니다.
            from PIL import ImageOps
            a_im, b_im = (ImageOps.pad(im, (480, 270), color=(0, 0, 0)) for im in (a_im, b_im))
            diff = ImageStat.Stat(ImageChops.difference(a_im.convert("L"), b_im.convert("L"))).mean[0]
            pair = Image.new("RGB", (960, 290), (20, 20, 24))
            pair.paste(a_im, (0, 20))
            pair.paste(b_im, (480, 20))
            ImageDraw.Draw(pair).text((6, 4), f"전 | 후  {os.path.basename(f)}  변화 {diff:.1f}", fill=(255, 230, 160), font=font(14))
            pair.save(os.path.join(out, "compare_" + os.path.splitext(os.path.basename(f))[0] + ".png"))
            compared += 1
    # 주민 시간 경과의 실제 정지 사진만 시간 순서대로 표시한다. 실시간 녹화가 아니다.
    timeline = {}
    for f in files:
        match = re.fullmatch(r"life_timelapse_(065|095|125|155|185|215)-0", os.path.splitext(os.path.basename(f))[0])
        if match:
            timeline.setdefault(match.group(1), []).append(f)
    timeline_path = os.path.join(out, "timeline_residents.gif")
    if os.path.isfile(timeline_path):
        os.remove(timeline_path)
    timeline_ready = len(timeline) == 6 and all(len(v) == 1 for v in timeline.values())
    if timeline_ready:
        from PIL import ImageOps
        ordered = []
        for key in sorted(timeline):
            with Image.open(timeline[key][0]) as im:
                frame = ImageOps.pad(im.convert("RGB"), (640, 360), color=(0, 0, 0))
            ImageDraw.Draw(frame).text((8, 8), key[:2] + ":30 | STILL CAPTURE", fill=(255, 255, 255))
            ordered.append(frame)
        ordered[0].save(timeline_path, save_all=True, append_images=ordered[1:], duration=1000, loop=0)
    # 자동 판정(CHECK) — 오류 기록 판정을 단계 출력에 덧붙인다
    cline, _ = console_check(sys.argv[1], repo)
    if cline:
        steps = list(steps or []) + [cline]
    checks = []
    for st in steps or []:
        body = st.split(":", 1)[1] if ":" in st else st
        for m in re.finditer(r"CHECK (\w+)=(PASS|FAIL) ?([^|]*)", body):
            checks.append((st.split(":", 1)[0], m.group(1), m.group(2), m.group(3).strip()))
    # (v10) 알려진 헛경보는 따로 둔다(false_alarms.json)
    known_fp = []
    try:
        fa = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "false_alarms.json"), encoding="utf-8")).get("items", [])
    except Exception:
        fa = []
    for i, c in enumerate(checks):
        if c[2] == "FAIL":
            for it in fa:
                if it.get("check") == c[1] and re.search(it.get("match", "$^"), c[3]):
                    checks[i] = (c[0], c[1], "KNOWN", c[3])
                    known_fp.append((c, it.get("why", "")))
                    break
    failed = [c for c in checks if c[2] == "FAIL"]
    # (v10) 검사 자체 의심: 같은 검사가 5번 넘게 나왔는데 모두 실패면 대상보다 검사 기준이 틀렸을 가능성이 크다
    suspect = []
    by = {}
    for c in checks:
        by.setdefault(c[1], []).append(c[2])
    for name, rs in by.items():
        if len(rs) >= 5 and all(r == "FAIL" for r in rs):
            suspect.append((name, len(rs)))
    # 검토판 + 볼 것 목록
    review_sheet(files, os.path.join(out, "review_sheet.png"))
    expects = expectations(arg("--script"))
    R = ["# 사진 검토 (눈으로 확인할 것)", "", "사진마다 '그렇게 보이나?'에 예/아니오로 답한다. 아니오면 이유를 적는다.", "",
         "| 사진 | 볼 것 | 예/아니오 |", "|---|---|---|"]
    for f in files:
        base = os.path.splitext(os.path.basename(f))[0]
        name = re.sub(r"-\d+$", "", base)
        R.append(f"| {base} | {expects.get(name, '화면이 깨지지 않고 의도한 장면이 보인다')} |  |")
    open(os.path.join(out, "REVIEW.md"), "w", encoding="utf-8").write("\n".join(R) + "\n")
    reasons = failure_reason(sys.argv[1], repo)
    # 보고서
    L = [f"# Studio 화면 검수 보고서", "", f"- 사진 {len(files)}장 · 장면 {len(ports)}곳 · 이상 {len(bad)} · 경고 {len(warns)} · 비슷함 {len(similar)}"
         + (f" · 전후 비교 {compared}장" if prev_dir else ""), ""]
    if comparison_skipped:
        L += ["## 전후 비교 미확인", ""] + ["- " + k for k in comparison_skipped] + [""]
    if timeline_ready:
        L += ["## 주민 시간 경과", "", "- timeline_residents.gif: 실제 정지 사진 6장 순차 표시. 실시간 녹화·모션 검증 아님.", ""]
    elif timeline:
        L += ["## 주민 시간 경과 미확인", "", "- 6개 시각의 유일한 사진이 모두 확보되지 않음.", ""]
    if reasons:
        L += ["## ❗ 실행 실패 이유", "", "```"] + reasons + ["```", ""]
        sig = next((r for r in reasons if r.startswith("STUDIO_QA_FAILURE_SIGNATURE")), "")
        if "MCP_TOOL_TIMEOUT" in sig:
            L += ["- 뜻: Studio 한 단계가 45초 안에 끝나지 않음(무거운 luau 단계 또는 Studio 멈칫). 그 단계를 가볍게 나누거나 다시 돌린다.", ""]
    rep = repeated_abort(reasons, arg("--script"), sys.argv[1], steps)
    if rep:
        L += ["## 🔁 같은 단계 반복 실패 (검사 스크립트 문제일 가능성)", ""] + [f"- {x}" for x in rep] + [""]
    if suspect:
        L += ["## 🤔 검사 자체 의심 (모두 실패)", ""]
        L += [f"- `{n}` {k}건 모두 실패 → 대상이 다 나쁘기보다 검사 기준이 게임 규칙과 다를 수 있다. 사진과 게임 코드로 먼저 확인(예: 배 36척 '옆으로놓임'은 헛경보였음). 확인되면 tools/devloop/false_alarms.json 에 적는다." for n, k in suspect]
        L += [""]
    if checks:
        L += [f"## 자동 판정 {len([c for c in checks if c[2] == 'PASS'])}/{len(checks)} 통과" + (f" · 알려진 헛경보 {len(known_fp)}" if known_fp else ""), "", "| 단계 | 검사 | 결과 | 내용 |", "|---|---|---|---|"]
        mark = {"PASS": "✅", "FAIL": "❌", "KNOWN": "🟡 헛경보"}
        L += [f"| {s_} | {n} | {mark.get(r, r)} | {d[:160]} |" for s_, n, r, d in checks]
        L += [""]
    if angle_avg:
        L += ["## 항구끼리 얼마나 다른가 (같은 각도 평균 유사도, 낮을수록 다름)", "", "| 각도 | 평균 유사도 |", "|---|---|"]
        L += [f"| {a} | {v:.2f} |" for a, v in sorted(angle_avg.items(), key=lambda t: -t[1])]
        L += [""]
    if pairs:
        L += ["## 가장 비슷한 항구 쌍 10 (0.85↑ 주의, 0.93↑ 경고)", "", "| 각도 | 항구 A | 항구 B | 유사도 |", "|---|---|---|---|"]
        L += [f"| {a} | {x} | {y} | {s:.2f}{' ⚠' if s >= SIMILAR else (' △' if s >= 0.85 else '')} |" for a, x, y, s in sorted(pairs, key=lambda t: -t[3])[:10]]
        L += [""]
    if similar:
        L += [f"## ⚠ 너무 비슷 (≥{SIMILAR})", "", "| 각도 | 항구 A | 항구 B | 유사도 |", "|---|---|---|---|"]
        L += [f"| {a} | {x} | {y} | {s:.2f} |" for a, x, y, s in sorted(similar, key=lambda t: -t[3])[:40]]
        L += [""]
    if bad or warns:
        L += ["## 이상·경고", "", "| 장면 | 각도 | 내용 |", "|---|---|---|"]
        L += [f"| {p} | {a} | ❌ {t} |" for p, a, t in bad] + [f"| {p} | {a} | ⚠ {t} |" for p, a, t in warns]
        L += [""]
    if steps:
        L += ["## 단계 출력 (STUDIO_STEP_OUT)", "", "```"] + [s[:400] for s in steps if not s.split(":", 1)[1].startswith(("SHOT", "bound"))][:250] + ["```", ""]
    L += ["## 시트", ""] + [f"- `sheet_{p}.png` ({len(v)}장)" for p, v in sorted(ports.items())]
    open(os.path.join(out, "REPORT.md"), "w", encoding="utf-8").write("\n".join(L) + "\n")
    print("\n".join(L[:3]))
    print(f"보고서: {os.path.join(out, 'REPORT.md')}")
    return 1 if (bad or failed or reasons) else 0


if __name__ == "__main__":
    sys.exit(main())
