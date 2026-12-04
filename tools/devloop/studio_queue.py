#!/usr/bin/env python3
"""Studio 확인 줄 도우미 (바이브 엔진 v3 · 2026-11-29 오너: "바이브 엔진 고도화 … 모두 적용").

오늘 실제로 막혔던 것:
  - 확인 하나에 Studio 한 판 → 다른 작업이 넣으면 대기 중이던 내 판이 취소(12번 연속 취소도 있었음)
  - 작업 가지가 병합되며 지워지면 "가지 없음"으로 확인 실패
  - 같은 커밋을 또 돌림
이 도구가 하는 일(새 워크플로 없이 기존 devloop-studio.yml 그대로 사용):
  1. 묶기: 스크립트 여러 개를 한 판으로 합친다(사진 이름이 겹치면 앞에 번호를 붙임).
  2. 커밋 고정: 대상 커밋 위에 묶음 파일만 더한 커밋을 git 저수준 명령으로 만들고(작업 폴더 안 건드림)
     전용 가지 `studio-run/<커밋12>-<묶음8>` 로 실행한다 → 작업 가지가 병합돼 지워져도 실행된다.
     (태그 올리기는 이 환경에서 막혀 있어 전용 가지를 쓴다. 이름이 내용 해시라 강제 올리기 불필요)
  3. 재사용: 같은 태그로 성공한 실행이 있으면 다시 돌리지 않고 그 결과를 쓴다(--force 로 무시).
  4. 대기열이 비었을 때만 넣고, 취소되면 다시 넣는다(최대 --tries).
  5. 끝나면 사진을 내려받고 studio_report.py 로 보고서를 만들고, --pr N 이면 요약을 그 변경 묶음에 댓글로 단다.
  6. 사흘 지난 studio-run/ 가지는 정리한다(--cleanup).

사용:
  studio_queue.py --ref <가지|커밋> --script a.json [--script b.json ...] [--game mare-essentia]
                  [--out 폴더] [--pr 번호] [--force] [--tries 12] [--dry-run]
  studio_queue.py --plan --script a.json --script b.json   # 합친 결과만 출력(실행 안 함)
  studio_queue.py --cleanup
  (v4) studio_queue.py --ref X --auto                 # 바뀐 파일로 스크립트 고르기(studio_pick.py · _map.json)
  (v4) studio_queue.py --ref X --script a.json --enqueue   # 우편함에 넣기만(바로 안 돌림)
  (v6) studio_queue.py --ref <합친커밋> --base <합친커밋>^ --auto   # 합친 뒤 자동 확인(merge_train --studio)
  (v4) studio_queue.py --drain                        # 우편함을 가지(ref)별로 한 판씩 묶어 돌림 → 내 요청끼리 줄을 다투지 않음
종료 코드: 0 성공 · 1 실패/판정 실패 · 2 사용법
"""
import hashlib
import json
import os
import re
import subprocess
import sys
import time

REPO = os.environ.get("STUDIO_REPO", "hans1177/jaewoon-games")
WORKFLOW = "devloop-studio.yml"
ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or os.getcwd()
HERE = os.path.dirname(os.path.abspath(__file__))


def sh(cmd, check=True, inp=None):
    r = subprocess.run(cmd, capture_output=True, text=True, input=inp, cwd=ROOT)
    if check and r.returncode != 0:
        raise RuntimeError(f"{' '.join(cmd)} → {r.stderr.strip() or r.stdout.strip()}")
    return r.stdout.strip()


def args_of(argv):
    a = {"script": [], "game": "mare-essentia", "tries": 12, "out": None, "pr": None, "ref": None}
    i = 0
    while i < len(argv):
        k = argv[i]
        if k in ("--script", "--ref", "--game", "--out", "--pr", "--tries", "--base", "--finalize-run", "--diagnose-run"):
            v = argv[i + 1]
            if k == "--script":
                a["script"].append(v)
            else:
                a[k[2:]] = int(v) if k == "--tries" else v
            i += 2
        else:
            a[k.lstrip("-").replace("-", "_")] = True
            i += 1
    return a


# ── 1. 묶기 ─────────────────────────────────────────────────────────
def merge_scripts(paths, read=None, origins=None):
    """스크립트 여러 개 → 한 판. 두 번째부터는 처음의 긴 대기(35초 부팅)를 줄이고, 사진 이름 충돌을 피한다."""
    read = read or (lambda p: json.load(open(os.path.join(ROOT, p), encoding="utf-8")))
    merged, names = [], set()
    for idx, p in enumerate(paths):
        steps = read(p)
        tag = os.path.splitext(os.path.basename(p))[0].replace("mare-", "")
        if idx > 0:
            # (v5) 앞 스크립트가 연 창·이야기책·대화·시각 고정을 닫는다(묶음 사이 겹침 방지)
            merged.append({"type": "luau", "ctx": "Client", "code": "workspace:SetAttribute('DevResult',nil) workspace:SetAttribute('DevCall','ResetUI') for i=1,12 do task.wait(0.25) if workspace:GetAttribute('DevResult') then break end end return 'RESET '..tostring(workspace:GetAttribute('DevResult'))"})
        merged.append({"type": "luau", "ctx": "Client", "code": f"return 'BATCH {idx + 1}/{len(paths)} {tag}'"})
        for k, st in enumerate(steps):
            if origins is not None:
                origins[len(merged)] = (p, k)
            st = dict(st)
            # 첫 스크립트만 부팅 대기를 그대로 둔다(뒤는 이미 켜진 Studio)
            if idx > 0 and k == 0 and st.get("type") == "wait" and int(st.get("ms", 0)) >= 20000:
                st["ms"] = 3000
            if st.get("type") == "capture":
                name = st.get("name", "shot")
                if name in names:
                    name = f"b{idx + 1}_{name}"
                names.add(name)
                st["name"] = name
            merged.append(st)
    return merged


def batch_hash(merged):
    return hashlib.sha1(json.dumps(merged, ensure_ascii=False, sort_keys=True).encode()).hexdigest()[:8]


# ── 2. 커밋 고정(태그) ────────────────────────────────────────────────
def resolve(ref):
    for cand in (f"origin/{ref}", ref):
        r = subprocess.run(["git", "rev-parse", "--verify", cand + "^{commit}"], capture_output=True, text=True, cwd=ROOT)
        if r.returncode == 0:
            return r.stdout.strip()
    sh(["git", "fetch", "-q", "origin", ref], check=False)
    return sh(["git", "rev-parse", "--verify", f"origin/{ref}^{{commit}}"])


def batch_commit(base_sha, game, merged, h, synced_scripts=None, sync_base=None):
    """대상 커밋 + 검증 묶음 및 동기화 후보만 격리 가지에 기록한다."""
    rel = f"roblox-games/{game}/tools/devloop/studio-scripts/_batch/{h}.json" if merged is not None else None
    env = dict(os.environ, GIT_INDEX_FILE=os.path.join(ROOT, ".git", f"studio-batch-{h}.idx"))
    def g(cmd, inp=None):
        r = subprocess.run(cmd, capture_output=True, text=True, input=inp, cwd=ROOT, env=env)
        if r.returncode != 0:
            raise RuntimeError(r.stderr)
        return r.stdout.strip()
    g(["git", "read-tree", base_sha])
    if rel:
        blob = sh(["git", "hash-object", "-w", "--stdin"], inp=json.dumps(merged, ensure_ascii=False, indent=1) + "\n")
        g(["git", "update-index", "--add", "--cacheinfo", f"100644,{blob},{rel}"])
    for script, steps in sorted((synced_scripts or {}).items()):
        prefix = f"roblox-games/{game}/tools/devloop/studio-scripts/"
        if not script.startswith(prefix) or "/" in script[len(prefix):] or not script.endswith(".json") or script[len(prefix):].startswith("_"):
            raise ValueError(f"동기화 대상 경로 오류: {script}")
        candidate = sh(["git", "hash-object", "-w", "--stdin"], inp=json.dumps(steps, ensure_ascii=False, indent=2) + "\n")
        g(["git", "update-index", "--cacheinfo", f"100644,{candidate},{script}"])
    tree = g(["git", "write-tree"])
    try:
        os.remove(env["GIT_INDEX_FILE"])
    except OSError:
        pass
    message = f"studio batch {h} on {base_sha[:12]}" if rel else f"qa selector sync {h} on {base_sha[:12]}"
    if sync_base:
        message += "\n\nSTUDIO_QA_SYNC_BASE=" + sync_base
    commit = sh(["git", "commit-tree", tree, "-p", base_sha, "-m", message])
    return commit, rel


def tag_name(base_sha, h):
    return f"studio-run/{base_sha[:12]}-{h}"


# ── 3·4. 재사용 · 대기열 · 재시도 ─────────────────────────────────────
def runs_for(tag):
    out = sh(["gh", "run", "list", "-R", REPO, "--workflow", WORKFLOW, "--branch", tag, "--limit", "10",
              "--json", "databaseId,status,conclusion,createdAt"], check=False)
    try:
        return json.loads(out or "[]")
    except json.JSONDecodeError:
        return []


def queued_count():
    out = sh(["gh", "run", "list", "-R", REPO, "--workflow", WORKFLOW, "--status", "queued", "--limit", "5",
              "--json", "databaseId"], check=False)
    try:
        return len(json.loads(out or "[]"))
    except json.JSONDecodeError:
        return 0


def dispatch(tag, game, script):
    sh(["gh", "workflow", "run", WORKFLOW, "-R", REPO, "--ref", tag, "-f", f"game={game}", "-f", f"script={script}"])


def wait_run(tag, since_ids, timeout=3600):
    t0 = time.time()
    run = None
    while time.time() - t0 < timeout:
        for r in runs_for(tag):
            if r["databaseId"] not in since_ids:
                run = r
                break
        if run:
            break
        time.sleep(6)
    if not run:
        return None, "dispatch-missing"
    rid = run["databaseId"]
    while time.time() - t0 < timeout:
        st = sh(["gh", "run", "view", str(rid), "-R", REPO, "--json", "status,conclusion"], check=False)
        try:
            j = json.loads(st)
        except json.JSONDecodeError:
            time.sleep(20)
            continue
        if j.get("status") == "completed":
            return rid, j.get("conclusion")
        time.sleep(30)
    return rid, "timeout"


# ── 5. 보고서 · 댓글 ──────────────────────────────────────────────────
def attach_sheet(tag, path, rid):
    """(v5) 검토판 사진을 실행 전용 가지에 덧붙여 올리고(빨리 감기, 강제 없음) 댓글용 그림 줄을 돌려준다."""
    try:
        from PIL import Image
        small = path.replace(".png", "_small.jpg")
        im = Image.open(path).convert("RGB")
        im.thumbnail((1600, 1600))
        im.save(small, quality=78)
        rel = f"studio-review/{rid}.jpg"
        blob = sh(["git", "hash-object", "-w", small])
        base = sh(["git", "ls-remote", "origin", f"refs/heads/{tag}"]).split()[0]
        sh(["git", "fetch", "-q", "origin", base], check=False)
        env_idx = os.path.join(ROOT, ".git", f"studio-review-{rid}.idx")
        env = dict(os.environ, GIT_INDEX_FILE=env_idx)
        subprocess.run(["git", "read-tree", base], cwd=ROOT, env=env, check=True)
        subprocess.run(["git", "update-index", "--add", "--cacheinfo", f"100644,{blob},{rel}"], cwd=ROOT, env=env, check=True)
        tree = subprocess.run(["git", "write-tree"], cwd=ROOT, env=env, capture_output=True, text=True, check=True).stdout.strip()
        os.remove(env_idx)
        commit = sh(["git", "commit-tree", tree, "-p", base, "-m", f"review sheet {rid}"])
        sh(["git", "push", "-q", "origin", f"{commit}:refs/heads/{tag}"])
        return f"![검토판](https://github.com/{REPO}/blob/{tag}/{rel}?raw=true)\n\n"
    except Exception as e:  # 사진 첨부 실패는 보고를 막지 않는다
        print("검토판 첨부 실패:", e)
        return ""


def report(rid, out, pr, merged=None, tag=None):
    os.makedirs(out, exist_ok=True)
    extra = []
    if merged is not None:
        sp = os.path.join(out, "script.json")
        json.dump(merged, open(sp, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        extra = ["--script", sp]
    rep = subprocess.run([sys.executable, os.path.join(HERE, "studio_report.py"), str(rid), "--out", out, "--repo", REPO] + extra,
                         capture_output=True, text=True, cwd=ROOT)
    print(rep.stdout[-2000:])
    md = os.path.join(out, "REPORT.md")
    image_md = ""
    if pr and tag and os.path.exists(os.path.join(out, "review_sheet.png")):
        image_md = attach_sheet(tag, os.path.join(out, "review_sheet.png"), rid)
    # (v6 장부 자동 갱신) 보고서가 나오면 미확인 장부·하루 요약을 다시 계산해 .studio/ 에 둔다
    try:
        subprocess.run([sys.executable, os.path.join(HERE, "verify_ledger.py"), "--days", "2", "--md", os.path.join(ROOT, ".studio", "LEDGER.md")],
                       capture_output=True, text=True, cwd=ROOT, timeout=600)
        subprocess.run([sys.executable, os.path.join(HERE, "daily_summary.py"), "--md", os.path.join(ROOT, ".studio", "SUMMARY.md"),
                        "--html", os.path.join(ROOT, ".studio", "SUMMARY.html")], capture_output=True, text=True, cwd=ROOT, timeout=600)
    except Exception as e:
        print("장부 갱신 실패:", e)
    tables = auto_tables(md, out)
    if pr and os.path.exists(md):
        body = open(md, encoding="utf-8").read()
        head = body.split("## 단계 출력")[0][:6000]
        msg = f"### 🎬 Studio 확인 (실행 {rid})\n\n{image_md}{head}\n\n{tables[:5000]}\n\n사진·전체 보고서: https://github.com/{REPO}/actions/runs/{rid}\n"
        sh(["gh", "api", f"repos/{REPO}/issues/{pr}/comments", "-f", f"body={msg}"], check=False)
    return rep.returncode


def auto_tables(md, out):
    """(v9) 보고서에 배·몹·모델 줄이 있으면 점검표를 자동으로 만들어 붙인다."""
    if not os.path.exists(md):
        return ""
    text = open(md, encoding="utf-8").read()
    parts = []
    for marker, tool, name in (("SHIPS ", "ship_mob_table.py", "SHIP_MOB.md"), ("RIGS ", "ship_mob_table.py", "SHIP_MOB.md"),
                               ("MOBTRACE ", "ship_mob_table.py", "SHIP_MOB.md"), ("MODELS ", "model_table.py", "MODELS.md")):
        dest = os.path.join(out, name)
        if marker in text and os.path.exists(os.path.join(HERE, tool)) and not os.path.exists(dest):
            r = subprocess.run([sys.executable, os.path.join(HERE, tool), md, "--md", dest], capture_output=True, text=True, cwd=ROOT)
            if os.path.exists(dest):
                parts.append(open(dest, encoding="utf-8").read())
            elif r.stderr:
                print(f"{tool} 실패:", r.stderr[-300:])
    return "\n".join(parts)


# ── 6. 정리 ──────────────────────────────────────────────────────────
def cleanup(days=3):
    out = sh(["gh", "api", f"repos/{REPO}/git/matching-refs/heads/studio-run/", "--paginate", "--jq", ".[].ref"], check=False)
    gone = 0
    now = time.time()
    for ref in out.split():
        sha = sh(["gh", "api", f"repos/{REPO}/git/{ref}", "--jq", ".object.sha"], check=False)
        when = sh(["gh", "api", f"repos/{REPO}/git/commits/{sha}", "--jq", ".committer.date"], check=False)
        try:
            ts = time.mktime(time.strptime(when[:19], "%Y-%m-%dT%H:%M:%S"))
        except ValueError:
            continue
        if now - ts > days * 86400:
            sh(["gh", "api", "-X", "DELETE", f"repos/{REPO}/git/{ref}"], check=False)
            gone += 1
    print(f"정리: studio-run 가지 {gone}개 삭제")
    return 0


INBOX = os.path.join(ROOT, ".studio", "inbox.json")


def inbox_load():
    try:
        return json.load(open(INBOX, encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return []


def inbox_save(items):
    os.makedirs(os.path.dirname(INBOX), exist_ok=True)
    json.dump(items, open(INBOX, "w", encoding="utf-8"), ensure_ascii=False, indent=1)


def main(argv):
    a = args_of(argv)
    if a.get("cleanup"):
        return cleanup()
    if a.get("finalize_run"):
        return finalize_sync(a["ref"], a["finalize_run"])
    if a.get("diagnose_run"):
        return diagnose_sync(a["ref"], a["diagnose_run"], a["out"])
    if a.get("auto") and a["ref"]:
        sys.path.insert(0, HERE)
        import studio_pick
        # 합쳐진 커밋을 볼 때는 --base <커밋>^ 로 "그 묶음이 바꾼 것"만 고른다(v6, merge_train --studio)
        base = a.get("base") or "origin/main"
        a["base"], a["ref"] = studio_pick.revision_pair(base, resolve(a["ref"]))
        a["script"] += [p for p in studio_pick.pick(a["base"], a["ref"], a["game"]) if p not in a["script"]]
        print("자동 선택:", a["script"])
        if a.get("dispatch_only") and not a["script"]:
            print("STUDIO_QA_SYNC_NO_CHANGES")
            return 0
    if a.get("enqueue"):
        items = inbox_load()
        for sc in a["script"]:
            items.append({"ref": resolve(a["ref"]), "base": a.get("base"), "script": sc, "pr": a["pr"], "game": a["game"]})
        inbox_save(items)
        print(f"우편함 {len(items)}건")
        return 0
    if a.get("drain"):
        # (v9) 처리는 한 번에 하나만: 둘이 동시에 돌면 같은 Studio 자리를 두고 서로 취소시킨다(실제로 겪음)
        import fcntl
        os.makedirs(os.path.dirname(INBOX), exist_ok=True)
        lock = open(os.path.join(os.path.dirname(INBOX), "drain.lock"), "w")
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            print("다른 처리가 이미 돌고 있음 → 우편함에 남겨 두면 그쪽이 이어서 처리")
            return 0
        code = 0
        rounds = 0
        while rounds < 5:
            items = inbox_load()
            if not items:
                if rounds == 0:
                    print("우편함 비어 있음")
                break
            rounds += 1
            code |= drain_once(items)
        return code
    if not a["script"]:
        print(__doc__)
        return 2
    return run_batch(a)


def drain_once(items):
    if True:
        inbox_save([])
        groups = {}
        for it in items:
            key = (it["ref"], it["game"], it.get("base"))
            groups.setdefault(key, {"scripts": [], "pr": it.get("pr")})
            if it["script"] not in groups[key]["scripts"]:
                groups[key]["scripts"].append(it["script"])
        code = 0
        for (ref, game, base), g in groups.items():
            sub = ["--ref", ref, "--game", game] + sum((["--script", s_] for s_ in g["scripts"]), []) + (["--pr", str(g["pr"])] if g["pr"] else [])
            if base:
                sub += ["--base", base]
            print(f"== 묶음 {ref}: {len(g['scripts'])}개")
            code |= main(sub)
        return code


# ── 검증 코드 영구 반영: 실제 Studio 성공 근거가 있는 후보만 기존 PR 경로로 ──
def verified_sync_evidence(run, checks, raw, rid, tag, rel, merged):
    """실제 실행 커밋과 검사 단계 전부를 대조한다. 일반 검사 판정을 완화하지 않는다."""
    head = run.get("headSha", "")
    if (run.get("conclusion") != "success" or run.get("headBranch") != tag
            or run.get("workflowName") != "Devloop Studio Capture"
            or len(head) != 40 or any(c not in "0123456789abcdef" for c in head)):
        return False
    if (str(checks.get("runId")) != str(rid) or checks.get("sourceRevision") != head
            or raw.get("sourceRevision") != head or checks.get("scriptIdentity") != rel
            or checks.get("result") != "PASS" or checks.get("portBatch")
            or checks.get("errors") != [] or raw.get("errors") != []):
        return False
    summary = raw.get("summary") or {}
    clicks = sum(st.get("type") in ("click_text", "click_from_luau") for st in merged)
    frames = sum(st.get("type") == "capture" for st in merged)
    if (not clicks or not frames or summary != checks.get("summary")
            or summary.get("plannedSteps") != len(merged) or summary.get("completedSteps") != len(merged)
            or summary.get("plannedClicks") != clicks or summary.get("successfulClicks") != clicks
            or summary.get("plannedFrames") != frames or summary.get("capturedFrames", 0) < frames
            or summary.get("skippedOptionalClicks", 0) or summary.get("abortedEarly")):
        return False
    rows = checks.get("steps")
    cap = raw.get("consoleCapture") or {}
    return (isinstance(rows, list) and len(rows) == len(merged)
            and all(row.get("step") == i and row.get("type") == step.get("type")
                    and row.get("status") == "PASS" for i, (row, step) in enumerate(zip(rows, merged)))
            and cap.get("captured") is True and cap.get("errors") == [])


def current_sync_base(base, game):
    # main의 동일 게임 트리와 중앙 정책이 달라졌으면 오래된 검사로 반영하지 않는다.
    sh(["git", "fetch", "--no-tags", "-q", "origin", "main"])
    main = sh(["git", "rev-parse", "FETCH_HEAD^{commit}"])
    sh(["git", "merge-base", "--is-ancestor", base, main])
    policy = ["company-learning/platform-release-roadmap.json", "company-learning/company-log-map.json",
              "company-learning/company-architecture-map.json", "company-learning/security-immune-system.json"]
    hashes = {}
    for file in [f"roblox-games/{game}", *policy]:
        old = sh(["git", "rev-parse", f"{base}:{file}"])
        if old != sh(["git", "rev-parse", f"{main}:{file}"]):
            raise RuntimeError("CURRENT_SOURCE_OR_POLICY_CHANGED:" + file)
        hashes[file] = old
    return main, hashes


def persist_sync(base, game, merged, synced, h, tag, rel, rid):
    """실물 검사 성공 후 원본 검사 파일만 PR에 남긴다. main 직접 쓰기/강제 병합 금지."""
    if not synced:
        return 0
    if game != "mare-essentia":
        print("STUDIO_QA_SYNC_UNVERIFIED=NO_CANONICAL_ARCHIVE_ROUTE")
        return 1
    try:
        run = json.loads(sh(["gh", "run", "view", str(rid), "-R", REPO,
                             "--json", "headSha,headBranch,conclusion,workflowName"]))
        def archived(name):
            return json.loads(sh(["gh", "api", f"repos/{REPO}/contents/runs/{rid}/{name}?ref={game}-studio-frames",
                                  "-H", "Accept: application/vnd.github.raw"]))
        checks, raw = archived("checks.json"), archived("report.json")
        if not verified_sync_evidence(run, checks, raw, rid, tag, rel, merged):
            raise RuntimeError("EXACT_STUDIO_EVIDENCE_REQUIRED")
        # 전체 정밀검사의 파일명을 묶음으로 바꾸면서 추가 자산 검사를 잃으면 승격 금지.
        if any(file.endswith("/mare-qa-click.json") for file in synced):
            audits = checks.get("audits") or {}
            if any(audits.get(key) != "PASS" for key in ("models", "registered", "features", "registry")):
                raise RuntimeError("STUDIO_QA_FULL_AUDIT_REQUIRED")
        head = run["headSha"]
        sh(["git", "fetch", "--no-tags", "-q", "origin", head])
        if sh(["git", "rev-parse", head + "^"]) != base:
            raise RuntimeError("EXECUTED_CANDIDATE_PARENT_MISMATCH")
        if set(sh(["git", "diff", "--name-only", base, head]).splitlines()) != set(synced) | {rel}:
            raise RuntimeError("EXECUTED_CANDIDATE_SCOPE_MISMATCH")
        for file, steps in {**synced, rel: merged}.items():
            if json.loads(sh(["git", "show", f"{head}:{file}"])) != steps:
                raise RuntimeError("EXECUTED_SCRIPT_CONTENT_MISMATCH:" + file)
        main, hashes = current_sync_base(base, game)
        branch = f"vibe/qa-sync-{base[:12]}-{h}"
        prs = json.loads(sh(["gh", "pr", "list", "-R", REPO, "--head", branch, "--base", "main",
                              "--state", "all", "--json", "number,state,url"]))
        if prs:
            pr = prs[0]
            print(f"STUDIO_QA_SYNC_PR={pr['state']}:{pr['url']}")
            return 0 if pr["state"] in ("OPEN", "MERGED") else 1
        commit, _ = batch_commit(base, game, None, h, synced)
        if set(sh(["git", "diff", "--name-only", base, commit]).splitlines()) != set(synced):
            raise RuntimeError("PERSISTENT_QA_SCOPE_MISMATCH")
        remote = sh(["git", "ls-remote", "origin", f"refs/heads/{branch}"])
        if remote:
            sh(["git", "fetch", "--no-tags", "-q", "origin", f"refs/heads/{branch}"])
            if sh(["git", "rev-parse", "FETCH_HEAD^{tree}"]) != sh(["git", "rev-parse", commit + "^{tree}"]):
                raise RuntimeError("EXISTING_SYNC_BRANCH_CONTENT_MISMATCH")
        else:
            sh(["git", "push", "-q", "origin", f"{commit}:refs/heads/{branch}"])
        body = (f"실제 Studio 실행 {rid}: https://github.com/{REPO}/actions/runs/{rid}\n"
                f"기준 소스 {base}, 실행 커밋 {head}, 현재 main {main}\n"
                "기존 검사 단계·단언·선택 여부·시간 제한 보존. 게임 소스 변경 없음.\n"
                "실제 클릭·화면·단계·콘솔·스크립트 원본 확인. 실행용 묶음 파일 제외.\n"
                "기존 PR 검사와 병합 권한 유지. 이 PR 생성만으로 main 반영 또는 배포 완료 아님.\n"
                + "\n".join(f"{file}: {digest}" for file, digest in hashes.items()))
        url = sh(["gh", "pr", "create", "-R", REPO, "--base", "main", "--head", branch,
                  "--title", "검증된 게임 화면 변경과 Studio 검사 동기화", "--body", body])
        print("STUDIO_QA_SYNC_PR=OPEN:" + url)
        return 0
    except (RuntimeError, ValueError, TypeError, KeyError) as error:
        print("STUDIO_QA_SYNC_UNVERIFIED=" + str(error))
        return 1


def prepare_batch(a):
    base = resolve(a["ref"]) if a["ref"] else None
    before = None
    synced = {}
    if base:
        import studio_pick
        changes = {}
        if a.get("base"):
            before, base = studio_pick.revision_pair(a["base"], base)
            changes = studio_pick.selector_changes(before, base, a["game"])
        def read(script):
            steps = studio_pick.read_revision_json(base, script)
            prefix = f"roblox-games/{a['game']}/tools/devloop/studio-scripts/"
            if not script.startswith(prefix) or "/" in script[len(prefix):] or script[len(prefix):].startswith("_"):
                return steps
            updated, evidence = studio_pick.sync_steps(steps, changes)
            if evidence:
                synced[script] = updated
                print("STUDIO_QA_SELECTOR_SYNC=" + json.dumps({"head": base, "base": before, "script": script, "changes": evidence}, ensure_ascii=False))
            return updated
        merged = merge_scripts(a["script"], read=read)
    else:
        merged = merge_scripts(a["script"])
    payload = {"steps": merged, "scripts": synced} if synced else merged
    if a.get("dispatch_only") and synced:
        payload["sourceBefore"] = before
    return base, before, merged, synced, batch_hash(payload)


# [자동 연결] 일반 main 변경의 후보만 기존 Studio 대기열에 넣고, 완료 이벤트에서 다시 검증한다.
def dispatch_sync(a, base, before, merged, synced, h):
    if not synced:
        print("STUDIO_QA_SYNC_NO_CHANGES")
        return 0
    if (a["game"] != "mare-essentia" or not a.get("auto") or not before
            or not re.fullmatch(r"[a-f0-9]{40}", base or "") or not re.fullmatch(r"[a-f0-9]{40}", before)):
        raise RuntimeError("STUDIO_QA_SYNC_INVALID_SOURCE")
    current_sync_base(base, a["game"])
    tag = tag_name(base, h)
    commit, rel = batch_commit(base, a["game"], merged, h, synced, sync_base=before)
    remote = sh(["git", "ls-remote", "origin", f"refs/heads/{tag}"])
    if remote:
        sh(["git", "fetch", "--no-tags", "-q", "origin", f"refs/heads/{tag}"])
        remote_sha = sh(["git", "rev-parse", "FETCH_HEAD"])
        if (sh(["git", "rev-parse", remote_sha + "^{tree}"]) != sh(["git", "rev-parse", commit + "^{tree}"])
                or sh(["git", "rev-parse", remote_sha + "^"]) != base
                or sh(["git", "show", "-s", "--format=%B", remote_sha]) != sh(["git", "show", "-s", "--format=%B", commit])):
            raise RuntimeError("STUDIO_QA_SYNC_EXISTING_CANDIDATE_MISMATCH")
    else:
        sh(["git", "push", "-q", "origin", f"{commit}:refs/heads/{tag}"])
    # 성공·실패·실행 중 모두 같은 후보를 새로 만들지 않는다. 실패는 별도 원인 분석 대상으로 남는다.
    existing = json.loads(sh(["gh", "run", "list", "-R", REPO, "--workflow", WORKFLOW, "--branch", tag,
                              "--limit", "10", "--json", "databaseId,status,conclusion"]))
    if not isinstance(existing, list):
        raise RuntimeError("STUDIO_QA_SYNC_RUN_HISTORY_UNVERIFIED")
    if existing:
        print("STUDIO_QA_SYNC_ALREADY_REQUESTED=" + tag)
        return 0
    dispatch(tag, a["game"], rel)
    print("STUDIO_QA_SYNC_DISPATCHED=" + tag)
    return 0


def reconstruct_sync(head, rid):
    """완료 이벤트에서 main의 도구만 실행한다. 후보 Git 객체는 읽기만 한다."""
    import studio_pick
    if not re.fullmatch(r"[a-f0-9]{40}", head or "") or not re.fullmatch(r"[1-9][0-9]{4,14}", str(rid)):
        raise RuntimeError("STUDIO_QA_SYNC_INVALID_RUN")
    sh(["git", "fetch", "--no-tags", "-q", "origin", head])
    message = sh(["git", "show", "-s", "--format=%B", head])
    match = re.fullmatch(r"studio batch ([a-f0-9]{8}) on ([a-f0-9]{12})\n\nSTUDIO_QA_SYNC_BASE=([a-f0-9]{40})", message)
    if not match:
        print("STUDIO_QA_SYNC_SKIP=NOT_AUTOMATIC_SYNC_CANDIDATE")
        return None
    h, prefix, before = match.groups()
    base = sh(["git", "rev-parse", head + "^"])
    if not base.startswith(prefix):
        raise RuntimeError("STUDIO_QA_SYNC_PARENT_MISMATCH")
    sh(["git", "merge-base", "--is-ancestor", before, base])
    game = "mare-essentia"
    a = {"ref": base, "base": before, "game": game, "dispatch_only": True,
         "script": studio_pick.pick(before, base, game)}
    revision, original, merged, synced, expected = prepare_batch(a)
    tag = tag_name(base, h)
    rel = f"roblox-games/{game}/tools/devloop/studio-scripts/_batch/{h}.json"
    if not synced or revision != base or original != before or expected != h:
        raise RuntimeError("STUDIO_QA_SYNC_PLAN_MISMATCH")
    if set(sh(["git", "diff", "--name-only", base, head]).splitlines()) != set(synced) | {rel}:
        raise RuntimeError("STUDIO_QA_SYNC_CANDIDATE_SCOPE_MISMATCH")
    for file, steps in {**synced, rel: merged}.items():
        if studio_pick.read_revision_json(head, file) != steps:
            raise RuntimeError("STUDIO_QA_SYNC_CANDIDATE_CONTENT_MISMATCH")
    return base, game, merged, synced, h, tag, rel, a["script"]


def finalize_sync(head, rid):
    plan = reconstruct_sync(head, rid)
    if plan is None:
        return 0
    base, game, merged, synced, h, tag, rel, _ = plan
    out = os.path.join(ROOT, ".studio", tag.replace("/", "_"))
    if report(rid, out, None, merged, tag):
        print("STUDIO_QA_REPAIR_REQUIRED=" + str(rid))
        return 1
    return persist_sync(base, game, merged, synced, h, tag, rel, rid)


# [실패 분리] 실행용 묶음이 실패해도 검사 수정본을 승격하거나 게임 오류로 추측하지 않는다.
def classify_sync_failure(run, checks, raw, head, rid, tag, rel, merged, scripts, originals, synced):
    attempt = run.get("run_attempt")
    if (run.get("head_sha") != head or run.get("head_branch") != tag
            or (run.get("head_repository") or {}).get("full_name") != REPO
            or run.get("path") != ".github/workflows/devloop-studio.yml"
            or run.get("event") != "workflow_dispatch" or run.get("status") != "completed"
            or run.get("conclusion") != "failure" or str(run.get("id")) != str(rid)
            or not isinstance(attempt, int) or attempt < 1
            or str(checks.get("runId")) != str(rid) or checks.get("sourceRevision") != head
            or raw.get("sourceRevision") != head or checks.get("scriptIdentity") != rel
            or checks.get("result") != "FAIL" or checks.get("portBatch")):
        raise RuntimeError("STUDIO_QA_SYNC_FAILURE_EVIDENCE_MISMATCH")
    errors = raw.get("errors")
    if not isinstance(errors, list) or errors != checks.get("errors") or not errors:
        raise RuntimeError("STUDIO_QA_SYNC_FAILURE_ERRORS_UNVERIFIED")
    transport = ("MCP timeout: tools/call", "MCP process exited code=", "Target is not reachable")
    if checks.get("failureSignature") in ("STUDIO_MCP_TOOL_TIMEOUT", "STUDIO_MCP_PLAYCLIENT_UNREACHABLE") and all(
            isinstance(error, str) and any(token in error for token in transport) for error in errors):
        return {"action": "RETRY_INFRA" if attempt == 1 else "INFRA_UNRESOLVED", "attempt": attempt}
    origins = {}
    rebuilt = merge_scripts(scripts, read=lambda file: synced.get(file, originals[file]), origins=origins)
    if rebuilt != merged:
        raise RuntimeError("STUDIO_QA_SYNC_ORIGIN_MAP_MISMATCH")
    rows = checks.get("steps")
    if not isinstance(rows, list) or len(rows) != len(merged):
        raise RuntimeError("STUDIO_QA_SYNC_FAILURE_STEPS_UNVERIFIED")
    failures = []
    for error in errors:
        if not isinstance(error, str):
            continue
        match = re.match(r"^step(\d+):.*AssistantCommand:\d+:\s*([A-Z][A-Z0-9_]{3,80})", error)
        if not match:
            continue
        index, marker = int(match[1]), match[2]
        if index not in origins:
            continue
        file, local = origins[index]
        row = rows[index]
        if row.get("step") != index or row.get("status") != "FAIL" or row.get("type") != "luau":
            continue
        step = originals[file][local]
        # 변경된 검사나 합친 세션의 상태가 원인일 수 있다. 같은 원본 전체를 새 세션에서 독립 재현한다.
        unchanged = file not in synced and step == merged[index] and step.get("type") == "luau"
        literal = '"' + marker in str(step.get("code", "")) or "'" + marker in str(step.get("code", ""))
        failures.append({"script": file, "step": local, "batchStep": index, "marker": marker,
                         "replayable": unchanged and literal})
    # 기존 스크립트를 독립 실행해 실패를 재현해야 자동 수리 두뇌가 게임 소스를 변경할 수 있다.
    paths = sorted({row["script"] for row in failures if row["replayable"]})
    if len(paths) == 1 and len(failures) == len(errors) and all(row["replayable"] for row in failures):
        return {"action": "REPLAY_CANONICAL", "attempt": attempt, "script": paths[0], "failures": failures}
    return {"action": "CAUSE_UNVERIFIED", "attempt": attempt, "failures": failures}


def diagnose_sync(head, rid, output):
    import studio_pick
    plan = reconstruct_sync(head, rid)
    if plan is None:
        return 0
    base, game, merged, synced, h, tag, rel, scripts = plan
    main, hashes = current_sync_base(base, game)
    # 보관 브랜치가 갱신되는 중에도 동일한 증거 커밋에서 두 파일을 읽는다.
    run = json.loads(sh(["gh", "api", f"repos/{REPO}/actions/runs/{rid}"]))
    archive = sh(["gh", "api", f"repos/{REPO}/git/ref/heads/{game}-studio-frames", "--jq", ".object.sha"])
    if not re.fullmatch(r"[a-f0-9]{40}", archive):
        raise RuntimeError("STUDIO_QA_SYNC_ARCHIVE_UNVERIFIED")
    def read(name):
        return json.loads(sh(["gh", "api", f"repos/{REPO}/contents/runs/{rid}/{name}?ref={archive}",
                              "-H", "Accept: application/vnd.github.raw"]))
    originals = {file: studio_pick.read_revision_json(base, file) for file in scripts}
    decision = classify_sync_failure(run, read("checks.json"), read("report.json"), head, rid,
                                     tag, rel, merged, scripts, originals, synced)
    decision.update({"runId": str(rid), "head": head, "base": base, "main": main, "hashes": hashes})
    if decision["action"] == "REPLAY_CANONICAL":
        script = decision["script"]
        # Git blob bytes are used, not the possibly dirty checkout.
        binary = subprocess.check_output(["git", "show", f"{base}:{script}"], cwd=ROOT)
        decision["scriptSha256"] = hashlib.sha256(binary).hexdigest()
    print("STUDIO_QA_SYNC_FAILURE=" + json.dumps(decision, ensure_ascii=False))
    if not output:
        raise RuntimeError("STUDIO_QA_SYNC_DIAGNOSIS_OUTPUT_REQUIRED")
    with open(output, "w", encoding="utf-8") as stream:
        json.dump(decision, stream, ensure_ascii=False)
    return 0


def run_batch(a):
    base, before, merged, synced, h = prepare_batch(a)
    if a.get("dispatch_only"):
        return dispatch_sync(a, base, before, merged, synced, h)
    if a.get("plan"):
        print(json.dumps({"hash": h, "steps": len(merged), "captures": [s["name"] for s in merged if s.get("type") == "capture"]}, ensure_ascii=False, indent=1))
        return 0
    if not a["ref"]:
        print("--ref 가 필요해요")
        return 2
    tag = tag_name(base, h)
    rel = f"roblox-games/{a['game']}/tools/devloop/studio-scripts/_batch/{h}.json"
    out = a["out"] or os.path.join(ROOT, ".studio", tag.replace("/", "_"))
    # 재사용
    if not a.get("force"):
        for r in runs_for(tag):
            if r.get("conclusion") == "success":
                print(f"재사용 {tag} 실행 {r['databaseId']} (이미 성공)")
                code = report(r["databaseId"], out, a["pr"], merged, tag)
                return code or persist_sync(base, a["game"], merged, synced, h, tag, rel, r["databaseId"])
    commit, rel = batch_commit(base, a["game"], merged, h, synced)
    if a.get("dry_run"):
        print(f"계획: {tag} → {commit[:12]} 파일 {rel} 단계 {len(merged)}")
        return 0
    remote = sh(["git", "ls-remote", "origin", f"refs/heads/{tag}"], check=False)
    if not remote:
        sh(["git", "push", "-q", "origin", f"{commit}:refs/heads/{tag}"])
    concl, rid = None, None
    for attempt in range(1, a["tries"] + 1):
        live = [r for r in runs_for(tag) if r.get("status") != "completed"]
        if live:
            # 이미 이 묶음으로 넣어 둔 판이 있으면 새로 넣지 않고 그 판을 기다린다(중복 방지)
            before = {r["databaseId"] for r in runs_for(tag)} - {live[0]["databaseId"]}
        else:
            while queued_count() > 0:
                time.sleep(45)
            before = {r["databaseId"] for r in runs_for(tag)}
            dispatch(tag, a["game"], rel)
        rid, concl = wait_run(tag, before)
        print(f"try{attempt} {rid} {concl}")
        if concl == "failure" and attempt == 1:
            # (v5) Studio 도구 시간 초과(환경 멈칫)는 한 번 더 돌린다
            log = sh(["gh", "run", "view", str(rid), "-R", REPO, "--log-failed"], check=False)
            if "STUDIO_MCP_TOOL_TIMEOUT" in log:
                print("  Studio 도구 시간 초과 → 한 번 더")
                continue
        if concl != "cancelled":
            break
    if concl == "success" or concl == "failure":
        code = report(rid, out, a["pr"], merged, tag)
        if concl != "success" or code != 0:
            print(f"STUDIO_QA_REPAIR_REQUIRED={base}:{rid}: {concl}, report={code}")
            return 1
        return persist_sync(base, a["game"], merged, synced, h, tag, rel, rid)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
