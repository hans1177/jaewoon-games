#!/usr/bin/env python3
"""카드 보상 그림 연결 점검 (2026-12-08 오너: "카드보상시 자산연결 제대로").

퀘스트·챕터·행동 종류별로 보상으로 주는 카드(Quests.luau)가 화면에서 제 그림을 쓰는지 가려낸다.
  ✅ 등록됨   AssetIds 에 CardArt/<id> 가 있음 → 카드에 그림이 나온다
  🔒 봉인됨   그림 파일은 있지만 잘못된 그림이라 일부러 막아 둠(assets/cardart/SEALED.json) → 맞는 그림으로 교체 필요
  📁 등록 안 됨 파일은 있는데 AssetIds 에 없음 → 드롭박스/등록기로 올려야 함(실제 연결 빠짐)
  ⬜ 그림 없음 파일도 없음 → 분야 색 임시 그림이 나온다
사용: python3 tools/devloop/card_reward_art.py [--strict]   (--strict: 📁 가 있으면 실패)
"""
import glob
import json
import os
import re
import sys

GAME = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "roblox-games", "mare-essentia")
GAME = os.path.normpath(GAME)


def rd(p):
    return open(os.path.join(GAME, p), encoding="utf-8").read()


def main(argv):
    quests = rd("src/ReplicatedStorage/Shared/Quests.luau")
    tree = rd("src/ReplicatedStorage/Shared/KnowledgeTree.luau")
    ids = rd("src/ReplicatedStorage/Shared/AssetIds.luau")
    defined = set(re.findall(r'\bn\("([a-z0-9_]+)"', tree))
    registered = set(re.findall(r'"CardArt/([A-Za-z0-9_]+)"', ids))
    sealed = json.load(open(os.path.join(GAME, "assets/cardart/SEALED.json"), encoding="utf-8")).get("sealed", {})
    files = {os.path.splitext(os.path.basename(f))[0] for f in glob.glob(os.path.join(GAME, "assets/cardart/*")) if f.lower().endswith((".jpg", ".jpeg", ".png", ".webp"))}
    used = sorted(t for t in set(re.findall(r'"([a-z]+[a-z0-9]*_[a-z0-9_]+)"', quests)) if t in defined)
    rows = {"등록 안 됨": [], "봉인됨": [], "그림 없음": [], "등록됨": []}
    for c in used:
        if c in registered:
            rows["등록됨"].append(c)
        elif c in sealed:
            rows["봉인됨"].append(c)
        elif c in files:
            rows["등록 안 됨"].append(c)
        else:
            rows["그림 없음"].append(c)
    mark = {"등록됨": "✅", "봉인됨": "🔒", "등록 안 됨": "📁", "그림 없음": "⬜"}
    print(f"# 카드 보상 그림 점검 — 보상 카드 {len(used)}종")
    for k in ("등록 안 됨", "봉인됨", "그림 없음", "등록됨"):
        v = rows[k]
        print(f"\n{mark[k]} {k} {len(v)}종" + (": " + ", ".join(v) if v and k != "등록됨" else ""))
        if k == "봉인됨":
            for c in v:
                print(f"   - {c}: {sealed[c]}")
    if "--strict" in argv and rows["등록 안 됨"]:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
