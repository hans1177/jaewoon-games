"""Vibe asset revisions: generators keep improving registered assets without a human.

Owner 2026-12-22: "자동 제작·등록·게임 자동 연결 이후 가공하면서 계속 업데이트 가능하게 (복장·헤어·악세 포함)".

  1. Each generator has a version below. Raise it whenever a generator change should reach assets that are already in game.
  2. Stages stamp `generatorVersion` into every proof/manifest row.
  3. When a key is already registered from an older generator version, the stage writes the new model as <name>_r2 .. _r9
     (never overwriting: the old id stays, rollback = drop the revision key).
  4. AssetLoader puts the newest registered revision on the shelf under the plain name, so every game lookup picks it up.
  5. `python3 tools/vibe_revision.py` lists outdated registered vibe assets; the autofill router dispatches them in batches.
"""
import json
import re
import sys
from pathlib import Path

GAME = Path("roblox-games/mare-essentia")
GENERATOR_VERSIONS = {
    "tools/vibe_town_prop.py": 1, "tools/vibe_town_stall.py": 1, "tools/vibe_town_plaza.py": 1,
    "tools/vibe_town_building.py": 1, "tools/vibe_town_landmark.py": 1,
    "tools/vibe_animal.py": 2,          # 2 = 네발 근육·발굽·입체 눈(2026-12-22 디테일)
    "tools/vibe_ship_refit_kit.py": 1, "tools/vibe_ship_cannon.py": 1, "tools/vibe_field_backdrop.py": 1,
    "tools/vibe_wardrobe.py": 1, "tools/vibe_refine.py": 1,
}
REV = re.compile(r"^(.+)_r([2-9])$")


def version_of(script):
    return GENERATOR_VERSIONS.get(script, 1)


def split(name):
    m = REV.match(name)
    return (m.group(1), int(m.group(2))) if m else (name, 1)


def proofs(dirname):
    d = GAME / "assets" / dirname
    for p in sorted(d.glob("*.glb.license.json")):
        try:
            yield p.name[:-len(".glb.license.json")], json.loads(p.read_text())
        except (OSError, ValueError):
            continue


def latest(dirname, base):
    """Highest revision number on disk for base (1 = only the original)."""
    best = 0
    for name, _ in proofs(dirname):
        b, n = split(name)
        if b == base:
            best = max(best, n)
    return best


def target_name(dirname, name, script, registry):
    """Name a stage should write for this generator output, or None when nothing new is needed."""
    group = {"town": "Town", "monsters": "Monsters", "naval": "Naval", "terrain": "Terrain", "people": "People"}[dirname]
    have = latest(dirname, name)
    if have == 0 and f"{group}/{name}" not in registry:
        return name                       # first production
    newest = name if have <= 1 else f"{name}_r{have}"
    try:
        proof = json.loads((GAME / "assets" / dirname / (newest + ".glb.license.json")).read_text())
    except (OSError, ValueError):
        return None                       # registered from another source (owner original etc.): never replace
    if proof.get("sourceScript") != script or int(proof.get("generatorVersion", 1)) >= version_of(script):
        return None
    if have >= 9:
        return None
    return f"{name}_r{max(have, 1) + 1}"


def outdated():
    rows = []
    for dirname in ("town", "monsters", "naval", "terrain"):
        seen = {}
        for name, proof in proofs(dirname):
            base, n = split(name)
            if n >= seen.get(base, (0, None))[0]:
                seen[base] = (n, proof)
        for base, (n, proof) in seen.items():
            script = proof.get("sourceScript", "")
            if script in GENERATOR_VERSIONS and int(proof.get("generatorVersion", 1)) < version_of(script):
                rows.append({"dir": dirname, "name": base, "script": script, "have": int(proof.get("generatorVersion", 1)),
                             "want": version_of(script)})
    return rows


if __name__ == "__main__":
    rows = outdated()
    print(json.dumps({"outdated": len(rows), "items": rows[: int(sys.argv[1]) if len(sys.argv) > 1 else 50]}, ensure_ascii=False))
