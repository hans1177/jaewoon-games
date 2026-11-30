#!/usr/bin/env python3
"""순서대로 합치기 (바이브 엔진 v3 · 2026-11-29 오너: "바이브 엔진 고도화 … 모두 적용").

변경 묶음 여러 개를 적힌 순서대로 하나씩 합친다. 새 워크플로·강제 올리기 없음.
  - 검사(gates·qa·discover-and-verify)가 모두 통과하면 합친다(squash).
  - 본판이 앞서 나가 '뒤처짐'이면 GitHub 의 브랜치 갱신(update-branch, 서버에서 본판을 합침)을 요청하고 검사를 다시 기다린다.
  - 진짜 충돌(dirty)이면 멈추지 않고 그 묶음만 건너뛰며 이유를 남긴다(사람·에이전트가 고친 뒤 다시 넣는다).
  - 쌓인 묶음(앞 묶음 위에 만든 것)은 앞 묶음이 합쳐진 뒤 자동으로 다시 본판을 받는다.

사용: merge_train.py 15986 15989 [--repo owner/name] [--checks gates,qa,discover-and-verify] [--minutes 120] [--studio]
  --studio (v6 "실제 바이브 엔진"): 합칠 때마다 그 묶음이 바꾼 파일에 맞는 Studio 확인을 골라
           합친 커밋으로 우편함에 넣고, 마지막에 우편함을 한 판으로 돌려 사진 보고서를 그 묶음에 댓글로 단다.
           (사람이 따로 Studio 확인을 시키지 않아도 합치기 → 화면 검수가 이어진다)
종료 코드: 0 모두 합침 · 1 일부 남음
"""
import json
import re
import subprocess
import sys
import time


def gh(path, method="GET", fields=None):
    cmd = ["gh", "api", "-X", method, path]
    for k, v in (fields or {}).items():
        cmd += ["-f", f"{k}={v}"]
    r = subprocess.run(cmd, capture_output=True, text=True)
    try:
        return r.returncode, json.loads(r.stdout or "{}")
    except json.JSONDecodeError:
        return r.returncode, {"raw": r.stdout, "err": r.stderr}


def arg(argv, name, default):
    return argv[argv.index(name) + 1] if name in argv else default


def checks_of(repo, sha, names):
    _, j = gh(f"repos/{repo}/commits/{sha}/check-runs?per_page=100")
    got = {}
    for c in j.get("check_runs", []):
        if c["name"] in names:
            got[c["name"]] = c.get("conclusion") or c.get("status")
    return got


def studio_enqueue(sha, pr):
    """합친 커밋 기준으로 Studio 확인을 우편함에 넣는다(바뀐 파일 → studio_pick 이 고름)."""
    import os
    here = os.path.dirname(os.path.abspath(__file__))
    subprocess.run(["git", "fetch", "-q", "origin", "main"], capture_output=True)
    r = subprocess.run([sys.executable, os.path.join(here, "studio_queue.py"), "--ref", sha, "--base", sha + "^",
                        "--auto", "--enqueue", "--pr", str(pr)], capture_output=True, text=True)
    print(f"  Studio 확인 예약: {(r.stdout.strip().splitlines() or ['?'])[-1]}")


def studio_drain():
    import os
    here = os.path.dirname(os.path.abspath(__file__))
    r = subprocess.run([sys.executable, os.path.join(here, "studio_queue.py"), "--drain"], capture_output=True, text=True)
    print("Studio 확인:", "\n".join((r.stdout + r.stderr).strip().splitlines()[-6:]))


def failure_reason(repo, sha, names):
    """(v9) 떨어진 검사의 실패 단계와 오류 줄을 바로 보여 준다(로그를 따로 뒤지지 않게)."""
    out = []
    _, j = gh(f"repos/{repo}/commits/{sha}/check-runs?per_page=100")
    for c in j.get("check_runs", []):
        if c["name"] not in names:
            continue
        m = re.search(r"/runs/(\d+)", c.get("details_url") or "")
        if not m:
            continue
        log = subprocess.run(["gh", "run", "view", m.group(1), "-R", repo, "--log-failed"], capture_output=True, text=True).stdout
        steps, errs = [], []
        for line in log.splitlines():
            parts = line.split("\t")
            if len(parts) >= 3 and parts[1] not in steps and parts[1] != "UNKNOWN STEP":
                steps.append(parts[1])
            raw = parts[-1]
            if "\x1b[36;1m" in raw:  # 실행 전에 찍히는 스크립트 본문(파란 글씨)은 오류가 아니다
                continue
            body = re.sub(r"\x1b\[[0-9;]*m", "", raw)
            body = re.sub(r"^\S+Z ", "", body).strip()
            if re.search(r"(##\[error\]|❌|Error|error:|FAIL|not ok|실패|Traceback|Assertion)", body):
                errs.append(body.replace("##[error]", "")[:200])
        errs = errs[-6:]  # 끝쪽이 진짜 원인
        out.append(f"[{c['name']}] 단계: {', '.join(steps[-2:]) or '?'}")
        out += [f"  {e}" for e in errs]
    return out


def main(argv):
    repo = arg(argv, "--repo", "hans1177/jaewoon-games")
    names = arg(argv, "--checks", "gates,qa,discover-and-verify").split(",")
    deadline = time.time() + int(arg(argv, "--minutes", "120")) * 60
    # 깃발 다음 값(--minutes 110 등)은 묶음 번호로 세지 않는다
    flagged = {i + 1 for i, a in enumerate(argv) if a.startswith("--")}
    prs = [int(a) for i, a in enumerate(argv) if a.isdigit() and i not in flagged]
    if not prs:
        print(__doc__)
        return 2
    left = list(prs)
    updated = set()
    dirty_seen = {}
    missing_since = {}
    while left and time.time() < deadline:
        n = left[0]
        _, pr = gh(f"repos/{repo}/pulls/{n}")
        if pr.get("state") != "open":
            print(f"{n} 이미 닫힘/합쳐짐")
            left.pop(0)
            continue
        ms = pr.get("mergeable_state")
        sha = pr["head"]["sha"]
        if ms in (None, "unknown"):
            # GitHub 이 아직 계산 중 → 잠깐 기다린다
            time.sleep(15)
            continue
        if ms == "dirty":
            # (v9) 방금 올린 직후엔 옛 상태(dirty)가 남아 있을 수 있어 두 번 더 확인한 뒤 건너뛴다
            if dirty_seen.get(n, 0) < 2:
                dirty_seen[n] = dirty_seen.get(n, 0) + 1
                time.sleep(30)
                continue
            print(f"{n} 충돌 → 건너뜀(고친 뒤 다시 넣기)")
            left.pop(0)
            continue
        if ms == "behind" and n not in updated:
            code, _ = gh(f"repos/{repo}/pulls/{n}/update-branch", "PUT", {"expected_head_sha": sha})
            print(f"{n} 본판 받기 요청 ({'ok' if code == 0 else '실패'})")
            updated.add(n)
            time.sleep(40)
            continue
        got = checks_of(repo, sha, names)
        states = set(got.values())
        if any(s in ("failure", "cancelled", "timed_out") for s in states):
            print(f"{n} 검사 실패 {got} → 건너뜀")
            for line in failure_reason(repo, sha, [k for k, v in got.items() if v in ("failure", "timed_out")]):
                print("   ", line)
            left.pop(0)
            continue
        if any(s in ("queued", "in_progress", "pending", None) for s in states):
            time.sleep(60)
            continue
        if len(got) < len(names):
            # (v9) 경로 조건으로 아예 안 도는 검사(예: tools 만 바꾸면 gates 없음)를 영원히 기다리지 않는다:
            # 나머지가 다 끝나고 10분 지나도 안 생기면 '해당 없음'으로 본다
            since = missing_since.setdefault((n, sha), time.time())
            if time.time() - since < 600:
                time.sleep(60)
                continue
            print(f"{n} 안 도는 검사 {sorted(set(names) - set(got))} → 해당 없음으로 보고 진행")
        code, res = gh(f"repos/{repo}/pulls/{n}/merge", "PUT", {"merge_method": "squash", "sha": sha})
        if res.get("merged"):
            print(f"{n} 합침")
            left.pop(0)
            if "--studio" in argv and res.get("sha"):
                studio_enqueue(res["sha"], n)
            # 다음 묶음이 뒤처졌으면 다음 바퀴에서 본판을 받는다
        else:
            print(f"{n} 합치기 실패 {res.get('message')}")
            time.sleep(30)
            if "conflict" in str(res.get("message", "")).lower():
                left.pop(0)
    if "--studio" in argv:
        studio_drain()
    if left:
        print(f"남음: {left}")
        return 1
    print("모두 합침")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
