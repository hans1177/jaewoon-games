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


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--blender", required=True)
    ap.add_argument("--species", default="")
    ap.add_argument("--auto", type=int, default=0, help="생성기 표에서 날짜 순환으로 N종 자동 선택")
    ap.add_argument("--trials", type=int, default=6)
    ap.add_argument("--gemini", action="store_true", help="무료 Gemini 인식 점수·방향 사용(키 없으면 자동 생략)")
    a = ap.parse_args()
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
            identity = rep.get("scientific") or species
            gem0 = vibe_gemini.review_creature(str(png), identity, keys) if (a.gemini and vibe_gemini) else None
            hints = {h["key"]: (1 if h["direction"] == "up" else -1) for h in (gem0 or {}).get("suggest", [])}
            for t in range(a.trials):
                trial = dict(best_params)
                # 첫 시도들은 Gemini가 짚은 방향부터(있으면), 나머지는 무작위 탐색
                picks = list(hints)[: 2 + (t % 2)] if hints and t < 2 else rng.sample(keys, k=min(len(keys), 2 + (t % 2)))
                for k in picks:
                    cur = trial.get(k, base[k])
                    sign = hints.get(k) if (hints and t < 2) else rng.choice((-1, 1))
                    val = cur * (1 + sign * rng.uniform(0.06, 0.15))
                    lo, hi = base[k] * (1 - STEP_LIMIT), base[k] * (1 + STEP_LIMIT)
                    trial[k] = round(min(max(val, min(lo, hi)), max(lo, hi)), 4)
                rep, tpng = render(a.blender, species, td / f"t{t}", trial)
                if not rep or rep.get("problems") or not tpng.exists():
                    continue
                res = score(tpng, best_png)
                if (res and not res.get("empty") and res["score"] >= best_score + MIN_GAIN
                        and res.get("darkening", 0) < 0.15 and res.get("detailDrop", 0) < 0.08):
                    best_score, best_params, best_png = res["score"], trial, tpng
            prev = tuned.get(species, {})
            gem1 = None
            if gem0 and best_params != current:   # 바뀐 안을 Gemini 인식 점수로 한 번 더 확인(떨어지면 되돌림)
                gem1 = vibe_gemini.review_creature(str(best_png), identity, keys)
                if gem1 and gem1["score"] < gem0["score"] - 0.5:
                    best_score, best_params = best["score"], current
            gain = round(best_score - best["score"], 1)
            tuned[species] = {"params": best_params, "score": best_score, "round": prev.get("round", 0) + 1,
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
