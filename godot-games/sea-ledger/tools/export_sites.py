#!/usr/bin/env python3
"""탐험 장소 목록을 원본 Sites.luau 에서 그대로 옮긴다 → data/sites.json (값은 원본만, 손으로 고치지 않음).
사용: python3 -I tools/export_sites.py <저장소 루트>"""
import json, re, sys
from pathlib import Path
root = Path(sys.argv[1]); src = (root/"roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Sites.luau").read_text(encoding="utf-8")
ports = set(json.loads((Path(__file__).resolve().parent.parent/"data/ports.json").read_text())["Ports"]); out = {}
for m in re.finditer(r'\{\s*id = "(\w+)",\s*name = "([^"]+)",\s*portId = "(\w+)",\s*minLevel = (\d+),\s*days = (\d+),(?:\s*fromYear = (\d+),)?\s*pool = \{([^}]*)\}', src):
    i, n, p, lv, d, y, pool = m.groups()
    out[i] = {"name": n, "port": p, "minLevel": int(lv), "days": int(d), "fromYear": int(y) if y else None, "pool": re.findall(r'"(\w+)"', pool)}
total = len(re.findall(r'^\s*\{\s*id = "', src, re.M))
print("SITES", len(out), "/", total, "ports missing", sorted({v["port"] for v in out.values()} - ports))
(Path(__file__).resolve().parent.parent/"data/sites.json").write_text(json.dumps(out, ensure_ascii=False, indent=0) + "\n", encoding="utf-8")
