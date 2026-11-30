#!/usr/bin/env python3
"""항구 차이 순위 (바이브 엔진 v6 월드 · 2026-11-29: "항구별 특징 없고 다 비슷").

전수 촬영(devloop-studio port_batch, 기존 워크플로) 실행들의 사진을 모아 studio_report 의 유사도로
항구마다 '가장 닮은 다른 항구'와 점수를 매기고, 너무 비슷한 항구를 위에서부터 보여 준다.
사용: port_similarity.py <실행번호|폴더> [<실행번호|폴더> ...] [--angle top]
"""
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import studio_report as R  # noqa: E402
from PIL import Image  # noqa: E402


def main(argv):
    srcs = [a for a in argv if not a.startswith("--")]
    angle = argv[argv.index("--angle") + 1] if "--angle" in argv else None
    if not srcs:
        print(__doc__)
        return 2
    out = tempfile.mkdtemp()
    sigs = {}
    for s in srcs:
        d, _ = R.fetch(s, out, "hans1177/jaewoon-games")
        for f in R.frames_of(d):
            port, ang = R.split_name(f)
            if angle and ang != angle:
                continue
            sigs.setdefault(port, []).append(R.signature(Image.open(f)))
    ports = sorted(sigs)
    rank = []
    for p in ports:
        best, who = 0, None
        for q in ports:
            if q == p:
                continue
            s = max(R.similarity(a, b) for a in sigs[p] for b in sigs[q])
            if s > best:
                best, who = s, q
        rank.append((best, p, who))
    rank.sort(reverse=True)
    print(f"항구 차이 순위: 항구 {len(ports)}곳 (높을수록 다른 항구와 닮음, 0.93↑ 경고)")
    for s, p, q in rank[:30]:
        print(f"  {s:.2f}{' ⚠' if s >= R.SIMILAR else ''}  {p} ≈ {q}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
