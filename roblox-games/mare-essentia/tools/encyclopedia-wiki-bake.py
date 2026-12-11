#!/usr/bin/env python3
"""Bake short Wikipedia introductions for explicitly mapped knowledge cards."""
import argparse
import hashlib
import json
import re
from time import monotonic
from pathlib import Path
from urllib.parse import urlencode, unquote
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
SHARED = ROOT / "src/ReplicatedStorage/Shared"
OUTPUT = SHARED / "EncyclopediaWikipediaGenerated.luau"


def literal(value):
    # Luau recognizes UTF-8 directly. Disallow control characters before encoding.
    return json.dumps(value, ensure_ascii=False)

def valid_title(title):
    return isinstance(title, str) and 0 < len(title) <= 160 and not re.search(r"[\x00-\x1f|#<>]", title)

def query(titles, language, *, categories=False, deadline=None):
    result = {}
    for start in range(0, len(titles), 20):
        if deadline is not None and monotonic() >= deadline:
            break
        batch = set(titles[start:start + 20])
        params = {"action": "query", "format": "json", "formatversion": 2,
                  "prop": "extracts|info|pageprops", "exintro": 1, "explaintext": 1,
                  "exlimit": 20, "exchars": 220, "titles": "|".join(sorted(batch))}
        if categories:
            params.update(prop=params["prop"] + "|categories", cllimit=500, clshow="!hidden")
        if language == "en":
            params.update(prop=params["prop"] + "|langlinks", lllang="ko", lllimit=20)
        req = Request(f"https://{language}.wikipedia.org/w/api.php?" + urlencode(params),
                      headers={"User-Agent": "MareEssentiaEncyclopedia/1.0 (https://github.com/hans1177/jaewoon-games)"})
        try:
            with urlopen(req, timeout=2) as response:
                payload = response.read(256 * 1024 + 1)
            if len(payload) > 256 * 1024:
                continue
            document = json.loads(payload)
            pages = document.get("query", {}).get("pages", [])
            if categories and "continue" in document:
                continue
        except (OSError, ValueError, AttributeError):
            break
        for page in pages:
            if not isinstance(page, dict):
                continue
            title, rev = page.get("title"), page.get("lastrevid")
            if (not valid_title(title) or title not in batch or page.get("ns") != 0
                    or page.get("pagelanguage") != language or page.get("missing") or page.get("redirect")
                    or "disambiguation" in (page.get("pageprops") or {})
                    or type(rev) is not int or rev < 1):
                continue
            result[title] = page
    return result

def entity_links(ids):
    result = {}
    for start in range(0, len(ids), 20):
        batch = ids[start:start + 20]
        params = urlencode({"action": "wbgetentities", "format": "json", "ids": "|".join(batch),
                            "props": "sitelinks", "sitefilter": "kowiki|enwiki"})
        request = Request("https://www.wikidata.org/w/api.php?" + params,
                          headers={"User-Agent": "MareEssentiaEncyclopedia/1.0 (https://github.com/hans1177/jaewoon-games)"})
        try:
            with urlopen(request, timeout=2) as response:
                raw = response.read(262145)
            if len(raw) > 262144:
                continue
            entities = json.loads(raw).get("entities", {})
            for qid in batch:
                item = entities.get(qid, {})
                links = item.get("sitelinks", {})
                if item.get("id") == qid and item.get("type") == "item":
                    result[qid] = {lang: title for lang in ("ko", "en")
                                   if valid_title(title := links.get(lang + "wiki", {}).get("title"))}
        except (OSError, ValueError, AttributeError):
            break
    return result

def excerpt_of(page, language):
    if not page or not isinstance(page.get("extract"), str):
        return None
    words = re.findall(r"\S+", re.sub(r"[\x00-\x1f<>]", " ", page["extract"]))
    if len(words) < 6:
        return None
    excerpt = " ".join(words[:22]).rstrip("…")
    if len(words) > 22 or not excerpt.endswith((".", "!", "?")):
        excerpt += "…"
    return page["title"], language, page["lastrevid"], excerpt

# Only fields with strong Wikipedia category signals may resolve a title without an ID.
CATEGORY_TERMS = {
    "Botany": ("식물", "나무", "속씨식물"), "Zoology": ("동물", "포유류", "조류", "어류", "곤충"),
    "Mineral": ("광물", "암석", "보석"), "Astronomy": ("천문", "별자리", "행성", "혜성"),
    "Weather": ("기상", "구름", "태풍", "바람"), "Geography": ("지리", "지형", "해협", "하구"),
    "Site": ("유적", "세계유산", "고고학"), "Shipbuilding": ("선박", "범선", "조선"),
}

def exact_korean_candidates(catalog, entries, entities, mapping, excluded):
    eligible = {}
    for key, card in catalog.items():
        if key not in entries and key not in entities and key not in mapping and key not in excluded:
            if card["field"] in CATEGORY_TERMS and valid_title(card["name"]):
                eligible.setdefault(card["name"], []).append(card)
    # Do not permanently exclude cards past an alphabetical cutoff. Preserve the build budget.
    titles = [name for name, cards in eligible.items() if len(cards) == 1]
    if not titles:
        return {}
    found = {}
    for title, page in query(titles, "ko", categories=True, deadline=monotonic() + 7).items():
        card = eligible[title][0]
        if not re.fullmatch(r"Q[1-9][0-9]*", (page.get("pageprops") or {}).get("wikibase_item", "")):
            continue
        cats = [c.get("title", "") for c in page.get("categories", []) if isinstance(c, dict)]
        if any(term in cat for cat in cats for term in CATEGORY_TERMS[card["field"]]):
            entry = excerpt_of(page, "ko")
            if entry:
                found[card["id"]] = entry
    return found

def art_coverage(catalog):
    """Find missing original-art jobs without looking up or downloading any images."""
    registered = json.loads((ROOT / "assets-registered.json").read_text(encoding="utf-8"))["assets"]
    approvals = json.loads((ROOT / "assets/APPROVED_IMAGES.json").read_text(encoding="utf-8"))["approved"]
    art_dir = ROOT / "assets/cardart"
    sealed = json.loads((art_dir / "SEALED.json").read_text(encoding="utf-8")).get("sealed", {})
    ids = dict(re.findall(r'\["([^"]+)"\]\s*=\s*(\d+)',
                          (SHARED / "AssetIds.luau").read_text(encoding="utf-8")))
    status = {key: [] for key in ("linked", "registered_not_linked", "approved_ready",
                                  "source_needs_review", "produce_original", "sealed")}
    for card_id, card in sorted(catalog.items()):
        asset_key = "CardArt/" + card_id
        asset = registered.get(asset_key, {})
        if card_id in sealed:
            bucket = "sealed"
        elif asset.get("assetId"):
            bucket = ("linked" if asset.get("assetType") == "Image" and
                      asset.get("usePermissionGranted") is True and
                      str(asset["assetId"]) == ids.get(asset_key) else "registered_not_linked")
        else:
            ready = [art_dir / (card_id + ext) for ext in (".png", ".jpg", ".jpeg")]
            originals = ready + [art_dir / "src" / (card_id + "-original" + ext)
                                 for ext in (".png", ".jpg", ".jpeg")]
            approval = approvals.get(asset_key)
            if isinstance(approval, str) and any(p.is_file() and
                    hashlib.sha256(p.read_bytes()).hexdigest() == approval for p in ready):
                bucket = "approved_ready"
            elif any(p.is_file() for p in originals):
                bucket = "source_needs_review"
            else:
                bucket = "produce_original"
        status[bucket].append(card)
    return status


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--catalog-report", action="store_true", help="list source coverage without network or writes")
    parser.add_argument("--art-report", type=Path, help="write the original art queue; no uploads")
    args = parser.parse_args()
    source = (SHARED / "KnowledgeCards.luau").read_text(encoding="utf-8")
    rows, articles = source.split("\nlocal Articles:", 1)
    rows = rows.split("\nlocal Rows:", 1)[1].split("\nfor _, r in Rows do", 1)[0]
    accepted = set()
    catalog = {}
    excluded = set()
    entities = {}
    mapping = {}
    for row in rows.splitlines():
        match = re.match(r'^\s*\{\s*"([a-z][a-z0-9_]*)",\s*"([^"]+)",\s*"([A-Za-z]+)"', row)
        if match:
            key, name, field = match.groups()
            catalog[key] = {"id": key, "name": name, "field": field}
            if (key.startswith("lost_astheria") or "(가상)" in name
                    or re.search(r'\bevidence\s*=\s*"fiction"', row)):
                excluded.add(key)
                continue
            accepted.add(key)
            entity = re.search(r'\bwikidata\s*=\s*"(Q[1-9][0-9]{0,11})"', row)
            if entity:
                entities[key] = entity[1]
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
    mapping = {key: title for key, title in mapping.items() if valid_title(title)}
    if args.art_report or not args.catalog_report:
        try:
            art = art_coverage(catalog)
            print("Encyclopedia art: " + ", ".join(f"{key}={len(value)}" for key, value in art.items()))
            if args.art_report:
                args.art_report.write_text(json.dumps(art, ensure_ascii=False, indent=2) + "\\n",
                                           encoding="utf-8")
                return
        except (OSError, ValueError, KeyError):
            if args.art_report:
                raise
            print("Encyclopedia art coverage unavailable; continuing text refresh.")
    if args.catalog_report:
        print(json.dumps({
            "total": len(catalog), "mapped": len(mapping),
            "wikidata_candidates": [catalog[key] for key in sorted(entities.keys() - mapping.keys())],
            "needs_source": [item for key, item in sorted(catalog.items()) if key not in mapping and key not in excluded and key not in entities],
            "game_fiction": [catalog[key] for key in sorted(excluded)],
        }, ensure_ascii=False, indent=2))
        return
    titles = sorted(set(mapping.values()))
    cache = {}
    by_english = query(titles, "en")
    korean_titles = {}
    for title, page in by_english.items():
        links = [link.get("title") for link in page.get("langlinks", [])
                 if isinstance(link, dict) and link.get("lang") == "ko"
                 and valid_title(link.get("title"))]
        if len(links) == 1:
            korean_titles[title] = links[0]
    by_korean = query(sorted(set(korean_titles.values())), "ko")
    for title, english in by_english.items():
        korean = by_korean.get(korean_titles.get(title))
        entry = excerpt_of(korean, "ko") or excerpt_of(english, "en")
        if entry:
            cache[title] = entry
    entries = {card: cache[title] for card, title in mapping.items() if title in cache}
    automatic = {card: qid for card, qid in entities.items() if card not in mapping}
    links = entity_links(sorted(set(automatic.values())))
    for lang in ("ko", "en"):
        pages = query(sorted({names[lang] for names in links.values() if lang in names}), lang)
        for card, qid in automatic.items():
            page = pages.get(links.get(qid, {}).get(lang))
            if card not in entries and page and (page.get("pageprops") or {}).get("wikibase_item") == qid:
                entry = excerpt_of(page, lang)
                if entry:
                    entries[card] = entry
    discovered = exact_korean_candidates(catalog, entries, entities, mapping, excluded)
    entries.update(discovered)
    print(f"Exact Korean title/category matches added: {len(discovered)}")
    # Keep previously validated excerpts when the source responds only partially.
    # The generated module uses one JSON-compatible record per line.
    cached = {}
    if OUTPUT.exists():
        for line in OUTPUT.read_text(encoding="utf-8").splitlines():
            match = re.fullmatch(
                r'\t([a-z][a-z0-9_]*) = \{ title = ("(?:[^"\\]|\\.)*"), language = "(ko|en)", revision = ([1-9][0-9]*), excerpt = ("(?:[^"\\]|\\.)*") \},',
                line,
            )
            if not match:
                continue
            card, title, language, rev, excerpt = match.groups()
            if card in accepted:
                try:
                    cached[card] = (json.loads(title), language, int(rev), json.loads(excerpt))
                except ValueError:
                    continue
    for card, current in entries.items():
        previous = cached.get(card)
        if previous and (previous[1] == "ko" and current[1] != "ko"
                         or previous[:2] == current[:2] and previous[2] > current[2]):
            continue
        cached[card] = current
    retained = len(cached.keys() - entries.keys())
    entries = cached
    if not entries:
        print("Wikipedia unavailable or no exact matches; retain the bundled encyclopedia.")
        return
    print(f"Previously bundled excerpts retained during refresh: {retained}")
    out = ["--!strict", "-- Generated from linked Wikipedia articles (CC BY-SA 4.0).", "return {"]
    for card, (page_title, language, rev, excerpt) in sorted(entries.items()):
        out.append(f"\t{card} = {{ title = {literal(page_title)}, language = {literal(language)}, revision = {rev}, excerpt = {literal(excerpt)} }},")
    out.append("}")
    tmp = OUTPUT.with_suffix(".tmp")
    tmp.write_text("\n".join(out) + "\n", encoding="utf-8")
    tmp.replace(OUTPUT)
    print(f"Bundled Wikipedia excerpts for {len(out)-4} knowledge cards.")


if __name__ == "__main__":
    main()
