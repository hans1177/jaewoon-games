#!/usr/bin/env python3
"""게임 소스 변경과 정확한 대상 커밋의 Studio 검사를 연결한다."""
import fnmatch
import json
import os
import re
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."


def arg(argv, name, default):
    return argv[argv.index(name) + 1] if name in argv else default


def git(*args):
    return subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8",
                          cwd=ROOT, check=True).stdout


def revision_pair(base, head):
    head = git("rev-parse", "--verify", head + "^{commit}").strip()
    return git("merge-base", base, head).strip(), head


def read_revision_json(head, file):
    return json.loads(git("show", f"{head}:{file}"))


# [변경 근거] 같은 생성자/버튼 속성의 문자열 하나만 변경된 경우.
DECLARATION = re.compile(r"""(?P<field>\bbutton\s*=\s*|\boverlayGui\s*\(\s*|\b\w+Button\.Text\s*=\s*)(?P<quote>['"])(?P<value>[^'"\\\r\n]+)(?P=quote)""")
AWAIT = re.compile(r"""(?P<start>\bawaitButton\s*\(\s*)(?P<q1>['"])(?P<root>[^'"\\\r\n]+)(?P=q1)(?P<sep>\s*,\s*)(?P<q2>['"])(?P<label>[^'"\\\r\n]+)(?P=q2)(?P<end>\s*\))""")


def selector_changes(base, head, game):
    scope = f"roblox-games/{game}/src/"
    files = git("diff", "--name-only", "--diff-filter=M", "-z", base, head, "--", scope).split("\0")
    proposals = []
    for file in files:
        if not file.endswith(".luau"):
            continue
        diff = git("diff", "--unified=0", "--no-ext-diff", "--no-renames", base, head, "--", file)
        for hunk in re.split(r"(?m)^@@[^\n]*\n", diff)[1:]:
            minus = [line[1:] for line in hunk.splitlines() if line.startswith("-")]
            plus = [line[1:] for line in hunk.splitlines() if line.startswith("+")]
            if len(minus) != 1 or len(plus) != 1:
                continue
            before, after = minus[0], plus[0]
            if before.lstrip().startswith("--") or after.lstrip().startswith("--"):
                continue
            for m in DECLARATION.finditer(before):
                for n in DECLARATION.finditer(after):
                    if m.group("field") != n.group("field") or m.group("value") == n.group("value"):
                        continue
                    if before[:m.start("value")] != after[:n.start("value")] or before[m.end("value"):] != after[n.end("value"):]:
                        continue
                    kind = "root" if m.group("field").startswith("overlayGui") else "label"
                    proposals.append((kind, m.group("value"), n.group("value"), file))
    # 전후 게임 원본 전체에서 문자열이 유일해야 한다. 모호한 변경은 기존 실패 처리에 맡긴다.
    out = {}
    for kind, old, new, file in proposals:
        if sum(p[:2] == (kind, old) or (p[0], p[2]) == (kind, new) for p in proposals) != 1:
            continue
        def occurrences(revision, value):
            literals = ('"' + value + '"', "'" + value + "'")
            result = subprocess.run(["git", "grep", "-F", "-l", "-e", literals[0], "-e", literals[1], revision, "--", scope],
                                    capture_output=True, text=True, encoding="utf-8", cwd=ROOT)
            if result.returncode not in (0, 1):
                raise RuntimeError("STUDIO_QA_SOURCE_SCAN_FAILED: " + result.stderr)
            return sum(sum(git("show", entry).count(literal) for literal in literals)
                       for entry in result.stdout.splitlines())
        if (occurrences(base, old), occurrences(base, new), occurrences(head, old), occurrences(head, new)) == (1, 0, 0, 1):
            out[(kind, old)] = (new, file)
    return out


def sync_steps(steps, changes):
    """실제 클릭 대상만 바꾼다. 단계 수/조건/선택 여부/시간 제한/상태 검증은 보존한다."""
    result, evidence = [], []
    for index, original in enumerate(steps):
        step = dict(original)
        def replace(kind, value, field):
            row = changes.get((kind, value))
            if not row:
                return value
            new, source = row
            evidence.append({"step": index, "field": field, "kind": kind, "old": value, "new": new, "source": source})
            return new
        if step.get("type") == "click_text" and isinstance(step.get("text"), str):
            step["text"] = replace("label", step["text"], "text")
        elif step.get("type") == "click_from_luau":
            for field in ("code", "scrollCode"):
                if not isinstance(step.get(field), str):
                    continue
                def rewrite(m):
                    root = replace("root", m.group("root"), field)
                    label = replace("label", m.group("label"), field)
                    return (m.group("start") + m.group("q1") + root + m.group("q1") + m.group("sep") +
                            m.group("q2") + label + m.group("q2") + m.group("end"))
                step[field] = AWAIT.sub(rewrite, step[field])
        result.append(step)
    return result, evidence


def pick(base, head, game):
    base, head = revision_pair(base, head)
    game_root = f"roblox-games/{game}/"
    files = git("diff", "--name-only", "-z", base, head, "--", game_root).split("\0")
    sdir = game_root + "tools/devloop/studio-scripts"
    m = read_revision_json(head, sdir + "/_map.json")
    available = {f for f in git("ls-tree", "-r", "--name-only", "-z", head, "--", sdir).split("\0")
                 if f.endswith(".json") and os.path.dirname(f) == sdir and not os.path.basename(f).startswith("_")}
    out = []
    # Studio 스크립트 파일 자체가 바뀌면 그 스크립트를 먼저 다시 돌린다.
    changed = sorted(set(files) & available)
    if changed:
        stat = git("diff", "--numstat", base, head, "--", *changed)
        size = {}
        for line in stat.splitlines():
            a, d, f = (line.split("\t") + ["", "", ""])[:3]
            size[f] = (int(a) if a.isdigit() else 0) + (int(d) if d.isdigit() else 0)
        out.extend(sorted(changed, key=lambda x: -size.get(x, 0)))
    # 기존 파일 규칙의 검사와 직접 변경 검사를 먼저 보존한다.
    direct = list(out)
    for rule in m["rules"]:
        if any(fnmatch.fnmatch(f, g) or fnmatch.fnmatch("/" + f, g) for f in files for g in rule["match"]):
            for sc in rule["scripts"]:
                p = f"{sdir}/{sc}"
                if p not in out and p in available:
                    out.append(p)
    out = out[:max(len(direct), m.get("max", 3))]
    # 새로 발견한 검사가 기존 검사 자리를 차지하거나 개수 제한으로 누락되지 않게 한다.
    changes = selector_changes(base, head, game)
    if changes:
        for p in sorted(available):
            if p not in out and sync_steps(read_revision_json(head, p), changes)[1]:
                out.append(p)
    return out


def main(argv):
    for p in pick(arg(argv, "--base", "origin/main"), arg(argv, "--head", "HEAD"), arg(argv, "--game", "mare-essentia")):
        print(p)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
