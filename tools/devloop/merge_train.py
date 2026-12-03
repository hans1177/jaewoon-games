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



def maintenance_ready(repo):
    """같은 저장소의 신뢰된 바이브 유지보수 PR을 검사 증거만으로 자동 병합한다."""
    if repo != "hans1177/jaewoon-games":
        return 2
    from urllib.parse import urlencode
    query = urlencode({"q": f"repo:{repo} is:pr is:open author:hans1177", "sort": "updated", "order": "desc", "per_page": 100})
    rc, result = gh(f"search/issues?{query}")
    if rc or result.get("incomplete_results") or not isinstance(result.get("items"), list):
        print("MAINTENANCE_AUTO_MERGE=SEARCH_UNVERIFIED")
        return 1
    required_base = {".github/workflows/vibe-qa.yml", ".github/workflows/vibe-regression.yml", ".github/workflows/game-development-sync.yml", ".github/workflows/company-security-immune.yml", ".github/workflows/main-write-guard.yml"}
    core = {"tools/vibe-brain.mjs", "qa/vibe-brain.test.mjs"}
    design = "tools/company-nemotron-design-review.mjs"
    allowed = core | {design}
    for item in result.get("items", []):
        n = item.get("number")
        if type(n) is not int or n < 1:
            continue
        rc, pr = gh(f"repos/{repo}/pulls/{n}")
        if rc:
            continue
        head, base = pr.get("head") or {}, pr.get("base") or {}
        sha = head.get("sha", "")
        base_sha = base.get("sha", "")
        if (pr.get("state") != "open" or pr.get("draft") or pr.get("mergeable_state") != "clean"
                or (pr.get("user") or {}).get("login") != "hans1177"
                or (head.get("repo") or {}).get("full_name") != repo
                or (base.get("repo") or {}).get("full_name") != repo or base.get("ref") != "main"
                or not re.fullmatch(r"[a-f0-9]{40}", sha) or not re.fullmatch(r"[a-f0-9]{40}", base_sha)):
            continue
        rc, files = gh(f"repos/{repo}/pulls/{n}/files?per_page=100")
        if rc or not isinstance(files, list) or len(files) != pr.get("changed_files"):
            continue
        changed = {f.get("filename") for f in files}
        if not core.issubset(changed) or not changed.issubset(allowed) or any(f.get("status") != "modified" for f in files):
            continue
        required = required_base | ({".github/workflows/devloop-gates.yml"} if design in changed else set())
        rc, data = gh(f"repos/{repo}/actions/runs?event=pull_request&head_sha={sha}&per_page=100")
        if rc or data.get("total_count", 0) > 100:
            continue
        latest = {}
        for run in data.get("workflow_runs", []):
            path = run.get("path")
            if (run.get("event") != "pull_request" or run.get("head_sha") != sha
                    or (run.get("head_repository") or {}).get("full_name") != repo
                    or not any(p.get("number") == n and (p.get("head") or {}).get("sha") == sha
                               and (p.get("base") or {}).get("sha") == base_sha
                               for p in run.get("pull_requests", []))):
                continue
            if path not in latest or run["id"] > latest[path]["id"]:
                latest[path] = run
        if (not required.issubset(latest) or any(latest[p].get("status") != "completed"
                or latest[p].get("conclusion") != "success" for p in required)
                or any(r.get("status") != "completed" or r.get("conclusion") not in ("success", "skipped")
                       for r in latest.values())):
            print(f"MAINTENANCE_AUTO_MERGE_QA_WAIT={n}")
            continue
        # 최신 본판 재검사를 GitHub 서버 자체가 병합 시 강제해야 한다.
        # 로컬 SHA 재조회만으로는 조회와 병합 사이의 본판 변경을 막을 수 없다.
        rules_rc, rules = gh(f"repos/{repo}/rules/branches/main?per_page=100")
        strict = (not rules_rc and isinstance(rules, list) and any(
            isinstance(rule, dict) and rule.get("type") == "required_status_checks"
            and isinstance(rule.get("parameters"), dict)
            and rule["parameters"].get("strict_required_status_checks_policy") is True
            and bool(rule["parameters"].get("required_status_checks"))
            for rule in rules))
        # 기존 브랜치 보호 방식도 읽기 권한이 있을 때 동일하게 인정한다.
        if not strict:
            protection_rc, protection = gh(f"repos/{repo}/branches/main/protection")
            if not protection_rc and isinstance(protection, dict):
                checks = protection.get("required_status_checks") or {}
                strict = (checks.get("strict") is True and bool(checks.get("checks") or checks.get("contexts"))
                          and (protection.get("enforce_admins") or {}).get("enabled") is True)
        if not strict:
            print(f"MAINTENANCE_AUTO_MERGE_STRICT_BASE_REQUIRED={n}")
            continue
        # 권한과 SHA를 병합 직전에 다시 확인한다. 후보 브랜치의 코드는 여기서 실행하지 않는다.
        rc, current = gh(f"repos/{repo}/pulls/{n}")
        brc, main = gh(f"repos/{repo}/git/ref/heads/main")
        if (rc or brc or current.get("state") != "open" or current.get("draft")
                or current.get("mergeable_state") != "clean"
                or (current.get("head") or {}).get("sha") != sha
                or (current.get("base") or {}).get("sha") != base_sha
                or (main.get("object") or {}).get("sha") != base_sha):
            print(f"MAINTENANCE_AUTO_MERGE_STALE={n}")
            continue
        rc, merged = gh(f"repos/{repo}/pulls/{n}/merge", "PUT", {"merge_method": "squash", "sha": sha})
        if rc or not merged.get("merged") or not re.fullmatch(r"[a-f0-9]{40}", merged.get("sha", "")):
            print(f"MAINTENANCE_AUTO_MERGE_UNVERIFIED={n}")
            return 1
        print(f"MAINTENANCE_AUTO_MERGE_MERGED={n}:{merged['sha']}")
        # Actions 토큰 병합은 push 이벤트를 재발행하지 않으므로 기존 공식 Studio 호출을 이어준다.
        rc, _ = gh(f"repos/{repo}/actions/workflows/studio-autoqa.yml/dispatches", "POST", {"ref": "main"})
        if rc:
            print(f"MAINTENANCE_AUTO_MERGE_RECHECK_UNVERIFIED={n}")
            return 1
        print(f"MAINTENANCE_AUTO_MERGE_RECHECK_DISPATCHED={n}")
        return 0
    return 0

def main(argv):
    repo = arg(argv, "--repo", "hans1177/jaewoon-games")
    if "--maintenance-ready" in argv:
        return maintenance_ready(repo)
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
