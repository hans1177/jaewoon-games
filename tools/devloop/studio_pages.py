#!/usr/bin/env python3
"""Studio 단계 출력 나눔 장 다시 잇기 (바이브 엔진 v9 · 2026-11-29).

Studio 실행기는 단계 출력을 약 400자에서 자른다. DevChecks.page 가 긴 결과를 'PAGE 이름 i/n «…»' 로 나눠 보내면
여기서 이어 붙여 원래 한 줄(예: 'SHIPS 36 fail=2 || …')로 되돌린다. 표 도구(model_table·ship_mob_table)가 먼저 부른다.
"""
import re

PAGE = re.compile(r"PAGE (\S+) (\d+)/(\d+) «(.*)»")


def join(text: str) -> str:
    """text 안의 나눔 장을 이름별로 이어 붙여 끝에 덧붙인 text 를 돌려준다(같은 이름이 여러 번 찍혀도 첫 묶음만)."""
    parts = {}
    for m in PAGE.finditer(text):
        key, i, n, body = m.group(1), int(m.group(2)), int(m.group(3)), m.group(4)
        parts.setdefault(key, {"n": n, "p": {}})["p"].setdefault(i, body)
    lines = []
    for key, d in parts.items():
        got = d["p"]
        full = "".join(got.get(i, "") for i in range(1, d["n"] + 1))
        if len(got) < d["n"]:
            full += f" …(장 {len(got)}/{d['n']}만 받음)"
        lines.append(full)
    return text + ("\n" + "\n".join(lines) if lines else "")


def steps(key: str, fn: str, args: str, pages: int, dc: str) -> list:
    """나눔 장을 받는 Studio 단계들(첫 장이 결과를 만든다). pages 는 넉넉히(끝나면 'PAGE … end' 로 가볍게 끝남)."""
    out = [{"type": "luau", "ctx": "Client", "code": f"local ok,r=pcall(function() return {dc}.page('{key}',1,'{fn}'{', ' + args if args else ''}) end) return if ok then r else 'PAGE {key} error '..tostring(r)"}]
    for i in range(2, pages + 1):
        out.append({"type": "luau", "ctx": "Client", "code": f"return {dc}.page('{key}',{i})"})
    return out
