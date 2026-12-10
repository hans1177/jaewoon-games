#!/usr/bin/env python3
"""쌓인 작업 정리 (바이브 엔진 v4 · 2026-11-29: 15981 이 squash 로 합쳐진 뒤 그 위에 쌓은 15986 이 충돌).

앞 묶음이 squash 병합되면, 그 위에 쌓은 가지는 같은 내용을 '다른 커밋'으로 들고 있어 본판과 충돌한다.
이 도구는 쌓인 가지에 본판을 합치고, 충돌 파일 중 **본판 쪽 내용이 앞 묶음의 마지막 내용과 같은 파일**은
(=본판이 앞 묶음 말고는 그 파일을 안 바꿈) 쌓인 가지 쪽을 그대로 택한다. 그 밖의 충돌은 남겨 두고 알린다.
강제 올리기 없이 합침 커밋을 하나 더 올린다.

사용: restack.py <쌓인 가지> <앞 묶음의 마지막 커밋|가지> [--push]
작업 폴더가 깨끗해야 한다. 끝나면 원래 가지로 돌아온다.
"""
import subprocess
import sys


def git(*a, check=True):
    r = subprocess.run(["git", *a], capture_output=True, text=True)
    if check and r.returncode != 0:
        raise SystemExit(f"git {' '.join(a)} → {r.stderr.strip()}")
    return r.stdout.strip()


def blob(ref, path):
    r = subprocess.run(["git", "rev-parse", f"{ref}:{path}"], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else None


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    child, parent = argv[0], argv[1]
    if git("status", "--porcelain"):
        print("작업 폴더가 깨끗하지 않아요")
        return 2
    start = git("rev-parse", "--abbrev-ref", "HEAD")
    git("fetch", "-q", "origin")
    parent_sha = git("rev-parse", parent if not parent.startswith("origin/") else parent)
    try:
        git("checkout", "-q", child)
        r = subprocess.run(["git", "merge", "--no-edit", "origin/main"], capture_output=True, text=True)
        if r.returncode == 0:
            print("충돌 없이 합쳐짐")
        else:
            conflicted = git("diff", "--name-only", "--diff-filter=U").split()
            left = []
            for f in conflicted:
                if blob("origin/main", f) is not None and blob("origin/main", f) == blob(parent_sha, f):
                    git("checkout", "--ours", "--", f)
                    git("add", "--", f)
                    print(f"  ✔ {f}: 본판 = 앞 묶음 내용 → 쌓인 쪽 택함")
                else:
                    left.append(f)
            if left:
                print("  ✖ 사람이 봐야 하는 충돌:", " ".join(left))
                git("merge", "--abort")
                return 1
            git("commit", "-q", "--no-edit")
        if "--push" in argv:
            git("push", "-q", "origin", child)
            print("올림")
        return 0
    finally:
        git("checkout", "-q", start, check=False)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
