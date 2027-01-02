#!/usr/bin/env python3
"""항구마다 지형·식생을 정한다(data/landforms.json). 실제 지역의 '대표 풍경'을 고른 것이지 측량 자료가 아니다.
form: flat 갯벌·삼각주 / hills 구릉 / ridge 산줄기 / alps 눈 덮인 높은 산 / fjord 피오르 / volcano 화산 / table 테이블산 / mesa 층진 사막 고원 / dune 모래언덕 / karst 석회암 탑
coast: beach 모래 / cliff 절벽 곶 / chalk 흰 절벽 / rocky 갯바위 / marsh 갈대·맹그로브"""
import json
from pathlib import Path
R = Path(__file__).resolve().parent.parent
D = {  # 지역 기본값
 "atlantic_europe": ("hills", "cliff", "temperate"), "mediterranean": ("ridge", "cliff", "med"), "north_sea": ("flat", "beach", "temperate"), "red_sea": ("mesa", "rocky", "desert"),
 "east_asia": ("ridge", "rocky", "eastasia"), "southeast_asia": ("volcano", "beach", "jungle"), "south_asia": ("hills", "beach", "jungle"), "west_africa": ("hills", "beach", "savanna"),
 "east_africa": ("flat", "beach", "savanna"), "americas": ("hills", "beach", "jungle")}
P = {}
def put(ids, *v):
    for i in ids.split(): P[i] = v
put("bordeaux la_rochelle rouen", "flat", "beach", "temperate"); put("porto dublin", "hills", "cliff", "temperate"); put("lisbon", "hills", "cliff", "med"); put("cadiz seville", "flat", "beach", "med")
put("gibraltar", "ridge", "cliff", "med"); put("ponta_delgada st_helena", "volcano", "cliff", "temperate"); put("las_palmas praia", "volcano", "rocky", "desert"); put("funchal", "volcano", "cliff", "jungle")
put("cape_town", "table", "rocky", "med"); put("mogadishu", "dune", "beach", "desert"); put("mozambique kilwa mombasa zanzibar", "flat", "beach", "palm")
put("shanghai tianjin", "flat", "marsh", "eastasia"); put("canton macau tainan", "hills", "rocky", "bamboo"); put("amoy ningbo", "ridge", "rocky", "bamboo"); put("edo", "volcano", "rocky", "eastasia"); put("hakodate", "ridge", "cliff", "boreal")
put("venice", "flat", "marsh", "temperate"); put("naples messina", "volcano", "cliff", "med"); put("ragusa split corfu ajaccio candia", "ridge", "cliff", "med"); put("genoa toulon marseille malaga trieste", "ridge", "rocky", "med")
put("valletta famagusta rhodes syracuse", "hills", "chalk", "med"); put("beirut", "alps", "rocky", "med"); put("istanbul athens thessaloniki smyrna", "hills", "rocky", "med"); put("acre valencia livorno", "flat", "beach", "med")
put("plymouth", "hills", "cliff", "temperate"); put("copenhagen", "flat", "chalk", "temperate"); put("bergen", "fjord", "cliff", "boreal"); put("sitka vancouver", "fjord", "rocky", "boreal"); put("oslo stockholm gothenburg helsinki", "hills", "rocky", "boreal")
put("tallinn visby", "flat", "cliff", "boreal"); put("riga st_petersburg koenigsberg", "flat", "beach", "boreal"); put("edinburgh", "table", "cliff", "heath"); put("glasgow", "ridge", "rocky", "heath"); put("amsterdam rotterdam antwerp hamburg london hull", "flat", "marsh", "temperate")
put("algiers bone oran tangier", "ridge", "rocky", "med"); put("agadir", "alps", "beach", "desert"); put("casablanca safi tunis", "hills", "cliff", "med"); put("alexandria benghazi tripoli mocha jeddah", "dune", "beach", "desert"); put("damietta basra", "flat", "marsh", "palm"); put("muscat bandar_abbas aden", "mesa", "cliff", "desert")
put("calcutta", "flat", "marsh", "jungle"); put("colombo madras cochin calicut", "flat", "beach", "palm"); put("diu surat", "flat", "beach", "savanna"); put("goa", "hills", "cliff", "jungle"); put("port_louis", "table", "rocky", "jungle")
put("sydney", "hills", "cliff", "eucalypt"); put("perth", "flat", "beach", "eucalypt"); put("darwin", "flat", "cliff", "eucalypt"); put("hobart", "table", "rocky", "eucalypt"); put("auckland", "volcano", "cliff", "temperate")
put("brunei rangoon bangkok singapore malacca port_moresby", "flat", "marsh", "jungle"); put("hoi_an", "karst", "beach", "jungle"); put("suva guam", "ridge", "beach", "jungle"); put("honolulu tahiti ternate banda ambon", "volcano", "cliff", "jungle")
put("benguela luanda", "mesa", "cliff", "savanna"); put("lagos calabar bissau", "flat", "marsh", "jungle"); put("sao_tome", "volcano", "rocky", "jungle"); put("dakar", "flat", "cliff", "savanna"); put("saint_louis", "dune", "beach", "savanna"); put("freetown", "ridge", "beach", "jungle"); put("ouidah elmina", "flat", "beach", "palm")
put("rio", "karst", "beach", "jungle"); put("nassau bridgetown campeche belem recife new_orleans paramaribo", "flat", "beach", "palm"); put("san_francisco", "hills", "cliff", "med"); put("halifax boston new_york philadelphia", "hills", "rocky", "temperate"); put("charleston", "flat", "marsh", "temperate"); put("quebec", "ridge", "cliff", "boreal"); put("st_johns", "hills", "cliff", "boreal")
put("valparaiso", "alps", "cliff", "med"); put("callao", "alps", "beach", "desert"); put("buenos_aires montevideo", "flat", "beach", "heath"); put("la_guaira port_of_spain santo_domingo kingston", "ridge", "beach", "jungle"); put("acapulco", "ridge", "cliff", "jungle"); put("guayaquil", "flat", "marsh", "jungle"); put("veracruz", "volcano", "beach", "jungle")
ports = json.loads((R/"data/ports.json").read_text())["Ports"]; kits = json.loads((R/"data/port_kits.json").read_text())["kits"]
bad = set(P) - set(ports); assert not bad, bad
out = {p: dict(zip(("form", "coast", "veg"), P.get(p) or D[kits.get(p, {}).get("region", "atlantic_europe")])) for p in sorted(ports)}
(R/"data/landforms.json").write_text(json.dumps(out, ensure_ascii=False, indent=0) + "\n")
for p in ("edo", "messina", "agadir", "beirut", "valparaiso", "callao", "bergen", "sitka", "vancouver"): out[p]["snow"] = True   # 실제로 흰 봉우리가 보이는 곳만
(R/"data/landforms.json").write_text(json.dumps(out, ensure_ascii=False, indent=0) + "\n")
from collections import Counter
print(len(out), Counter(v["form"] for v in out.values()), Counter(v["veg"] for v in out.values()))
