"""Print up to two missing ordinary authored Vibe Animal IDs (read-only)."""
import ast
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = Path("roblox-games/mare-essentia")
KEY = re.compile(r"(?:zoo|am|pac)_[a-z0-9_]+")
MODEL = re.compile(r"((?:zoo|am|pac)_[a-z0-9_]+)\.glb(?:\.license\.json)?$", re.I)
LIMIT = 2


def read_json(root, rel):
    return json.loads((root / rel).read_text(encoding="utf-8"))


def ids(paths):
    for path in paths:
        name = str(path).lower().rsplit("/", 1)[-1]
        m = MODEL.fullmatch(name)
        if m:
            yield m[1]
        elif KEY.fullmatch(name):
            yield name


def curated_ids(stager, generator):
    curated = next((ast.literal_eval(n.value) for n in ast.parse(stager).body
                   if isinstance(n, ast.Assign)
                   and any(isinstance(t, ast.Name) and t.id == "NAMES" for t in n.targets)), {})
    declared = {k.value for n in ast.walk(ast.parse(generator)) if isinstance(n, ast.Dict)
                for k in n.keys if isinstance(k, ast.Constant) and isinstance(k.value, str)}
    return {k for k in curated if KEY.fullmatch(k) and k in declared}


def select(root, tracked):
    curated = curated_ids((root / "tools/vibe_animal_stage.py").read_text(encoding="utf-8"),
                          (root / "tools/vibe_animal.py").read_text(encoding="utf-8"))
    registry = read_json(root, GAME / "assets-registered.json")["assets"]
    owner = (root / GAME / "docs/ASSET_MANAGEMENT.md").read_text(encoding="utf-8")
    owner_static = re.findall(r"(?m)^- \x60(Animals/[a-z0-9_-]+)\x60 \x60[0-9a-f]{64}\x60", owner)
    state = read_json(root, GAME / "assets/dropbox-imported.json")["files"]
    wanted = read_json(root, GAME / "assets-wanted.json")
    safety = read_json(root, Path("company-learning/platform-release-roadmap.json"))
    excluded_policy = safety["livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]["blockedAssets"]
    excluded = {sid for key in registry if key.startswith("Animals/") for sid in ids([key])}
    excluded.update(ids(owner_static))
    excluded.update(ids(p for p in tracked if any(f"/assets/{folder}/" in p for folder in (
        "animals", "inbox/Animals", "inbox-hold/Animals"))))
    # Pending, private, rejected and old exact same-key Dropbox evidence all hold that key.
    for path, row in state.items():
        if "/animals/" in path.lower() or row.get("kind") == "Animals":
            excluded.update(ids((path, row.get("file", ""))))
    excluded.update(ids(wanted["inboxWaiting"]))
    source_practice = wanted["animalSourcePractice"]
    for record in (*source_practice["candidates"], *source_practice["rejected"]):
        excluded.update(ids([record.get("name", ""), *record.get("targets", [])]))
    for record in excluded_policy:
        excluded.update(ids(record.get("sourcePaths", []) + record.get("assetKeys", [])))
    for directory in ("animals", "inbox/Animals", "inbox-hold/Animals"):
        asset_dir = root / GAME / "assets" / directory
        excluded.update(ids(p.name for p in asset_dir.glob("*.glb*")))
        manifest_path = GAME / "assets" / directory / "vibe-animal-manifest.json"
        if (root / manifest_path).exists():
            excluded.update(ids(row["file"] for row in read_json(root, manifest_path)["files"]))
    return sorted(curated - excluded)[:LIMIT]


def main():
    listed = subprocess.check_output(["git", "-C", str(ROOT), "ls-files", "-z", "--",
                                      str(GAME / "assets")]).decode().split("\0")
    print(",".join(select(ROOT, listed)))


if __name__ == "__main__":
    main()
