#!/usr/bin/env python3
"""The sounds the game makes itself, out of nothing but noise and sines (no recordings, so nobody's
licence to mind): the Water Cannon's jet and the Portal. Writes assets/audio/sfx/*.wav.

    python3 tools/sounds.py
"""
import array
import math
import os
import random
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")


class Band:
    """A band-pass filter whose middle may move while it runs."""

    def __init__(self, q):
        self.q = q
        self.x1 = self.x2 = self.y1 = self.y2 = 0.0

    def run(self, x, hz):
        w = 2.0 * math.pi * hz / RATE
        alpha = math.sin(w) / (2.0 * self.q)
        y = (alpha * (x - self.x2) + 2.0 * math.cos(w) * self.y1 - (1.0 - alpha) * self.y2) / (1.0 + alpha)
        self.x2, self.x1 = self.x1, x
        self.y2, self.y1 = self.y1, y
        return y


def ramp(t, a, b):
    """0 before a, 1 after b, soft in between."""
    x = min(max((t - a) / (b - a), 0.0), 1.0)
    return x * x * (3.0 - 2.0 * x)


def wander(rng, seconds, per_second):
    """A slow, soft line of random values in -1..1."""
    points = [rng.uniform(-1.0, 1.0) for _ in range(int(seconds * per_second) + 3)]

    def at(t):
        x = t * per_second
        i = int(x)
        return points[i] + (points[i + 1] - points[i]) * ramp(x - i, 0.0, 1.0)
    return at


def room(dry, share, seconds):
    """A small stone room round the sound."""
    out = [0.0] * len(dry)
    for delay in (1557, 1617, 1491, 1422):
        keep = 10.0 ** (-3.0 * delay / RATE / seconds)
        line = [0.0] * delay
        for i, x in enumerate(dry):
            y = line[i % delay]
            line[i % delay] = x + y * keep
            out[i] += y * 0.25
    for delay in (225, 556):
        line = [0.0] * delay
        for i, x in enumerate(out):
            y = line[i % delay]
            line[i % delay] = x + y * 0.5
            out[i] = y - x * 0.5
    return [a * (1.0 - share) + b * share for a, b in zip(dry, out)]


def jet(seed):
    """Water under pressure lets go, pours for a second and drips after."""
    rng = random.Random(seed)
    seconds = 1.35
    body, hiss, weight = Band(0.7), Band(0.8), Band(0.9)
    swell = wander(rng, seconds, 21)
    turn = wander(rng, seconds, 9)
    soft = 0.0
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        loud = ramp(t, 0.0, 0.03) * (1.0 + 0.7 * (1.0 - ramp(t, 0.03, 0.16))) * (1.0 - ramp(t, 0.7, 1.12)) * (1.0 - 0.25 * t)
        y = body.run(x, 760.0 + 240.0 * turn(t) + 800.0 * (1.0 - ramp(t, 0.0, 0.18)))
        y += 0.3 * hiss.run(x, 2900.0 + 500.0 * swell(t)) + 1.9 * weight.run(x, 270.0 + 60.0 * turn(t))
        soft += 0.3 * (y - soft)  # water is dull beside steam
        out.append(soft * loud * (1.0 + 0.45 * swell(t)))
    for _ in range(26):  # drops and bubbles
        start = rng.uniform(0.12, 1.2)
        hz = rng.uniform(420.0, 1500.0)
        long = rng.uniform(0.02, 0.055)
        size = rng.uniform(0.05, 0.16)
        first = int(start * RATE)
        turned = 0.0
        for i in range(min(int(long * 4 * RATE), len(out) - first)):
            t = i / RATE
            turned += 2.0 * math.pi * hz * (1.0 + 0.55 * min(t / long, 2.0)) / RATE
            out[first + i] += size * math.sin(turned) * math.exp(-t / long) * ramp(t, 0.0, 0.003)
    return room(out, 0.12, 0.35)


def portal(seed):
    """Air and light are pulled down a deep well."""
    rng = random.Random(seed)
    seconds = 1.7
    rush, low = Band(1.7), Band(1.1)
    turn = wander(rng, seconds, 7)
    glow = [(hz * rng.uniform(0.996, 1.004), rng.uniform(2.0, 5.0), rng.uniform(0.0, 6.0), life)
        for hz, life in ((207.7, 0.62), (311.1, 0.55), (415.3, 0.46), (622.3, 0.36), (932.3, 0.27))]
    phase = [0.0] * len(glow)
    deep = 0.0
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        up, down = ramp(t, 0.0, 0.24), ramp(t, 0.24, 0.85)
        hz = 240.0 + 1150.0 * up - 1190.0 * down
        y = 1.5 * rush.run(x, hz * (1.0 + 0.08 * turn(t))) * ramp(t, 0.0, 0.1) * (1.0 - ramp(t, 0.3, 1.0))
        y += 0.8 * low.run(x, 170.0) * up * (1.0 - ramp(t, 0.3, 0.9))
        deep += 2.0 * math.pi * (46.0 + 62.0 * math.exp(-t / 0.3)) / RATE
        y += (0.62 * math.sin(deep) + 0.26 * math.sin(2.0 * deep)) * ramp(t, 0.0, 0.05) * math.exp(-max(t - 0.12, 0.0) / 0.3)
        for k, (f, beat, own, life) in enumerate(glow):  # it sinks as it fades
            phase[k] += 2.0 * math.pi * f * (1.0 - 0.13 * ramp(t, 0.1, 1.1)) / RATE
            y += 0.1 * math.sin(phase[k]) * (0.7 + 0.3 * math.sin(beat * 6.28 * t + own)) * ramp(t, 0.0, 0.07) * math.exp(-t / life)
        out.append(y)
    return room(out, 0.3, 1.1)


def save(name, sound):
    end = len(sound) - 1
    fade = int(0.06 * RATE)
    peak = max(abs(x) for x in sound) / 0.89
    data = array.array("h", (int(32767 * x / peak * min((end - i) / fade, 1.0)) for i, x in enumerate(sound)))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())


if __name__ == "__main__":
    for n in (1, 2, 3):
        save("shot_water_%d" % n, jet(40 + n))
    for n in (1, 2):
        save("portal_%d" % n, portal(70 + n))
