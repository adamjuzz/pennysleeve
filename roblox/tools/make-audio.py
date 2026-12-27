#!/usr/bin/env python3
"""Makes every sound and song of the game from nothing: only maths, no recordings.

    python3 tools/make-audio.py            makes everything in audio/
    python3 tools/make-audio.py bark boss  only these
    python3 tools/make-audio.py --check    measures the finished files

Needs numpy (pip install numpy) and ffmpeg. The tunes are written out below and were made up for this game.
A song is a circle: a note that rings past the end carries on at the start, so the loop has no seam.
"""
import os
import subprocess
import sys
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
TAU = 2 * np.pi
PEAK = 10 ** (-3.4 / 20)  # a bit under -3 dB, because ogg can overshoot
rng = np.random.default_rng(7)


# ---------- Small helpers ----------
def clock(d):
    return np.arange(int(d * SR)) / SR


def pitch(name):  # "F#4" to Hz
    n = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}[name[0]]
    n += name.count("#") - name[1:].count("b")
    return 440 * 2 ** ((n + 12 * int(name[-1]) - 57) / 12)


def fade(x, a=0.002, b=0.01):  # no clicks at either end
    x = np.array(x, dtype=float)
    a, b = min(len(x) // 2, max(1, int(a * SR))), min(len(x) // 2, max(1, int(b * SR)))
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    return x


def band(x, lo=0, hi=20000, soft=0.35):  # keeps lo to hi, with soft edges. Works on a circle
    n = len(x)
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1e-6)
    g = np.ones_like(f)
    if lo:
        g *= 1 / (1 + (lo / f) ** (2 / soft))
    if hi < 20000:
        g *= 1 / (1 + (f / hi) ** (2 / soft))
    return np.fft.irfft(np.fft.rfft(x, axis=0) * (g if x.ndim == 1 else g[:, None]), n, axis=0)


def hiss(d, lo=0, hi=20000):
    x = band(rng.standard_normal(int(d * SR)), lo, hi)
    return x / (np.std(x) + 1e-9) * 0.3


def sweep(f):  # a phase from a list of frequencies, one for each sample
    return TAU * np.cumsum(f) / SR


def line(d, *pts):  # a curve through (time, value) points
    return np.interp(clock(d), [p[0] for p in pts], [p[1] for p in pts])


def glide(d, a, b, k=1.0):  # frequency from a to b
    u = np.linspace(0, 1, int(d * SR)) ** k
    return a * (b / a) ** u


def tones(phase, amps, f):  # a sum of harmonics; any above 15 kHz are left out, so nothing aliases
    top = np.max(f)
    out = np.zeros(len(phase))
    for i, a in enumerate(amps):
        k = i + 1
        if a and k * top < 15000:
            out += a * np.sin(k * phase)
    return out


def buzz(n, p=1.0, odd=False):
    return [0 if odd and k % 2 == 0 else 1 / k ** p for k in range(1, n + 1)]


def mix(*parts):  # (sound, start in seconds, loudness)
    n = max(int(t * SR) + len(x) for x, t, _ in parts)
    out = np.zeros(n)
    for x, t, g in parts:
        i = int(t * SR)
        out[i:i + len(x)] += x * g
    return out


# ---------- Toy instruments: frequency and length in, sound out ----------
def ring(f, d, parts):  # struck things: (ratio, loudness, seconds to fade)
    t = clock(d)
    return fade(sum(a * np.sin(TAU * f * r * t) * np.exp(-t / s) for r, a, s in parts if f * r < 16000), 0.001, 0.03)


def glock(f, d):
    return ring(f, 0.9, [(1, 1, 0.28), (2.756, 0.34, 0.12), (5.4, 0.13, 0.05), (8.9, 0.05, 0.02)])


def toypiano(f, d):
    return ring(f, 0.7, [(1, 1, 0.2), (2.01, 0.45, 0.14), (3.03, 0.3, 0.09), (5.2, 0.16, 0.05), (7.1, 0.08, 0.03)])


def string(f, d, pick, dull, ringtime):  # a plucked string: high harmonics die first
    t = clock(d)
    out = np.zeros(len(t))
    for k in range(1, 24):
        if k * f > 13000:
            break
        out += np.sin(np.pi * k * pick) / k ** 0.9 * np.sin(TAU * k * f * t * (1 + 0.00012 * k * k)) * np.exp(-t / ringtime * (1 + dull * k))
    return fade(out, 0.002, 0.03)


def uke(f, d):
    return string(f, 0.55, 0.23, 0.28, 0.42)


def pizz(f, d):
    return string(f, 0.4, 0.37, 0.7, 0.26)


def bass(f, d):  # plucked funk bass with a soft thumb
    d = max(0.12, d)
    t = clock(d + 0.05)
    x = string(f, d + 0.05, 0.31, 0.16, 0.85) + 0.5 * np.sin(TAU * f * t) * np.exp(-t / 0.5)
    return fade(np.tanh(x * 1.2), 0.003, 0.05)


def tuba(f, d):
    d = max(0.14, d)
    t = clock(d + 0.06)
    env = np.minimum(1, t / 0.028) * (0.62 + 0.38 * np.exp(-t / 0.12))
    ph = sweep(f * (1 - 0.05 * np.exp(-t / 0.02)))
    out = sum(a * np.sin(k * ph) * env ** (0.7 + 0.35 * k) for k, a in enumerate([1, 0.75, 0.5, 0.34, 0.2, 0.12, 0.07], 1))
    return fade(out, 0.004, 0.06)


def reed(f, d):  # a toy clarinet
    t = clock(d + 0.04)
    vib = 1 + 0.006 * np.sin(TAU * 5.4 * t) * np.clip((t - 0.16) / 0.2, 0, 1)
    env = np.minimum(1, t / 0.018) * (0.75 + 0.25 * np.exp(-t / 0.15))
    ff = f * vib * (1 - 0.025 * np.exp(-t / 0.015))
    amps = [1, 0.06, 0.42, 0.05, 0.2, 0.04, 0.1, 0.02, 0.05]
    return fade(tones(sweep(ff), amps, ff) * env, 0.006, 0.045)


def brass(f, d):
    t = clock(d + 0.05)
    env = np.minimum(1, t / 0.03) * (0.66 + 0.34 * np.exp(-t / 0.1))
    ph = sweep(f * (1 - 0.03 * np.exp(-t / 0.025)) * (1 + 0.004 * np.sin(TAU * 5.6 * t) * np.clip((t - 0.2) / 0.2, 0, 1)))
    out = np.zeros(len(t))
    for k in range(1, 15):
        if k * f > 12000:
            break
        out += np.sin(k * ph) / k ** 0.75 * env ** (1 + 0.3 * k) / (1 + (k * f / 3600) ** 2)
    return fade(out, 0.004, 0.05)


def whistle(f, d):  # lips, with a bit of air and a slide into the note
    t = clock(d + 0.06)
    ff = f * (1 - 0.06 * np.exp(-t / 0.03)) * (1 + 0.009 * np.sin(TAU * 5.2 * t) * np.clip((t - 0.12) / 0.2, 0, 1))
    x = np.sin(sweep(ff)) + 0.09 * np.sin(2 * sweep(ff))
    return fade(x * np.minimum(1, t / 0.03) + 0.06 * hiss(len(t) / SR + 1e-6, f * 0.8, f * 2)[:len(t)], 0.012, 0.06)


def ghost(f, d):  # a wobbly singing saw
    t = clock(d + 0.16)
    ff = f * (1 - 0.09 * np.exp(-t / 0.06)) * (1 + 0.014 * np.sin(TAU * 5.8 * t) * np.clip(t / 0.35, 0, 1))
    return fade((np.sin(sweep(ff)) + 0.16 * np.sin(2 * sweep(ff)) + 0.06 * np.sin(3 * sweep(ff))) * np.minimum(1, t / 0.07), 0.02, 0.15)


def squeeze(f, d):  # squeeze box, for the chords
    t = clock(d + 0.04)
    x = sum(tones(TAU * f * q * t + p, buzz(8, 1.25), f * q) for q, p in ((1, 0), (1.006, 1.7)))
    return fade(x * 0.5, 0.012, 0.04)


# ---------- Drums ----------
def kick(d=0.26):
    t = clock(d)
    return fade(np.sin(sweep(48 + 130 * np.exp(-t / 0.022))) * np.exp(-t / 0.085) + 0.15 * hiss(d, 1500, 5000) * np.exp(-t / 0.004), 0.001, 0.03)


def snare(d=0.2):
    t = clock(d)
    return fade(0.55 * np.sin(sweep(185 + 90 * np.exp(-t / 0.012))) * np.exp(-t / 0.045) + 1.1 * hiss(d, 1100, 8500) * np.exp(-t / 0.05), 0.001, 0.03)


def hat(d=0.06, s=0.016):
    return fade(hiss(d, 6500, 13500) * np.exp(-clock(d) / s) * 1.6, 0.001, 0.01)


def openhat():
    return hat(0.24, 0.075)


def shaker():
    t = clock(0.08)
    return fade(hiss(0.08, 4500, 11000) * np.sin(np.pi * np.clip(t / 0.07, 0, 1)) ** 2, 0.004, 0.01)


def clap():
    t = clock(0.2)
    env = sum(np.where(t >= s, np.exp(-(t - s) / q), 0) for s, q in ((0, 0.006), (0.011, 0.006), (0.023, 0.045)))
    return fade(hiss(0.2, 900, 5200) * env, 0.001, 0.03)


def wood(f=900):
    return ring(f, 0.12, [(1, 1, 0.022), (1.51, 0.5, 0.014), (2.7, 0.2, 0.008)])


def cowbell():
    t = clock(0.22)
    x = sum(tones(TAU * f * t, buzz(9, 1, True), f) for f in (562, 845))
    return fade(band(x, 500, 5500) * np.exp(-t / 0.055), 0.001, 0.03)


def tom(f=120):
    t = clock(0.34)
    return fade(np.sin(sweep(f * (1 + 0.6 * np.exp(-t / 0.03)))) * np.exp(-t / 0.11) + 0.12 * hiss(0.34, 400, 3000) * np.exp(-t / 0.015), 0.001, 0.05)


def crash():
    t = clock(1.4)
    return fade(hiss(1.4, 3000, 13000) * np.exp(-t / 0.38), 0.002, 0.2)


# ---------- The band ----------
def level(x):  # every note and drum hit gets the same strength, so the numbers in the songs mean the same for all of them
    n = int(0.04 * SR)
    e = np.convolve(x ** 2, np.ones(n) / n, "valid" if len(x) > n else "full")
    return x * 0.3 / np.sqrt(e.max())


CHORDS = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 10), "m7": (0, 3, 10)}
NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]


def chord(name):  # "Bb7" to the root (0 to 11) and the kind
    r = name[:2] if name[1:2] in ("b", "#") else name[:1]
    return round(12 * np.log2(pitch(r + "4") / pitch("C4"))) % 12, name[len(r):]


def hz(n):  # half steps above C0
    return pitch("C0") * 2 ** (n / 12)


class Song:
    """bpm, bars of 16 steps, swing 0 to 0.33 (how late every second step is)."""

    def __init__(self, bpm, bars, swing=0.0, room=1.0, loop=True, tail=0.0):
        self.step, self.bars, self.swing, self.loop, self.room = 15 / bpm, bars, swing, loop, room
        self.n = int(round((bars * 16 * self.step + tail) * SR))
        self.dry, self.wet = np.zeros((self.n, 2)), np.zeros((self.n, 2))
        self.cache = {}

    def when(self, bar, s):
        i = int(np.floor(s))
        return (bar * 16 + s + (self.swing if i % 2 else 0)) * self.step

    def put(self, x, bar, s, gain=1.0, pan=0.0, wet=0.2):
        i = int(self.when(bar, s) * SR)
        at = np.arange(i, i + len(x))
        if self.loop:
            at %= self.n
        else:
            at = at[at < self.n]
            x = x[:len(at)]
        a = (pan + 1) * np.pi / 4
        y = x[:, None] * np.array([np.cos(a), np.sin(a)]) * gain * 1.414
        self.dry[at] += y  # a note is always shorter than the song, so no place comes twice
        self.wet[at] += y * wet

    def note(self, inst, f, bar, s, steps, gain, pan=0.0, wet=0.2, short=0.92):
        key = (inst.__name__, round(f, 2), steps, short)
        if key not in self.cache:
            self.cache[key] = level(inst(f, steps * self.step * short))
        self.put(self.cache[key], bar, s, gain * (0.93 + 0.14 * rng.random()), pan, wet)

    def tune(self, bar, text, *voices):
        """One bar after another, split by |. "D5.3" is a D for three steps, "-.4" is quiet for four.
        voices: (instrument, loudness, octaves up, pan)"""
        for k, part in enumerate(text.rstrip("|").split("|")):
            s = 0
            for tok in part.split():
                n, l = tok.split(".")
                l = int(l)
                if n != "-":
                    for inst, g, up, pan in voices:
                        self.note(inst, pitch(n) * 2 ** up, bar + k, s, l, g * (1.08 if s % 4 == 0 else 1), pan)
                s += l
            assert s == 16 or not self.loop, f"bar {bar + k} has {s} steps: {part}"

    def changes(self, bar, text):  # chords: "G | C D7" gives half a bar to each of two
        for k, part in enumerate(text.rstrip("|").split("|")):
            c = part.split()
            for i, name in enumerate(c):
                yield bar + k, i * 16 // len(c), 16 // len(c), *chord(name)

    def comp(self, bar, text, inst, hits, g, low=48, pan=0.0, steps=1.6, wet=0.2):
        for b, s0, l, root, kind in self.changes(bar, text):
            for h in hits:
                if h < l:
                    for i, n in enumerate(CHORDS[kind]):
                        n += root + low
                        while n >= low + 12:
                            n -= 12
                        self.note(inst, hz(n), b, s0 + h, steps, g, pan + (i - 1) * 0.12, wet)

    def low(self, bar, text, inst, hits, g, base=24):  # bass: hits are (step, half steps over the root, length)
        for b, s0, l, root, kind in self.changes(bar, text):
            for h, up, n in hits:
                if h < l:
                    q = root + base + (12 if root < 4 else 0)
                    if up == 4 and "m" in kind:
                        up = 3
                    self.note(inst, hz(q + up), b, s0 + h, n, g, 0, 0.05)

    def drum(self, bars, sound, text, g, pan=0.0, wet=0.12):  # "x..o" is loud, nothing, nothing, soft
        fixed = None if callable(sound) else level(sound)
        for b in bars:
            for s, c in enumerate(text.replace(" ", "")):
                if c != ".":
                    self.put(level(sound()) if fixed is None else fixed, b, s, g * (1 if c == "x" else 0.5) * (0.92 + 0.16 * rng.random()), pan, wet)

    def done(self):
        t = clock(1.1 * self.room)
        ir = np.stack([band(rng.standard_normal(len(t)) * np.exp(-t / (0.2 * self.room)), 350, 5200) for _ in range(2)], 1)
        ir[:int(0.012 * SR)] = 0
        ir /= np.sqrt(np.sum(ir ** 2, 0))
        n = self.n if self.loop else self.n + len(t)
        w = np.fft.irfft(np.fft.rfft(self.wet, n, axis=0) * np.fft.rfft(ir, n, axis=0), n, axis=0)[:self.n]
        x = self.dry + w * 0.9
        x = band(x + 0.9 * band(x, 2600), 38, 15000, 0.5)  # a bit more sparkle
        x = limit(x)
        if not self.loop:
            for c in x.T:
                c[:] = fade(c, 0.001, 0.25)
        return x


def limit(x, loud=-17.0):  # turns the whole song to one loudness, and dips for the highest peaks instead of clipping them
    n, size = len(x), 256
    for _ in range(3):
        x = x * 10 ** (loud / 20) / np.sqrt(np.mean(x ** 2))
        p = np.abs(x).max(1)
        p = np.pad(p, (0, -n % size)).reshape(-1, size).max(1)
        p = np.max([np.roll(p, i) for i in range(-5, 6)], 0)  # looks around, and over the end to the start
        g = np.minimum(1, PEAK / p)
        w = np.hanning(9)[1:-1]
        g = sum(np.roll(g, i - 3) * v for i, v in enumerate(w / w.sum()))
        at = (np.arange(len(g)) + 0.5) * size
        x = x * np.interp(np.arange(n), at, g, period=n)[:, None]
    return x * min(1, PEAK / np.abs(x).max())


def master(x):  # for one sound effect
    x = np.tanh(x / np.max(np.abs(x)) * 1.3)
    x = fade(x - np.mean(x), 0.001, 0.012)
    return x / np.max(np.abs(x)) * PEAK


# ---------- Songs ----------
def street():  # a street parade with a funky bass
    S = Song(120, 32, 0.12)
    A = "G|G|C|G|Em|A7|C D7|G"
    A2 = "G|G|C|G|Em|A7|C D7|G"
    B = "Em|B7|C|G|Am|D7|G E7|A7 D7"
    C = "G7|C7|G7|C7|D#|F|D7|D7"
    six = ("D5.3 B4.3 D5.2 E5.2 D5.2 -.4|A#4.1 B4.3 D5.2 -.2 G5.3 D5.3 -.2|E5.3 C5.3 E5.2 G5.2 E5.2 -.4|"
           "D#5.1 E5.1 D5.2 B4.4 -.2 D5.2 B4.2 G4.2|E5.3 G5.3 F#5.2 E5.2 B4.2 -.4|C#5.3 E5.3 D5.2 C#5.2 A4.2 -.4|")
    S.tune(0, six + "C5.2 E5.2 G5.2 E5.2 F#5.2 E5.2 D5.2 C5.2|B4.3 D5.3 G5.4 -.2 D5.1 D#5.1 E5.2", (reed, 0.34, 0, -0.15))
    S.tune(8, six + "C5.2 E5.2 A5.2 G5.2 F#5.2 D5.2 E5.2 F#5.2|G5.4 -.2 G4.2 G5.4 -.4", (reed, 0.3, 0, -0.15), (glock, 0.2, 1, 0.3))
    S.tune(16, "-.2 B4.2 E5.2 F#5.2 G5.4 F#5.2 E5.2|D#5.6 B4.2 -.8|-.2 G4.2 C5.2 D5.2 E5.4 D5.2 C5.2|B4.6 D5.2 -.8|"
           "-.2 A4.2 C5.2 E5.2 A5.4 G5.2 E5.2|F#5.3 E5.3 D5.2 C5.2 A4.2 -.4|B4.2 D5.2 G5.2 D5.2 G#4.2 B4.2 E5.2 D5.2|"
           "C#5.4 E5.4 D5.2 C5.2 A4.2 F#4.2", (brass, 0.3, 0, 0.1))
    S.tune(16, "-.16|-.8 F#5.2 A5.2 B5.2 -.2|-.16|-.8 G5.2 B5.2 D6.2 -.2|-.16|-.12 F#5.2 A5.2|-.16|-.16", (toypiano, 0.26, 0, 0.35))
    riff = "G4.1 -.1 G4.1 A#4.2 -.1 D5.2 -.2 C5.2 A#4.2 G4.2|-.16|"
    S.tune(24, riff + riff + "D#5.2 G5.2 A#5.2 G5.2 D#5.4 -.4|F5.2 A5.2 C6.2 A5.2 F5.4 -.4|"
           "F#5.2 -.2 F#5.2 -.2 A5.2 F#5.2 D5.2 -.2|C5.2 D5.2 E5.2 F#5.2 A5.2 F#5.2 E5.2 D5.2", (toypiano, 0.34, 0, 0.25), (pizz, 0.3, -1, -0.25))
    S.tune(24, "-.16|-.4 E4.1 -.1 G4.1 -.1 A#4.2 -.2 G4.2 -.2|-.16|-.4 E4.1 -.1 G4.1 -.1 A#4.2 -.2 C5.2 -.2|-.16|-.16|-.16|-.16", (brass, 0.3, 0, -0.2))
    funk = [(0, 0, 3), (3, 0, 1), (6, 7, 2), (8, 0, 2), (10, 12, 2), (12, 7, 2), (14, 4, 2)]
    S.low(0, A + "|" + A2, bass, funk, 0.4)
    S.low(16, B, tuba, [(0, 0, 3), (4, 7, 2), (8, 0, 3), (12, 7, 2), (14, 4, 2)], 0.42)
    S.low(24, C, bass, [(0, 0, 2), (3, 0, 1), (5, 12, 1), (7, 10, 1), (8, 0, 2), (11, 0, 1), (13, 7, 1), (14, 10, 2)], 0.42)
    S.comp(0, A, uke, [2, 6, 10, 13, 14], 0.13, 53, 0.3)
    S.comp(8, A2, uke, [2, 6, 10, 13, 14], 0.13, 53, 0.3)
    S.comp(16, B, squeeze, [4, 6, 12, 14], 0.075, 53, -0.3, 1.2)
    S.comp(28, "D#|F|D7|D7", squeeze, [0, 6, 12], 0.08, 53, -0.3, 1.6)
    al = range(32)
    S.drum(al, kick(), "x.....o.x.o.....", 0.62, 0, 0.03)
    S.drum([b for b in al if b % 8 != 7], snare(), "....x..o.o..x...", 0.3)
    S.drum([7, 15, 23, 31], snare(), "....x..ox.oxx.xx", 0.3)
    S.drum(range(24), hat, "x.o.x.o.x.o.x.oo", 0.13, 0.25)
    S.drum(range(8, 16), clap(), "....x.......x...", 0.2, -0.1)
    S.drum(range(24, 32), shaker, "xoxoxoxoxoxoxoxo", 0.2, 0.3)
    S.drum(range(24, 28), cowbell(), "x...x..o..x.x...", 0.09, -0.35)
    S.drum([16, 24], crash(), "x...............", 0.12, 0.2)
    return S.done()


def menu():  # a lazy afternoon on the porch, whistling
    S = Song(108, 32, 0.3, 1.2)
    A = "F|Dm|Gm|C7|F|F7|Bb C|F"
    B = "Bb|Bbm|F|D7|G7|G7|C7|C7"
    six = ("A4.4 C5.2 F5.4 E5.2 C5.4|D5.6 A4.2 -.8|Bb4.4 D5.2 G5.4 F5.2 D5.4|E5.6 C5.2 -.8|"
           "C5.2 F5.2 A5.4 G5.2 F5.2 C5.4|Eb5.4 C5.2 A4.2 -.4 A4.2 Bb4.2|")
    end1, end2 = "D5.4 F5.4 E5.2 G5.2 Bb5.4|A5.4 F5.6 -.6", "D5.2 C5.2 Bb4.2 D5.2 C5.2 D5.2 E5.2 G5.2|F5.6 -.2 C5.2 F5.2 -.4"
    S.tune(0, six + end1, (whistle, 0.3, 0, -0.1))
    S.tune(8, six + end2, (whistle, 0.26, 0, -0.1), (glock, 0.15, 1, 0.35))
    S.tune(16, "F5.6 D5.2 Bb4.4 D5.4|F5.6 Db5.2 Bb4.4 Db5.4|C5.4 A4.2 C5.2 F5.4 -.4|F#5.4 D5.2 F#5.2 A5.4 -.4|"
           "G5.4 F5.2 D5.2 B4.4 D5.4|F5.4 D5.2 B4.2 G4.4 -.4|C5.2 D5.2 E5.2 F5.2 G5.2 A5.2 Bb5.2 G5.2|E5.4 G5.4 C5.4 -.4", (reed, 0.27, 0, 0.12))
    S.tune(24, six + end2, (whistle, 0.24, 0, -0.1), (toypiano, 0.2, 0, 0.3))
    answer = "-.16|-.8 F5.2 A5.2 D6.2 -.2|-.16|-.8 G5.2 Bb5.2 C6.2 -.2|"
    S.tune(0, answer + "-.16|-.16|-.16|-.8 C6.2 A5.2 F5.2 -.2", (toypiano, 0.17, 0, 0.35))
    S.tune(24, answer + "-.16|-.16|-.16|-.16", (glock, 0.13, 0, -0.35))
    oom = [(0, 0, 3), (8, 7, 3), (14, 4, 2)]
    S.low(0, A + "|" + A, bass, oom, 0.4)
    S.low(16, B, tuba, [(0, 0, 3), (4, 0, 2), (8, 7, 3), (12, 7, 2)], 0.36)
    S.low(24, A, bass, oom, 0.4)
    S.comp(0, A + "|" + A + "|" + B + "|" + A, uke, [4, 7, 12, 15], 0.15, 53, 0.22, wet=0.25)
    S.comp(16, B, squeeze, [0, 8], 0.05, 53, -0.3, 7)
    S.drum(range(32), kick(), "x.......x.......", 0.42, 0, 0.03)
    S.drum(range(4, 32), shaker, "o.x.o.xoo.x.o.xo", 0.17, -0.3)
    S.drum(range(8, 32), wood(780), "....x.......x..o", 0.16, 0.3)
    S.drum(range(16, 32), clap(), "............x...", 0.12, 0)
    return S.done()


def night():  # tiptoeing past the garages
    S = Song(126, 32, 0.0, 1.8)
    A = "Dm|Dm|Bb|A7|Dm|Gm|Bb A7|Dm"
    B = "Gm|Dm|A7|Dm|Gm|C7|F|A7"
    C = "Dm|Dm|Eb|Eb|Dm|Dm|Bb|A7"
    creep = ("D5.2 -.1 D5.1 F5.2 E5.2 C#5.2 D5.2 -.4|A4.2 -.1 A4.1 D5.2 C5.2 G#4.2 A4.2 -.4|D5.2 -.1 D5.1 F5.2 D5.2 Bb4.4 -.4|"
             "C#5.2 E5.2 G5.2 E5.2 C#5.4 -.4|F5.2 -.1 F5.1 A5.2 G5.2 E5.2 F5.2 -.4|D5.2 -.1 D5.1 G5.2 F5.2 D5.2 Bb4.2 -.4|"
             "Bb4.2 D5.2 F5.2 Bb5.2 A5.2 G5.2 E5.2 C#5.2|D5.4 -.4 A4.2 G#4.2 A4.2 -.2")
    S.tune(0, creep, (pizz, 0.42, 0, -0.2), (reed, 0.13, -1, 0.2))
    S.tune(8, creep, (pizz, 0.36, 0, -0.2), (reed, 0.2, -1, 0.2), (glock, 0.12, 1, 0.4))
    S.tune(16, "Bb5.8 A5.4 G5.4|A5.12 F5.4|E5.6 F5.2 G5.4 E5.4|F5.12 -.4|Bb5.8 D6.4 Bb5.4|G5.12 E5.4|A5.6 G5.2 F5.4 C5.4|E5.8 C#5.4 -.4", (ghost, 0.24, 0, 0.05))
    tick = "D4.2 F4.2 A4.2 F4.2 D4.2 F4.2 G#4.2 A4.2|"
    odd = "Eb4.2 G4.2 Bb4.2 G4.2 Eb4.2 G4.2 A4.2 Bb4.2|"
    S.tune(24, tick + tick + odd + odd, (pizz, 0.36, 0, -0.25))
    S.tune(28, tick + tick + "Bb4.2 D5.2 F5.2 D5.2 Bb4.2 D5.2 E5.2 F5.2|A4.2 C#5.2 E5.2 G5.2 A5.4 -.4", (pizz, 0.34, 0, -0.25), (toypiano, 0.2, 1, 0.3))
    S.tune(24, "-.16|-.8 A5.8|-.16|-.8 Bb5.8|-.16|-.8 D6.8|-.16|-.16", (ghost, 0.15, 0, 0.3))
    tip = [(0, 0, 2), (4, 7, 1), (8, 0, 2), (11, 0, 1), (12, 7, 1), (14, 12, 1)]
    S.low(0, A + "|" + A, bass, tip, 0.42)
    S.low(16, B, bass, [(0, 0, 3), (6, 7, 2), (8, 12, 2), (10, 7, 2), (14, 0, 2)], 0.42)
    S.low(24, C, tuba, [(0, 0, 2), (3, 0, 1), (6, 0, 2), (8, 0, 2), (11, 0, 1), (14, 7, 2)], 0.38)
    S.comp(8, A, squeeze, [4, 12], 0.06, 53, -0.3, 1)
    S.comp(16, B, uke, [2, 4, 7, 10, 12, 15], 0.11, 53, 0.3)
    S.comp(24, C, squeeze, [3, 11], 0.07, 53, -0.3, 1)
    S.drum(range(32), kick(), "x.......x..o....", 0.55, 0, 0.03)
    S.drum(range(8, 32), snare(), "....o.......x...", 0.24, 0, 0.3)
    S.drum(range(32), wood(1150), "x...o...x...o...", 0.1, 0.4, 0.4)
    S.drum(range(32), wood(860), "..o...o...o...oo", 0.1, -0.4, 0.4)
    S.drum(range(8, 32), hat, "o.x.o.x.o.x.o.xo", 0.12, 0.25)
    S.drum(range(24, 32), tom(110), "......x.......xo", 0.3, -0.2)
    S.drum([15, 23, 31], tom(150), "........x.x.xxxx", 0.25, 0.2)
    S.drum([16], crash(), "x...............", 0.1)
    return S.done()


def boss():  # a very large somebody marches down the street
    S = Song(144, 32, 0.0, 1.2)
    A = "Cm|Cm|Ab|G7|Cm|Cm|Fm G7|Cm"
    B = "Fm|Cm|Fm|Cm|Ab|Eb|D7|G7"
    C = "Cm|Db|Cm|Db|Fm|Fm|G7|G7"
    big = ("C5.3 C5.1 G5.4 F#5.2 G5.2 Eb5.4|C5.3 C5.1 G5.4 Ab5.2 G5.2 -.4|C5.3 C5.1 Ab5.4 G5.2 Ab5.2 Eb5.4|D5.3 D5.1 F5.4 D5.2 B4.2 G4.4|"
           "C5.3 C5.1 G5.4 F#5.2 G5.2 Eb5.4|C5.2 Eb5.2 G5.2 C6.2 Bb5.2 G5.2 -.4|Ab5.2 F5.2 C5.2 F5.2 G5.2 F5.2 D5.2 B4.2|C5.4 -.2 G4.2 C5.4 -.4")
    S.tune(0, big, (brass, 0.3, -1, -0.12), (brass, 0.16, 0, 0.2))
    S.tune(8, big, (brass, 0.3, 0, -0.1), (brass, 0.2, -1, 0.15), (glock, 0.13, 1, 0.35))
    S.tune(16, "C5.2 F5.2 Ab5.4 G5.2 F5.2 -.4|Eb5.2 G5.2 C6.4 Bb5.2 G5.2 -.4|Ab5.3 Ab5.3 G5.2 F5.4 -.4|G5.3 G5.3 F5.2 Eb5.4 -.4|"
           "Eb5.2 Ab5.2 C6.4 Bb5.4 Ab5.4|G5.4 Bb5.4 G5.4 Eb5.4|F#5.3 A5.3 F#5.2 D5.4 -.4|G5.2 F5.2 D5.2 B4.2 G4.2 B4.2 D5.2 F5.2", (reed, 0.32, 0, 0.1), (toypiano, 0.2, 0, -0.3))
    stomp = "C4.2 -.2 C4.2 Eb4.2 F#4.2 G4.2 -.4|Db4.2 -.2 Db4.2 F4.2 Ab4.2 F4.2 -.4|"
    S.tune(24, stomp, (brass, 0.36, 0, -0.1))
    S.tune(26, stomp, (brass, 0.3, 0, -0.1), (brass, 0.2, 1, 0.2))
    S.tune(28, "F4.2 Ab4.2 C5.2 Ab4.2 F5.2 C5.2 Ab4.2 C5.2|Ab4.2 C5.2 F5.2 C5.2 Ab5.2 F5.2 C5.2 F5.2|G5.4 D5.4 B4.4 G4.4|G4.2 B4.2 D5.2 F5.2 G5.2 B5.2 D6.2 -.2",
           (reed, 0.28, 0, 0.1), (toypiano, 0.2, 0, -0.3))
    march = [(0, 0, 2), (4, 7, 2), (8, 0, 2), (11, 0, 1), (12, 7, 2), (14, 4, 1)]
    S.low(0, A + "|" + A + "|" + B, tuba, march, 0.46)
    S.low(24, C, tuba, [(0, 0, 2), (2, 0, 1), (4, 0, 2), (8, 0, 2), (10, 12, 1), (12, 7, 2)], 0.46)
    S.comp(0, A + "|" + A, squeeze, [2, 6, 10, 14], 0.08, 53, 0.3, 1)
    S.comp(16, B, uke, [2, 3, 6, 10, 11, 14], 0.12, 53, 0.3)
    S.comp(28, "Fm|Fm|G7|G7", brass, [0, 6, 12], 0.09, 53, 0, 1.6)
    S.drum(range(32), kick(), "x...o...x..ox...", 0.62, 0, 0.03)
    S.drum([b for b in range(32) if b % 4 != 3], snare(), "..o.x.oo..o.x.o.", 0.26)
    S.drum([3, 7, 11, 15, 19, 23, 27, 31], snare(), "..o.x.oox.xxxoxx", 0.26)
    S.drum(range(8, 32), hat, "x.o.x.o.x.o.x.o.", 0.12, 0.25)
    S.drum(range(32), tom(82), "x.......x.......", 0.36, -0.15, 0.2)
    S.drum(range(16, 24), cowbell(), "x...x...x...x.x.", 0.07, -0.35)
    S.drum([0, 8, 16, 24], crash(), "x...............", 0.13, 0.2)
    return S.done()


def jingle_win():
    S = Song(132, 2, 0.0, 1.2, False, 0.7)
    S.tune(0, "G4.1 -.1 C5.2 E5.2 D5.1 E5.1 G5.4 A5.2 B5.2|C6.6 G5.2 C6.4", (brass, 0.32, 0, -0.1), (glock, 0.22, 1, 0.3))
    S.low(0, "C|C", tuba, [(0, 0, 2), (4, 7, 2), (8, 0, 2), (12, 7, 2)], 0.4)
    S.comp(0, "C|C", uke, [2, 6, 8, 10], 0.16, 53, 0.2)
    S.comp(1, "C", squeeze, [0, 8], 0.09, 53, 0, 4)
    S.drum([0], snare(), "x.oox.oox.oxxxxx", 0.24)
    S.drum([1], kick(), "x.......x.......", 0.6)
    S.drum([1], crash(), "x.......x.......", 0.16)
    return S.done()


def jingle_lose():  # slips, stumbles and sits down. Not too sad
    S = Song(112, 2, 0.2, 1.2, False, 0.5)
    S.tune(0, "Eb5.2 -.1 C5.1 D5.2 B4.2 Bb4.2 G4.2 Ab4.2 F#4.2|G4.3 -.1 Eb4.2 -.2 C4.6", (reed, 0.36, 0, -0.1), (pizz, 0.34, 0, 0.2))
    S.low(0, "Cm|Cm", tuba, [(0, 0, 2), (4, 7, 2), (8, 0, 2), (12, 7, 2)], 0.4)
    S.comp(0, "Cm|Cm", squeeze, [2, 6, 10], 0.08, 53, 0.2, 1)
    S.drum([1], tom(90), "..........x.....", 0.6)
    S.drum([1], wood(700), "............x.xx", 0.2, 0.3)
    return S.done()


# ---------- Sound effects ----------
def env(d, s):
    return np.exp(-clock(d) / s)


def bloop(d, a, b, s, amps=(1, 0.2, 0.08), k=1.0):  # a tone that slides
    f = glide(d, a, b, k)
    return fade(tones(sweep(f), amps, f) * env(d, s), 0.002, 0.01)


def sfx_shot():  # nail gun: a tap and a puff of air
    return mix((bloop(0.09, 900, 240, 0.018), 0, 0.8), (hiss(0.09, 2000, 9000) * env(0.09, 0.011), 0, 0.9))


def sfx_pop():  # a bubble
    return mix((bloop(0.11, 330, 980, 0.035, (1, 0.1), 0.6), 0, 1), (hiss(0.03, 1500, 7000) * env(0.03, 0.004), 0, 0.5))


def sfx_boom():  # round and soft, like a big drum in a cartoon
    d = 0.95
    t = clock(d)
    a = np.sin(sweep(44 + 120 * np.exp(-t / 0.06))) * env(d, 0.24)
    b = band(rng.standard_normal(len(t)), 250, 1400) * env(d, 0.13)
    return mix((fade(a), 0, 1), (fade(b), 0, 1.6), (bloop(0.3, 420, 150, 0.07, (1, 0.5, 0.3)), 0, 0.5), (hiss(0.2, 800, 5000) * env(0.2, 0.03), 0, 0.9))


def sfx_star():  # firework: a thump, then glitter
    parts = [(bloop(0.3, 220, 60, 0.08), 0, 0.8), (hiss(0.5, 1800, 9000) * env(0.5, 0.09), 0, 0.6)]
    for i in range(14):
        parts.append((ring(rng.uniform(2200, 5200), 0.12, [(1, 1, 0.03), (2.7, 0.3, 0.015)]), 0.08 + i * 0.045 + rng.random() * 0.03, 0.26 * 0.9 ** i))
    return mix(*parts)


def sfx_coin():
    return mix((ring(pitch("B5"), 0.09, [(1, 1, 0.05), (3, 0.25, 0.02)]), 0, 0.7), (ring(pitch("F#6"), 0.36, [(1, 1, 0.1), (3, 0.2, 0.03)]), 0.06, 0.9))


def notes(inst, text, gap, g=1.0):
    return mix(*[(inst(pitch(n), 0.12), i * gap, g) for i, n in enumerate(text.split())])


def sfx_take():
    return notes(toypiano, "G5 B5 E6", 0.065)


def sfx_bags():  # look up: groceries
    return mix((notes(glock, "E6 C6 E6 G6", 0.1), 0, 0.8), (notes(uke, "C5 G4 C5 E5", 0.1), 0, 0.7))


def voice(d, f, forms, p=1.1, rough=0.0):  # a cartoon throat: buzz through two or three mouth shapes
    ph = sweep(f * (1 + rough * band(rng.standard_normal(len(f)), 0, 90) * 6))
    out = np.zeros(len(f))
    for k in range(1, 40):
        if k * np.max(f) > 12000:
            break
        g = sum(a / (1 + ((k * f - c) / w) ** 2) for c, w, a in forms)
        out += np.sin(k * ph) / k ** p * g
    return out


def sfx_hurt():  # "oof"
    d = 0.24
    f = line(d, (0, 250), (0.05, 300), (d, 150))
    return fade(voice(d, f, [(520, 130, 1), (1000, 160, 0.6), (2500, 300, 0.12)]) * line(d, (0, 0), (0.015, 1), (0.1, 0.8), (d, 0)) + 0.1 * hiss(d, 500, 3000)[:int(d * SR)] * env(d, 0.05))


def sfx_slip():  # a slide whistle going up, then a squeak
    d = 0.32
    f = glide(d, 520, 1900, 1.4) * (1 + 0.01 * np.sin(TAU * 26 * clock(d)))
    return fade(tones(sweep(f), (1, 0.25, 0.1), f) * line(d, (0, 0), (0.03, 1), (0.24, 0.9), (d, 0)), 0.005, 0.03)


def sfx_clang():  # a dustbin lid
    return mix((ring(610, 0.7, [(1, 0.8, 0.16), (1.47, 0.7, 0.2), (2.09, 0.6, 0.14), (2.56, 0.5, 0.1), (3.9, 0.35, 0.07), (5.3, 0.25, 0.04)]), 0, 1), (hiss(0.05, 2500, 9000) * env(0.05, 0.007), 0, 0.8))


def sfx_bark():  # a small dog: "arf", the voice jumps up and drops while the mouth opens and shuts
    def arf(d, up):
        f = line(d, (0, 420 * up), (0.03, 760 * up), (0.07, 700 * up), (d, 380 * up))
        c1, c2 = line(d, (0, 600), (0.04, 1250), (d, 700)), line(d, (0, 1500), (0.04, 2300), (d, 1400))
        x = voice(d, f, [(c1, 260, 1), (c2, 350, 0.8), (3900, 600, 0.25)], 0.6, 0.02)
        x += 0.5 * hiss(d, 1200, 4500)[:len(x)] * line(d, (0, 1), (0.03, 0.5), (d, 0.1))
        return fade(x * line(d, (0, 0), (0.008, 1), (0.07, 0.8), (d, 0)), 0.002, 0.02)
    return mix((arf(0.13, 1), 0, 1), (arf(0.12, 1.08), 0.19, 0.8))


def sfx_launch():  # thoomp: out of a tube
    d = 0.4
    return mix((bloop(0.2, 130, 420, 0.06, (1, 0.4, 0.2)), 0, 1), (fade(band(rng.standard_normal(int(d * SR)), 700, 3500) * line(d, (0, 0), (0.05, 1), (d, 0)), 0.01, 0.05), 0.03, 0.45))


def horn_note(f, d):  # a rubber-ball horn
    t = clock(d)
    ff = f * (1 - 0.06 * np.exp(-t / 0.03)) * line(d, (0, 1), (d * 0.8, 1), (d, 0.9))
    return fade(voice(d, ff, [(900, 300, 1), (1700, 350, 0.7), (2900, 500, 0.3)], 0.5) * line(d, (0, 0), (0.02, 1), (d * 0.8, 0.8), (d, 0)))


def sfx_horn():
    return mix((horn_note(233, 0.17), 0, 1), (horn_note(233, 0.34), 0.24, 1))


def sfx_shout():  # a grumpy "hrrr-ah!" from somebody big and silly
    d = 0.5
    t = clock(d)
    f = line(d, (0, 110), (0.2, 135), (0.3, 190), (d, 120)) * (1 + 0.05 * np.sin(TAU * 27 * t) * line(d, (0, 1), (0.25, 0.6), (d, 0.2)))
    c1, c2 = line(d, (0, 350), (0.2, 400), (0.3, 780), (d, 600)), line(d, (0, 1000), (0.3, 1350), (d, 1100))
    return fade(voice(d, f, [(c1, 140, 1), (c2, 190, 0.7), (2600, 350, 0.2)], 0.7, 0.01) * line(d, (0, 0), (0.04, 0.6), (0.27, 1), (d, 0)))


def sfx_spray():  # a short squirt, played again and again
    d = 0.2
    return fade(hiss(d, 2200, 7500) * line(d, (0, 0), (0.03, 1), (d, 0)) * (1 + 0.3 * np.sin(TAU * 34 * clock(d))), 0.01, 0.04)


def sfx_boing():  # a spring: the pitch wobbles while it dies
    d = 0.55
    t = clock(d)
    f = 210 * (1 + 0.5 * np.exp(-t / 0.2) * np.sin(TAU * (9 + 14 * t) * t + 0.6))
    return fade(tones(sweep(f), (1, 0.55, 0.4, 0.2, 0.12), f) * env(d, 0.16))


def sfx_zap():  # friendly electricity
    d = 0.24
    t = clock(d)
    f = glide(d, 1500, 420) * (1 + 0.18 * np.sign(np.sin(TAU * 62 * t)))
    return fade(mix((tones(sweep(f), buzz(7, 1.1), f) * env(d, 0.08), 0, 0.7), (hiss(d, 3000, 9500) * env(d, 0.05) * (np.sin(TAU * 95 * t) > 0), 0, 0.7)))


def sfx_suck():  # backwards and upwards, then a plop
    d = 0.5
    x = band(rng.standard_normal(int(d * SR)), 400, 2600) * np.linspace(0, 1, int(d * SR)) ** 1.8 * 0.7
    f = glide(d, 170, 640, 1.6)
    x = x + tones(sweep(f), (1, 0.4, 0.2), f) * np.linspace(0, 1, len(x)) ** 1.5 * 0.7
    return mix((fade(x, 0.01, 0.012), 0, 1), (sfx_pop(), d - 0.01, 1))


def sfx_ice():  # tinkling, with a crunch
    parts = [(hiss(0.12, 2500, 8000) * env(0.12, 0.025), 0, 0.7)]
    for i, f in enumerate((2093, 3136, 2637, 3951, 3520, 4699)):
        parts.append((ring(f, 0.35, [(1, 1, 0.07), (2.76, 0.3, 0.03)]), i * 0.035, 0.45 * 0.88 ** i))
    return mix(*parts)


def sfx_roll():  # wheels on the pavement
    d = 0.6
    t = clock(d)
    x = band(rng.standard_normal(len(t)), 180, 1500) * (0.55 + 0.45 * np.sign(np.sin(TAU * 19 * t))) * line(d, (0, 0), (0.06, 1), (0.35, 0.8), (d, 0))
    parts = [(fade(band(x, 100, 2500)), 0, 1)] + [(wood(420 + 50 * (i % 2)), 0.03 + i * 0.105, 0.6 * 0.85 ** i) for i in range(5)]
    return mix(*parts)


def sfx_beat():  # one hit on the dance floor
    return mix((kick(0.3), 0, 1), (clap(), 0, 0.8), (bloop(0.16, 330, 330, 0.06, buzz(6)), 0, 0.4))


def sfx_crack():  # a wooden crate
    return mix((wood(520), 0, 0.9), (wood(740), 0.028, 0.8), (wood(390), 0.07, 0.8), (hiss(0.16, 900, 6000) * env(0.16, 0.03), 0, 0.9), (hiss(0.1, 700, 4000) * env(0.1, 0.02), 0.07, 0.6), (tom(140)[:int(0.2 * SR)] * line(0.2, (0, 1), (0.2, 0))[:int(0.2 * SR)], 0, 0.5))


def sfx_kick():  # whoosh and a big soft thump
    d = 0.2
    w = fade(band(rng.standard_normal(int(d * SR)), 500, 2600) * line(d, (0, 0), (0.11, 1), (d, 0)), 0.01, 0.02)
    return mix((w, 0, 0.6), (bloop(0.28, 420, 90, 0.08, (1, 0.6, 0.35, 0.2)), 0.1, 1.1), (hiss(0.05, 600, 3500) * env(0.05, 0.01), 0.1, 0.6))


def sfx_win():
    return mix((notes(brass, "C5 E5 G5", 0.11), 0, 0.6), (brass(pitch("C6"), 0.42), 0.33, 0.7), (brass(pitch("E5"), 0.42), 0.33, 0.4), (glock(pitch("C7"), 1)[:int(0.6 * SR)] * line(0.6, (0, 1), (0.4, 1), (0.6, 0)), 0.33, 0.35))


def sfx_lose():  # "uh-oh": also used when a boss turns up
    return mix((tuba(pitch("G3"), 0.16), 0, 0.8), (reed(pitch("G4"), 0.16), 0, 0.5), (tuba(pitch("C#3"), 0.4), 0.24, 0.9), (reed(pitch("C#4"), 0.4), 0.24, 0.5), (tom(80), 0.24, 0.7))


def sfx_up():
    return mix((notes(toypiano, "C5 E5 G5 C6 E6", 0.06), 0, 0.7), (notes(reed, "C5 E5 G5 C6 E6", 0.06), 0, 0.35))


MUSIC = {"menu": menu, "street": street, "night": night, "boss": boss}
JINGLES = {"jingle_win": jingle_win, "jingle_lose": jingle_lose}
def sfx_tune():  # a music box, one little turn
    return notes(glock, "G5 E6 C6 G6 C6", 0.07)


def sfx_quack():  # a very large bath duck
    d = 0.34
    f = line(d, (0, 210), (0.06, 330), (d, 230))
    return fade(voice(d, f, [(900, 220, 1), (1700, 320, 0.8), (3000, 500, 0.3)], 0.5, 0.03) * line(d, (0, 0), (0.03, 1), (0.2, 0.7), (d, 0)))


# ---------- Buttons and menus: wood, a toy piano and a paper bag ----------
def sfx_hover():  # a fingernail on a bottle
    return ring(pitch("E7"), 0.06, [(1, 1, 0.012), (2.7, 0.2, 0.005)])


def sfx_press():  # a knock on a wooden crate
    return mix((wood(620), 0, 1), (bloop(0.1, 260, 150, 0.025), 0, 0.7))


def bag(d):
    return hiss(d, 1800, 8000) * env(d, 0.05) * (0.6 + 0.4 * np.sin(TAU * 38 * clock(d)))


def sfx_open():  # a paper bag opens, two notes up
    return fade(mix((bag(0.2), 0, 0.5), (toypiano(pitch("C5"), 0.1), 0, 0.6), (toypiano(pitch("G5"), 0.1), 0.07, 0.8))[:int(0.42 * SR)], 0.002, 0.15)


def sfx_close():  # the same two notes down, and shut
    return fade(mix((toypiano(pitch("G5"), 0.1), 0, 0.7), (toypiano(pitch("C5"), 0.1), 0.07, 0.7), (wood(420), 0.08, 0.6))[:int(0.4 * SR)], 0.002, 0.15)


def sfx_set():  # a buckle clicks shut
    return fade(mix((wood(1500), 0, 0.7), (wood(1050), 0.05, 0.9), (glock(pitch("A5"), 0.1), 0.06, 0.6))[:int(0.5 * SR)], 0.001, 0.2)


def sfx_good():  # a full till: up the scale and coins on top
    return mix((notes(toypiano, "C5 E5 G5 C6", 0.08), 0, 0.7), (notes(glock, "C6 E6 G6 C7", 0.08), 0, 0.35), (sfx_coin(), 0.3, 0.5))


def sfx_bad():  # two dull knocks and a low grunt: locked
    return mix((wood(240), 0, 1), (reed(pitch("E3"), 0.08), 0, 0.5), (wood(190), 0.14, 1), (reed(pitch("C3"), 0.14), 0.14, 0.6))


SFX = {k[4:]: f for k, f in list(globals().items()) if k.startswith("sfx_")}


# ---------- Writing and measuring ----------
def save(name, x, quality):
    os.makedirs(OUT, exist_ok=True)
    assert np.all(np.isfinite(x)), name
    ch = x.shape[1] if x.ndim > 1 else 1
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    "-c:a", "libvorbis", "-q:a", str(quality), os.path.join(OUT, name + ".ogg")], input=x.astype("<f4").tobytes(), check=True)


def load(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(OUT, name + ".ogg"), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").reshape(-1, 1 if name in SFX else 2).astype(float)


def db(v):
    return 20 * np.log10(max(v, 1e-9))


def check():
    bad = 0
    print("name          secs   peak    rms  quiet  dc     seam   low/mid/high %   centre")
    for name in [*MUSIC, *JINGLES, *SFX]:
        path = os.path.join(OUT, name + ".ogg")
        if not os.path.exists(path):
            print(name, "MISSING")
            bad += 1
            continue
        x = load(name)
        m, d = x.mean(1), len(x) / SR
        n = max(1, int(0.05 * SR))
        blocks = np.array([np.sqrt(np.mean(m[i:i + n] ** 2)) for i in range(0, max(1, len(m) - n + 1), n)])
        quiet = np.mean(blocks < 10 ** (-50 / 20)) * 100
        p = np.abs(np.fft.rfft(m)) ** 2
        f = np.fft.rfftfreq(len(m), 1 / SR)
        part = [p[(f >= a) & (f < b)].sum() / p.sum() * 100 for a, b in ((0, 250), (250, 2500), (2500, 23000))]
        mid = (p * f).sum() / p.sum()
        # The jump from the last sample to the first, next to the usual jump inside the song
        seam = np.abs(x[0] - x[-1]).max()
        usual = np.percentile(np.abs(np.diff(x, axis=0)).max(1), 99)
        wrong = []
        peak, rms = np.abs(x).max(), np.sqrt(np.mean(x ** 2))
        if not np.all(np.isfinite(x)):
            wrong.append("NaN")
        if not -6 < db(peak) < -2:
            wrong.append("peak")
        if abs(m.mean()) > 0.01:
            wrong.append("dc")
        if name in MUSIC:
            if not 45 <= d <= 90:
                wrong.append("length")
            if seam > usual:
                wrong.append("seam")
            if quiet > 1 or not -24 < db(rms) < -12:
                wrong.append("loudness")
        elif name in SFX and not 0.05 <= d <= 1.25:
            wrong.append("length")
        bad += len(wrong) > 0
        print(f"{name:12s} {d:6.2f} {db(peak):6.1f} {db(rms):6.1f} {quiet:5.1f}% {m.mean():6.3f} {seam:.3f}/{usual:.3f}  {part[0]:3.0f}/{part[1]:3.0f}/{part[2]:3.0f}  {mid:6.0f} Hz {' '.join(wrong)}")
    size = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT))
    print(f"{len(os.listdir(OUT))} files, {size / 1e6:.2f} MB, {'ALL GOOD' if not bad else f'{bad} WRONG'}")
    return bad


def main():
    global rng
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    if "--check" in sys.argv:
        sys.exit(1 if check() else 0)
    for name, fn in {**MUSIC, **JINGLES, **SFX}.items():
        if want and name not in want:
            continue
        rng = np.random.default_rng(sum(map(ord, name)))  # the same file every time
        x = fn()
        save(name, x if name in MUSIC or name in JINGLES else master(x), 4 if name in MUSIC else 5)
    sys.exit(1 if check() else 0)


if __name__ == "__main__":
    main()
