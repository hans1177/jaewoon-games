#!/usr/bin/env python3
"""Studio 촬영 사진 자체를 채점한다(AI 없음): 빈 장면·메뉴 화면이 '통과'로 남는 가짜 통과를 잡는다.

2026-12-22 오너 "제작기 고도화 아이디어 모두 적용"(#1 Studio 사진 점수). 실제 사례:
  - mare-dance: 단계 27/27 통과인데 사진 10장 모두 국가 선택 메뉴.
  - mare-captain-look: 통과인데 사진 3장 모두 하늘·바다뿐(항구·캐릭터 없음).
사진마다 픽셀 통계만 본다:
  detail  = 밝기 기울기 평균(경계·물체가 많을수록 큼). 빈 하늘·바다는 매우 낮다.
  sky_sea = 하늘/바다색(파랑·청록, 밝음) 비율.
  flat_ui = 큰 단색 패널(양피지·메뉴) 비율 — 가로 줄마다 색 변화가 거의 없는 줄의 비율.
판정: EMPTY_SCENE(detail 낮고 sky_sea 높음) / MENU_OVERLAY(양피지색·단색 줄 많음) / NO_CHANGE(다른 장면 3장 이상이 똑같은 사진) / OK. 이름에 'menu'·'ui'가 든 사진은 메뉴 판정을 하지 않는다.

  python3 tools/studio_frame_check.py <frames-dir> [--json]
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def stats(path):
    im = np.asarray(Image.open(path).convert("RGB").resize((416, 172)), dtype=np.float32) / 255.0
    g = im.mean(axis=2)
    gx = np.abs(np.diff(g, axis=1)).mean()
    gy = np.abs(np.diff(g, axis=0)).mean()
    detail = float((gx + gy) * 100)
    r, gg, b = im[..., 0], im[..., 1], im[..., 2]
    sky_sea = float(((b > r + 0.08) & (b > 0.45) & (gg > r)).mean())
    row_var = np.abs(np.diff(im, axis=1)).mean(axis=(1, 2))
    flat_ui = float((row_var < 0.012).mean())
    warm = float(((r > 0.6) & (gg > 0.5) & (b < gg - 0.05) & (r > b + 0.15)).mean())   # 양피지색
    return {"detail": round(detail, 2), "skySea": round(sky_sea, 3), "flatRows": round(flat_ui, 3), "parchment": round(warm, 3)}


def verdict(name, s):
    if s["detail"] < 1.2 and s["skySea"] > 0.6:
        return "EMPTY_SCENE"
    if not any(k in name.lower() for k in ("menu", "ui", "panel", "card")) and s["parchment"] > 0.65 and s["flatRows"] > 0.5:
        return "MENU_OVERLAY"
    return "OK"


def main():
    d = Path(sys.argv[1])
    rows = []
    for p in sorted(list(d.glob("*.jpg")) + list(d.glob("*.png"))):
        s = stats(p)
        rows.append({"frame": p.name, **s, "verdict": verdict(p.name, s)})
    # 서로 다른 장면 이름인데 사진이 똑같으면(3장 이상) 화면이 안 바뀐 것 — 동작·카메라가 실제로 적용되지 않았다.
    sig = {}
    for r in rows:
        sig.setdefault((r["detail"], r["skySea"], r["flatRows"], r["parchment"]), []).append(r)
    for same in sig.values():
        if len({x["frame"].rsplit("-", 1)[0].removesuffix("-b") for x in same}) >= 3:
            for x in same:
                if x["verdict"] == "OK":
                    x["verdict"] = "NO_CHANGE"
    bad = [r for r in rows if r["verdict"] != "OK"]
    if "--json" in sys.argv:
        print(json.dumps({"frames": len(rows), "bad": len(bad), "rows": rows}, ensure_ascii=False))
    else:
        for r in rows:
            print(f'{r["verdict"]:13} detail={r["detail"]:5} sky={r["skySea"]:.2f} parch={r["parchment"]:.2f}  {r["frame"]}')
    print("STUDIO_FRAME_CHECK=" + json.dumps({"frames": len(rows), "bad": len(bad),
                                              "badFrames": [r["frame"] + ":" + r["verdict"] for r in bad]}, ensure_ascii=False))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
