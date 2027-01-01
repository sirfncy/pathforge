#!/usr/bin/env python3
"""The sounds the game makes itself, out of nothing but noise and sines (no recordings, so nobody's
licence to mind): the Water Cannon's jet, the Portal closing and opening, two Twinstones that are linked,
a monster that bursts and one that heals the others, a boss that draws breath and roars, and the shell
that closes round it and breaks; and what the Slow and Storm Towers and their upgrades strike with. Writes assets/audio/sfx/*.wav.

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


def stones(rng, start, end, land):
    """Heavy stones grind through the earth from start to end, and land if they are to."""
    earth, deep, grit = Band(0.8), Band(0.7), Band(1.3)
    drag, catch = wander(rng, 5.0, 24), wander(rng, 5.0, 47)
    turned = [0.0]

    def at(t):
        x = rng.uniform(-1.0, 1.0)
        moves = ramp(t, start, start + 0.12) * (1.0 - ramp(t, end - 0.1, end + 0.04)) * (0.62 + 0.38 * drag(t))
        y = 14.0 * deep.run(earth.run(x, 118.0 + 26.0 * drag(t)), 130.0)
        y = (y + 0.3 * grit.run(x, 780.0 + 300.0 * catch(t)) * max(catch(t), 0.0)) * moves
        after = t - end
        if land and after > 0.0:
            turned[0] += 2.0 * math.pi * (43.0 + 48.0 * math.exp(-after / 0.05)) / RATE
            y += (1.5 * math.sin(turned[0]) + 0.6 * x * math.exp(-after / 0.02)) * math.exp(-after / 0.13)
        return y
    return at


def portal(seed):
    """Air and light are pulled down a deep well, and then its stones sink into the ground."""
    rng = random.Random(seed)
    seconds = 3.0
    ground = stones(rng, 0.98, 2.12, True)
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
        out.append(y + 0.42 * ground(t))
    return room(out, 0.3, 1.1)


def portal_open(seed):
    """The stones rise, and light wells up between them."""
    rng = random.Random(seed)
    seconds = 3.6
    ground = stones(rng, 0.0, 1.3, False)
    rush = Band(1.5)
    turn = wander(rng, seconds, 6)
    glow = [(hz * rng.uniform(0.997, 1.003), rng.uniform(2.0, 4.0), rng.uniform(0.0, 6.0), life)
        for hz, life in ((155.6, 0.95), (207.7, 0.9), (311.1, 0.8), (415.3, 0.66), (622.3, 0.5))]
    phase = [0.0] * len(glow)
    deep = 0.0
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        open_ = t - 1.34  # the whirl begins
        y = 0.5 * ground(t)
        swell = ramp(t, 0.7, 1.4)
        y += 1.0 * rush.run(x, (260.0 + 700.0 * ramp(open_, -0.2, 0.3) - 420.0 * ramp(open_, 0.3, 1.1)) * (1.0 + 0.08 * turn(t))) * ramp(open_, -0.35, 0.05) * (1.0 - ramp(open_, 0.1, 1.0))
        if open_ > 0.0:
            deep += 2.0 * math.pi * (52.0 + 30.0 * math.exp(-open_ / 0.12)) / RATE
            y += 0.6 * math.sin(deep) * ramp(open_, 0.0, 0.02) * math.exp(-open_ / 0.28)
        for k, (f, beat, own, life) in enumerate(glow):  # it rises into its chord
            phase[k] += 2.0 * math.pi * f * (0.89 + 0.11 * ramp(t, 0.7, 1.5)) / RATE
            y += 0.12 * math.sin(phase[k]) * (0.72 + 0.28 * math.sin(beat * 6.28 * t + own)) * swell * math.exp(-max(open_, 0.0) / life)
        out.append(y)
    return room(out, 0.32, 1.3)


def link(seed):
    """A stone rings, a breath of air runs over to its twin, and that answers a fifth higher."""
    rng = random.Random(seed)
    seconds = 1.8
    air = Band(1.4)
    rings = [(start, hz * ratio * rng.uniform(0.998, 1.002), size, life, rng.uniform(0.0, 6.0))
        for start, hz in ((0.0, 207.7), (0.24, 311.1))
        for ratio, size, life in ((0.5, 0.5, 0.5), (1.0, 1.0, 0.6), (2.01, 0.42, 0.36), (2.74, 0.2, 0.17), (5.2, 0.06, 0.05))]
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        y = 0.9 * air.run(rng.uniform(-1.0, 1.0), 420.0 + 900.0 * ramp(t, 0.02, 0.26) - 560.0 * ramp(t, 0.26, 0.8)) * ramp(t, 0.0, 0.2) * (1.0 - ramp(t, 0.22, 0.8))
        for start, hz, size, life, own in rings:
            if t > start:
                y += 0.3 * size * math.sin(2.0 * math.pi * hz * (t - start) + own) * ramp(t - start, 0.0, 0.012) * math.exp(-(t - start) / life)
        out.append(y)
    return room(out, 0.34, 1.2)


def burst(seed):
    """A taut skin gives way: a dull thump, a wet tear, and what was in it patters down."""
    rng = random.Random(seed)
    seconds = 0.85
    tear, wet, low = Band(1.1), Band(2.2), Band(0.8)
    turn = wander(rng, seconds, 38)
    deep = 0.0
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        deep += 2.0 * math.pi * (52.0 + 88.0 * math.exp(-t / 0.035)) / RATE
        y = 1.1 * math.sin(deep) * ramp(t, 0.0, 0.004) * math.exp(-t / 0.085)
        y += 1.5 * tear.run(x, 330.0 + 900.0 * math.exp(-t / 0.05) + 90.0 * turn(t)) * ramp(t, 0.0, 0.006) * math.exp(-t / 0.07)
        y += 1.6 * wet.run(x, 640.0 + 330.0 * turn(t)) * max(turn(t * 0.93 + 0.05), 0.0) * ramp(t, 0.02, 0.08) * math.exp(-t / 0.16)
        y += 0.9 * low.run(x, 170.0) * ramp(t, 0.0, 0.02) * math.exp(-t / 0.13)
        out.append(y)
    for _ in range(17):  # drops
        start = rng.uniform(0.07, 0.6)
        hz = rng.uniform(260.0, 820.0)
        long = rng.uniform(0.014, 0.034)
        size = rng.uniform(0.07, 0.2) * (1.0 - 0.6 * start)
        first = int(start * RATE)
        turned = 0.0
        for i in range(min(int(long * 5 * RATE), len(out) - first)):
            t = i / RATE
            turned += 2.0 * math.pi * hz * (1.0 - 0.35 * min(t / long, 1.6)) / RATE
            out[first + i] += size * math.sin(turned) * math.exp(-t / long) * ramp(t, 0.0, 0.002)
    return room(out, 0.14, 0.4)


def mend(seed):
    """A breath over embers: they glow up, crackle, and sink again."""
    rng = random.Random(seed)
    seconds = 1.5
    air, warm = Band(1.2), Band(0.9)
    turn = wander(rng, seconds, 8)
    glow = [(hz * rng.uniform(0.997, 1.003), rng.uniform(2.0, 4.5), rng.uniform(0.0, 6.0), size)
        for hz, size in ((146.8, 1.0), (220.0, 0.8), (293.7, 0.6), (349.2, 0.45), (587.3, 0.14))]
    phase = [0.0] * len(glow)
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        swell = ramp(t, 0.0, 0.38) * math.exp(-max(t - 0.38, 0.0) / 0.3)
        y = 0.5 * air.run(x, 620.0 + 520.0 * swell + 60.0 * turn(t)) * swell
        y += 0.6 * warm.run(x, 210.0) * swell
        for k, (f, beat, own, size) in enumerate(glow):
            phase[k] += 2.0 * math.pi * f * (0.985 + 0.015 * ramp(t, 0.0, 0.4)) / RATE
            y += 0.16 * size * math.sin(phase[k]) * (0.75 + 0.25 * math.sin(beat * 6.28 * t + own)) * swell
        out.append(y)
    for _ in range(9):  # they crackle
        first = int(rng.uniform(0.12, 0.95) * RATE)
        loud, hz = rng.uniform(0.03, 0.09), rng.uniform(1500.0, 3200.0)
        for i in range(int(0.012 * RATE)):
            out[first + i] += loud * math.sin(2.0 * math.pi * hz * i / RATE) * math.exp(-i / RATE / 0.0022)
    return room(out, 0.3, 0.9)


def growl(rng, seconds, low, high, force):
    """A huge throat: slow, uneven pulses of air through three cavities, and breath between them."""
    throat = [Band(3.0), Band(3.6), Band(3.2)]
    air, chest = Band(0.8), Band(1.4)
    rough, drift = wander(rng, seconds, 46), wander(rng, seconds, 6)
    phase = 0.0
    last = 0.0
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        push = force(t)
        phase += (low + (high - low) * push) * (1.0 + 0.16 * rough(t) + 0.05 * drift(t)) / RATE
        cycle = phase % 1.0
        pulse = math.exp(-cycle * 7.0) * (1.0 - 0.45 * (int(phase) % 2)) - 0.14
        x = 1.6 * (pulse - 0.45 * last)
        last = pulse
        noise = rng.uniform(-1.0, 1.0)
        x += noise * (0.03 + 0.14 * math.exp(-cycle * 5.0)) * push
        open_ = 0.6 + 0.6 * push
        y = 1.0 * throat[0].run(x, 190.0 * open_) + 0.85 * throat[1].run(x, 470.0 * open_) + 0.3 * throat[2].run(x, 1050.0 * open_)
        y += 1.1 * chest.run(x, 88.0) + 0.04 * air.run(noise, 1700.0) * push
        out.append(math.tanh(3.4 * y * push) * 0.8)
    return out


def roar(seed):
    """It opens its jaws, bellows, and lets it die away in a rattle."""
    rng = random.Random(seed)
    slack = wander(rng, 2.1, 9)

    def force(t):
        return ramp(t, 0.0, 0.13) * (1.0 - ramp(t, 0.75, 1.95)) * (0.86 + 0.14 * slack(t))
    out = growl(rng, 2.1, 34.0, 74.0, force)
    for i in range(int(0.6 * RATE)):  # the ground answers
        t = i / RATE
        out[i] += 0.3 * math.sin(2.0 * math.pi * (30.0 * t + 1.6 * (1.0 - math.exp(-t * 14.0)))) * ramp(t, 0.0, 0.03) * math.exp(-t / 0.16)
    return room(out, 0.36, 1.5)


def breath(seed):
    """The air it draws in first."""
    rng = random.Random(seed)
    seconds = 1.35
    wind, hiss, low = Band(1.5), Band(1.1), Band(2.0)
    flutter = wander(rng, seconds, 24)
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        swell = ramp(t, 0.0, 1.0) ** 1.5 * (1.0 - ramp(t, 1.05, 1.25))
        y = wind.run(x, 260.0 + 520.0 * swell) + 0.35 * hiss.run(x, 1300.0 + 900.0 * swell) + 0.8 * low.run(x, 95.0)
        out.append(y * swell * (0.8 + 0.2 * flutter(t)))
    return room(out, 0.3, 1.0)


def ward(seed):
    """Glass that sets: a low hum swells, and small cracks run through it."""
    rng = random.Random(seed)
    seconds = 1.3
    grit = Band(1.6)
    tones = [(98.0, 1.0), (147.5, 0.7), (233.0, 0.4), (392.6, 0.22), (631.0, 0.1)]
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        swell = ramp(t, 0.0, 0.5) * math.exp(-max(t - 0.5, 0.0) / 0.22)
        y = 0.9 * grit.run(rng.uniform(-1.0, 1.0), 300.0 + 700.0 * swell) * swell
        for hz, size in tones:
            y += 0.2 * size * math.sin(2.0 * math.pi * hz * t * (0.97 + 0.03 * ramp(t, 0.0, 0.5))) * swell
        out.append(y)
    for _ in range(12):
        shard(out, rng, rng.uniform(0.1, 0.62), rng.uniform(900.0, 2300.0), rng.uniform(0.02, 0.06), 0.006)
    return room(out, 0.34, 1.1)


def shard(out, rng, at, hz, loud, ring):
    """One splinter of glass rings: two tones that do not quite agree."""
    first = int(at * RATE)
    own = rng.uniform(1.4, 1.9)
    for i in range(min(int(ring * 7.0 * RATE), len(out) - first)):
        t = i / RATE
        out[first + i] += loud * (math.sin(2.0 * math.pi * hz * t) + 0.5 * math.sin(2.0 * math.pi * hz * own * t)) * math.exp(-t / ring) * min(t / 0.0006, 1.0)


def ward_broken(seed):
    """Thick glass gives way: a dull blow, and splinters that rain down."""
    rng = random.Random(seed)
    seconds = 1.5
    crunch, body = Band(0.8), Band(1.2)
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        y = 1.1 * crunch.run(x, 1500.0 * math.exp(-t * 3.0) + 500.0) * math.exp(-t / 0.07)
        y += 1.2 * body.run(x, 170.0) * math.exp(-t / 0.11)
        y += 0.6 * math.sin(2.0 * math.pi * (56.0 * t + 1.2 * (1.0 - math.exp(-t * 22.0)))) * math.exp(-t / 0.12)
        out.append(y * ramp(t, 0.0, 0.003))
    for _ in range(46):
        at = 0.01 + rng.expovariate(4.2)
        if at < seconds - 0.1:
            shard(out, rng, at, rng.uniform(850.0, 3400.0), rng.uniform(0.03, 0.13) * math.exp(-at * 1.6), rng.uniform(0.01, 0.045))
    return room(out, 0.3, 1.0)


def chill(seed):
    """The Slow Tower's pulse: cold air breathes out, and frost rings faintly in it."""
    rng = random.Random(seed)
    seconds = 1.0
    air, low = Band(1.1), Band(1.0)
    turn = wander(rng, seconds, 11)
    tones = [(hz * rng.uniform(0.996, 1.004), size, life, rng.uniform(0.0, 6.0))
        for hz, size, life in ((174.6, 1.0, 0.24), (261.6, 0.7, 0.2), (349.2, 0.5, 0.16), (523.3, 0.22, 0.12), (784.0, 0.08, 0.08))]
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        swell = ramp(t, 0.0, 0.07) * math.exp(-max(t - 0.07, 0.0) / 0.17)
        y = 1.1 * air.run(x, 380.0 + 700.0 * math.exp(-t / 0.14) + 60.0 * turn(t)) * swell + 0.9 * low.run(x, 150.0) * swell
        for hz, size, life, own in tones:  # they sink a little as they fade
            y += 0.24 * size * math.sin(2.0 * math.pi * hz * (t - 0.1 * t * t) + own) * ramp(t, 0.0, 0.025) * math.exp(-t / life)
        out.append(y)
    for _ in range(7):
        shard(out, rng, rng.uniform(0.04, 0.4), rng.uniform(1100.0, 2400.0), rng.uniform(0.015, 0.04), 0.012)
    return room(out, 0.28, 0.8)


def quake(seed):
    """The Tremor Tower: a blow into the ground, and the earth that rolls away from it."""
    rng = random.Random(seed)
    seconds = 1.0
    earth, grit = Band(0.9), Band(1.2)
    shake = wander(rng, seconds, 27)
    deep = 0.0
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        deep += 2.0 * math.pi * (44.0 + 62.0 * math.exp(-t / 0.04)) / RATE
        y = 1.3 * math.sin(deep) * ramp(t, 0.0, 0.004) * math.exp(-t / 0.13)
        y += 2.6 * earth.run(x, 135.0 + 30.0 * shake(t)) * (0.6 + 0.4 * shake(t)) * ramp(t, 0.0, 0.03) * math.exp(-t / 0.22)
        y += 0.5 * grit.run(x, 620.0 + 200.0 * shake(t)) * (math.exp(-t / 0.03) + max(shake(t), 0.0) * math.exp(-t / 0.2))
        out.append(y * ramp(t, 0.0, 0.002))
    return room(out, 0.16, 0.5)


def whirl(seed):
    """The Storm Tower: a tornado tears loose and howls away."""
    rng = random.Random(seed)
    seconds = 1.6
    howl, body, low = Band(3.2), Band(1.0), Band(1.0)
    turn = wander(rng, seconds, 9)
    spin = 0.0
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        spin += 2.0 * math.pi * (5.0 + 5.0 * ramp(t, 0.0, 0.5)) / RATE  # it goes round and round
        loud = ramp(t, 0.0, 0.16) * (1.0 - ramp(t, 0.45, 1.5)) * (0.78 + 0.22 * math.sin(spin))
        rise = ramp(t, 0.0, 0.35) - 0.5 * ramp(t, 0.5, 1.5)
        y = 1.1 * howl.run(x, 300.0 + 360.0 * rise + 70.0 * math.sin(spin) + 50.0 * turn(t))
        y += 1.2 * body.run(x, 460.0 + 240.0 * rise) + 1.5 * low.run(x, 140.0)
        out.append(y * loud)
    return room(out, 0.2, 0.7)


def beam(seed):
    """The Laser: it catches with a snap, and hums as it burns."""
    rng = random.Random(seed)
    seconds = 0.75
    air = Band(1.3)
    jitter = wander(rng, seconds, 60)
    phase = 0.0
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        phase += 2.0 * math.pi * (138.6 + 260.0 * math.exp(-t / 0.03) + 3.0 * jitter(t)) / RATE
        hum = sum(math.sin(k * phase) / k ** 1.25 for k in (1, 2, 3, 4, 6))
        loud = ramp(t, 0.0, 0.006) * (0.55 + 0.45 * math.exp(-t / 0.05)) * (1.0 - ramp(t, 0.16, 0.55))
        y = 0.42 * hum * loud * (0.85 + 0.15 * jitter(t))
        y += 0.9 * air.run(x, 1500.0 + 1300.0 * math.exp(-t / 0.05)) * loud * (0.35 + 0.65 * max(jitter(t), 0.0))
        out.append(y)
    return room(out, 0.18, 0.5)


def thunder(seed):
    """The Thunder Spire: the air cracks open, and the clap rolls off."""
    rng = random.Random(seed)
    seconds = 1.7
    crack, clap, roll = Band(0.6), Band(0.8), Band(0.8)
    drift = wander(rng, seconds, 13)
    strokes = [0.0] + sorted(rng.uniform(0.015, 0.17) for _ in range(5))
    deep = 0.0
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        x = rng.uniform(-1.0, 1.0)
        snap = sum((1.0 if k == 0 else 0.5) * math.exp(-(t - at) / 0.011) for k, at in enumerate(strokes) if t >= at)
        deep += 2.0 * math.pi * (41.0 + 50.0 * math.exp(-t / 0.05)) / RATE
        y = 0.9 * crack.run(x, 1900.0 * math.exp(-t / 0.15) + 500.0) * snap
        y += 1.0 * clap.run(x, 420.0) * ramp(t, 0.0, 0.01) * math.exp(-t / 0.1)
        y += 2.4 * roll.run(x, 105.0 + 25.0 * drift(t)) * (0.6 + 0.4 * drift(t)) * ramp(t, 0.02, 0.1) * math.exp(-t / 0.4)
        y += 0.7 * math.sin(deep) * ramp(t, 0.0, 0.006) * math.exp(-t / 0.15)
        out.append(y * ramp(t, 0.0, 0.0015))
    return room(out, 0.26, 1.1)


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
    save("portal_open", portal_open(75))
    save("link", link(77))
    for n in (1, 2):
        save("split_%d" % n, burst(80 + n))
    for n in (1, 2):
        save("mend_%d" % n, mend(90 + n))
    for n in (1, 2):
        save("roar_%d" % n, roar(100 + n))
    save("breath", breath(105))
    save("ward", ward(107))
    for n in (1, 2):
        save("shatter_%d" % n, ward_broken(110 + n))
    for name, made in (("slow", chill), ("tremor", quake), ("storm", whirl), ("tempest", beam), ("thunder", thunder)):
        for n in (1, 2):
            save("shot_%s_%d" % (name, n), made(120 + n))
