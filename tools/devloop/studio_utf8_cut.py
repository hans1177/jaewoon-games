#!/usr/bin/env python3
"""Studio 스크립트의 바이트 자르기를 글자 경계 자르기로 바꾼다 (바이브 엔진 v9 · 2026-11-29).

string.sub(글, 1, N) 은 바이트로 자른다 → 한글(3바이트) 중간에서 잘리면 깨진 글자가 남고,
그 출력이 Studio 도구 응답(JSON)을 망가뜨려 단계가 45초 시간 초과로 끝날 수 있다(주민 생활 10단계에서 3번 연속).
  studio_utf8_cut.py --fix [파일…]   바꾼다(기본: 모든 studio-scripts/*.json)
  studio_utf8_cut.py --check         남은 바이트 자르기가 있으면 1
바꾸는 모양: string.sub(X,1,N) → __cut(X,N), 코드 앞에 __cut 함수를 한 번 넣는다.
"""
import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DIR = os.path.join(os.path.dirname(os.path.dirname(HERE)), "roblox-games", "mare-essentia", "tools", "devloop", "studio-scripts")
HELPER = ("local function __cut(s,n) s=tostring(s) if #s<=n then return s end "
          "return string.sub(s,1,(utf8.offset(s,0,n+1) or (n+1))-1) end ")


def convert(code):
    out, i, n = [], 0, 0
    while True:
        j = code.find("string.sub(", i)
        if j < 0:
            out.append(code[i:])
            break
        k, depth, args, cur = j + len("string.sub("), 1, [], ""
        while k < len(code) and depth:
            ch = code[k]
            if ch in "([{":
                depth += 1
            elif ch in ")]}":
                depth -= 1
                if depth == 0:
                    break
            if ch == "," and depth == 1:
                args.append(cur)
                cur = ""
            else:
                cur += ch
            k += 1
        args.append(cur)
        if len(args) == 3 and args[1].strip() == "1" and "utf8.offset" not in args[2]:
            out.append(code[i:j] + f"__cut({args[0].strip()},{args[2].strip()})")
            n += 1
        else:
            out.append(code[i:k + 1])
        i = k + 1
    new = "".join(out)
    if n and "local function __cut(" not in new:
        new = HELPER + new
    return new, n


def files(argv):
    fs = [a for a in argv if a.endswith(".json")]
    return fs or sorted(glob.glob(os.path.join(DIR, "*.json")))


def main(argv):
    total = 0
    for f in files(argv):
        if os.path.basename(f).startswith("_"):
            continue
        try:
            steps = json.load(open(f, encoding="utf-8"))
        except Exception:
            continue
        if not isinstance(steps, list):
            continue
        changed = 0
        for st in steps:
            if isinstance(st, dict) and isinstance(st.get("code"), str) and "string.sub(" in st["code"]:
                new, n = convert(st["code"])
                if n:
                    changed += n
                    if "--fix" in argv:
                        st["code"] = new
        if changed:
            total += changed
            print(f"{os.path.basename(f)}: 바이트 자르기 {changed}곳" + (" → 고침" if "--fix" in argv else ""))
            if "--fix" in argv:
                # 원래 모양(한 줄 / 들여쓰기 1·2칸 / 아스키 이스케이프)을 그대로 지켜 바뀐 줄만 보이게
                raw = open(f, encoding="utf-8").read()
                ind = None
                m = re.match(r"\[\n( +)", raw)
                if m:
                    ind = len(m.group(1))
                compact = ind is None
                text = json.dumps(steps, ensure_ascii="\\u" in raw and not re.search(r"[가-힣]", raw),
                                  indent=ind, separators=(",", ":") if compact else None)
                if raw.endswith("\n"):
                    text += "\n"
                open(f, "w", encoding="utf-8").write(text)
    if "--check" in argv and total:
        return 1
    print(f"합계 {total}곳")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
