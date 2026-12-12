"""Placeholder battle sounds, synthesised (no licenses). Run from the project root:
    python art/sfx/make_sfx.py
Writes assets/sfx/*.wav (mono, 22050 Hz, 16-bit). Replace with better sounds in phase 9.
"""
from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parents[2] / "assets" / "sfx"
rnd = random.Random(7)


def write(name: str, samples: list[float]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    peak = max(1e-6, max(abs(s) for s in samples))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(s / peak * 0.8 * 32767)) for s in samples))


def env(i: int, n: int, attack: float = 0.004, curve: float = 4.0) -> float:
    t = i / RATE
    a = min(1.0, t / attack)
    return a * (1.0 - i / n) ** curve


def hit() -> list[float]:  # dull clack of bone on wood/steel
    n = int(RATE * 0.07)
    lp = 0.0
    out = []
    for i in range(n):
        lp += (rnd.uniform(-1, 1) - lp) * 0.35
        tone = math.sin(2 * math.pi * 380 * i / RATE) * 0.5
        out.append((lp + tone) * env(i, n, curve=3))
    return out


def bow() -> list[float]:  # string twang: falling pitch
    n = int(RATE * 0.12)
    return [math.sin(2 * math.pi * (520 - 260 * i / n) * i / RATE) * env(i, n, curve=2.5) for i in range(n)]


def bones() -> list[float]:  # undead collapses: rattle of short clicks
    n = int(RATE * 0.22)
    out = [0.0] * n
    for _ in range(9):
        start = rnd.randint(0, n - 600)
        f = rnd.uniform(900, 1700)
        for k in range(500):
            out[start + k] += math.sin(2 * math.pi * f * k / RATE) * (1 - k / 500) ** 6
    return out


def thud() -> list[float]:  # a human falls
    n = int(RATE * 0.16)
    lp = 0.0
    out = []
    for i in range(n):
        lp += (rnd.uniform(-1, 1) - lp) * 0.08
        out.append((lp * 1.6 + math.sin(2 * math.pi * 90 * i / RATE)) * env(i, n, curve=3))
    return out


def rout() -> list[float]:  # a short panicked yelp: rising then falling squeak
    n = int(RATE * 0.25)
    out = []
    ph = 0.0
    for i in range(n):
        x = i / n
        f = 600 + 500 * math.sin(math.pi * x)
        ph += 2 * math.pi * f / RATE
        out.append(math.sin(ph) * (0.6 + 0.4 * math.sin(ph * 0.5)) * env(i, n, attack=0.02, curve=1.5))
    return out


def zap() -> list[float]:  # necromancer's lightning: crackle over a falling buzz
    n = int(RATE * 0.32)
    out = []
    ph = 0.0
    for i in range(n):
        x = i / n
        ph += 2 * math.pi * (180 - 120 * x) / RATE
        buzz = 1.0 if math.sin(ph) > 0 else -1.0
        crackle = rnd.uniform(-1, 1) if rnd.random() < 0.35 * (1 - x) else 0.0
        out.append((buzz * 0.45 + crackle) * env(i, n, attack=0.002, curve=2.2))
    return out


def rise() -> list[float]:  # bones snapping back together: clicks speeding up and rising in pitch
    n = int(RATE * 0.3)
    out = [0.0] * n
    t = 0
    k = 0
    while t < n - 400:
        f = 700 + 90 * k
        for j in range(350):
            out[t + j] += math.sin(2 * math.pi * f * j / RATE) * (1 - j / 350) ** 5
        k += 1
        t += max(300, int(1800 / (1 + k * 0.6)))
    return out


def roar() -> list[float]:  # low growl of the bone knight
    n = int(RATE * 0.45)
    out = []
    ph = 0.0
    lp = 0.0
    for i in range(n):
        x = i / n
        ph += 2 * math.pi * (95 - 35 * x) / RATE
        lp += (rnd.uniform(-1, 1) - lp) * 0.12
        saw = (ph / math.pi) % 2 - 1
        out.append((saw * 0.6 + lp * 0.9) * env(i, n, attack=0.03, curve=1.6))
    return out


def holy() -> list[float]:  # priest's banishing light: bright chime
    n = int(RATE * 0.5)
    return [
        (math.sin(2 * math.pi * 880 * i / RATE) + 0.6 * math.sin(2 * math.pi * 1320 * i / RATE)
         + 0.3 * math.sin(2 * math.pi * 1760 * i / RATE)) * env(i, n, attack=0.005, curve=2.0)
        for i in range(n)
    ]


def hiss() -> list[float]:  # miasma: a long poisonous hiss with a low swell
    n = int(RATE * 0.6)
    out = []
    lp = 0.0
    for i in range(n):
        lp += (rnd.uniform(-1, 1) - lp) * 0.5
        swell = math.sin(2 * math.pi * 70 * i / RATE) * 0.3
        out.append((lp + swell) * env(i, n, attack=0.08, curve=1.4))
    return out


# ---- phase 7: interface and map (appended after the battle sounds: their noise stays the same)


def click() -> list[float]:  # a dry wooden tick: menu moves, toggles
    n = int(RATE * 0.035)
    lp = 0.0
    out = []
    for i in range(n):
        lp += (rnd.uniform(-1, 1) - lp) * 0.6
        out.append((lp * 0.5 + math.sin(2 * math.pi * 1900 * i / RATE)) * env(i, n, attack=0.001, curve=6))
    return out


def coin() -> list[float]:  # gold: two bright metal pings
    n = int(RATE * 0.32)
    out = [0.0] * n
    for start, f in [(0, 1975), (int(RATE * 0.07), 2637)]:
        m = n - start
        for k in range(m):
            out[start + k] += (math.sin(2 * math.pi * f * k / RATE) + 0.4 * math.sin(2 * math.pi * f * 2.76 * k / RATE))                 * (1 - k / m) ** 3
    return out


def drum() -> list[float]:  # a war drum: two low beats (battle starts, the army marches)
    n = int(RATE * 0.5)
    out = [0.0] * n
    for start, amp in [(0, 0.7), (int(RATE * 0.2), 1.0)]:
        m = int(RATE * 0.25)
        lp = 0.0
        for k in range(m):
            lp += (rnd.uniform(-1, 1) - lp) * 0.08
            f = 90 - 40 * k / m
            out[start + k] += amp * (math.sin(2 * math.pi * f * k / RATE) + lp * 0.6) * (1 - k / m) ** 3
    return out


def stamp() -> list[float]:  # a rubber stamp hits the desk: a thump and a paper slap
    n = int(RATE * 0.18)
    lp = 0.0
    out = []
    for i in range(n):
        lp += (rnd.uniform(-1, 1) - lp) * 0.25
        body = math.sin(2 * math.pi * (120 - 60 * i / n) * i / RATE)
        out.append((body + lp * 0.8) * env(i, n, attack=0.001, curve=5))
    return out


def deny() -> list[float]:  # can't: a short low double buzz
    n = int(RATE * 0.16)
    out = []
    for i in range(n):
        gate = 1.0 if (i // int(RATE * 0.04)) % 2 == 0 else 0.15
        saw = ((i * 110 / RATE) % 1.0) * 2 - 1
        out.append(saw * gate * env(i, n, curve=1.5) * 0.6)
    return out


def page() -> list[float]:  # a page turns: a soft swish
    n = int(RATE * 0.16)
    lp = 0.0
    out = []
    for i in range(n):
        lp += (rnd.uniform(-1, 1) - lp) * 0.3
        swell = math.sin(math.pi * i / n)
        out.append(lp * swell)
    return out


def level() -> list[float]:  # a level: a rising shimmer of four notes
    n = int(RATE * 0.7)
    out = [0.0] * n
    for j, f in enumerate([523, 659, 784, 1047]):
        start = int(RATE * 0.08 * j)
        m = n - start
        for k in range(m):
            out[start + k] += math.sin(2 * math.pi * f * k / RATE) * min(1.0, k / 200) * (1 - k / m) ** 2 * 0.5
    return out


def win() -> list[float]:  # the battle is won: a short low brass-ish sting
    n = int(RATE * 0.9)
    out = [0.0] * n
    for j, f in enumerate([196, 262, 392]):
        start = int(RATE * 0.12 * j)
        m = n - start
        for k in range(m):
            t = k / RATE
            tone = sum(math.sin(2 * math.pi * f * h * t) / h for h in (1, 2, 3, 4))
            out[start + k] += tone * min(1.0, k / 400) * (1 - k / m) ** 1.6 * 0.35
    return out


def toll() -> list[float]:  # the battle is lost: a funeral bell
    n = int(RATE * 1.4)
    return [
        (math.sin(2 * math.pi * 147 * i / RATE) + 0.5 * math.sin(2 * math.pi * 294.7 * i / RATE)
         + 0.35 * math.sin(2 * math.pi * 352 * i / RATE)) * env(i, n, attack=0.004, curve=2.2)
        for i in range(n)
    ]


if __name__ == "__main__":
    for name, fn in {"hit": hit, "bow": bow, "bones": bones, "thud": thud, "rout": rout, "zap": zap,
                     "rise": rise, "roar": roar, "holy": holy, "hiss": hiss,
                     "click": click, "coin": coin, "drum": drum, "stamp": stamp, "deny": deny,
                     "page": page, "level": level, "win": win, "toll": toll}.items():
        write(name, fn())
    print("sfx ->", OUT, sorted(p.name for p in OUT.glob("*.wav")))
