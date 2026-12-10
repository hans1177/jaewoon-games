#!/usr/bin/env python3
"""Refresh the reviewed Korean Wikipedia excerpt for the story encyclopedia.
Run explicitly; the game only reads the committed Luau snapshot.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys
from urllib.parse import urlencode
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "src/ReplicatedStorage/Shared/StoryKnowledgeWiki.luau"
PAGE_ID = 55769
TITLE = "후추"
APPROVED_EXCERPT = "남인도의 말라바(Malabar) 해안이 원산지이다."
API = "https://ko.wikipedia.org/w/api.php"


def render(data: dict) -> str:
    pages = data.get("query", {}).get("pages", [])
    if len(pages) != 1:
        raise ValueError("expected exactly one Wikipedia page")
    page = pages[0]
    revision = page.get("lastrevid")
    if (page.get("pageid") != PAGE_ID or page.get("ns") != 0 or page.get("title") != TITLE
            or page.get("pagelanguage") != "ko" or "disambiguation" in page.get("pageprops", {})
            or type(revision) is not int or revision <= 0
            or APPROVED_EXCERPT not in page.get("extract", "")):
        raise ValueError("approved sentence or article identity changed; review before updating")
    if page.get("revisions", [{}])[0].get("revid") != revision:
        raise ValueError("inconsistent revision; retry later")
    return (
        "--!strict\n"
        "-- Reviewed snapshot; regenerated via tools/story-wiki-refresh.py.\n"
        f"-- 「{TITLE}」, Korean Wikipedia contributors, revision {revision}, CC BY-SA 4.0.\n"
        f"-- https://ko.wikipedia.org/wiki/Special:PermanentLink/{revision}\n"
        "return {\n"
        f"\tgood_pepper = {{ title = {json.dumps(TITLE, ensure_ascii=False)}, revision = {revision}, "
        f"excerpt = {json.dumps(APPROVED_EXCERPT, ensure_ascii=False)} }},\n"
        "}\n"
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="write the verified snapshot (default: preview)")
    args = parser.parse_args()
    params = urlencode({"action": "query", "prop": "extracts|info|revisions|pageprops",
                        "exintro": 1, "explaintext": 1, "rvprop": "ids", "pageids": PAGE_ID,
                        "format": "json", "formatversion": 2})
    req = Request(f"{API}?{params}", headers={"User-Agent": "MareEssentiaStoryCodex/1.0 (https://github.com/hans1177/jaewoon-games)"})
    try:
        with urlopen(req, timeout=12) as response:
            payload = response.read(256 * 1024 + 1)
        if len(payload) > 256 * 1024:
            raise ValueError("Wikipedia response exceeds size limit")
        result = render(json.loads(payload))
    except (OSError, ValueError, KeyError, TypeError, IndexError, AttributeError) as error:
        print(f"Wikipedia refresh stopped; saved snapshot retained: {error}", file=sys.stderr)
        return 1
    if args.write:
        temp = OUTPUT.with_suffix(".luau.tmp")
        temp.write_text(result, encoding="utf-8")
        temp.replace(OUTPUT)
    else:
        sys.stdout.write(result)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
