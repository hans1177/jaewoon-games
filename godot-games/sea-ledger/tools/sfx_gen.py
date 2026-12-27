#!/usr/bin/env python3
"""바다의 장부 효과음 — 외부 자산·AI 없이 수식으로 합성(저작권 문제 없음, 재현 가능).
python3 tools/sfx_gen.py  → assets/sfx/*.wav (22050Hz 16비트 모노)"""
import math, os, random, struct, wave

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx')
random.seed(1517)


def env(t, a, d):
    return min(1.0, t / a) * math.exp(-t / d) if a > 0 else math.exp(-t / d)


def tone(f, dur, a=0.004, d=0.15, harm=(1.0,), vol=0.5, bend=0.0):
    n = int(SR * dur); out = []
    for i in range(n):
        t = i / SR; ff = f * (1 + bend * t)
        s = sum(h * math.sin(2 * math.pi * ff * (k + 1) * t) for k, h in enumerate(harm))
        out.append(vol * env(t, a, d) * s / max(1.0, sum(harm)))
    return out


def noise(dur, d=0.05, vol=0.4, lp=0.5):
    n = int(SR * dur); out = []; y = 0.0
    for i in range(n):
        t = i / SR; y = y + lp * (random.uniform(-1, 1) - y)
        out.append(vol * env(t, 0.001, d) * y)
    return out


def mix(*parts):
    n = max(len(p) for _, p in parts); out = [0.0] * n
    for off, p in parts:
        o = int(off * SR)
        for i, v in enumerate(p):
            if o + i < n + int(SR * 2):
                if o + i >= len(out): out.extend([0.0] * (o + i - len(out) + 1))
                out[o + i] += v
    return out


def save(name, s):
    peak = max(1e-6, max(abs(v) for v in s)); g = min(1.0, 0.9 / peak)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, v * g)) * 32767)) for v in s))


os.makedirs(OUT, exist_ok=True)
# 버튼: 나무 딸깍
save('click', mix((0, noise(0.05, 0.008, 0.6, 0.6)), (0, tone(1400, 0.05, 0.001, 0.012, (1, 0.3), 0.35))))
# 팝업: 종이 펼침
save('paper', mix((0, noise(0.22, 0.07, 0.35, 0.25)), (0.05, noise(0.15, 0.05, 0.25, 0.4))))
# 사기/팔기: 동전 짤랑(금속 비조화 배음)
coin = lambda f: tone(f, 0.45, 0.001, 0.12, (1, 0.6, 0.35, 0.2), 0.45)
save('coin', mix((0, coin(2093)), (0.06, coin(2637)), (0.11, coin(3136)), (0, noise(0.03, 0.006, 0.3, 0.8))))
# 레버 당김: 금속 철컥 + 래칫
save('lever', mix((0, noise(0.12, 0.03, 0.6, 0.35)), (0, tone(180, 0.2, 0.002, 0.06, (1, 0.5), 0.5)),
                  *[(0.05 + k * 0.035, tone(900 + k * 60, 0.03, 0.001, 0.01, (1,), 0.25)) for k in range(5)]))
# 릴 맞음: 맑은 딩 / 빗나감: 둔탁한 쿵
save('reel_hit', mix((0, tone(1318, 0.5, 0.002, 0.18, (1, 0.4, 0.15), 0.5)), (0, tone(1976, 0.4, 0.002, 0.1, (1,), 0.2))))
save('reel_miss', mix((0, tone(110, 0.3, 0.002, 0.09, (1, 0.6, 0.3), 0.6, -0.6)), (0, noise(0.1, 0.03, 0.4, 0.2))))
# 흥정 성공: 상승 아르페지오 + 동전 / 실패: 하강 두 음
arp = [523, 659, 784, 1046]
save('win', mix(*[(k * 0.09, tone(f, 0.6, 0.003, 0.25, (1, 0.5, 0.2), 0.4)) for k, f in enumerate(arp)], (0.36, coin(2637)), (0.42, coin(3136))))
save('lose', mix((0, tone(392, 0.35, 0.004, 0.18, (1, 0.5, 0.3), 0.45)), (0.22, tone(311, 0.55, 0.004, 0.28, (1, 0.5, 0.3), 0.45, -0.08))))
# 출항: 배 종 두 번 + 파도
bell = lambda: tone(587, 1.6, 0.002, 0.6, (1, 0.0, 0.5, 0.0, 0.3, 0.25), 0.5)
save('bell', mix((0, bell()), (0.55, bell()), (0, noise(2.0, 0.9, 0.15, 0.03))))
# 실패·오류: 짧은 나무 두드림 두 번
save('deny', mix((0, tone(220, 0.12, 0.001, 0.04, (1, 0.4), 0.5)), (0.1, tone(196, 0.14, 0.001, 0.05, (1, 0.4), 0.5))))
# 사냥: 머스킷(부싯돌 찰칵 → 폭발음 → 산울림), 장전 / 조업: 그물 휙, 물 첨벙, 밧줄 삐걱, 물고기 파닥
save('shot', mix((0, noise(0.02, 0.005, 0.5, 0.9)), (0.03, noise(0.5, 0.05, 1.0, 0.55)), (0.03, tone(70, 0.4, 0.001, 0.10, (1, 0.5), 0.9, -0.5)), (0.25, noise(1.3, 0.35, 0.16, 0.08)), (0.6, noise(1.2, 0.4, 0.08, 0.05))))
save('reload', mix((0, noise(0.08, 0.02, 0.5, 0.5)), (0.25, noise(0.2, 0.09, 0.25, 0.3)), (0.5, noise(0.2, 0.09, 0.25, 0.3)), (0.8, tone(820, 0.06, 0.001, 0.015, (1, 0.6), 0.4)), (0.8, noise(0.05, 0.01, 0.4, 0.6))))
save('whoosh', [v * math.sin(math.pi * i / (SR * 0.55)) for i, v in enumerate(noise(0.55, 9.0, 0.6, 0.12))])
save('splash', mix((0, noise(0.9, 0.22, 0.9, 0.30)), (0.05, noise(0.6, 0.15, 0.5, 0.7)), *[(0.2 + k * 0.07, tone(500 + 130 * (k * 7 % 5), 0.08, 0.002, 0.02, (1,), 0.12, 2.0)) for k in range(7)]))
save('rope', mix(*[(k * 0.06, tone(140 + 25 * (k % 3), 0.09, 0.004, 0.03, (1, 0.7, 0.5, 0.4), 0.30, 1.2)) for k in range(5)]))
save('flop', mix((0, noise(0.09, 0.02, 0.8, 0.35)), (0, tone(150, 0.08, 0.001, 0.02, (1, 0.4), 0.5))))
save('stamp', mix((0, tone(85, 0.25, 0.001, 0.06, (1, 0.6, 0.3), 0.9, -0.4)), (0, noise(0.12, 0.025, 0.7, 0.3))))
print('SFX_DONE', sorted(os.listdir(OUT)))
# 축제: 큰북 · 작은북 · 손뼉
save('drum', mix((0, tone(92, 0.6, 0.002, 0.16, (1, 0.45, 0.2), 0.9, -0.55)), (0, noise(0.05, 0.012, 0.5, 0.3))))
save('drum_hi', mix((0, tone(215, 0.3, 0.001, 0.06, (1, 0.5, 0.3), 0.6, -0.4)), (0, noise(0.09, 0.02, 0.4, 0.6))))
save('clap', mix(*[(k * 0.011, noise(0.12, 0.022, 0.5, 0.75)) for k in range(4)]))
