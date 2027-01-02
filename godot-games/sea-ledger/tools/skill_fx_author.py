#!/usr/bin/env python3
"""Generate a compact Godot-native semantic VFX catalog, without paid tools/assets.

Default: python tools/skill_fx_author.py
Custom: python tools/skill_fx_author.py --source author.json --output data/skill_fx_presets.json
The source is a JSON map of named presets in the format described by DEFAULT.
Only approved visual-only shapes are accepted; this cannot create or grant skills.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path

DEFAULT = {
    "plant_success": {
        "event": "work.plant.contact",
        "min_quality": 0.6, "perfect_quality": 1.0,
        "duration": 0.78, "reduced_duration": 0.32,
        "range": 0.46, "rise": 0.44,
        "layers": [
            {"shape": "leaf", "count": {"minimum": 3, "mobile": 5, "desktop": 8},
             "perfect_extra": {"minimum": 0, "mobile": 1, "desktop": 2},
             "reduced_count": 2, "scale": [0.060, 0.105], "rise_factor": 0.85, "drift_factor": 1.0, "colors": ["#90b769", "#b7cb82", "#668e54"],
             "perfect_only": False},
            {"shape": "sliver", "count": {"minimum": 0, "mobile": 2, "desktop": 3},
             "perfect_extra": {"minimum": 0, "mobile": 0, "desktop": 1},
             "reduced_count": 0, "scale": [0.055, 0.090], "rise_factor": 1.55, "drift_factor": 0.75, "colors": ["#edc477", "#f5dfa1"],
             "perfect_only": True},
        ],
    },
    "watering_success": {
        "event": "work.tend.contact", "min_quality": 0.6, "perfect_quality": 1.0,
        "duration": 0.68, "reduced_duration": 0.30, "range": 0.25, "rise": 0.33,
        "layers": [
            {"shape": "drop", "motion": "fall",
             "count": {"minimum": 3, "mobile": 5, "desktop": 8},
             "perfect_extra": {"minimum": 0, "mobile": 1, "desktop": 2},
             "reduced_count": 2, "scale": [0.045, 0.085],
             "rise_factor": 1.0, "drift_factor": 0.75, "mobile_scale": 1.35, "minimum_scale": 1.45,
             "colors": ["#87c6d8", "#c0e2e7", "#6eabc4"], "perfect_only": False},
            {"shape": "foam", "motion": "skim",
             "count": {"minimum": 0, "mobile": 1, "desktop": 2},
             "perfect_extra": {"minimum": 0, "mobile": 0, "desktop": 0},
             "reduced_count": 0, "scale": [0.038, 0.065],
             "rise_factor": 0.15, "drift_factor": 0.65, "mobile_scale": 1.3, "minimum_scale": 1.4,
             "colors": ["#d4e8de", "#a4ced0"], "perfect_only": True},
        ],
    },
    "net_haul_success": {
        "event": "fish.net.haul", "min_quality": 0.5, "perfect_quality": 1.0,
        "duration": 0.78, "reduced_duration": 0.32, "range": 0.95, "rise": 0.76,
        "layers": [
            {"shape": "drop", "motion": "splash",
             "count": {"minimum": 3, "mobile": 6, "desktop": 10},
             "perfect_extra": {"minimum": 0, "mobile": 1, "desktop": 2},
             "reduced_count": 2, "scale": [0.09, 0.18],
             "rise_factor": 1.0, "drift_factor": 0.86, "mobile_scale": 1.40, "minimum_scale": 1.50,
             "colors": ["#d5eced", "#90c3d4", "#b8e2e4"], "perfect_only": False},
            {"shape": "foam", "motion": "skim",
             "count": {"minimum": 1, "mobile": 2, "desktop": 4},
             "perfect_extra": {"minimum": 0, "mobile": 0, "desktop": 1},
             "reduced_count": 1, "scale": [0.10, 0.22],
             "rise_factor": 0.12, "drift_factor": 1.0, "mobile_scale": 1.35, "minimum_scale": 1.45,
             "colors": ["#e1eeea", "#a8cdd5", "#f0eee0"], "perfect_only": False},
        ],
    },
    "loom_row_success": {
        "event": "work.loom.reed_contact", "min_quality": 0.6, "perfect_quality": 1.0,
        "duration": 0.56, "reduced_duration": 0.27, "range": 0.42, "rise": 0.075,
        "layers": [
            {"shape": "thread", "motion": "sweep",
             "count": {"minimum": 2, "mobile": 4, "desktop": 6},
             "perfect_extra": {"minimum": 0, "mobile": 1, "desktop": 2},
             "reduced_count": 2, "scale": [0.080, 0.16],
             "rise_factor": 0.85, "drift_factor": 1.0, "tint_mix": 0.70,
             "mobile_scale": 1.25, "minimum_scale": 1.35,
             "colors": ["#e4d3a4", "#f5edcf", "#cabb98"], "perfect_only": False},
            {"shape": "sliver", "motion": "sweep",
             "count": {"minimum": 0, "mobile": 1, "desktop": 2},
             "perfect_extra": {"minimum": 0, "mobile": 0, "desktop": 0},
             "reduced_count": 0, "scale": [0.040, 0.065],
             "rise_factor": 1.2, "drift_factor": 0.7,
             "colors": ["#e4bd79", "#f1d49e"], "perfect_only": True},
        ],
    },
    "orchard_ripe_catch": {
        "event": "work.orchard.ripe_basket_contact", "min_quality": 1.0, "perfect_quality": 1.0,
        "duration": 0.52, "reduced_duration": 0.27, "range": 0.24, "rise": 0.18,
        "layers": [
            {"shape": "chaff", "motion": "settle",
             "count": {"minimum": 2, "mobile": 4, "desktop": 6},
             "perfect_extra": {"minimum": 0, "mobile": 0, "desktop": 0},
             "reduced_count": 1, "scale": [0.055, 0.09],
             "rise_factor": 1.0, "drift_factor": 1.0,
             "mobile_scale": 1.3, "minimum_scale": 1.4,
             "colors": ["#ccb07b", "#b99a63", "#ecd3a0"], "perfect_only": False},
        ],
    },
}

def number(v, lo, hi):
    if isinstance(v, bool) or not isinstance(v, (int, float)) or not (lo <= v <= hi):
        raise ValueError(f"out-of-range number {v!r} ({lo}..{hi})")
    return v

def compile_catalog(source):
    if not isinstance(source, dict) or not source or len(source) > 32:
        raise ValueError("expected 1..32 named presets")
    import re
    result = {}
    for key, p in sorted(source.items()):
        if not re.fullmatch(r"[a-z][a-z0-9_]{1,48}", key):
            raise ValueError(f"invalid preset name {key}")
        if not re.fullmatch(r"[a-z][a-z0-9_.]{1,63}", p["event"]):
            raise ValueError(f"invalid semantic event {p['event']}")
        q = number(p["min_quality"], 0, 1)
        number(p["perfect_quality"], q, 1)
        number(p["duration"], .15, 2)
        number(p["reduced_duration"], .1, p["duration"])
        number(p["range"], 0, 2)
        number(p["rise"], 0, 2)
        if not 1 <= len(p["layers"]) <= 4:
            raise ValueError("expected 1..4 layers")
        counts = {tier: 0 for tier in ("minimum", "mobile", "desktop")}
        reduced = 0
        for layer in p["layers"]:
            if layer["shape"] not in {"leaf", "sliver", "drop", "foam", "thread", "chaff"}:
                raise ValueError("unsupported authored shape")
            if layer.get("motion", "drift") not in {"drift", "fall", "splash", "skim", "sweep", "settle"}:
                raise ValueError("unsupported authored motion")
            if not isinstance(layer["perfect_only"], bool):
                raise ValueError("perfect_only must be boolean")
            for tier in counts:
                for field in ("count", "perfect_extra"):
                    n = number(layer[field][tier], 0, 24)
                    if not isinstance(n, int):
                        raise ValueError("particle count must be an integer")
                    counts[tier] += n
            n = number(layer["reduced_count"], 0, 4)
            if not isinstance(n, int):
                raise ValueError("reduced_count must be an integer")
            reduced += n
            a, b = layer["scale"]; number(a, .01, .35); number(b, a, .35)
            number(layer.get("rise_factor", 1), .1, 2); number(layer.get("drift_factor", 1), .1, 2)
            number(layer.get("mobile_scale", 1), .5, 1.5); number(layer.get("minimum_scale", 1), .5, 1.5)
            number(layer.get("tint_mix", 0), 0, 1)
            if not 1 <= len(layer["colors"]) <= 8 or any(not re.fullmatch(r"#[0-9a-fA-F]{6}", c) for c in layer["colors"]):
                raise ValueError("colors must be 1..8 RGB hex values")
        if counts["minimum"] > 6 or counts["mobile"] > 12 or counts["desktop"] > 24 or reduced > 4:
            raise ValueError("preset exceeds visual-only device budget")
        result[key] = p
    return {"schema": 1, "presets": result}

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--source", type=Path, help="optional JSON authoring source")
    ap.add_argument("--output", type=Path, default=Path(__file__).resolve().parents[1] / "data" / "skill_fx_presets.json")
    ap.add_argument("--list", action="store_true", help="list built-in semantic presets without writing")
    args = ap.parse_args()
    if args.list:
        print("\n".join(f"{key}: {p['event']}" for key, p in DEFAULT.items()))
        return
    source = json.loads(args.source.read_text(encoding="utf-8")) if args.source else DEFAULT
    result = compile_catalog(source)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(f"Generated {len(result['presets'])} visual preset(s): {args.output}")
if __name__ == "__main__":
    main()
