#!/usr/bin/env python3
"""대사 말투·반복 검사 (바이브 엔진 v6 스토리 · 2026-11-29).

동료 대사(CompanionChatter.luau 개인 대사, CompanionTalk.luau 호감도 대화)에서 동료마다 문장 끝 말투를 세어
하오체(-오/-소/-요?X)·해요체(-요)·해라체(-다)·하십시오체(-니다)가 섞인 정도를 본다. 주된 말투가 70% 미만이면 경고.
같은 문장이 여러 곳에 그대로 반복되면 알린다.
사용: speech_style.py [--strict]   (--strict 면 경고도 실패로)
"""
import os
import re
import subprocess
import sys
from collections import Counter, defaultdict

ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True).stdout.strip() or "."
SH = os.path.join(ROOT, "roblox-games/mare-essentia/src/ReplicatedStorage/Shared")


def ending(sentence):
    s = re.sub(r"[\s.!?…~\"'”]+$", "", sentence)
    if not s or not re.search(r"[가-힣]$", s):
        return None
    if s.endswith(("니다", "니까", "십시오")):
        return "하십시오체"
    if s.endswith("요"):
        return "해요체"
    if re.search(r"(오|소|구려|시오|게|네|지|세)$", s) and not s.endswith(("세요",)):
        return "하오체"
    if s.endswith(("다", "냐", "자", "라", "군", "어", "야", "지")):
        return "해라체"
    return None


def blocks():
    """(동료 id, 문장들)"""
    out = defaultdict(list)
    for fname in ("CompanionChatter.luau", "CompanionTalk.luau"):
        p = os.path.join(SH, fname)
        if not os.path.exists(p):
            continue
        src = open(p, encoding="utf-8").read()
        for m in re.finditer(r"\n\t((?:n|c|t)_[a-z_]+) = \{(.*?)\n\t\},", src, re.S):
            for s in re.findall(r'"([^"]{4,})"', m.group(2)):
                out[m.group(1)].append(s)
    return out


def main(argv):
    data = blocks()
    warn, rep = 0, 0
    allc = Counter()
    for cid, lines in sorted(data.items()):
        c = Counter()
        for line in lines:
            for sent in re.split(r"(?<=[.!?])\s+", line):
                e = ending(sent)
                if e:
                    c[e] += 1
        total = sum(c.values())
        if total >= 4:
            main_style, n = c.most_common(1)[0]
            if n / total < 0.7:
                warn += 1
                print(f"⚠ {cid}: 말투 섞임 {dict(c)} (주된 {main_style} {n / total:.0%})")
        for line in lines:
            allc[line] += 1
    for line, n in allc.items():
        if n > 1:
            rep += 1
            print(f"⚠ 같은 대사 {n}번: {line[:60]}")
    print(f"말투 검사: 동료 {len(data)}명 · 말투 섞임 {warn} · 반복 {rep}")
    return 1 if ("--strict" in argv and (warn or rep)) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
