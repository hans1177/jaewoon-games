#!/usr/bin/env python3
"""하루 요약 (바이브 엔진 v4 · 2026-11-29).

오늘 합쳐진 것 · 열린 것 · 검사 실패 · Studio 실행 결과 · 화면 미확인을 한 장(Markdown, 원하면 HTML)으로.
사용: daily_summary.py [--date 2026-11-29] [--title '마레|바이브'] [--md out.md] [--html out.html]
"""
import html
import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import verify_ledger  # noqa: E402

REPO = "hans1177/jaewoon-games"


def arg(argv, name, default):
    return argv[argv.index(name) + 1] if name in argv else default


def studio_runs(date):
    r = subprocess.run(["gh", "run", "list", "-R", REPO, "--workflow", "devloop-studio.yml", "--limit", "60",
                        "--json", "databaseId,status,conclusion,headBranch,createdAt"], capture_output=True, text=True)
    try:
        runs = json.loads(r.stdout or "[]")
    except json.JSONDecodeError:
        runs = []
    return [x for x in runs if x["createdAt"].startswith(date)]


def main(argv):
    date = arg(argv, "--date", time.strftime("%Y-%m-%d", time.gmtime()))
    rows = verify_ledger.ledger(1, None, arg(argv, "--title", None))
    runs = studio_runs(date)
    merged = [r for r in rows if r["state"] == "합쳐짐"]
    opened = [r for r in rows if r["state"] == "열림"]
    failing = [r for r in rows if r["tests"] == "❌" and r["state"] == "열림"]
    unseen = [r for r in rows if r["screen"] != "✅ 확인" and r["state"] != "닫힘"]
    cnt = {}
    for x in runs:
        k = x.get("conclusion") or x.get("status")
        cnt[k] = cnt.get(k, 0) + 1
    L = [f"# 하루 요약 {date}", "",
         f"- 합쳐짐 {len(merged)} · 열림 {len(opened)} · 검사 실패(열림) {len(failing)} · 화면 미확인 {len(unseen)}",
         f"- Studio 실행 {len(runs)}회: " + ", ".join(f"{k} {v}" for k, v in sorted(cnt.items())), ""]
    for title, items in (("합쳐진 것", merged), ("열려 있는 것", opened), ("검사 실패", failing), ("화면 미확인", unseen)):
        L += [f"## {title} ({len(items)})", ""] + [f"- #{r['n']} {r['title']}" + (f" — {r['todo']}" if title == "화면 미확인" and r['todo'] else "") for r in items] + [""]
    md = "\n".join(L) + "\n"
    if "--md" in argv:
        open(arg(argv, "--md", "summary.md"), "w", encoding="utf-8").write(md)
    if "--html" in argv:
        body = "".join(f"<h2>{html.escape(l[3:])}</h2>" if l.startswith("## ") else f"<h1>{html.escape(l[2:])}</h1>" if l.startswith("# ")
                       else f"<li>{html.escape(l[2:])}</li>" if l.startswith("- ") else "" for l in L)
        open(arg(argv, "--html", "summary.html"), "w", encoding="utf-8").write(f"<!doctype html><meta charset=utf-8><title>하루 요약</title><body>{body}</body>")
    print(md)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
