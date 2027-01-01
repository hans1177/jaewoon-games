"""원판 Services/Battle.luau 의 WARS 표 → data/wars.json (숫자·이름 그대로). 사용: python3 tools/wars.py <Battle.luau>"""
import re, json, sys
s = open(sys.argv[1], encoding="utf-8").read()
s = s[s.index("local WARS = {"):s.index("local WAR_BY_ID")]
out = []
for m in re.finditer(r'\{ id = "(\w+)",(.*?)\n\s*waves = \{(.*?)\} \} \},', s, re.S):
    h, w = m.group(2), m.group(3) + "} }"
    d = {"id": m.group(1)}
    for k, v in re.findall(r'(\w+) = ("[^"]*"|\d+)', h): d[k] = json.loads(v)
    d["waves"] = [{k: (json.loads(v) if v not in ("true", "false") else v == "true") for k, v in re.findall(r'(\w+) = ("[^"]*"|-?\d+|true|false)', x)} for x in re.findall(r"\{([^{}]*)\}", "{" + w.split("{", 1)[1])]
    out.append(d)
json.dump({"note": "원판 Battle.luau WARS", "wars": out}, open("data/wars.json", "w"), ensure_ascii=False, indent=1)
print(len(out), [(d["id"], len(d["waves"]), d["coins"]) for d in out])
