#!/usr/bin/env python3
"""화면 글자 검사 (바이브 엔진 v5 · 2026-11-29 실제 사고에서).

1. 글꼴에 없는 기호: 게임 글꼴(Gotham)·기본 대체 글꼴에 없어 네모(□)로 보이는 기호를 찾는다.
   (2026-11-29 촬영: '눌러서 다음 ▸', '닫기 ✕' 가 네모로 보임. ▶·🔊 는 정상 확인)
   목록은 tools/devloop/glyph_deny.txt(확인된 네모 기호). 새로 네모를 보면 여기에 더한다.
2. 한국어 조사: 받침 있는 글자 뒤 '를'(예: 선장님를 → 선장님을), 받침 없는 글자 뒤 '을'로 끝나는 짧은 낱말은 경고.
   변수·자리표시 바로 뒤 조사({name}를, .. "을)는 이름에 따라 틀리므로 경고로 알린다.
사용: text_check.py [경로 ...]   기본: roblox-games/*/src 의 .luau 문자열
종료 코드: 오류(네모 기호·받침 뒤 '를')가 있으면 1. 경고만 있으면 0
"""
import glob
import os
import re
import subprocess
import sys

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
DENY = os.path.join(os.path.dirname(os.path.abspath(__file__)), "glyph_deny.txt")
STR = re.compile(r'"((?:[^"\\\n]|\\.)*)"')


def deny_set():
    if not os.path.exists(DENY):
        return set()
    out = set()
    for l in open(DENY, encoding="utf-8"):
        l = l.split("#", 1)[0].strip()
        out.update(ch for ch in l if not ch.isspace())
    return out


def has_batchim(ch):
    code = ord(ch)
    return 0xAC00 <= code <= 0xD7A3 and (code - 0xAC00) % 28 != 0


def check_text(t, deny):
    errs, warns = [], []
    for ch in set(t) & deny:
        errs.append(f"글꼴에 없는 기호 '{ch}' (네모로 보임)")
    for m in re.finditer(r"([가-힣])를(?=[\s.,!?·)\]'\"」]|$)", t):
        if has_batchim(m.group(1)):
            errs.append(f"조사 오류 '{m.group(1)}를' → '{m.group(1)}을'")
    if re.search(r"\}(을|를|이|가|은|는|와|과)(?![가-힣])", t):
        warns.append("자리표시 바로 뒤 조사({이름}를 등) — 이름 받침에 따라 틀릴 수 있음")
    return errs, warns


def main(argv):
    deny = deny_set()
    files = [a for a in argv if not a.startswith("--")] or glob.glob(os.path.join(ROOT, "roblox-games/*/src/**/*.luau"), recursive=True)
    nerr = nwarn = 0
    for p in files:
        for i, line in enumerate(open(p, encoding="utf-8", errors="replace"), 1):
            code = line
            if code.lstrip().startswith("--"):
                continue
            for m in STR.finditer(code):
                errs, warns = check_text(m.group(1), deny)
                for e in errs:
                    nerr += 1
                    print(f"❌ {os.path.relpath(p, ROOT)}:{i}: {e}\n    {m.group(1)[:120]}")
                if "--warn" in argv:
                    for w in warns:
                        nwarn += 1
                        print(f"⚠ {os.path.relpath(p, ROOT)}:{i}: {w}\n    {m.group(1)[:120]}")
    print(f"글자 검사: 오류 {nerr} · 경고 {nwarn}")
    return 1 if nerr else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
