#!/usr/bin/env python3
"""사진 검토 답 남기기 (바이브 엔진 v5 · 2026-11-29).

촬영이 끝나면(studio_queue 보고서 폴더) 에이전트나 사람이 review_sheet.png 를 보고 REVIEW.md 의 "볼 것"에 예/아니오로 답한다.
이 도구는 답을 REVIEW.md 에 채우고, --pr 이면 '🔎 사진 검토' 댓글로 단다 → verify_ledger.py 가 화면 확인 판정에 쓴다.
답 파일(JSON): {"사진이름": ["예"|"아니오", "이유(선택)"], ...}  또는  --all-yes / --answer 이름=아니오:이유
사용: review_answer.py <보고서 폴더> [answers.json] [--answer 이름=예|아니오[:이유]] [--pr N]
등록 전 재검증: review_answer.py <가공 후보 보고서 폴더> --check-approved (읽기 전용)
"""
import json
import hashlib
from pathlib import Path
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
    check_approved = "--check-approved" in argv
    check_evidence = "--check-evidence" in argv
    if (check_approved or check_evidence) and (argv != [folder, "--check-approved" if check_approved else "--check-evidence"] or Path(folder).is_symlink() or Path(review).is_symlink()):
        print("MODEL_REFINEMENT_REVIEW_REJECTED: 읽기 전용 재검증 인수 또는 경로 오류")
        return 1
    try:
        rows = Path(review).read_text(encoding="utf-8").splitlines()
    except (OSError, UnicodeError) as exc:
        print("MODEL_REFINEMENT_REVIEW_REJECTED:", exc)
        return 1
    answers = {}
    if len(argv) > 1 and argv[1].endswith(".json"):
        answers.update(json.load(open(argv[1], encoding="utf-8")))
    for i, a in enumerate(argv):
        if a == "--answer":
            k, v = argv[i + 1].split("=", 1)
            yn, _, why = v.partition(":")
            answers[k] = [yn, why]
    # 가공 후보는 기존 Studio 검토와 구분하고 12각도 실물 검토를 일괄 승인하지 않는다.
    refined = bool(rows and rows[0] == "# 원본 가공 후보 사진 검토") or folder.rstrip("/").endswith(".glb.review")
    if (check_approved or check_evidence) and not refined:
        print("MODEL_REFINEMENT_REVIEW_REJECTED: 가공 후보 전용")
        return 1
    if refined:
        try:
            base = Path(folder).resolve()
            candidate = Path(str(base).removesuffix(".review"))
            if candidate.suffix != ".glb" or not candidate.is_file() or candidate.is_symlink():
                raise ValueError("후보 모델 없음")
            digest = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
            report = json.loads(Path(str(candidate) + ".quality.json").read_text(encoding="utf-8"))
            proof = json.loads(Path(str(candidate) + ".license.json").read_text(encoding="utf-8"))
            evidence = report["reviewEvidence"]
            comparison = proof["visualComparison"]
            h = digest(candidate)
            if (report["decision"] != "NUMERIC_CANDIDATE_ONLY" or report["selected"] != h
                    or proof["sourceSha256"] != h or comparison["candidateSha256"] != h
                    or comparison["status"] != "NUMERIC_CANDIDATE_ONLY"
                    or evidence != comparison["reviewEvidence"]
                    or evidence["candidateSha256"] != h or evidence["folder"] != base.name
                    or evidence["sourceSha256"] != report["sourceSha256"]
                    or comparison["sourceSha256"] != report["sourceSha256"]
                    or proof["originalFiles"][0]["sha256"] != report["sourceSha256"]
                    or evidence["scope"] != "LOCAL_SOURCE_RENDER_ONLY"
                    or evidence["nativeVisualQa"] != "UNVERIFIED"):
                raise ValueError("후보·원본·검토 증빙 불일치")
            angles = "front,side,back,left,frontLeft,frontRight,backLeft,backRight,top,highFront,highBack,lowFront".split(",")
            expected = ["compare_" + v for v in angles]
            if [v["view"] for v in evidence["views"]] != angles:
                raise ValueError("12각도 증빙 누락")
            for name, v in zip(expected, evidence["views"]):
                p = base / (name + ".png")
                if v["file"] != p.name or p.is_symlink() or digest(p) != v["sha256"]:
                    raise ValueError("사진 해시 불일치: " + name)
            sheet = base / "review_sheet.png"
            if sheet.is_symlink() or digest(sheet) != evidence["sheetSha256"]:
                raise ValueError("검토판 해시 불일치")
            names = [m.group(1).strip() for line in rows
                     if (m := re.match(r"^\| (compare_[^|]+) \|", line))]
            if check_approved:
                # 이미 실제 검토한 표를 읽고 동일한 모델·원본·사진 해시를 다시 대조한다.
                # 자동 승인이나 파일 수정은 하지 않는다.
                for line in rows:
                    match = re.fullmatch(r"\| (compare_[^|]+) \| [^|]+ \| ✅ 예(?: — ([^|\r\n]+))? \|", line)
                    if match:
                        name = match[1].strip()
                        if name in answers:
                            raise ValueError("중복 검토 답: " + name)
                        answers[name] = ["예", match[2] or ""]
            if names != expected or "--all-yes" in argv or (not check_evidence and set(answers) != set(expected)):
                raise ValueError("12각도 각각 명시 검토 필요; 일괄 승인 금지")
            for name, ans in answers.items():
                if (not isinstance(ans, list) or not 1 <= len(ans) <= 2
                        or ans[0] not in ("예", "아니오")
                        or any(not isinstance(v, str) or any(ch in v for ch in "|\r\n") for v in ans)):
                    raise ValueError("잘못된 검토 답: " + name)
        except (OSError, ValueError, KeyError, TypeError, IndexError) as exc:
            print("MODEL_REFINEMENT_REVIEW_REJECTED:", exc)
            return 1
    if check_evidence:
        print("MODEL_REFINEMENT_PHOTO_EVIDENCE=PASS; VISUAL_REVIEW=UNVERIFIED; REGISTRATION=UNVERIFIED")
        return 0
    if check_approved:
        print("MODEL_REFINEMENT_LOCAL_REVIEW_RECHECK=PASS; NATIVE_QA=UNVERIFIED; REGISTRATION=UNVERIFIED")
        return 0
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
    if refined:
        print("MODEL_REFINEMENT_LOCAL_REVIEW=" + ("PASS" if yes == 12 and not no else "FAIL") + "; NATIVE_QA=UNVERIFIED")
    if "--pr" in argv:
        pr = argv[argv.index("--pr") + 1]
        body = ("### 강화 모델 로컬 사진 검토 (실제 Studio 미검증)\n\n" if refined else "### 🔎 사진 검토\n\n") + "\n".join(out[2:]) + f"\n\n예 {yes} · 아니오 {no}\n"
        subprocess.run(["gh", "api", f"repos/{REPO}/issues/{pr}/comments", "-f", f"body={body}"], capture_output=True)
    return 1 if no or (refined and yes != 12) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
