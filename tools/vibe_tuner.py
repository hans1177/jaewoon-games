#!/usr/bin/env python3
"""Vibe autonomous tuner (no AI): improve generator parameters by measured scores only.

Owner 2026-12-22: "제작기 바이브 고도화 계속, 바이브 엔진 AI 도움 없이".
For each species: render the current design with a transparent background, score the object pixels with
tools/vibe_object_score.py (contrast, saturation, colour harmony, silhouette interest, detail, outline - pixel
statistics only), then try small deterministic mutations of the species' shape numbers. A mutation is kept only if
  * the generator's own QA passes (triangles, bones, clips, weights, texture mapping),
  * the score rises by at least MIN_GAIN,
  * it does not darken the interior or lose detail (vibe_object_score darkening / detailDrop guards),
  * every number stays within +-STEP_LIMIT of the hand-authored base (no drift into a different animal).
Winners are written to tools/vibe_tuned/animal.json, which tools/vibe_animal.py applies on every run.

  python3 tools/vibe_tuner.py --blender <blender> --species zoo_camel,pred_grey_wolf --trials 6
"""
import argparse
import json
import os
import random
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
try:
    import vibe_gemini  # 무료 Gemini(있으면): 종 인식 점수 + 고칠 방향. 없으면 픽셀 점수만.
except ImportError:
    vibe_gemini = None
TUNED = ROOT / "vibe_tuned" / "animal.json"
TUNED_BUILDING = ROOT / "vibe_tuned" / "building.json"
BUILDING_KEYS = ("pitch", "over", "lift")
BUILDING_SAMPLES = ("house_2", "bld_chapel", "bld_market_stalls")   # 문화권 하나의 수치가 모든 건물에 쓰이므로 세 종류 평균으로 본다
MIN_GAIN = 1.5
STEP_LIMIT = 0.25
# tunable shape numbers per body plan (colours and identity are never touched)
KEYS = {
    "quad": ["leg", "head", "snout", "ears", "girth", "muzzle", "limb", "slender", "shoulder", "neck_up", "tail_w"],
    "bird": ["beak", "leg", "neck", "span", "bill_w"],
    "hexa": ["head_r", "thorax_r", "abd_r", "stance", "antenna", "mandible", "wing_len", "leg_r"],
    "chain": ["arm_len"],
    "swim": ["hw"],
}


def plan_of(species):
    if species.startswith("insect_"):
        return "hexa"
    src = (ROOT / "vibe_animal.py").read_text()
    if f'"{species}": _quad(' in src or f'"{species}": dict(plan="quad"' in src:
        return "quad"
    if f'"{species}": _bird(' in src:
        return "bird"
    if f'"{species}": dict(plan="chain"' in src:
        return "chain"
    return "swim"


def render(blender, species, out, tune=None):
    env = dict(os.environ, VIBE_PREVIEW_ALPHA="1", VIBE_TUNE=json.dumps(tune or {}))
    r = subprocess.run([blender, "-b", "--factory-startup", "--python", str(ROOT / "vibe_animal.py"), "--", "--species", species,
                        "--out", str(out), "--preview"], capture_output=True, text=True, env=env, timeout=900)
    line = next((l for l in r.stdout.splitlines() if l.startswith("VIBE_ANIMAL=")), None)
    if not line:
        return None, None
    rep = json.loads(line.split("=", 1)[1])
    return rep, out / f"{species}.png"


def score(png, parent=None):
    cmd = [sys.executable, str(ROOT / "vibe_object_score.py"), "--png", str(png)] + (["--parent", str(parent)] if parent else [])
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
    try:
        res = json.loads(r.stdout.strip().splitlines()[-1])
        return res["results"][0] if res.get("available") else None
    except (ValueError, IndexError, KeyError):
        return None


def base_numbers(blender, species, tmp):
    """Ask the generator for the species' current numbers (the dict it actually uses) through a tiny probe."""
    probe = (
        "import sys,json;sys.argv=['x','--','--species','%s'];sys.path.insert(0,%r);"
        "import vibe_animal as v;tab={**v.SPECIES,**v.BIRDS,**v.CRUSTS,**v.QUADS,**getattr(v,'CHAINS',{}),**getattr(v,'INSECTS',{})};"
        "print('PROBE='+json.dumps({k:x for k,x in tab['%s'].items() if isinstance(x,(int,float)) and not isinstance(x,bool)}))"
    ) % (species, str(ROOT), species)
    r = subprocess.run([blender, "-b", "--factory-startup", "--python-expr", probe], capture_output=True, text=True, timeout=300)
    line = next((l for l in r.stdout.splitlines() if l.startswith("PROBE=")), None)
    return json.loads(line[6:]) if line else {}


def transfer_from(tuned, species, plan, base, keys):
    """같은 몸 구조(plan)에서 점수가 오른 종 가운데 원래 수치가 가장 비슷한 종의 상대 변화를 빌려 온다."""
    best, dist = None, 0.35   # 평균 상대 차이 35% 넘으면 비슷하지 않다고 본다
    for other, row in tuned.items():
        if other == species or row.get("plan") != plan or not row.get("params") or not row.get("base"):
            continue
        hist = row.get("history") or []
        if not hist or hist[-1].get("after", 0) <= hist[0].get("before", 0):
            continue
        shared = [k for k in keys if row["base"].get(k)]
        if len(shared) < 3:
            continue
        d = sum(abs(base[k] - row["base"][k]) / abs(row["base"][k]) for k in shared) / len(shared)
        if d < dist:
            best, dist = row, d
    if not best:
        return None
    out = {}
    for k, v in best["params"].items():
        if k in keys and best["base"].get(k):
            r = min(max(v / best["base"][k], 1 - STEP_LIMIT), 1 + STEP_LIMIT)
            out[k] = round(base[k] * r, 4)
    return out or None


def tune_buildings(a):
    """문화권(group)별 지붕 경사·처마 길이·들림을 세 종류 건물 평균 픽셀 점수로 조정한다(AI 없음, 같은 가드)."""
    tuned = json.loads(TUNED_BUILDING.read_text()) if TUNED_BUILDING.exists() else {}
    probe = ("import sys,json,os;os.environ['VIBE_TUNE_BASE']='1';sys.argv=['x'];sys.path.insert(0,%r);"
             "import vibe_town_building as b;print('PROBE='+json.dumps({g:{k:s[k] for k in %r if isinstance(s.get(k),(int,float))} for g,s in b.STYLE.items()}))"
             ) % (str(ROOT), BUILDING_KEYS)
    r = subprocess.run([a.blender, "-b", "--factory-startup", "--python-expr", probe], capture_output=True, text=True, timeout=300)
    line = next((l for l in r.stdout.splitlines() if l.startswith("PROBE=")), None)
    if not line:
        print("VIBE_TUNER=" + json.dumps([{"generator": "building", "result": "PROBE_FAILED"}]))
        return
    bases = json.loads(line[6:])
    groups = [g for g in (a.species.split(",") if a.species else sorted(bases)) if g in bases]
    if a.auto:
        import datetime
        day = datetime.date.today().toordinal()
        pool = sorted(bases)
        groups = [pool[(day * a.auto + i) % len(pool)] for i in range(min(a.auto, len(pool)))]

    def shot(group, params, out):
        scores, pngs = [], []
        for kind in BUILDING_SAMPLES:
            env = dict(os.environ, VIBE_PREVIEW_ALPHA="1", VIBE_TUNE=json.dumps({group: params}))
            r = subprocess.run([a.blender, "-b", "--factory-startup", "--python", str(ROOT / "vibe_town_building.py"), "--",
                                "--asset", f"{group}_{kind}", "--out", str(out), "--preview"], capture_output=True, text=True,
                               env=env, timeout=900)
            line = next((l for l in r.stdout.splitlines() if l.startswith("VIBE_TOWN=")), None)
            png = out / f"{group}_{kind}.png"
            if not line or json.loads(line.split("=", 1)[1]).get("problems") or not png.exists():
                return None, None
            pngs.append(png)
        return pngs, None

    summary = []
    for group in groups:
        base = bases[group]
        keys = [k for k in BUILDING_KEYS if base.get(k)]
        if not keys:
            summary.append({"generator": "building", "group": group, "result": "NO_TUNABLE"})
            continue
        with tempfile.TemporaryDirectory() as td:
            td = Path(td)
            current = dict(tuned.get(group, {}).get("params", {}))
            pngs, _ = shot(group, current, td / "base")
            res0 = [score(p) for p in pngs] if pngs else []
            if not res0 or any(not x or x.get("empty") for x in res0):
                summary.append({"generator": "building", "group": group, "result": "BASE_FAILED"})
                continue
            start = best_score = round(sum(x["score"] for x in res0) / len(res0), 1)
            best_params, best_pngs = current, pngs
            rng = random.Random(f"building:{group}:{tuned.get(group, {}).get('round', 0)}")
            for t in range(a.trials):
                trial = dict(best_params)
                for k in rng.sample(keys, k=min(len(keys), 1 + (t % 2))):
                    val = trial.get(k, base[k]) * (1 + rng.choice((-1, 1)) * rng.uniform(0.06, 0.15))
                    lo, hi = base[k] * (1 - STEP_LIMIT), base[k] * (1 + STEP_LIMIT)
                    trial[k] = round(min(max(val, min(lo, hi)), max(lo, hi)), 4)
                tp, _ = shot(group, trial, td / f"t{t}")
                if not tp:
                    continue
                res = [score(p, q) for p, q in zip(tp, best_pngs)]
                if any(not x or x.get("empty") for x in res):
                    continue
                avg = sum(x["score"] for x in res) / len(res)
                if (avg >= best_score + MIN_GAIN and all(x.get("darkening", 0) < 0.15 and x.get("detailDrop", 0) < 0.08 for x in res)):
                    best_score, best_params, best_pngs = round(avg, 1), trial, tp
            culture = None
            if a.gemini and vibe_gemini and vibe_gemini.available() and best_params != current:
                # [문화 정체성 확인] 바뀐 안이 원래보다 그 문화권 건축으로 덜 읽히면(0.5점 넘게 하락) 되돌린다.
                c0 = vibe_gemini.review_culture(str(pngs[0]), group)
                c1 = vibe_gemini.review_culture(str(best_pngs[0]), group)
                culture = {"before": (c0 or {}).get("score"), "after": (c1 or {}).get("score"), "issues": (c1 or {}).get("issues", [])}
                if c0 and c1 and c1["score"] < c0["score"] - 0.5:
                    best_score, best_params = start, current
                    culture["reverted"] = True
            prev = tuned.get(group, {})
            tuned[group] = {"params": best_params, "score": best_score, "round": prev.get("round", 0) + 1,
                            "culture": culture or prev.get("culture"),
                            "samples": list(BUILDING_SAMPLES),
                            "history": (prev.get("history", []) + [{"before": start, "after": best_score}])[-10:]}
            summary.append({"generator": "building", "group": group, "before": start, "after": best_score,
                            "gain": round(best_score - start, 1), "params": best_params})
    TUNED_BUILDING.parent.mkdir(parents=True, exist_ok=True)
    TUNED_BUILDING.write_text(json.dumps(tuned, ensure_ascii=False, indent=1, sort_keys=True) + "\n")
    print("VIBE_TUNER=" + json.dumps(summary, ensure_ascii=False))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--blender", required=True)
    ap.add_argument("--species", default="")
    ap.add_argument("--auto", type=int, default=0, help="생성기 표에서 날짜 순환으로 N종 자동 선택")
    ap.add_argument("--trials", type=int, default=6)
    ap.add_argument("--gemini", action="store_true", help="무료 Gemini 인식 점수·방향 사용(키 없으면 자동 생략)")
    ap.add_argument("--generator", choices=("animal", "building"), default="animal")
    a = ap.parse_args()
    if a.generator == "building":
        return tune_buildings(a)
    tuned = json.loads(TUNED.read_text()) if TUNED.exists() else {}
    if a.auto:
        import datetime
        import re as _re
        pool = sorted(set(_re.findall(r'^\s{4}"((?:zoo|am|pac|pred|insect)_[a-z0-9_]+)": (?:_quad|_bird|_insect|dict)\(',
                                       (ROOT / "vibe_animal.py").read_text(), _re.M)))
        day = datetime.date.today().toordinal()
        a.species = ",".join(pool[(day * a.auto + i) % len(pool)] for i in range(min(a.auto, len(pool))))
    summary = []
    for species in [s for s in a.species.split(",") if s]:
        with tempfile.TemporaryDirectory() as td:
            td = Path(td)
            base = base_numbers(a.blender, species, td)
            current = dict(tuned.get(species, {}).get("params", {}))
            rep, png = render(a.blender, species, td / "base", current)
            if not rep or rep.get("problems") or not png.exists():
                summary.append({"species": species, "result": "BASE_FAILED"})
                continue
            best = score(png)
            if not best or best.get("empty"):
                summary.append({"species": species, "result": "SCORE_UNAVAILABLE"})
                continue
            best_score, best_params, best_png = best["score"], current, png
            keys = [k for k in KEYS[plan_of(species)] if k in base and base[k]]
            rng = random.Random(f"{species}:{tuned.get(species, {}).get('round', 0)}")
            # [실패 기억] 지난 회차에 점수를 못 올린 (수치, 방향)은 반대 방향으로 시도한다.
            tabu = {(x[0], x[1]) for x in tuned.get(species, {}).get("tabu", [])}
            failed = []
            # [비슷한 종 전이] 아직 튜닝 안 된 종은 같은 몸 구조에서 점수가 오른 종의 상대 변화(비율)를 첫 시도로 쓴다.
            donor = None if current else transfer_from(tuned, species, plan_of(species), base, keys)
            identity = rep.get("scientific") or species
            gem0 = vibe_gemini.review_creature(str(png), identity, keys) if (a.gemini and vibe_gemini) else None
            hints = {h["key"]: (1 if h["direction"] == "up" else -1) for h in (gem0 or {}).get("suggest", [])}
            for t in range(a.trials):
                trial = dict(best_params)
                if t == 0 and donor:
                    picks, trial = [], {**trial, **donor}
                # 첫 시도들은 Gemini가 짚은 방향부터(있으면), 나머지는 무작위 탐색
                elif hints and t < 2:
                    picks = list(hints)[: 2 + (t % 2)]
                else:
                    picks = rng.sample(keys, k=min(len(keys), 2 + (t % 2)))
                signs = {}
                for k in picks:
                    cur = trial.get(k, base[k])
                    sign = hints.get(k) if (hints and t < 2) else rng.choice((-1, 1))
                    if (k, sign) in tabu:
                        sign = -sign
                    signs[k] = sign
                    val = cur * (1 + sign * rng.uniform(0.06, 0.15))
                    lo, hi = base[k] * (1 - STEP_LIMIT), base[k] * (1 + STEP_LIMIT)
                    trial[k] = round(min(max(val, min(lo, hi)), max(lo, hi)), 4)
                rep, tpng = render(a.blender, species, td / f"t{t}", trial)
                if not rep or rep.get("problems") or not tpng.exists():
                    failed += [[k, v] for k, v in signs.items()]
                    continue
                res = score(tpng, best_png)
                if (res and not res.get("empty") and res["score"] >= best_score + MIN_GAIN
                        and res.get("darkening", 0) < 0.15 and res.get("detailDrop", 0) < 0.08):
                    best_score, best_params, best_png = res["score"], trial, tpng
                else:
                    failed += [[k, v] for k, v in signs.items()]
            prev = tuned.get(species, {})
            gem1 = None
            if gem0 and best_params != current:   # 바뀐 안을 Gemini 인식 점수로 한 번 더 확인(떨어지면 되돌림)
                gem1 = vibe_gemini.review_creature(str(best_png), identity, keys)
                if gem1 and gem1["score"] < gem0["score"] - 0.5:
                    best_score, best_params = best["score"], current
            gain = round(best_score - best["score"], 1)
            tuned[species] = {"params": best_params, "score": best_score, "round": prev.get("round", 0) + 1,
                              "plan": plan_of(species), "base": {k: base[k] for k in keys},
                              "tabu": (prev.get("tabu", []) + failed)[-12:], "donor": donor and sorted(donor),
                              "gemini": {"before": (gem0 or {}).get("score"), "after": (gem1 or gem0 or {}).get("score"),
                                         "issues": (gem1 or gem0 or {}).get("issues", [])} if gem0 else prev.get("gemini"),
                              "history": (prev.get("history", []) + [{"before": best["score"], "after": best_score}])[-10:]}
            summary.append({"species": species, "before": best["score"], "after": best_score, "gain": gain,
                            "changed": sorted(set(best_params) - set(current)) if gain else []})
    TUNED.parent.mkdir(parents=True, exist_ok=True)
    TUNED.write_text(json.dumps(tuned, ensure_ascii=False, indent=1, sort_keys=True) + "\n")
    print("VIBE_TUNER=" + json.dumps(summary, ensure_ascii=False))


if __name__ == "__main__":
    main()
