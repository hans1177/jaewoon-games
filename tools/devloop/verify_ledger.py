#!/usr/bin/env python3
"""미확인 장부 (바이브 엔진 v4 · 2026-11-29: '화면에서는 아직 확인 못 함'이 쌓이는 걸 한눈에).

최근 변경 묶음마다 [시험 통과 · 화면 확인 · 합쳐짐] 상태를 한 표로 만든다.
  - 시험: 변경 묶음 검사(gates·qa·discover-and-verify) 결과
  - 화면: studio_queue.py --pr 가 단 '🎬 Studio 확인' 댓글이 있고 그 안에 ❌ 가 없으면 확인, ❌ 가 있으면 불합격
  - 본문 '미검증 항목:' 줄도 함께 보여 준다
저장소에 아무것도 쓰지 않는다(GitHub 에서 읽기만).
사용: verify_ledger.py [--days 2] [--md 출력.md] [--author hans1177]
"""
import json
import re
import subprocess
import sys
import time

REPO = "hans1177/jaewoon-games"


def gh(path):
    r = subprocess.run(["gh", "api", path], capture_output=True, text=True)
    try:
        return json.loads(r.stdout or "null")
    except json.JSONDecodeError:
        return None


def arg(argv, name, default):
    return argv[argv.index(name) + 1] if name in argv else default


def ledger(days=2, author=None, title_filter=None):
    since = time.strftime("%Y-%m-%d", time.gmtime(time.time() - days * 86400))
    q = f"repo:{REPO} is:pr created:>={since}" + (f" author:{author}" if author else "")
    res = gh(f"search/issues?q={q.replace(' ', '+')}&per_page=100") or {}
    rows = []
    for it in res.get("items", []):
        n = it["number"]
        body = it.get("body") or ""
        if "## 검증" not in body:
            continue
        if title_filter and not re.search(title_filter, it["title"]):
            continue
        pr = gh(f"repos/{REPO}/pulls/{n}") or {}
        merged = pr.get("merged")
        state = "합쳐짐" if merged else ("닫힘" if pr.get("state") == "closed" else "열림")
        sha = (pr.get("head") or {}).get("sha")
        tests = "?"
        if sha:
            runs = (gh(f"repos/{REPO}/commits/{sha}/check-runs?per_page=100") or {}).get("check_runs", [])
            got = {c["name"]: (c.get("conclusion") or c.get("status")) for c in runs if c["name"] in ("gates", "qa", "discover-and-verify")}
            tests = "✅" if got and all(v == "success" for v in got.values()) and len(got) == 3 else ("❌" if any(v in ("failure", "cancelled") for v in got.values()) else "…")
        comments = gh(f"repos/{REPO}/issues/{n}/comments?per_page=100") or []
        studio = [c["body"] for c in comments if "🎬 Studio 확인" in (c.get("body") or "")]
        review = [c["body"] for c in comments if "🔎 사진 검토" in (c.get("body") or "")]
        screen = "미확인" if not studio else ("❌ 불합격" if "❌" in studio[-1] else "✅ 확인")
        # (v5) 사진 검토 답이 있으면 그것까지 본다: 아니오가 하나라도 있으면 불합격, 없으면 판정만으로 '확인'은 '판정만'으로 표시
        if studio and screen == "✅ 확인":
            screen = "✅ 확인" if review and "❌" not in review[-1] else ("❌ 사진 불합격" if review else "△ 판정만(사진 미검토)")
        m = re.search(r"\*\*미검증 항목:\*\*\s*(.+)", body)
        rows.append({"n": n, "title": it["title"], "state": state, "tests": tests, "screen": screen, "todo": (m.group(1).strip() if m else "")[:80]})
    rows.sort(key=lambda r: -r["n"])
    return rows


def to_md(rows):
    un = [r for r in rows if r["screen"] != "✅ 확인" and r["state"] != "닫힘"]
    L = ["# 미확인 장부", "", f"- 변경 묶음 {len(rows)}개 · 화면 미확인/불합격 {len(un)}개", "",
         "| 번호 | 제목 | 상태 | 시험 | 화면 | 미검증 항목 |", "|---|---|---|---|---|---|"]
    for r in rows:
        L.append(f"| {r['n']} | {r['title'][:50]} | {r['state']} | {r['tests']} | {r['screen']} | {r['todo']} |")
    return "\n".join(L) + "\n"


def main(argv):
    rows = ledger(int(arg(argv, "--days", "2")), arg(argv, "--author", None), arg(argv, "--title", None))
    md = to_md(rows)
    if "--md" in argv:
        open(arg(argv, "--md", "VERIFY_LEDGER.md"), "w", encoding="utf-8").write(md)
    if "--json" in argv:
        print(json.dumps(rows, ensure_ascii=False))
    else:
        print(md)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
