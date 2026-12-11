#!/usr/bin/env python3
"""Bake short Wikipedia introductions for explicitly mapped knowledge cards."""
import json
import re
from pathlib import Path
from urllib.parse import urlencode, unquote
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
SHARED = ROOT / "src/ReplicatedStorage/Shared"
OUTPUT = SHARED / "EncyclopediaWikipediaGenerated.luau"
API = "https://en.wikipedia.org/w/api.php"

def literal(value):
    # Luau recognizes UTF-8 directly. Disallow control characters before encoding.
    return json.dumps(value, ensure_ascii=False)

def main():
    source = (SHARED / "KnowledgeCards.luau").read_text(encoding="utf-8")
    rows, articles = source.split("\nlocal Articles:", 1)
    rows = rows.split("\nlocal Rows:", 1)[1].split("\nfor _, r in Rows do", 1)[0]
    accepted = set()
    mapping = {}
    for row in rows.splitlines():
        match = re.match(r'^\s*\{\s*"([a-z][a-z0-9_]*)"', row)
        if match and not re.search(r'evidence\s*=\s*"fiction"', row):
            accepted.add(match[1])
            title = re.search(r'\bwikiTitle\s*=\s*"([^"]+)"', row)
            if title:
                mapping[match[1]] = unquote(title[1]).replace("_", " ")
    for key, raw in re.findall(r'(?m)^\t([a-z][a-z0-9_]*)\s*=\s*\{\s*topic\s*=\s*"([^"]+)"', articles):
        title = unquote(raw).replace("_", " ")
        if key in accepted and not re.search(r'[\x00-\x1f|#<>]', title) and len(title) <= 160:
            mapping.setdefault(key, title)
    mapping = {key: title for key, title in mapping.items()
               if 0 < len(title) <= 160 and not re.search(r"[\x00-\x1f|#<>]", title)}
    # Reviewed links for older cards without their own source title. Keep game classifications unchanged.
    for key, title in json.loads((ROOT / "tools/encyclopedia-wiki-sources.json").read_text(encoding="utf-8")).items():
        if key in accepted:
            mapping.setdefault(key, unquote(title).replace("_", " "))
    titles = sorted(set(mapping.values()))
    cache = {}
    for start in range(0, len(titles), 20):
        params = urlencode({"action": "query", "format": "json", "formatversion": 2,
                            "prop": "extracts|info|pageprops", "exintro": 1, "explaintext": 1,
                            "exlimit": 20, "exchars": 220, "titles": "|".join(titles[start:start+20])})
        req = Request(API + "?" + params, headers={
            "User-Agent": "MareEssentiaEncyclopedia/1.0 (https://github.com/hans1177/jaewoon-games)"})
        try:
            with urlopen(req, timeout=4) as response:
                payload = response.read(256 * 1024 + 1)
                if len(payload) > 256 * 1024:
                    break
                data = json.loads(payload)
            pages = data.get("query", {}).get("pages", [])
        except (OSError, ValueError, AttributeError):
            # The build can continue with the shipped in-game articles.
            break
        for page in pages:
            title, rev = page.get("title"), page.get("lastrevid")
            if (title not in titles or page.get("ns") != 0 or page.get("pagelanguage") != "en"
                    or "disambiguation" in page.get("pageprops", {}) or type(rev) is not int or rev < 1):
                continue
            if not isinstance(page.get("extract"), str):
                continue
            words = re.findall(r"\S+", re.sub(r"[\x00-\x1f<>]", " ", page.get("extract", "")))
            if len(words) >= 6:
                excerpt = " ".join(words[:22]).rstrip("…")
                if len(words) > 22 or not excerpt.endswith((".", "!", "?")):
                    excerpt += "…"
                cache[title] = (rev, excerpt)
    if not cache:
        print("Wikipedia unavailable or no exact matches; retain the bundled encyclopedia.")
        return
    out = ["--!strict", "-- Generated at build time from mapped English Wikipedia articles (CC BY-SA 4.0).", "return {"]
    for card, title in sorted(mapping.items()):
        if title in cache:
            rev, excerpt = cache[title]
            out.append(f"\t{card} = {{ title = {literal(title)}, revision = {rev}, excerpt = {literal(excerpt)} }},")
    out.append("}")
    tmp = OUTPUT.with_suffix(".tmp")
    tmp.write_text("\n".join(out) + "\n", encoding="utf-8")
    tmp.replace(OUTPUT)
    print(f"Bundled Wikipedia excerpts for {len(out)-4} knowledge cards.")


if __name__ == "__main__":
    main()
