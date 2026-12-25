#!/usr/bin/env python3
"""Make an offline contact sheet from a local Studio recording + report.json.

No Studio connection, network, upload, semantic pass or release judgment.
The marked timestamps are requested seek positions (not frame-accurate proof).
Run: python studio_video_review.py /path/to/report.json -o /new/review
Requires ffmpeg and Pillow. Original evidence is read only; keep output briefly.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import subprocess
from PIL import Image, ImageDraw, ImageChops, ImageStat, ImageOps


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        while block := f.read(1024 * 1024):
            h.update(block)
    return h.hexdigest()


def marker_plan(report, limit=24):
    video = report["video"]
    duration = float(video["durationSeconds"])
    if not math.isfinite(duration) or not 0.1 < duration <= 86400:
        raise ValueError("invalid recording duration")
    markers = []
    for item in video.get("markers", []):
        t = float(item["seconds"])
        step = item["step"]
        if type(step) is not int or step < 0 or not math.isfinite(t) or not 0 <= t < duration:
            raise ValueError("invalid marker")
        markers.append((t, step, str(item.get("type", "")), str(item.get("name", ""))[:70]))
    markers.sort()
    if not markers:
        raise ValueError("no recording markers")
    failed = {i["step"] for i in report.get("stepFailures", []) if type(i.get("step")) is int}
    final = max(0.0, duration - 0.12)
    slots = {}
    def add(t, label, priority):
        t = round(min(final, max(0.0, t)), 3)
        key = round(t, 1)
        if key in slots:
            old = slots[key]
            slots[key] = (old[0], old[1] + " | " + label, min(priority, old[2]))
        else:
            slots[key] = (t, label, priority)
    add(0, "start", 2); add(final, "end", 2)
    for i, (t, step, kind, name) in enumerate(markers):
        end = markers[i+1][0] if i+1 < len(markers) else duration
        if step in failed:
            add(t, f"step {step} failure start", 0)
            add(max(t, end - 0.12), f"step {step} before next", 0)
        if kind == "capture":
            add(t, f"step {step} capture {name}", 1)
    for fraction in (.25, .5, .75):
        add(duration*fraction, f"context {fraction:.0%}", 3)
    chosen = sorted(slots.values(), key=lambda x: (x[2], x[0]))[:limit]
    return [(t, label) for t, label, _ in sorted(chosen)], sorted(failed)


def review(report_path, out, limit=24):
    report_path, out = Path(report_path), Path(out)
    if not 1 <= limit <= 48 or out.exists():
        raise ValueError("new output directory; sample limit 1..48")
    report = json.loads(report_path.read_text(encoding="utf-8-sig"))
    video = report["video"]
    revision = report.get("sourceRevision")
    if not revision or video.get("sourceRevision") != revision:
        raise ValueError("recording revision mismatch")
    name = video["file"]
    if not isinstance(name, str) or Path(name).name != name or not name.lower().endswith(".mp4"):
        raise ValueError("expected local MP4 filename")
    src = report_path.parent / name
    if src.is_symlink() or not src.is_file() or src.stat().st_size != video["bytes"]:
        raise ValueError("recording missing or size mismatch")
    sha = digest(src)
    if sha != video["sha256"]:
        raise ValueError("recording hash mismatch")
    plan, failed = marker_plan(report, limit)
    out.mkdir(parents=True, exist_ok=False)
    records, thumbs = [], []
    for i, (t, label) in enumerate(plan):
        dest = out / f"frame_{i:02d}.png"
        row = {"requestedSeconds": t, "label": label, "file": dest.name}
        try:
            r = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-ss", str(t),
                                "-i", str(src), "-map", "0:v:0", "-frames:v", "1",
                                "-vf", "scale=640:-2", "-n", str(dest)],
                               capture_output=True, timeout=30)
            if r.returncode or not dest.is_file():
                raise ValueError("frame extraction failed")
            with Image.open(dest) as im:
                rgb = im.convert("RGB")
            thumb = ImageOps.pad(rgb, (320,180), color=(0,0,0))
            miniature = thumb.resize((80,45))
            row["sha256"] = digest(dest)
            row["pixelMeanDifferenceFromPrevious"] = (
                round(sum(ImageStat.Stat(ImageChops.difference(thumbs[-1][1], miniature)).mean)/3, 3)
                if thumbs else None)
            row["decodedFrameIdenticalToPrevious"] = (
                bool(thumbs and thumbs[-1][2] == hashlib.sha256(rgb.tobytes()).hexdigest()))
            thumbs.append((thumb, miniature, hashlib.sha256(rgb.tobytes()).hexdigest(), row))
        except (OSError, ValueError, subprocess.TimeoutExpired):
            row["error"] = "FRAME_UNAVAILABLE"
        records.append(row)
    if thumbs:
        cols = 4
        sheet = Image.new("RGB", (cols*320, math.ceil(len(thumbs)/cols)*202), (24,24,28))
        d = ImageDraw.Draw(sheet)
        for i, (im, _, _, row) in enumerate(thumbs):
            x, y = i%cols*320, i//cols*202
            sheet.paste(im, (x,y+22))
            label = f"{row['requestedSeconds']:.2f}s {row['label']}"[:48]
            d.text((x+4,y+4), label.encode("ascii","replace").decode(), fill="white")
        sheet.save(out/"review_sheet.png")
    result = {"status": "REVIEW_REQUIRED" if len(thumbs)==len(plan) else "INCOMPLETE_REVIEW",
              "sourceRevision": revision, "recordingSha256": sha,
              "executionSummary": report.get("summary", {}),
              "failedSteps": failed, "reportedErrorCount": len(report.get("errors", [])),
              "samples": records, "semanticReviewPassed": False,
              "note": "Seek times are requested positions. Small pixel change is not proof of a frozen or correct scene."}
    (out/"VIDEO_REVIEW.json").write_text(json.dumps(result, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    return result


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("report")
    p.add_argument("-o", "--out", required=True)
    p.add_argument("--limit", type=int, default=24)
    a = p.parse_args()
    try:
        print(json.dumps(review(a.report, a.out, a.limit), ensure_ascii=False))
    except (ValueError, KeyError, OSError, TypeError) as exc:
        p.exit(1, f"video review: {exc}\n")
