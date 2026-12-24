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
import os
import re
import subprocess
import sys
import time


def gh(path, method="GET", fields=None, *, token=None):
    cmd = ["gh", "api", "-X", method, path]
    for k, v in (fields or {}).items():
        cmd += ["-f", f"{k}={v}"]
    env = dict(os.environ, GH_TOKEN=token) if token else None
    r = subprocess.run(cmd, capture_output=True, text=True, env=env)
    # 갱신 실패는 HTTP 상태만 기록한다. 응답 본문·인증정보는 로그에 노출하지 않는다.
    refresh = re.fullmatch(r"repos/[^/]+/[^/]+/pulls/([0-9]+)/update-branch", path)
    if r.returncode and method == "PUT" and refresh:
        status = re.search(r"\(HTTP ([45][0-9]{2})\)", r.stderr or "")
        print(f"MAINTENANCE_AUTO_MERGE_REFRESH_HTTP={refresh.group(1)}:{status.group(1) if status else 'UNKNOWN'}")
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
    # 후보 브랜치 갱신에만 앱 인증 사용. 병합·조회·배포 인증은 기존 그대로.
    refresh_token = os.environ.get("MARE_MAINTENANCE_REFRESH_TOKEN", "").strip()
    # 검사 완료 이벤트는 정확한 PR/커밋만 조회. 정기 실행은 누락 작업을 기존 검색으로 복구한다.
    validated_main = os.environ.get("MAINTENANCE_VALIDATED_MAIN", "").strip()
    if validated_main:
        rc, main = gh(f"repos/{repo}/git/ref/heads/main")
        if rc or not re.fullmatch(r"[a-f0-9]{40}", validated_main) or (main.get("object") or {}).get("sha") != validated_main:
            print("MAINTENANCE_AUTO_MERGE=CONTEXT_STALE")
            return 0
    event_head = os.environ.get("MAINTENANCE_EVENT_HEAD", "").strip()
    if event_head:
        try:
            numbers = json.loads(os.environ.get("MAINTENANCE_EVENT_PRS", "[]"))
        except (ValueError, TypeError):
            numbers = None
        if (not re.fullmatch(r"[a-f0-9]{40}", event_head) or not isinstance(numbers, list)
                or not numbers or any(type(n) is not int or n < 1 for n in numbers)):
            print("MAINTENANCE_AUTO_MERGE=EVENT_UNVERIFIED")
            return 0
        result = {"items": [{"number": n} for n in dict.fromkeys(numbers)]}
    else:
        page_size = 10
        search = {"q": f"repo:{repo} is:pr is:open base:main draft:false author:hans1177", "sort": "updated", "order": "desc", "per_page": page_size}
        rc, result = gh(f"search/issues?{urlencode(search)}")
        if rc or result.get("incomplete_results") or not isinstance(result.get("items"), list):
            print("MAINTENANCE_AUTO_MERGE=SEARCH_UNVERIFIED")
            return 1
        # 최근 10건과 순환 10건만 확인하여 등록기와 공유하는 API 한도를 보호한다.
        # 기존 10분 정기 회차에서 모든 검색 가능 페이지를 순환한다.
        total = result.get("total_count")
        if type(total) is int and total > page_size and len(result["items"]) == page_size:
            pages = min(100, (total + page_size - 1) // page_size)
            page = 2 + (int(time.time()) // 600) % (pages - 1)
            rc, older = gh(f"search/issues?{urlencode(dict(search, page=page))}")
            if not rc and not older.get("incomplete_results") and isinstance(older.get("items"), list):
                seen = set()
                candidates = []
                for item in older["items"] + result["items"]:
                    number = item.get("number") if isinstance(item, dict) else None
                    if type(number) is int and number > 0 and number not in seen:
                        seen.add(number)
                        candidates.append(item)
                result["items"] = candidates
                print(f"MAINTENANCE_AUTO_MERGE_SEARCH_PAGE={page}/{pages}")
            else:
                print(f"MAINTENANCE_AUTO_MERGE_SEARCH_PAGE_UNVERIFIED={page}")
            if total > 1000:
                print("MAINTENANCE_AUTO_MERGE_SEARCH_LIMIT=1000")
    required_base = {".github/workflows/vibe-qa.yml", ".github/workflows/vibe-regression.yml", ".github/workflows/game-development-sync.yml", ".github/workflows/company-security-immune.yml", ".github/workflows/main-write-guard.yml"}
    core = {"tools/vibe-brain.mjs", "qa/vibe-brain.test.mjs"}
    design = "tools/company-nemotron-design-review.mjs"
    allowed = core | {design}
    mare_doc = "roblox-games/mare-essentia/docs/ASSET_MANAGEMENT.md"
    mare_seed = "roblox-games/mare-essentia/assets-wanted.seed.json"
    mare_source = "tools/devloop/assets_wanted.py"
    mare_visual = "tools/devloop/studio_report.py"
    mare_workflow = ".github/workflows/owner-mare-essentia-assets.yml"
    mare_uploader = "tools/mare-essentia-upload-assets.mjs"
    mare_asset_root = "roblox-games/mare-essentia/assets/"
    mare_qa = "qa/company-roblox-dedicated-experience.test.mjs"
    mare_fetch = "tools/vibe-cc0-fetch.mjs"
    mare_fetch_qa = "qa/vibe-cc0-library.test.mjs"
    mare_allowed = {mare_doc, mare_seed, mare_source, mare_workflow, mare_qa, mare_fetch, mare_fetch_qa, mare_visual}
    mare_required = {".github/workflows/game-development-sync.yml", ".github/workflows/company-security-immune.yml", ".github/workflows/main-write-guard.yml"}
    # 오너가 요청한 기존 마레 검사 경량화·주민 반입/등록 책임 파일 조합만 허용한다.
    # 중앙정책·보안 규칙·게임 저장/전투 파일은 이 범위에 포함하지 않는다.
    mare_gate = ".github/workflows/devloop-gates.yml"
    mare_light_scope = {mare_gate, "qa/mare-essentia-datastore-name.test.mjs", "roblox-games/mare-essentia/tests/run.sh"}
    mare_intake_qa_scope = {".github/workflows/vibe-qa.yml", "roblox-games/mare-essentia/tests/run.sh"}
    mare_intake_qa_scopes = (mare_intake_qa_scope, mare_intake_qa_scope | {"qa/vibe-brain.test.mjs"})
    mare_resident_scope = {mare_gate, mare_workflow, "qa/vibe-engine-v8.test.mjs",
        "tools/devloop/register_asset.py", "tools/devloop/glb_preview.py", "tools/mare-essentia-upload-assets.mjs"}
    mare_registration_checks = mare_required | {mare_gate, ".github/workflows/vibe-qa.yml"}
    # 오너 로블록스 집중 지시: 이 유지보수 자동병합기의 웹 게임 후보만 제외한다.
    # 중앙 권한·기존 웹 서비스·정규 공개 정책은 변경하지 않는다.
    game_root = re.compile(r"^roblox-games/[a-z0-9][a-z0-9_-]*/[^/].*$")
    asset_root = re.compile(r"^assets/(?:(?:external|roblox|shared|native-authoring)/.+|[a-z0-9][a-z0-9_-]*\.(?:js|mjs|css))$")
    dev_tool = re.compile(r"^tools/(?:devloop/.+|mare-essentia-[a-z0-9_-]+\.(?:py|mjs)|vibe-[a-z0-9_-]+\.mjs|game-development-[a-z0-9_-]+\.mjs)$")
    dev_qa = re.compile(r"^qa/[a-z0-9][a-z0-9_-]*\.(?:test\.mjs|test\.cjs|test\.js|mjs)$")
    dev_workflows = {mare_gate, mare_workflow, ".github/workflows/devloop-studio.yml",
        ".github/workflows/studio-autoqa.yml", ".github/workflows/vibe-brain.yml"}
    sensitive = re.compile(r"(?:^|/)(?:\.git(?:hub)?|\.env(?:\..*)?|credentials?|secrets?|id_rsa)(?:/|$)|\.(?:pem|key|p12|pfx)$", re.I)
    authority_assets = re.compile(r"^assets/(?:company-|department-|vibe-(?:company-|continuous-queue|local-executor|orchestrator|development-ai))")
    protected_tools = re.compile(r"^tools/(?:vibe-(?:llm|.*credential|.*secret)|devloop/[^/]*(?:credential|secret|token|auth)[^/]*)")
    protected_qa = re.compile(r"^qa/(?:company-security-|company-central-|main-write-guard|vibe2-owner-game-flow-lock)")
    guard_paths = mare_allowed | core | {design, "tools/devloop/merge_train.py"}
    game_sync = ".github/workflows/game-development-sync.yml"
    security_check = ".github/workflows/company-security-immune.yml"
    vibe_check = ".github/workflows/vibe-qa.yml"
    regression_check = ".github/workflows/vibe-regression.yml"
    # 한 회차는 병합 우선, 갱신은 검사 통과 후보가 없을 때 최대 한 건만 한다.
    refresh_candidate = None
    current_qa_pending = False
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
        if event_head and sha != event_head:
            print(f"MAINTENANCE_AUTO_MERGE_EVENT_STALE={n}")
            continue
        if (pr.get("state") != "open" or pr.get("draft") or pr.get("mergeable_state") not in ("clean", "behind", "unstable", "unknown")
                or (pr.get("user") or {}).get("login") != "hans1177"
                or (head.get("repo") or {}).get("full_name") != repo
                or (base.get("repo") or {}).get("full_name") != repo or base.get("ref") != "main"
                or not re.fullmatch(r"[a-f0-9]{40}", sha) or not re.fullmatch(r"[a-f0-9]{40}", base_sha)):
            continue
        # 기존 단일 페이지의 정확한 파일 집합 검증을 만족할 수 없는 후보는 조회하지 않는다.
        if type(pr.get("changed_files")) is not int or not 1 <= pr["changed_files"] <= 100:
            print(f"MAINTENANCE_AUTO_MERGE_FILES_UNVERIFIED={n}")
            continue
        rc, files = gh(f"repos/{repo}/pulls/{n}/files?per_page=100")
        if rc or not isinstance(files, list) or len(files) != pr.get("changed_files"):
            continue
        changed = {f.get("filename") for f in files}
        # 입고 검사 정리의 정확한 책임 파일 집합 외에는 기존 워크플로 제한 유지.
        allowed_workflows = dev_workflows | ({".github/workflows/vibe-qa.yml"} if changed in mare_intake_qa_scopes else set())
        if not changed or any(not isinstance(p,str) or not p or "\\" in p or any(part in ("", ".", "..") for part in p.split("/")) or (sensitive.search(p) and p not in allowed_workflows) for p in changed):
            continue
        statuses = {f.get("status") for f in files}
        if not statuses.issubset({"modified", "added", "renamed"}):
            print(f"MAINTENANCE_AUTO_MERGE_REMOVAL_REVIEW={n}")
            continue
        if any(f.get("status") == "renamed" and (
                not isinstance(f.get("previous_filename"), str) or not game_root.fullmatch(f["previous_filename"])
                or sensitive.search(f["previous_filename"]) or
                f["previous_filename"].split("/")[:2] != f["filename"].split("/")[:2]) for f in files):
            print(f"MAINTENANCE_AUTO_MERGE_RENAME_REVIEW={n}")
            continue
        modified_only = statuses == {"modified"}
        mare_light = modified_only and changed == mare_light_scope
        mare_resident = modified_only and changed == mare_resident_scope
        mare_intake_qa = modified_only and changed in mare_intake_qa_scopes
        mare = (modified_only and changed.issubset(mare_allowed)) or mare_light or mare_resident or mare_intake_qa
        game_files = {p for p in changed if game_root.fullmatch(p)}
        asset_files = {p for p in changed if asset_root.fullmatch(p) and not authority_assets.search(p)}
        tool_files = {p for p in changed if dev_tool.fullmatch(p) and not protected_tools.search(p)}
        qa_files = {p for p in changed if dev_qa.fullmatch(p) and not protected_qa.search(p)
                    and p != "qa/vibe-browser-smoke.mjs" and not re.search(r"(?:^qa/web-|^qa/.*(?:web-only|web3d|browser-smoke))", p)}
        flow_files = changed & dev_workflows
        # 기존 등록기와 원본 격리 이동만 함께 수정한 복구는 이미 Vibe QA의
        # mare-dropbox-inbox 회귀 검사 대상이다. 다른 실행 코드의 QA 변경 조건은 유지한다.
        hold_files = [f for f in files if f.get("filename") != mare_uploader]
        hold_names = {f["filename"] for f in hold_files}
        hold_prefix = mare_asset_root + "inbox-hold/Town/"
        inbox_prefix = mare_asset_root + "inbox/Town/"
        mare_intake_repair = (
            tool_files == {mare_uploader}
            and changed == {mare_uploader} | hold_names
            and any(f.get("filename") == mare_uploader and f.get("status") == "modified" for f in files)
            and bool(hold_files)
            and all(re.fullmatch(re.escape(hold_prefix) + r"[a-z0-9_-]+\.glb(?:\.license\.json)?", f["filename"])
                    and f.get("status") == "renamed"
                    and f.get("previous_filename") == inbox_prefix + f["filename"][len(hold_prefix):]
                    and all(type(f.get(k)) is int and f[k] == 0 for k in ("additions", "deletions", "changes"))
                    for f in hold_files)
            and all((p[:-len(".license.json")] if p.endswith(".license.json") else p + ".license.json") in hold_names
                    for p in hold_names))
        general = False
        if mare_light or mare_resident or mare_intake_qa:
            required = set(mare_registration_checks)
            if mare_resident or (mare_intake_qa and "qa/vibe-brain.test.mjs" in changed):
                required.add(".github/workflows/vibe-regression.yml")
        elif modified_only and core.issubset(changed) and changed.issubset(allowed):
            required = required_base | ({".github/workflows/devloop-gates.yml"} if design in changed else set())
        elif mare:
            # 실행 파일은 해당 계약 검사와 함께 변경한 소유자 후보만 자동 병합한다.
            if ((changed & {mare_source, mare_workflow} and mare_qa not in changed)
                    or (mare_fetch in changed and mare_fetch_qa not in changed)
                    or (mare_visual in changed and not {mare_source, mare_qa, mare_doc}.issubset(changed))):
                print(f"MAINTENANCE_AUTO_MERGE_SCOPE_QA_REQUIRED={n}")
                continue
            required = set(mare_required)
            if changed & {mare_doc,mare_seed,mare_visual}:
                required |= {".github/workflows/devloop-gates.yml",".github/workflows/vibe-qa.yml"}
            if mare_qa in changed:
                required.add(".github/workflows/owner-roblox-dedicated-private-experiences.yml")
            if mare_fetch_qa in changed:
                required |= {".github/workflows/vibe-qa.yml",".github/workflows/vibe-regression.yml",".github/workflows/vibe-variation-practice.yml"}
        elif (changed == game_files | asset_files | tool_files | qa_files | flow_files
                and (game_files or asset_files or tool_files or flow_files)
                and (not (tool_files or flow_files) or qa_files or mare_intake_repair)
                and all(f.get("status") == "modified" for f in files if f.get("filename") in flow_files)):
            general = True
            mare = any(p.startswith("roblox-games/mare-essentia/") for p in game_files) or bool(
                changed & {mare_workflow, mare_gate, "tools/devloop/glb_preview.py", "tools/devloop/glb_tool.py",
                    "tools/devloop/glb_render.mjs", "qa/vibe-engine-v8.test.mjs"}) or any(p.startswith("tools/mare-essentia-") for p in tool_files)
            # 일반 게임은 기존 영향 범위별 QA를 사용한다. 실행 도구/워크플로와
            # 기존 민감 경로의 독립 보안 검사는 반드시 유지한다.
            required = {game_sync}
            if tool_files or flow_files or changed & guard_paths:
                required.add(security_check)
            if changed & guard_paths or flow_files:
                required.add(".github/workflows/main-write-guard.yml")
            if asset_files or tool_files or flow_files or any(p.startswith("roblox-games/") for p in game_files):
                required.add(vibe_check)
            if mare:
                required.add(mare_gate)
            if any(p.startswith("qa/vibe-") for p in qa_files):
                required.add(regression_check)
            print(f"MAINTENANCE_AUTO_MERGE_SCOPE={n}:games={len(game_files)} assets={len(asset_files)} tools={len(tool_files)} qa={len(qa_files)}")
        else:
            print(f"MAINTENANCE_AUTO_MERGE_SCOPE_REVIEW={n}")
            continue
        refreshable = mare or general
        if not refreshable and pr.get("mergeable_state") != "clean":
            continue
        print(f"MAINTENANCE_AUTO_MERGE_CANDIDATE={n}:{pr.get('mergeable_state')}")
        rc, data = gh(f"repos/{repo}/actions/runs?event=pull_request&head_sha={sha}&per_page=100")
        if rc or not isinstance(data.get("workflow_runs"), list) or data.get("total_count", 0) > 100:
            print(f"MAINTENANCE_AUTO_MERGE_RUNS_UNVERIFIED={n}")
            continue
        latest = {}
        prior = {}
        for run in data.get("workflow_runs", []):
            path = run.get("path")
            if (run.get("event") != "pull_request" or run.get("head_sha") != sha
                    or (run.get("head_repository") or {}).get("full_name") != repo
                    or not any(p.get("number") == n and (p.get("head") or {}).get("sha") == sha
                               for p in run.get("pull_requests", []))):
                continue
            if path not in prior or run["id"] > prior[path]["id"]:
                prior[path] = run
            if not any(p.get("number") == n and (p.get("head") or {}).get("sha") == sha
                       and (p.get("base") or {}).get("sha") == base_sha for p in run.get("pull_requests", [])):
                continue
            if path not in latest or run["id"] > latest[path]["id"]:
                latest[path] = run
        # 같은 head·같은 전체 소스 트리의 성공 증빙만 재사용한다.
        # 최신 검사 실패/진행, 다른 트리, 불명확한 증빙은 기존 재검사 경로를 유지한다.
        if (not required.issubset(latest) and required.issubset(prior)
                and all(r.get("status") == "completed" and r.get("conclusion") in ("success", "skipped")
                        for r in prior.values())
                and all(prior[p].get("conclusion") == "success" for p in required)
                and all(r.get("status") == "completed" and r.get("conclusion") in ("success", "skipped")
                        for r in latest.values())):
            tested_bases = [{(p.get("base") or {}).get("sha")
                             for p in r.get("pull_requests", [])
                             if p.get("number") == n and (p.get("head") or {}).get("sha") == sha}
                            for r in prior.values()]
            if tested_bases and all(len(b) == 1 and b == tested_bases[0] for b in tested_bases):
                tested_base = next(iter(tested_bases[0]))
                if isinstance(tested_base, str) and re.fullmatch(r"[a-f0-9]{40}", tested_base) and tested_base != base_sha:
                    old_rc, old = gh(f"repos/{repo}/git/commits/{tested_base}")
                    new_rc, new = gh(f"repos/{repo}/git/commits/{base_sha}")
                    old_tree = (old.get("tree") or {}).get("sha", "")
                    new_tree = (new.get("tree") or {}).get("sha", "")
                    if (not old_rc and not new_rc and old.get("sha") == tested_base and new.get("sha") == base_sha
                            and isinstance(old_tree, str) and re.fullmatch(r"[a-f0-9]{40}", old_tree)
                            and old_tree == new_tree):
                        latest = prior.copy()
                        print(f"MAINTENANCE_AUTO_MERGE_EVIDENCE_REUSED={n}:{tested_base}:{base_sha}:"
                              + ",".join(str(r["id"]) for r in latest.values()))
        if (not required.issubset(latest) or any(latest[p].get("status") != "completed"
                or latest[p].get("conclusion") != "success" for p in required)
                or any(r.get("status") != "completed" or r.get("conclusion") not in ("success", "skipped")
                       for r in latest.values())):
            absent = sorted(required-set(latest))
            failed = sorted(p for p,r in latest.items() if r.get("status")=="completed" and r.get("conclusion") not in ("success","skipped"))
            pending = sorted(p for p,r in latest.items() if r.get("status")!="completed")
            if validated_main and base_sha == validated_main and not failed and pending:
                current_qa_pending = True
            # 오래된 검사와 미실행/실패를 구분한다. 이미 최신 head의 검사 중에는 재갱신하지 않는다.
            print(f"MAINTENANCE_AUTO_MERGE_QA_WAIT={n} missing={','.join(absent)} pending={','.join(pending)} failed={','.join(failed)}")
            # 기존 기본 토큰이 생성한 승인 대기 검사만 구분한다. 실제 실패/진행 중인 검사는 건드리지 않는다.
            approval_blocked = (required.issubset(prior)
                and any(r.get("conclusion") == "action_required" for r in prior.values())
                and all(r.get("status") == "completed" and (r.get("conclusion") in ("success", "skipped")
                    or (r.get("conclusion") == "action_required" and (r.get("actor") or {}).get("login") == "github-actions[bot]"))
                    for r in prior.values()))
            if (not event_head and refreshable and ((absent and not failed and required.issubset(prior)
                    and all(r.get("status")=="completed" and r.get("conclusion")=="success" for p,r in prior.items() if p in required)
                    and all(r.get("status")=="completed" and r.get("conclusion") in ("success","skipped") for r in prior.values())
                    and any(p not in latest for p in required)) or approval_blocked)):
                # 기존 병합 열차의 GitHub 서버 갱신 사용. 성공 여부를 숨기거나 구 검사로 병합하지 않는다.
                rc, current = gh(f"repos/{repo}/pulls/{n}")
                brc, main = gh(f"repos/{repo}/git/ref/heads/main")
                # 시작 시 검증한 main이 바뀌면 나머지 후보도 이 회차에서 병합/갱신할 수 없다.
                if validated_main and not brc and re.fullmatch(r"[a-f0-9]{40}", (main.get("object") or {}).get("sha", "")) and main["object"]["sha"] != validated_main:
                    print("MAINTENANCE_AUTO_MERGE=CONTEXT_STALE")
                    return 0
                if (not rc and not brc and current.get("state")=="open" and current.get("mergeable_state") in ("clean","behind","unstable")
                        and (current.get("head") or {}).get("sha")==sha and (current.get("base") or {}).get("sha")==base_sha
                        and re.fullmatch(r"[a-f0-9]{40}", (main.get("object") or {}).get("sha",""))
                        and (not validated_main or main["object"]["sha"]==validated_main)):
                    # PR 응답의 과거 base가 아니라 실제 main과 비교한다.
                    live_main = main["object"]["sha"]
                    rc, comparison = gh(f"repos/{repo}/compare/{live_main}...{sha}")
                    if not rc and comparison.get("behind_by",0)>0:
                        if not refresh_token:
                            print(f"MAINTENANCE_AUTO_MERGE_REFRESH_AUTH_REQUIRED={n}")
                            continue
                        if refresh_candidate is None:
                            refresh_candidate = (n, sha, base_sha, live_main)
            continue
        # 권한과 SHA를 병합 직전에 다시 확인한다. 후보 브랜치의 코드는 여기서 실행하지 않는다.
        rc, current = gh(f"repos/{repo}/pulls/{n}")
        brc, main = gh(f"repos/{repo}/git/ref/heads/main")
        if validated_main and not brc and re.fullmatch(r"[a-f0-9]{40}", (main.get("object") or {}).get("sha", "")) and main["object"]["sha"] != validated_main:
            print("MAINTENANCE_AUTO_MERGE=CONTEXT_STALE")
            return 0
        if (rc or brc or current.get("state") != "open" or current.get("draft")
                or current.get("mergeable_state") != "clean"
                or (current.get("head") or {}).get("sha") != sha
                or (current.get("base") or {}).get("sha") != base_sha
                or (main.get("object") or {}).get("sha") != base_sha
                or (validated_main and base_sha != validated_main)):
            print(f"MAINTENANCE_AUTO_MERGE_STALE={n}")
            # 정확한 기존 검사 전부가 통과했어도 main이 전진하면 병합하지 않는다.
            live_main = (main.get("object") or {}).get("sha","") if not brc else ""
            if (not event_head and refreshable and not rc and current.get("state")=="open" and not current.get("draft")
                    and current.get("mergeable_state") in ("clean","behind")
                    and (current.get("head") or {}).get("sha")==sha
                    and (current.get("base") or {}).get("ref")=="main"
                    and (current.get("base") or {}).get("sha")==base_sha
                    and re.fullmatch(r"[a-f0-9]{40}",live_main)
                    and (not validated_main or live_main==validated_main)
                    and (live_main!=base_sha or current.get("mergeable_state")=="behind")):
                crc, comparison = gh(f"repos/{repo}/compare/{live_main}...{sha}")
                if not crc and comparison.get("behind_by",0)>0:
                    if not refresh_token:
                        print(f"MAINTENANCE_AUTO_MERGE_REFRESH_AUTH_REQUIRED={n}")
                        continue
                    if refresh_candidate is None:
                        refresh_candidate = (n, sha, base_sha, live_main)
            continue
        rc, merged = gh(f"repos/{repo}/pulls/{n}/merge", "PUT", {"merge_method": "squash", "sha": sha})
        if rc or not merged.get("merged") or not re.fullmatch(r"[a-f0-9]{40}", merged.get("sha", "")):
            print(f"MAINTENANCE_AUTO_MERGE_UNVERIFIED={n}")
            return 1
        print(f"MAINTENANCE_AUTO_MERGE_MERGED={n}:{merged['sha']}")
        # Actions 토큰 병합은 push 이벤트를 재발행하지 않으므로 변경에 맞는 기존 실행기를 호출한다.
        workflows = []
        if mare and (changed & {mare_seed,mare_source,mare_workflow,mare_qa,mare_uploader}
                     or any(p.startswith(mare_asset_root) for p in game_files)):
            workflows.append("owner-mare-essentia-assets.yml")
        elif not (mare_light or mare_intake_qa) and (mare or not general):
            # 정확히 기존 검사기만 바뀐 경우 게임 실물이 그대로라 Studio를 다시 돌리지 않는다.
            workflows.append("studio-autoqa.yml")
        if general:
            # 로블록스·공용 제작 도구 개선은 기존 소스 동기화에 연결한다.
            # 로블록스 집중 중에는 웹 Pages 별도 실행을 요청하지 않는다.
            workflows.append("company-roblox-source-drift-sync.yml")
        dispatch_failed = False
        for workflow in dict.fromkeys(workflows):
            payload = {"ref": "main"}
            if workflow == "company-roblox-source-drift-sync.yml":
                # Actions 병합 이벤트는 다시 발생하지 않는다. 실제 병합 PR 번호를 기존 동기화기에 전달한다.
                payload["inputs"] = {"merged_pr_number": str(n)}
            rc, _ = gh(f"repos/{repo}/actions/workflows/{workflow}/dispatches", "POST", payload)
            if rc:
                dispatch_failed = True
                print(f"MAINTENANCE_AUTO_MERGE_RECHECK_UNVERIFIED={n}:{workflow}")
            else:
                print(f"MAINTENANCE_AUTO_MERGE_RECHECK_DISPATCHED={n}:{workflow}")
        if dispatch_failed:
            return 1
        return 0
    # 완료 이벤트는 즉시 병합만 시도한다. 비동기 갱신 요청은 기존 10분 정기
    # 검색/수동 실행에서만 한 건씩 처리하여 여러 검사 완료 신호의 반복 요청을 막는다.
    if event_head:
        return 0
    # 이미 최신 본판의 검사가 진행 중이면 추가 갱신으로 경쟁을 만들지 않는다.
    if current_qa_pending:
        print("MAINTENANCE_AUTO_MERGE=WAIT_CURRENT_QA")
        return 0
    if refresh_candidate:
        n, sha, base_sha, live_main = refresh_candidate
        # 검색 중 후보/본판이 바뀌면 갱신하지 않는다. 기존 앱·정확한 head 조건 유지.
        rc, current = gh(f"repos/{repo}/pulls/{n}")
        brc, main = gh(f"repos/{repo}/git/ref/heads/main")
        if (rc or brc or current.get("state") != "open" or current.get("draft")
                or current.get("mergeable_state") not in ("clean", "behind", "unstable")
                or (current.get("user") or {}).get("login") != "hans1177"
                or (current.get("head") or {}).get("sha") != sha
                or ((current.get("head") or {}).get("repo") or {}).get("full_name") != repo
                or (current.get("base") or {}).get("sha") != base_sha
                or (current.get("base") or {}).get("ref") != "main"
                or ((current.get("base") or {}).get("repo") or {}).get("full_name") != repo
                or (main.get("object") or {}).get("sha") != live_main
                or (validated_main and live_main != validated_main)):
            print(f"MAINTENANCE_AUTO_MERGE_REFRESH_STALE={n}")
            return 0
        code,_ = gh(f"repos/{repo}/pulls/{n}/update-branch","PUT",{"expected_head_sha":sha},token=refresh_token)
        print(f"MAINTENANCE_AUTO_MERGE_BASE_REFRESH={n}:{'REQUESTED' if not code else 'FAILED'}")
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
