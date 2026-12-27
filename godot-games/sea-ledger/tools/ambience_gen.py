#!/usr/bin/env python3
"""바다의 장부 자연 소리·일하는 소리 — 수식으로 합성(외부 자산·AI 없음). python3 tools/ambience_gen.py → assets/audio/amb_*.ogg, assets/sfx/*.wav"""
import os, subprocess, wave
import numpy as np
SR = 32000
R = np.random.default_rng(1517)
HERE = os.path.dirname(os.path.abspath(__file__)) + "/../assets/"


def band(n, lo, hi):   # 띠 잡음(앞뒤가 이어지게 주파수에서 만든다)
    f = np.fft.rfftfreq(n, 1 / SR)
    a = np.exp(-0.5 * (np.log(np.maximum(f, 1) / np.sqrt(lo * hi)) / (0.5 * np.log(hi / lo))) ** 2)
    x = np.fft.irfft(a * np.exp(1j * R.uniform(0, 2 * np.pi, len(f))), n)
    return x / np.abs(x).max()


def slow(n, k, lo=0.0):   # 천천히 오르내리는 세기(고리)
    t = np.arange(n) / n
    s = sum(R.uniform(0.3, 1) * np.sin(2 * np.pi * (i + 1) * t + R.uniform(0, 7)) for i in range(k)) 
    s = (s - s.min()) / (s.max() - s.min())
    return lo + (1 - lo) * s


def put(x, s, at, vol):
    i = int(at * SR)
    k = np.arange(i, i + len(s)) % len(x)
    np.add.at(x, k, s * vol)


def gull(f=1500.0, d=0.34):
    t = np.arange(int(d * SR)) / SR
    p = f * (1 + 0.35 * np.sin(np.pi * t / d) - 0.25 * t / d)
    ph = 2 * np.pi * np.cumsum(p) / SR
    return (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)) * np.sin(np.pi * t / d) ** 0.6 * (1 + 0.3 * np.sin(2 * np.pi * 38 * t)) * 0.4


def bird(kind):
    out = []
    for i in range([3, 6, 2][kind]):
        d = [0.11, 0.055, 0.22][kind]
        t = np.arange(int(d * SR)) / SR
        f = [3200, 4300, 2400][kind] * (1 + 0.05 * i) * (1 + [0.25, -0.3, 0.12][kind] * np.sin(np.pi * t / d))
        out += [np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / d) ** 1.4 * 0.3, np.zeros(int([0.05, 0.03, 0.12][kind] * SR))]
    return np.concatenate(out)


def crackle(n, rate):
    x = np.zeros(n)
    for _ in range(int(n / SR * rate)):
        m = int(R.uniform(0.002, 0.012) * SR)
        put(x, R.normal(0, 1, m) * np.exp(-np.arange(m) / (m * 0.25)), R.uniform(0, n / SR), R.uniform(0.05, 0.5) ** 1.5)
    return x


def ogg(name, x, lufs):
    x = x / np.abs(x).max() * 0.7
    raw = (x * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-af", f"volume={lufs}dB", "-c:a", "libvorbis", "-q:a", "2", HERE + f"audio/{name}.ogg"], input=raw, check=True)


def wav(name, x, vol=0.8):
    x = x / np.abs(x).max() * vol
    with wave.open(HERE + f"sfx/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())


def ring(fs, d, dec):
    t = np.arange(int(d * SR)) / SR
    return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / (dec * k)) for f, a, k in fs)


def main():
    os.makedirs(HERE + "audio", exist_ok=True)
    n = 40 * SR
    sea = band(n, 90, 500) * slow(n, 7, 0.35) + 0.55 * band(n, 600, 5000) * slow(n, 9) ** 2.2
    ogg("amb_sea", sea + 0.25 * band(n, 200, 900) * slow(n, 3), 0)
    port = 0.45 * band(n, 90, 500) * slow(n, 7, 0.4) + 0.22 * band(n, 600, 4000) * slow(n, 10) ** 2.5
    for at in [3, 3.5, 4.1, 14, 14.4, 23, 31, 31.5, 32.1, 32.6]: put(port, gull(R.uniform(1250, 1750), R.uniform(0.25, 0.42)), at, R.uniform(0.05, 0.16))
    ogg("amb_port", port, 0)
    forest = 0.35 * band(n, 300, 3000) * slow(n, 5, 0.3) + 0.10 * band(n, 3000, 8000) * slow(n, 8)
    for _ in range(26): put(forest, bird(int(R.integers(3))), R.uniform(0, 39), R.uniform(0.05, 0.28))
    ogg("amb_forest", forest, -2)
    m = 20 * SR
    ogg("amb_fire", 0.16 * band(m, 60, 400) * slow(m, 6, 0.6) + crackle(m, 14), -3)
    # 일하는 소리
    t = lambda d: np.arange(int(d * SR)) / SR
    hit = ring([(1180, 1, 1), (2730, 0.7, 0.7), (4120, 0.5, 0.5), (6350, 0.35, 0.3)], 0.9, 0.22)
    hit[:200] += R.normal(0, 1.2, 200)
    wav("anvil", hit)
    x = band(int(0.32 * SR), 900, 6000) * (0.4 + 0.6 * np.abs(np.sin(2 * np.pi * 26 * t(0.32)))) * np.sin(np.pi * t(0.32) / 0.32) ** 0.5
    wav("saw", x, 0.5)
    x = band(int(0.22 * SR), 300, 2600) * np.exp(-t(0.22) / 0.035) + ring([(210, 1, 1), (330, 0.6, 0.7)], 0.22, 0.05)[:int(0.22 * SR)]
    wav("loom", x, 0.7)
    x = band(int(0.55 * SR), 80, 700) * np.sin(np.pi * t(0.55) / 0.55) ** 1.2
    wav("bellows", x, 0.7)
    x = band(int(0.6 * SR), 250, 1800) * slow(int(0.6 * SR), 5, 0.2) * np.sin(np.pi * t(0.6) / 0.6)
    wav("stir", x, 0.4)
    x = ring([(150, 1, 1), (240, 0.5, 0.6)], 0.18, 0.04) + 0.5 * band(int(0.18 * SR), 400, 2500) * np.exp(-t(0.18) / 0.02)
    wav("catch", x, 0.7)
    x = ring([(2100, 1, 1), (3350, 0.6, 0.8), (5200, 0.35, 0.5)], 0.9, 0.3)
    wav("glass", x, 0.45)
    x = band(int(0.45 * SR), 2500, 9000) * np.exp(-t(0.45) / 0.13)
    wav("quench", x, 0.6)
    x = 0.5 * band(int(0.3 * SR), 800, 7000) * (np.sin(2 * np.pi * 9 * t(0.3)) ** 2) * np.sin(np.pi * t(0.3) / 0.3)
    wav("rustle", x, 0.45)
    wav("gull", np.concatenate([gull(1600, 0.35), np.zeros(3000), gull(1450, 0.3)]), 0.5)


main()
