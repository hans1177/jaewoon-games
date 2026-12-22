#!/usr/bin/env python3
"""Free Gemini vision helper for the Vibe engine (optional: everything still works without a key).

Owner 2026-12-22: "제미나이 연결했어 무료, 활용 제안 적용". Uses the same free model rotation and free-tier switch as
tools/vibe2-gemini-free-rotation.mjs (GEMINI_FREE_MODELS, repository variable VIBE2_GEMINI_FREE_TIER_VERIFIED == YES).
Returns None on any failure, missing key or quota, so callers fall back to pixel scores.
"""
import base64
import json
import os
import time
import urllib.error
import urllib.request

FREE_MODELS = ("gemini-3.8-flash", "gemini-3.5-flash-lite")
ENDPOINT = "https://generativelanguage.googleapis.com/v1beta/models/{}:generateContent"


def available():
    return bool(os.environ.get("GEMINI_API_KEY")) and os.environ.get("VIBE2_GEMINI_FREE_TIER_VERIFIED", "YES") == "YES"


def ask_json(prompt, png=None, timeout=90):
    """One JSON answer from the first free model that responds."""
    if not available():
        return None
    parts = [{"text": prompt}]
    if png:
        parts.append({"inline_data": {"mime_type": "image/png", "data": base64.b64encode(open(png, "rb").read()).decode()}})
    body = json.dumps({"contents": [{"role": "user", "parts": parts}],
                       "generationConfig": {"temperature": 0.1, "maxOutputTokens": 1024, "responseMimeType": "application/json"}}).encode()
    for model in FREE_MODELS:
        req = urllib.request.Request(ENDPOINT.format(model), data=body, method="POST",
                                     headers={"content-type": "application/json", "x-goog-api-key": os.environ["GEMINI_API_KEY"]})
        try:
            with urllib.request.urlopen(req, timeout=timeout) as r:
                out = json.loads(r.read())
            text = out["candidates"][0]["content"]["parts"][0]["text"]
            return json.loads(text)
        except urllib.error.HTTPError as e:
            if e.code == 429:
                time.sleep(4)
            continue
        except Exception:
            continue
    return None


def review_creature(png, identity, keys):
    """Recognisability 0-10 + up to 3 shape fixes expressed only on the generator's own numeric keys."""
    prompt = ("You are checking a low-poly 3D game model render. Intended subject: " + identity + ". "
              "Answer JSON {\"score\": 0-10 (how clearly it reads as that subject: silhouette, proportions, anatomy), "
              "\"issues\": [short strings], \"suggest\": [{\"key\": one of " + json.dumps(keys) + ", \"direction\": \"up\"|\"down\"}]} "
              "with at most 3 suggestions. Only use the listed keys. No prose.")
    res = ask_json(prompt, png)
    if not isinstance(res, dict) or not isinstance(res.get("score"), (int, float)):
        return None
    res["suggest"] = [s for s in res.get("suggest", []) if isinstance(s, dict) and s.get("key") in keys
                      and s.get("direction") in ("up", "down")][:3]
    res["issues"] = [str(x)[:120] for x in res.get("issues", [])][:5]
    return res


CULTURE_NAMES = {"west": "Northern/Western European (16th-17th c.)", "south": "Mediterranean Southern European",
                 "levant": "Levantine / Ottoman / Arab", "tropical": "Tropical (South-East Asian / Pacific stilt and thatch)",
                 "eastasia": "Chinese / Korean", "japan": "Japanese (Edo period)"}


def review_culture(png, group):
    """건물 사진이 의도한 문화권 건축으로 읽히는지 0-10 (원본 수치만 쓰는 튜너가 문화 정체성을 잃지 않게 하는 확인용)."""
    culture = CULTURE_NAMES.get(group, group)
    prompt = ("You are checking a low-poly 3D game building render. Intended architecture: " + culture + ". "
              "Answer JSON {\"score\": 0-10 (how clearly the roof form, proportions and details read as that culture), "
              "\"issues\": [short strings]}. No prose.")
    res = ask_json(prompt, png)
    if not isinstance(res, dict) or not isinstance(res.get("score"), (int, float)):
        return None
    res["issues"] = [str(x)[:120] for x in res.get("issues", [])][:5]
    return res
