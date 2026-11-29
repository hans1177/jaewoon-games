#!/usr/bin/env python3
"""사진 검토 답 남기기 (바이브 엔진 v5 · 2026-11-29).

촬영이 끝나면(studio_queue 보고서 폴더) 에이전트나 사람이 review_sheet.png 를 보고 REVIEW.md 의 "볼 것"에 예/아니오로 답한다.
이 도구는 답을 REVIEW.md 에 채우고, --pr 이면 '🔎 사진 검토' 댓글로 단다 → verify_ledger.py 가 화면 확인 판정에 쓴다.
답 파일(JSON): {"사진이름": ["예"|"아니오", "이유(선택)"], ...}  또는  --all-yes / --answer 이름=아니오:이유
사용: review_answer.py <보고서 폴더> [answers.json] [--answer 이름=예|아니오[:이유]] [--pr N]
"""
import json
import os
import re
import subprocess
import sys

REPO = "hans1177/jaewoon-games"


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    folder = argv[0]
    review = os.path.join(folder, "REVIEW.md")
    rows = [l for l in open(review, encoding="utf-8").read().splitlines()]
    answers = {}
    if len(argv) > 1 and argv[1].endswith(".json"):
        answers.update(json.load(open(argv[1], encoding="utf-8")))
    for i, a in enumerate(argv):
        if a == "--answer":
            k, v = argv[i + 1].split("=", 1)
            yn, _, why = v.partition(":")
            answers[k] = [yn, why]
    out, yes, no = [], 0, 0
    for l in rows:
        m = re.match(r"^\| ([^|]+) \| ([^|]+) \|\s*([^|]*)\|$", l)
        if m and m.group(1).strip() not in ("사진", "---"):
            name = m.group(1).strip()
            ans = answers.get(name) or answers.get(re.sub(r"-\d+$", "", name))
            if "--all-yes" in argv and not ans:
                ans = ["예", ""]
            if ans:
                mark = "✅ 예" if ans[0].startswith("예") else "❌ 아니오"
                yes += mark.startswith("✅")
                no += mark.startswith("❌")
                l = f"| {name} | {m.group(2).strip()} | {mark}{(' — ' + ans[1]) if len(ans) > 1 and ans[1] else ''} |"
        out.append(l)
    open(review, "w", encoding="utf-8").write("\n".join(out) + "\n")
    print(f"사진 검토: 예 {yes} · 아니오 {no}")
    if "--pr" in argv:
        pr = argv[argv.index("--pr") + 1]
        body = "### 🔎 사진 검토\n\n" + "\n".join(out[2:]) + f"\n\n예 {yes} · 아니오 {no}\n"
        subprocess.run(["gh", "api", f"repos/{REPO}/issues/{pr}/comments", "-f", f"body={body}"], capture_output=True)
    return 1 if no else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
