#!/usr/bin/env python3
"""Discover currently reachable port-folk outfits for the existing Vibe batch.

Source only; no new placement, images, geometry, paid service, material write,
or adoption. Exact committed routing, existing maker, and common batch identity
are mandatory. No arbitrary design filename or unapproved image implies a role.
"""
from __future__ import annotations

import hashlib
import json
import re
import subprocess
from pathlib import Path

PREFIX = "godot-games/sea-ledger/"
FOLK = "scripts/port_folk.gd"
HUMAN = "scripts/human.gd"
MAKER = "tools/people/active_garment_female_sailor.py"
TEXTILES = {"linen", "leather", "satin", "wool", "velvet"}
SCHEMA = "sea-ledger-godot-vibe-job-v1"
TOKEN = re.compile(r"^[a-z0-9_]+$")


def block(text: str, marker: str) -> str:
    if text.count(marker) != 1:
        raise ValueError("unrecognized runtime route: " + marker)
    start = text.index(marker) + len(marker) - 1
    depth = 0
    quote = False
    escaped = False
    for i in range(start, len(text)):
        ch = text[i]
        if quote:
            if escaped:
                escaped = False
            elif ch == "\\":
                escaped = True
            elif ch == '"':
                quote = False
        elif ch == '"':
            quote = True
        elif ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
    raise ValueError("unterminated runtime route")


def extract_roles(folk):
    # Match current real reachability semantics, not just outfit names in a list:
    # work-specific attire is male only; guard and cleric are male only.
    anchors = (
        'var sex := "f" if rng.randf() < 0.42 and job not in ["guard", "cleric"] else "m"',
        'var kit: Array = w[sex]',
        'and w.has("rich_" + sex): kit = w["rich_" + sex]',
        'if sex == "m" and w.get("jobs", {}).has(job): kit = [w.jobs[job]]',
        'if job == "guard": kit = [w.guard]',
        'l.outfit = q[0]',
    )
    if any(folk.count(a) != 1 for a in anchors):
        raise ValueError("port folk runtime selection changed; no inferred jobs")
    wear = json.loads(block(folk, "const WEAR := {"))
    roles = {}
    def add(sex, row, origin):
        if (not isinstance(row, list) or len(row) != 3 or
                not isinstance(row[0], str) or not TOKEN.fullmatch(row[0]) or
                not isinstance(row[1], list) or not all(isinstance(x, str) for x in row[1]) or
                not isinstance(row[2], str)):
            raise ValueError("unrecognized current wardrobe row")
        roles.setdefault((sex, row[0]), set()).add(origin)
    for region, data in wear.items():
        if not TOKEN.fullmatch(region):
            raise ValueError("unknown region key")
        for sex in ("m", "f"):
            for field in (sex, "rich_" + sex):
                for garment in data.get(field, []):
                    add(sex, garment, region + ":" + field)
        if "guard" in data:
            add("m", data["guard"], region + ":guard")
        for job, garment in data.get("jobs", {}).items():
            add("m", garment, region + ":job:" + job)
    # Cleric and player/customization settings intentionally have separate
    # dynamic routes; this narrow discovery never invents their exact usage.
    return roles


def inspect_role(human, sex, outfit):
    cloth = block(human, "const CLOTH := {")
    item = re.search(r'^\s*"' + re.escape(outfit) + r'": \{([^{}]*)\}', cloth, re.M)
    if not item:
        return [], ["UNKNOWN_CURRENT_HUMAN_CLOTH_ROUTE"]
    fields = re.compile(r'\s*"([a-z0-9_]+)"\s*:\s*(?:\["([a-z0-9_:]+)",\s*Color\([^()]+\),\s*([0-9.]+)\]|"([a-z]+)")\s*(?:,|$)')
    txt = item[1]
    pos = 0
    parts = {}
    while pos < len(txt):
        m = fields.match(txt, pos)
        if not m:
            return [], ["UNSUPPORTED_CURRENT_MATERIAL_DECLARATION"]
        pos = m.end()
        part, kind, _, metal = m.groups()
        if part in parts:
            raise ValueError("duplicate garment declaration")
        parts[part] = kind if kind else metal
    if any(kind.startswith("art:") for kind in parts.values()):
        return [], ["HOLD_EXISTING_AUTHORED_ART_WARDROBE"]
    marker = "const ACTIVE_GARMENT_BAKES_F := {" if sex == "f" else "const ACTIVE_GARMENT_BAKES := {"
    existing = set(re.findall(r'"([a-z0-9_:]+)"\s*:\s*\[', block(human, marker)))
    if not existing:
        raise ValueError("unrecognized current material binding")
    scoped = set()
    if "const VIBE_OUTFIT_ADOPTION_BAKES := {" in human:
        scoped = set(re.findall(r'"([a-z0-9_:]+)"\s*:\s*\[', block(human, "const VIBE_OUTFIT_ADOPTION_BAKES := {")))
    # Direct declared piece gap is a *preflight* only. The existing maker
    # remains authoritative for dynamic shirt/loose/hose slot mapping and UV,
    # and existing adoption rules remain authoritative for candidate routing.
    gaps = sorted(part + ":" + kind for part, kind in parts.items()
                  if kind in TEXTILES and not part.endswith("_skirt")
                  and part + ":" + kind not in existing
                  and sex + ":" + outfit + ":" + part + ":" + kind not in scoped)
    return gaps, [] if gaps else ["NO_DIRECT_ELIGIBLE_MISSING_TEXTILE_ROUTE"]


def plans_from_sources(human, folk, schema=SCHEMA):
    if schema != SCHEMA:
        raise ValueError("existing Godot native batch job schema required")
    roles = extract_roles(folk)
    rows = []
    for (sex, outfit), origins in sorted(roles.items()):
        gaps, reasons = inspect_role(human, sex, outfit)
        row = {"sex": sex, "outfit": outfit, "active_origins": sorted(origins),
               "direct_missing_textile_preflight": gaps,
               "status": "CANDIDATE_JOB_AVAILABLE" if gaps else "KEEP_OR_HOLD",
               "reasons": reasons}
        if gaps:
            row["job"] = {"schema": schema, "platform": "godot",
                          "kind": "active_outfit", "sex": sex, "outfit": outfit}
        rows.append(row)
    return rows


def committed_text(root, game, commit, rel):
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise ValueError("exact Git commit required")
    p = game / rel
    if p.is_symlink() or not p.resolve().is_relative_to(game.resolve()):
        raise ValueError("nonregular source path")
    raw = p.read_bytes()
    git = lambda *a: subprocess.check_output(["git", "-C", str(root), *a], text=True).strip()
    expected = git("rev-parse", commit + ":" + PREFIX + rel)
    observed = hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()
    if observed != expected:
        raise ValueError("working source differs from exact committed route: " + rel)
    return raw.decode("utf-8"), observed


def discover(root: Path, source_commit: str, schema: str = SCHEMA):
    """Return candidate intents for the *existing* batch, not trusted artifacts.

    Caller applies ordinary batch.job_key()/history dedup and existing stage
    receipt and adoption review. Do not enqueue from an arbitrary filename.
    """
    game = root / "godot-games" / "sea-ledger"
    human, h = committed_text(root, game, source_commit, HUMAN)
    folk, f = committed_text(root, game, source_commit, FOLK)
    maker, m = committed_text(root, game, source_commit, MAKER)
    if "--outfit" not in maker or "HOLD_OVERLAPPING_UV_KEEP_ORIGINAL" not in maker:
        raise ValueError("existing scoped native outfit maker unavailable")
    return {"schema": "sea-ledger-active-port-outfit-intents-v1",
            "source_commit": source_commit,
            "source_blobs": {HUMAN: h, FOLK: f, MAKER: m},
            "image_only_new_geometry": "HOLD_NO_AUTHORIZED_GARMENT_GEOMETRY_ADAPTER",
            "production_activation": False, "visual_approval": False,
            "rows": plans_from_sources(human, folk, schema)}


def main():
    import argparse
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source-commit", required=True)
    p.add_argument("--root", type=Path, required=True)
    a = p.parse_args()
    print(json.dumps(discover(a.root.resolve(), a.source_commit), ensure_ascii=False, sort_keys=True))

if __name__ == "__main__":
    main()
