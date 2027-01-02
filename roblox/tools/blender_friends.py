# Sculpted hats, the things of "Your corner", the bee and the robot vacuum. Same form as tools/toys.py: every function gives
# { joint or None: [(shape, colour, weight)], 'extra': { joint: [finished pieces] } }. Hats are in studs, y = 0 is the top of the head.
import math
import sys
from sculpt import *
from buddies import eyes, smile, INK, CREAM
from toys import flower, star, TAU

rod = tube

H, GOLD, WOOD, DARK = math.pi / 2, '#ffc31f', '#c98a4b', '#8a5a3a'
around = lambda n, r, y=0.0, off=0.0: [(math.sin(i / n * TAU + off) * r, y, math.cos(i / n * TAU + off) * r) for i in range(n)]


# ---------- Small helpers ----------
def rnd(prof, k=0):
    """Rounds the corners of an outline. A point is (radius, height) or (radius, height, how round)."""
    out = []
    for i, p in enumerate(prof):
        if len(p) < 3 or i in (0, len(prof) - 1):
            out.append(tuple(p[:2]))
            continue
        a, b, c = (np.array(q[:2], float) for q in prof[i - 1:i + 2])
        u, v = a - b, c - b
        lu, lv = np.linalg.norm(u), np.linalg.norm(v)
        r = min(p[2], lu * 0.49, lv * 0.49)
        s, e, m = b + u / lu * r, b + v / lv * r, k or (2 if r >= 0.1 else 1)
        for t in np.linspace(0, 1, m + 1):
            out.append(tuple((1 - t) ** 2 * s + 2 * t * (1 - t) * b + t * t * e))
    return out


def lathe(prof, n, col, at=(0, 0, 0), k=0, limit=0.95, **o):
    return spin(rnd(prof, k), n, col, at, limit=limit, **o)


def hoop(R, r, col, at=(0, 0, 0), n=22, m=5, **o):
    """A ring that lies flat; rx=H makes it stand."""
    return spin([(R + r * math.cos(a), r * math.sin(a)) for a in np.linspace(-math.pi, math.pi, m + 1)], n, col, at, limit=1.4, **o)


def bead(c, r, col, n=8, **o):
    f = egg(c, r, **o)
    V, T = globe(f, n)
    m = f.egg[2]
    q = ((V - f.egg[0]) @ m) / (f.egg[1] ** 2)
    N = (q / np.linalg.norm(q, axis=1, keepdims=True)) @ m.T
    return V, N, T, np.tile(hue(col), (len(V), 1))


def tint(piece, where, col):
    """Another colour for the corners where `where(points)` is true."""
    v, n, t, c = piece
    c = c.copy()
    c[where(v)] = hue(col)
    return v, n, t, c


def moved(piece, at=(0, 0, 0), rx=0, ry=0, rz=0, about=(0, 0, 0)):
    v, n, t, c = piece
    m, o = turn(rx, ry, rz), np.array(about, float)
    return (v - o) @ m.T + o + np.array(at, float), n @ m.T, t, c


def sheet(fn, nu, nv, thick, col):
    """Cloth: fn(u, v) gives the middle, both from 0 to 1. col(i, j) is the colour of a field, or one colour."""
    V, T, C = [], [], []
    g = np.array([[fn(i / nu, j / nv) for j in range(nv + 1)] for i in range(nu + 1)], float)
    du, dv = np.gradient(g, axis=0), np.gradient(g, axis=1)
    n = np.cross(dv, du)
    n /= np.maximum(1e-9, np.linalg.norm(n, axis=-1, keepdims=True))
    top, low = g + n * thick / 2, g - n * thick / 2
    def quad(a, b, c, d, cc):
        k = len(V)
        V.extend([a, b, c, d]), C.extend([cc] * 4), T.extend([(k, k + 1, k + 2), (k, k + 2, k + 3)])
    pick = col if callable(col) else lambda i, j: col
    N = []
    for i in range(nu):
        for j in range(nv):
            q, c = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)], hue(pick(i, j))
            quad(*[top[a] for a in q], c), N.extend([n[a] for a in q])
            quad(*[low[a] for a in q[::-1]], c * 0.86), N.extend([-n[a] for a in q[::-1]])
    for line, side in (([(i, 0) for i in range(nu + 1)], -1), ([(i, nv) for i in range(nu + 1)], 1)):
        for i in range(nu):
            a, b = (line[i], line[i + 1]) if side < 0 else (line[i + 1], line[i])
            quad(top[a], top[b], low[b], low[a], hue(pick(i, 0 if side < 0 else nv - 1))), N.extend([side * dv[a] / max(1e-9, np.linalg.norm(dv[a]))] * 4)
    for line, side in (([(0, j) for j in range(nv + 1)], -1), ([(nu, j) for j in range(nv + 1)], 1)):
        for j in range(nv):
            a, b = (line[j + 1], line[j]) if side < 0 else (line[j], line[j + 1])
            quad(top[a], top[b], low[b], low[a], hue(pick(0 if side < 0 else nu - 1, j))), N.extend([side * du[a] / max(1e-9, np.linalg.norm(du[a]))] * 4)
    V, N, T, C = np.array(V), np.array(N), np.array(T), np.array(C)
    f = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    bad = (f * N[T].sum(1)).sum(1) < 0
    T[bad] = T[bad][:, ::-1]
    return V, N, T, C


def pillow(c, half, p=3.2, rx=0, ry=0, rz=0):
    """A stuffed cushion: between a ball and a box."""
    c, h, m = np.array(c, float), np.array(half, float), turn(rx, ry, rz)
    big = np.abs(m) @ h
    def f(x):
        q = np.maximum(np.abs((x - c) @ m) / h, 1e-6)
        n = (q ** p).sum(-1) ** (1 / p)
        g = (q / np.maximum(n, 1e-6)[..., None]) ** (p - 1) / h
        return (n - 1) / np.maximum(np.linalg.norm(g, axis=-1), 1e-6)
    return F(f, c - big, c + big)


def helix(a, b, r, turns, wire, col, n=5, per=8):
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    u = np.cross(d, (0, 0, 1.0))
    u /= np.linalg.norm(u)
    w = np.cross(d, u)
    k = int(turns * per)
    return tube([a + (b - a) * i / k + (u * math.cos(i / per * TAU) + w * math.sin(i / per * TAU)) * r for i in range(k + 1)], wire, col, n)


def tube(points, radii, col, n=8, smooth=0):
    """A round rod; smooth: how many extra steps between two points."""
    P = np.array(points, float)
    R = np.broadcast_to(np.array(radii, float), len(P))
    if smooth:
        pad, q, rr = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]), [], []
        for i in range(len(P) - 1):
            a, b, c, d = pad[i:i + 4]
            for s in range(smooth + 1):
                x = s / (smooth + 1)
                q.append(0.5 * (2 * b + (c - a) * x + (2 * a - 5 * b + 4 * c - d) * x * x + (3 * b - a - 3 * c + d) * x ** 3)), rr.append(R[i] + (R[i + 1] - R[i]) * x)
        P, R = np.array(q + [P[-1]]), np.array(rr + [R[-1]])
    v, _, t, c = rod(P, R, col, n)
    key, inv = np.unique(np.round(v, 6), axis=0, return_inverse=True)
    v, nn, t = facets(key, inv.reshape(-1)[t], 1.35)
    return v, nn, t, np.tile(hue(col), (len(v), 1))


def candy(prof, n, cols, twist=0.0, bulge=0.0, m=2, at=(0, 0, 0)):
    """Turned like a lathe, but every one of the n fields around has its own colour. twist: turns from the bottom to the top."""
    out, L = [], len(prof)
    ang = lambda k, a: a + twist * TAU * k / (L - 1)
    for i in range(n):
        V, N, T = [], [], []
        for k, (r, h) in enumerate(prof):
            a_, b_ = prof[max(0, k - 1)], prof[min(L - 1, k + 1)]
            up = np.array([b_[1] - a_[1], a_[0] - b_[0]]) / max(1e-9, math.hypot(b_[1] - a_[1], a_[0] - b_[0]))
            for w in range(m + 1):
                a = ang(k, (i + w / m) / n * TAU)
                q = r + bulge * math.sin(w / m * math.pi)
                V.append((math.sin(a) * q, h, math.cos(a) * q))
                s = (w / m - 0.5) * (0.5 if bulge else 0)
                N.append((math.sin(a + s) * up[0], up[1], math.cos(a + s) * up[0]))
                if k and w:
                    c, d = k * (m + 1) + w, (k - 1) * (m + 1) + w
                    T += [(d - 1, d, c), (d - 1, c, c - 1)]
        out.append((np.array(V) + np.array(at, float), np.array(N), np.array(T), np.tile(hue(cols[i % len(cols)]), (len(V), 1))))
    return out


def coin(p, n, r, col, deep=0.35, seg=14):
    """A round button lying on a skin."""
    v, nn, t, c = lathe([(r, -0.02), (r, r * deep, r * 0.25), (0, r * deep)], seg, col)
    z = np.array(n, float) / np.linalg.norm(n)
    x = np.cross(z, V3(0.2, 0.1, 0.97))
    x /= np.linalg.norm(x)
    m = np.stack([x, z, np.cross(x, z)], 1)
    return v @ m.T + p, nn @ m.T, t, c


def on(f, x, y, back=False):
    p = front(f, x, y, 2.6, back)
    return p, out_of(f, p)


def disc(c, R, r):
    return puck(c, R, r, min(r * 0.9, 0.05), 1)


# ---------- Hats ----------
def cone():
    O, W = '#ff7f1c', '#fff6e6'
    base = join(0.1, brick((0, 0.02, 0), (0.85, 0.075, 0.85), 0.07), disc((0, 0.1, 0), 0.72, 0.05))
    at = lambda y: 0.6 - 0.47 * (y - 0.1) / 1.42
    def part(a, b, c, more=0.0):
        return spin([(at(a) + more * 0.2, a), (at(a) + more, a + 0.015), (at(b) + more, b - 0.015), (at(b) + more * 0.2, b)], 26, c, limit=0.7)
    extra = [spin([(0.76, 0.11), (0.66, 0.13), (0.61, 0.17), (at(0.24), 0.24)], 26, O), spin([(at(0.24), 0.24), (at(0.62), 0.62)], 26, O), part(0.62, 0.94, W, 0.014), spin([(at(0.94), 0.94), (at(1.12), 1.12)], 26, O), part(1.12, 1.3, W, 0.012),
             lathe([(at(1.3), 1.3), (at(1.5), 1.5), (0.12, 1.55), (0.085, 1.55), (0.07, 1.45), (0, 1.44)], 20, O)]
    for i in range(4):
        a = (i + 0.5) * H
        extra.append(lathe([(0.13, 0.07), (0.12, 0.115, 0.02), (0, 0.12)], 12, '#ff9a45', (math.sin(a) * 0.93, 0, math.cos(a) * 0.93)))
    return {None: [(base, O, 1)], 'extra': {None: extra}}


def pan():
    iron, extra = '#3f394c', []
    extra.append(lathe([(0, -0.08), (0.74, -0.08, 0.08), (0.93, 0.27, 0.05), (0.99, 0.31, 0.04), (0.97, 0.36, 0.04), (0.88, 0.33, 0.05), (0.72, 0.06, 0.12), (0, 0.05)], 28, iron))
    extra.append(hoop(0.95, 0.035, '#6b6280', (0, 0.345, 0), 28, 5))
    extra += [spin([(0.36, 0.05), (0.38, 0.075), (0.34, 0.1), (0.2, 0.115), (0, 0.12)], 26, '#fffdf5', (0.14, 0, 0.12), limit=1.2, wave=lambda k, a: (0.05 * math.sin(a * 3 + 1) + 0.045 * math.sin(a * 5) if k < 3 else 0, 0)), bead((0.12, 0.13, 0.13), (0.17, 0.12, 0.17), '#ffb81f', 14)]
    handle = join(0.05, bow([(0, 0.22, -0.88), (0, 0.27, -1.1), (0, 0.33, -1.32)], [0.09, 0.075, 0.085], 5), egg((0, 0.2, -0.93), (0.19, 0.1, 0.1)))
    grip = bow([(0, 0.33, -1.3), (0, 0.38, -1.6), (0, 0.4, -1.95), (0, 0.38, -2.12)], [0.105, 0.125, 0.115, 0.09], 5)
    extra += [hoop(0.075, 0.03, '#d5d3dd', (0, 0.38, -2.24), 12, 5), bead((0.09, 0.27, -0.86), 0.04, '#d5d3dd', 7), bead((-0.09, 0.27, -0.86), 0.04, '#d5d3dd', 7), bead((0.17, 0.25, 0.2), (0.04, 0.025, 0.04), '#fff6d0', 7)]
    for x, d, c in ((0, 0, '#c4483a'), (0.055, 0.012, '#ffc9b0')):  # a slice of bacon
        q = [(-0.52 + x + 0.03 * math.sin(i * 1.7), 0.1 + d + 0.045 * math.sin(i * 1.5), -0.42 + i * 0.12) for i in range(8)]
        extra.append(blade(q, [0.05 if d else 0.12] * 8, c, 0.03, 0.0, 0.8))
    return {None: [(handle, iron, 0.7), (grip, '#e8432f', 0.9)], 'extra': {None: extra}}


def party():
    body = limb((0, 0.12, 0), (0, 1.4, 0), 0.59, 0.07)
    body = cut(0.01, body, brick((0, -0.52, 0), (1, 0.48, 1), 0.005))
    cols = ['#ff6fae', '#ffd23e', '#ff6fae', '#4bd5f0', '#ff6fae', '#9be05a']
    stripes = candy([(0.59 - 0.52 * k / 7, 0.02 + 1.42 * k / 7) for k in range(8)], 12, cols, 0.42)
    frill = lathe([(0.5, -0.03), (0.6, 0.0), (0.76, 0.02), (0.74, 0.07), (0.56, 0.1)], 42, '#fff6e6', limit=1.2, wave=lambda k, a: (0, 0.05 * math.sin(a * 14) * (1 if k in (2, 3) else 0)))
    puffs = [bead(V3(0, 1.5, 0) + V3(math.sin(a) * math.cos(b), math.sin(b), math.cos(a) * math.cos(b)) * 0.12, 0.105, ('#ffe27a', '#ffd23e')[i % 2], 7) for i, (a, b) in enumerate([(i * 2.4, math.asin(1 - (i + 0.5) / 5.5)) for i in range(9)])]
    return {'extra': {None: [*stripes, frill, *puffs]}}


def lamp():
    n = 48
    fold = lambda k, a: (0.022 * math.cos(a * 24), 0)
    cloth = tint(spin([(1.0, -0.26), (0.9, 0.06), (0.76, 0.35), (0.62, 0.58), (0.53, 0.76)], n, '#ffe07a', wave=fold, limit=0.5), lambda v: v[:, 1] < -0.2, '#ffcf5a')
    inner = spin([(0.52, 0.74), (0.75, 0.3), (0.97, -0.26)], 24, '#fff3c4')
    extra = [cloth, inner, hoop(1.02, 0.06, '#e8432f', (0, -0.27, 0), 28, 5), hoop(0.53, 0.05, '#e8432f', (0, 0.77, 0), 18, 5), lathe([(0.52, 0.78), (0.3, 0.84), (0.1, 0.87), (0.055, 0.92), (0.05, 1.0)], 16, '#ffcf5a')]
    for x, y, z in around(18, 1.02, -0.36):  # tassels
        extra.append(spin([(0.0, y - 0.12), (0.055, y - 0.07), (0.05, y), (0.02, y + 0.06)], 6, '#ff9a3d', (x, 0, z), limit=1.2))
    extra += [bead((0, 1.08, 0), 0.11, '#ffc31f', 12), *[bead((0.74, -0.42 - i * 0.075, 0.82), 0.024, '#d5d3dd', 5) for i in range(3)], bead((0.74, -0.66, 0.82), 0.05, '#4bd5f0', 8)]
    return {None: [(egg((0, 0.08, 0), (0.42, 0.18, 0.42)), '#e8b93e', 0.5)], 'extra': {None: extra}}


def bananas():
    extra = [hoop(0.69, 0.1, '#3f9a4a', (0, 0, 0), 22, 5)]
    for i in range(7):
        a = i / 7 * TAU
        s, c = math.sin(a), math.cos(a)
        out = [(0.68, 0.0), (0.79, 0.2), (0.86, 0.42), (0.85, 0.64), (0.76, 0.83), (0.68, 0.92), (0.65, 0.98)]
        b = tube([(s * r, y, c * r) for r, y in out], [0.1, 0.145, 0.155, 0.14, 0.1, 0.045, 0.04], '#ffd23e', 7)
        b = tint(b, lambda v: v[:, 1] > 0.895, '#6b4a3a')
        extra.append(tint(b, lambda v: v[:, 1] < 0.1, '#d8d24a'))
        a += TAU / 14
        s, c = math.sin(a), math.cos(a)
        extra.append(blade([(s * 0.7, 0.06, c * 0.7), (s * 0.86, 0.16, c * 0.86), (s * 1.0, 0.15, c * 1.0), (s * 1.1, 0.04, c * 1.1)], [0.05, 0.12, 0.09, 0.01], '#57b85a' if i % 2 else '#6fce62', 0.025, 0.3))
        p = V3(s * 0.8, 0.1, c * 0.8)
        extra.append(bead(p, 0.125, ('#e8432f', '#ff6fae', '#ff9a3d')[i % 3], 10))
        extra.append(bead(p + V3(s * 0.08, 0.07, c * 0.08), 0.03, '#ffe9e0', 5))
    return {'extra': {None: extra}}


def propeller():
    extra, cols, sy = [], ['#4d8fd6', '#ffd23e', '#e8432f', '#4d8fd6', '#9be05a', '#ff8a2e'], 0.6
    for i in range(6):  # six stuffed panels with a seam between them
        V, N, T = [], [], []
        for u in range(6):
            for w in range(5):
                a, e = (i + w / 4) / 6 * TAU, -0.32 + (H + 0.32) * u / 5
                d = V3(math.sin(a) * math.cos(e), math.sin(e) * 0.84, math.cos(a) * math.cos(e))
                V.append(d * V3(1.13, 1, 1.13) * (0.7 + 0.045 * math.sin(w / 4 * math.pi) * math.cos(max(0, e)))), N.append(d + V3(math.cos(a), 0, -math.sin(a)) * (w / 2 - 1) * 0.35)
                if u and w:
                    k = u * 5 + w
                    T += [(k - 6, k - 5, k), (k - 6, k, k - 1)]
        N = np.array(N) / np.linalg.norm(N, axis=1, keepdims=True)
        extra.append((np.array(V), N, np.array(T), np.tile(hue(cols[i]), (30, 1))))
    extra.append(hoop(0.775, 0.06, '#c9331f', (0, -0.215, 0), 24, 5))
    brim = join(0.02, *[egg((0, -0.18, 0.79), (0.5, 0.05, 0.42), rx=0.22), egg((0, -0.17, 0.67), (0.56, 0.05, 0.25), rx=0.1)])
    extra += [lathe([(0.12, 0.57), (0.1, 0.63, 0.02), (0.045, 0.66, 0.02), (0.04, 0.84)], 10, '#ffc31f'), bead((0, 0.92, 0), (0.1, 0.085, 0.1), '#ffc31f', 10)]
    wings = [(join(0.04, egg((g * 0.5, 0.87, 0), (0.42, 0.035, 0.16), rx=g * 0.42), limb((0, 0.87, 0), (g * 0.3, 0.87, 0), 0.05, 0.035)), c, 1) for g, c in ((1, '#ffd23e'), (-1, '#ff6fae'))]
    return {None: [(brim, '#e8432f', 1), *wings], 'extra': {None: extra}}


def fish():
    extra = [lathe([(0, -0.1), (0.5, -0.08, 0.1), (0.8, 0.2, 0.2), (0.87, 0.5, 0.2), (0.76, 0.86, 0.15), (0.64, 0.99)], 28, '#9fe0f6'),
             hoop(0.66, 0.055, '#e8fbff', (0, 1.02, 0), 24, 5), spin([(0.63, 0.97), (0.36, 0.955), (0.2, 0.975), (0, 0.97)], 20, '#4fb9e2')]
    bowl = join(0.1, egg((0, 0.42, 0), (0.86, 0.6, 0.86)))
    sand = [spin([(0.5, -0.11), (0.73, -0.05), (0.79, 0.07), (0.7, 0.16)], 30, '#f3d9a0', limit=1.3, wave=lambda k, a: (0.02 * math.sin(a * 9), 0.03 * math.sin(a * 5) if k == 3 else 0))]
    O, W = '#ff8a1f', '#fff6e6'
    # one fish looks over the edge
    body = join(0.06, egg((0.0, 1.12, 0.04), (0.23, 0.27, 0.3), rx=-0.35), egg((0, 1.0, -0.12), (0.17, 0.2, 0.24)))
    tail = join(0.03, *[bow([(0, 0.98, -0.28), (g * 0.1, 1.14, -0.42), (g * 0.19, 1.3, -0.45)], [0.05, 0.06, 0.035], 4) for g in (1, -1)])
    fin = join(0.03, bow([(0, 1.34, 0.0), (0, 1.46, -0.08), (0, 1.44, -0.18)], [0.05, 0.045, 0.02], 4))
    skins = [(body, O, 1.4), (tail, '#ffb04a', 0.8), (fin, '#ffb04a', 0.7), (patch(body, egg((0, 1.0, 0.3), (0.16, 0.14, 0.2)), 0.008), W, 0.7), 
             *[(egg((g * 0.27, 1.05, 0.05), (0.11, 0.03, 0.07), rz=g * -0.5), '#ffb04a', 0.7) for g in (1, -1)], (ring((0, 1.09, 0.35), 0.035, 0.016), '#d95f10', 0.6)]
    for g in (1, -1):
        q = front(body, g * 0.115, 1.2, 1.5)
        extra += [bead(q, (0.08, 0.09, 0.05), '#ffffff', 9), bead(q + V3(0, 0, 0.032), (0.05, 0.06, 0.028), INK, 8), bead(q + V3(0.016, 0.025, 0.054), 0.018, '#ffffff', 5)]
    # the other swims past the window
    def swim(x, y, g, s):
        f = join(0.03, egg((x, y, 0), (0.19 * s, 0.12 * s, 1)), limb((x - g * 0.17 * s, y, 0), (x - g * 0.32 * s, y + 0.08 * s, 0), 0.03, 0.05 * s), limb((x - g * 0.17 * s, y, 0), (x - g * 0.32 * s, y - 0.08 * s, 0), 0.03, 0.05 * s))
        return F(lambda p: np.where(p[..., 2] > 0, f(p * V3(1, 1, 0)), 1.0), f.lo * V3(1, 1, 0), f.hi)
    side = patch(bowl, swim(0.02, 0.4, 1, 1.25), 0.035, 0.03)
    e = on(bowl, 0.15, 0.44)[0]
    extra += [*sand, bead(e + V3(0, 0, 0.03), (0.035, 0.04, 0.02), INK, 7), bead(e + V3(0.01, 0.015, 0.047), 0.011, '#ffffff', 5)]
    for x, y, r in ((0.42, 0.55, 0.04), (0.47, 0.68, 0.055), (0.38, 0.78, 0.03)):
        extra.append(bead(on(bowl, x, y)[0], r, '#ffffff', 7))
    weed = [(chain([on(bowl, x + 0.03 * math.sin(i * 1.6), 0.02 + i * h)[0] for i in range(6)], [0.05, 0.05, 0.045, 0.04, 0.032, 0.02], 0.01), '#4fb85a', 0.7) for x, h in ((-0.5, 0.11), (-0.38, 0.075))]
    return {None: skins + weed + [(side, O, 1)], 'extra': {None: extra}}


def stars():
    extra = [hoop(0.745, 0.095, '#ff6fae', (0, -0.1, 0), 26, 6)]
    for i, (x, y, z) in enumerate(around(12, 0.825, -0.07, 0.26)):
        extra.append(bead((x, y, z), 0.035, ('#fff6e6', '#ffd23e')[i % 2], 6))
    for g in (1, -1):
        a, b, m = V3(g * 0.42, 0.02, 0), V3(g * 0.66, 0.88, 0), V3(g * 0.72, 1.2, 0)
        extra.append(helix(V3(g * 0.72, -0.02, 0), b, 0.075, 4, 0.021, '#d5d3dd', 3, 7))
        for s in (1, -1):
            v, n, t, c = star(V3(0, 0, 0), V3(0, 0, s), 0.4, '#ffc62e', 0.3)
            v[:, 2] = np.where(np.abs(v[:, 2]) < 0.03, 0, v[:, 2])
            extra.append(moved((v, n, t, c), m, rz=-g * 0.25))
        for q in (1, -1):
            extra.append(moved(bead((q * 0.085, 0.03, 0.115), (0.034, 0.045, 0.02), INK, 7), m, rz=-g * 0.25))
            extra.append(moved(bead((q * 0.15, -0.05, 0.1), (0.035, 0.025, 0.015), '#ff8f6a', 6), m, rz=-g * 0.25))
        extra.append(moved(tube([(x, -0.045 + 5 * x * x, 0.118) for x in (-0.06, -0.03, 0, 0.03, 0.06)], 0.012, INK, 4), m, rz=-g * 0.25))
    return {'extra': {None: extra}}


def disco():
    V, N, T, C = [], [], [], []
    cols = ['#ffffff', '#dfe9fa', '#c4d2ec', '#eef3ff', '#ff9fcb', '#d2def4', '#ffffff', '#6fdcf5', '#b7c6e4', '#ffe58a', '#e6eefc']
    s = 0
    for r in range(-4, 5):
        e0, e1 = (r - 0.5) * 0.335, (r + 0.5) * 0.335
        k = max(6, round(17 * math.cos(r * 0.335)))
        for i in range(k):
            s += 1
            gap = 0.012
            a0, a1 = i / k * TAU + gap / math.cos(r * 0.335), (i + 1) / k * TAU - gap / math.cos(r * 0.335)
            at = lambda a, e, q: V3(math.sin(a) * math.cos(e) * q, 0.5 + math.sin(e) * q, math.cos(a) * math.cos(e) * q)
            o = [at(a0, e0 + gap, 0.85), at(a1, e0 + gap, 0.85), at(a1, e1 - gap, 0.85), at(a0, e1 - gap, 0.85)]
            m = sum(o) / 4
            n = m - V3(0, 0.5, 0)
            n /= np.linalg.norm(n)
            q = [m + (p - m) * 0.86 + n * 0.045 for p in o]
            c = hue(cols[(s * 7 + r * 3) % 11])
            j = len(V)
            V += q
            N += [n] * 4
            C += [c] * 4
            T += [(j, j + 1, j + 2), (j, j + 2, j + 3)]
            for h in range(4):
                b, d = h, (h + 1) % 4
                f = np.cross(o[d] - o[b], q[b] - o[b])
                f /= np.linalg.norm(f)
                j = len(V)
                V += [o[b], o[d], q[d], q[b]]
                N += [f] * 4
                C += [c * 0.86] * 4
                T += [(j, j + 1, j + 2), (j, j + 2, j + 3)]
    extra = [(np.array(V), np.array(N), np.array(T), np.array(C)), bead((0, 0.5, 0), 0.84, '#8f9cba', 14)]
    extra += [lathe([(0.27, 1.27), (0.25, 1.4, 0.04), (0.12, 1.45, 0.03), (0.1, 1.5), (0, 1.52)], 14, '#ffc62e'), hoop(0.1, 0.035, '#ffc62e', (0, 1.58, 0), 12, 5, rx=H)]
    return {'extra': {None: extra}}


def cake():
    extra = [lathe([(0, -0.1), (0.6, -0.1), (1.02, -0.06, 0.03), (1.04, -0.02, 0.02), (0.8, -0.03), (0, -0.03)], 24, '#e9f4fb'),
             spin([(0.84, -0.04), (0.85, 0.16), (0.84, 0.4)], 26, '#ff8fc0'), spin([(0.55, 0.52), (0.56, 0.68), (0.55, 0.9)], 22, '#ffe07a')]
    def icing(r, y, n, m, d, col):  # runs down the side
        drip = lambda k, a: (0, (0.5 + 0.5 * math.sin(a * m + math.sin(a * 2) * 0.8)) * d) if k < 2 else (0, 0)
        return lathe([(r - 0.02, y - d - 0.08), (r + 0.05, y - d - 0.04), (r + 0.04, y - 0.03, 0.05), (r - 0.05, y + 0.02), (0, y + 0.02)], n, col, wave=drip, limit=1.2)
    extra += [icing(0.85, 0.5, 48, 8, 0.17, '#fff6e6'), icing(0.56, 0.96, 36, 6, 0.14, '#ff9fcb')]
    for i, p in enumerate(around(12, 0.86, 0.0)):
        extra.append(bead(p, (0.1, 0.09, 0.1), '#fff6e6' if i % 2 else '#ffd0e4', 6))
    for i, (x, y, z) in enumerate(around(6, 0.4, 1.02)):
        extra += [spin([(0.12, y - 0.04), (0.09, y + 0.03), (0, y + 0.05)], 8, '#fff6e6', (x, 0, z), limit=1.2), bead((x, y + 0.1, z), 0.085, '#e8432f', 7), bead((x + 0.025, y + 0.15, z + 0.04), 0.018, '#ffd9d0', 4)]
    c = ['#ff6fae', '#4bd5f0', '#9be05a', '#ffd23e']
    for i in range(10):
        a = i * 2.4
        extra.append(tube([(math.sin(a) * 0.7 - 0.03, 0.535, math.cos(a) * 0.7), (math.sin(a) * 0.7 + 0.03, 0.535, math.cos(a) * 0.7 + 0.03 * math.cos(i))], 0.016, c[i % 4], 4))
    for i in range(5):
        extra.append(spin([(0.062, 0.97 + i * 0.085), (0.062, 0.97 + (i + 1) * 0.085)] + ([(0, 0.97 + (i + 1) * 0.085)] if i == 4 else []), 9, '#ffffff' if i % 2 else '#4bd5f0'))
    extra += [spin([(0, 1.4), (0.07, 1.47), (0.085, 1.53), (0.045, 1.64), (0, 1.73)], 9, '#ffb01f', limit=1.3), spin([(0, 1.4), (0.045, 1.46), (0.05, 1.5), (0, 1.6)], 7, '#fff3a0', (0, 0, 0.045), limit=1.3)]
    return {'extra': {None: extra}}


def trophy():
    extra = [lathe([(0, -0.08), (0.7, -0.08, 0.04), (0.68, 0.05, 0.03), (0.61, 0.08, 0.02), (0.58, 0.17), (0, 0.17)], 22, '#5a4366'),
             lathe([(0.36, 0.16), (0.34, 0.22, 0.04), (0.14, 0.32), (0.1, 0.42), (0.17, 0.47), (0.1, 0.53), (0.2, 0.62), (0.5, 0.8, 0.15), (0.67, 1.12), (0.71, 1.52), (0.77, 1.56), (0.75, 1.62), (0.66, 1.56), (0.6, 1.12, 0.09), (0.3, 0.86, 0.1), (0, 0.8)], 24, '#ffc62e')]
    extra[1] = tint(extra[1], lambda v: (np.hypot(v[:, 0], v[:, 2]) < 0.65) & (v[:, 1] > 0.79) & (np.hypot(v[:, 0], v[:, 2]) < 0.4 + (v[:, 1] - 0.95) * 0.7), '#e59a12')
    for g in (1, -1):
        p = np.array([(0.68, 1.42, 0), (0.86, 1.5, 0), (1.03, 1.38, 0), (1.03, 1.14, 0), (0.88, 0.95, 0), (0.7, 0.9, 0), (0.56, 0.96, 0)]) * V3(g, 1, 1)
        extra.append(tube(p, [0.05, 0.06, 0.07, 0.07, 0.06, 0.05, 0.045], '#ffb01f', 6, 1))
        extra += [bead((g * 0.93, 1.52, 0), 0.06, '#ffe07a', 7)]
    cup = limb((0, 0.7, 0), (0, 1.5, 0), 0.38, 0.7)
    p = V3(0, 1.14, 0.655)
    extra += [star(p, V3(0, -0.3, 1), 0.25, '#fff6e6', 0.3), lathe([(0.3, -0.03), (0.3, 0.02, 0.01), (0.27, 0.035)], 24, '#ffe07a', p - V3(0, 0.01, 0.03), rx=H + 0.3), spin([(0.3, 0.02), (0, 0.02)], 24, '#e8432f', p - V3(0, 0.01, 0.03), rx=H + 0.3)]
    plate = brick((0, 0.02, 0.655), (0.27, 0.05, 0.05), 0.02)
    return {None: [(plate, '#ffe07a', 0.4)], 'extra': {None: extra}}


def phones():
    extra, arc = [], []
    for i in range(13):
        a = (i / 12 - 0.5) * math.pi
        arc.append((math.sin(a) * 0.76, -0.52 + math.cos(a) * 0.7, 0))
    extra.append(tube(arc, 0.055, '#ffe27a', 7))
    soft = bow([(math.sin(a) * 0.72, -0.5 + math.cos(a) * 0.68, 0) for a in np.linspace(-0.85, 0.85, 6)], [0.07, 0.1, 0.115, 0.115, 0.1, 0.07], 4)
    skins = [(soft, '#ff5fb0', 1)]
    for g in (1, -1):
        c = (g * 0.75, -0.6, 0)
        side = dict(axis='x') if g > 0 else dict(axis='x', ry=math.pi)
        extra += [moved(lathe([(0.1, -0.2), (0.26, -0.2, 0.05), (0.33, -0.12, 0.06), (0.31, -0.03, 0.03), (0.2, 0.0)], 20, '#2f2348', **side), c),
                  moved(lathe([(0.3, -0.04), (0.36, 0.0, 0.03), (0.35, 0.09, 0.05), (0.27, 0.15, 0.04), (0.24, 0.14)], 22, '#ff5fb0', **side), c),
                  moved(lathe([(0.25, 0.12), (0.23, 0.15), (0.19, 0.15), (0.18, 0.12)], 20, '#4bf0e0', **side), c),
                  moved(lathe([(0.19, 0.11), (0.17, 0.14, 0.02), (0, 0.15)], 18, '#2f2348', **side), c)]
        v, n, t, k = star(V3(0, 0, 0), V3(0, 0, 1), 0.13, '#ffe27a', 0.3)
        extra.append(moved(moved((v, n, t, k), (0, 0, 0.15), 0), c, ry=g * H))
        skins.append((join(0.03, brick((g * 0.79, -0.42, 0), (0.045, 0.14, 0.07), 0.035)), '#ffc31f', 0.4))
    return {None: skins, 'extra': {None: extra}}


def detective():
    B, extra = '#8a5c36', []
    def brim(k, a):  # up at the sides, down in front
        s = max(0, min(1, (k - 1) / 3)) if k < 5 else max(0, min(1, (9 - k) / 3))
        return (0.06 * math.cos(2 * a) * s, (0.13 * math.sin(a) ** 2 - 0.075 * max(0, math.cos(a)) ** 2) * s)
    extra.append(spin([(0.5, -0.045), (0.66, -0.04), (0.8, -0.04), (0.95, -0.03), (1.05, 0.0), (1.06, 0.025), (1.03, 0.045), (0.9, 0.02), (0.76, 0.015), (0.64, 0.04)], 30, B, wave=brim, limit=1.3))
    crown = join(0.08, limb((0, 0.18, 0.1), (0, 0.4, 0.06), 0.6, 0.5), limb((0, 0.18, -0.1), (0, 0.42, -0.08), 0.6, 0.5))
    crown = both(0.12, crown, egg((0, 0.05, 0), (0.95, 0.72, 0.95)))
    crown = cut(0.16, crown, limb((0, 0.98, 0.5), (0, 0.94, -0.45), 0.2, 0.16))
    crown = cut(0.18, crown, join(0.02, *[egg((g * 0.46, 0.66, 0.5), (0.17, 0.26, 0.24)) for g in (1, -1)]))
    crown = cut(0.01, crown, brick((0, -0.5, 0), (1, 0.48, 1), 0.01))
    ribbon = band(crown, (0, 0.12, 0), (0, 1, 0), 0.1, 0.022)
    knot = join(0.03, pillow((0.66, 0.12, 0.12), (0.05, 0.09, 0.13), 3), egg((0.7, 0.12, 0.12), (0.04, 0.07, 0.04)))
    extra += [blade([(0.68, 0.1, 0.12), (0.76, 0.32, 0.06), (0.8, 0.54, -0.04), (0.78, 0.76, -0.18), (0.7, 0.94, -0.36)], [0.02, 0.085, 0.11, 0.09, 0.01], '#7fce4e', 0.02, 0.3, 0.8), blade([(0.7, 0.1, 0.16), (0.8, 0.26, 0.17), (0.86, 0.44, 0.13), (0.87, 0.6, 0.04)], [0.02, 0.06, 0.075, 0.01], '#ffc31f', 0.02, 0.3, 0.8)]
    return {None: [(crown, B, 1.5), (ribbon, '#e8432f', 0.9), (knot, '#c9331f', 0.4)], 'extra': {None: extra}}


def mayorhat():
    G = '#ffc62e'
    curl = lambda k, a: (0.05 * math.cos(2 * a) * (1 if 1 <= k <= 7 else 0), 0.16 * math.sin(a) ** 2 * (min(1, k / 3) if k < 5 else max(0, (8 - k) / 3)))
    extra = [spin([(0.6, -0.06), (0.85, -0.055), (1.0, -0.045), (1.12, 0.0), (1.15, 0.04), (1.12, 0.08), (0.98, 0.035), (0.84, 0.02), (0.68, 0.03)], 26, '#f0b01f', wave=curl, limit=1.3),
             lathe([(0.69, 0.0), (0.665, 0.3), (0.68, 0.62), (0.75, 1.0), (0.82, 1.14, 0.03), (0.8, 1.2, 0.03), (0.72, 1.17, 0.04), (0, 1.13)], 24, G), hoop(0.805, 0.035, '#ffe58a', (0, 1.175, 0), 24, 4),
             spin([(0.71, 0.03), (0.715, 0.1), (0.695, 0.3), (0.67, 0.33)], 28, '#6b2f6b', limit=1.2), hoop(0.7, 0.022, '#ffe58a', (0, 0.325, 0), 24, 3), hoop(0.72, 0.022, '#ffe58a', (0, 0.05, 0), 24, 3)]
    p = V3(0, 0.22, 0.72)  # a rosette with a gem
    extra += [lathe([(0.24, -0.05), (0.25, 0.02, 0.02), (0.14, 0.05)], 30, '#fff6e6', p, rx=H, wave=lambda k, a: (0.022 * math.cos(a * 10), 0)), lathe([(0.17, 0.02), (0.16, 0.07, 0.02), (0.1, 0.09)], 16, GOLD, p, rx=H), bead(p + V3(0, 0, 0.08), (0.11, 0.11, 0.07), '#e8432f', 10), bead(p + V3(0.03, 0.04, 0.135), (0.028, 0.028, 0.014), '#ffd9d0', 5)]
    for g in (1, -1):
        extra.append(sheet(lambda u, v, g=g: (g * (0.04 + u * 0.1) + (v - 0.5) * 0.11, 0.1 - u * 0.24, 0.755 + u * 0.09), 2, 1, 0.025, '#fff6e6'))
    return {'extra': {None: extra}}


def hardhat():
    Y = '#ffc31f'
    shell = join(0.03, egg((0, 0.06, -0.01), (0.49, 0.55, 0.52)), *[bow([(x, 0.2, 0.46), (x * 0.9, 0.47, 0.32), (x * 0.8, 0.6 - abs(x) * 0.35, 0), (x * 0.9, 0.47, -0.34), (x, 0.2, -0.47)], [0.03, 0.055, 0.06, 0.055, 0.03], 5) for x in (0, 0.17, -0.17)])
    shell = cut(0.02, shell, brick((0, -0.5, 0), (1, 0.53, 1), 0.01))
    brim = lathe([(0.3, 0.02), (0.58, 0.0, 0.02), (0.62, 0.035, 0.03), (0.58, 0.075), (0.47, 0.1)], 28, Y, wave=lambda k, a: (0.16 * max(0, math.cos(a)) ** 3 * (0 if k in (0, 6) else 1), -0.03 * max(0, math.cos(a)) ** 2 * (k < 6)), limit=1.2)
    p, n = on(shell, 0, 0.27)
    lampy = [lathe([(0.17, -0.06), (0.17, 0.06, 0.03), (0.12, 0.07)], 18, '#4a4152', p, rx=math.atan2(n[2], n[1])), lathe([(0.125, 0.05), (0.09, 0.085), (0, 0.095)], 16, '#fff3b0', p, rx=math.atan2(n[2], n[1]))]
    strap = spin([(0.485, 0.085), (0.505, 0.1), (0.5, 0.15), (0.475, 0.165)], 28, '#e8432f', limit=1.0)
    strap = (strap[0] * V3(1, 1, 1.06), *strap[1:])
    return {None: [(shell, Y, 1.4)], 'extra': {None: [brim, strap, *lampy]}}


# ---------- The bee and the robot ----------
def bee():
    Y, K = '#ffc62e', '#3a2d45'
    half = lambda z: 0.275 * math.sqrt(max(0, 1 - ((z + 0.05) / 0.36) ** 2)) ** 0.85
    cut_ = [(-0.405, -0.3, K), (-0.3, -0.21, Y), (-0.21, -0.12, K), (-0.12, -0.02, Y), (-0.02, 0.07, K), (0.07, 0.29, Y)]
    coat = [spin([(half(a + (b - a) * q), a + (b - a) * q) for q in (0, 0.33, 0.67, 1)], 18, c, axis='z', limit=1.4) for a, b, c in cut_]
    head = join(0.05, egg((0, 0.05, 0.33), (0.215, 0.2, 0.18)))
    skins = [(join(0.03, limb((0, 0, -0.36), (0, -0.01, -0.5), 0.07, 0.012)), K, 0.5), (head, '#ffd95a', 1.2),
             smile(head, -0.02, 0.05, 0.022, 0.009, K)]
    extra = [*coat, hoop(0.19, 0.055, '#fff3d0', (0, 0.03, 0.2), 14, 5, rx=H)]
    for g in (1, -1):
        q, w = front(head, g * 0.095, 0.075), front(head, g * 0.145, 0.0)
        extra += [bead(q, (0.05, 0.06, 0.03), K, 8, ry=g * 0.4), bead(q + V3(0.014, 0.024, 0.026), 0.017, '#ffffff', 5), bead(w, (0.034, 0.024, 0.014), '#ff9a6a', 6, ry=g * 0.6)]
        extra += [tube([(g * 0.06, 0.22, 0.36), (g * 0.09, 0.33, 0.4), (g * 0.13, 0.38, 0.47)], 0.014, K, 5), bead((g * 0.135, 0.39, 0.485), 0.035, K, 6),
                  bead((g * 0.3, 0.33, 0.02), (0.25, 0.022, 0.13), '#dff5ff', 12, rz=g * 0.62, ry=g * 0.35), bead((g * 0.24, 0.24, -0.14), (0.17, 0.02, 0.095), '#c9ecfb', 10, rz=g * 0.45, ry=g * 0.8)]
        extra += [bead((g * 0.13, -0.23, z), (0.04, 0.055, 0.045), K, 6) for z in (0.14, 0.0, -0.13)]
    return {None: skins, 'extra': {None: extra}}


def robot():
    C, K, extra = '#4bd5f0', '#33283c', {}
    body = [lathe([(0.8, 0.09), (0.93, 0.1, 0.03), (0.97, 0.2, 0.04), (0.95, 0.32)], 32, K), lathe([(0.95, 0.31), (0.99, 0.33, 0.02), (0.99, 0.39, 0.02), (0.94, 0.42)], 32, GOLD),
            lathe([(0.95, 0.4), (0.9, 0.54, 0.1), (0.72, 0.74, 0.15), (0.4, 0.9, 0.2), (0, 0.95)], 32, C), lathe([(0, 0.09), (0.8, 0.09)], 16, '#241d2c', flip=True)]
    dome = join(0.02, egg((0, 0.36, 0), (0.95, 0.6, 0.95)))
    body += [lathe([(0.32, 0.88), (0.31, 0.945, 0.02), (0.25, 0.965, 0.02), (0.24, 0.95), (0, 0.95)], 20, '#2f9fbd', (0, -0.02, -0.2), rx=0), coin(V3(0.45, 0.8, -0.3), V3(0.42, 0.9, -0.28), 0.11, '#ff5d7e', 0.4), coin(V3(-0.45, 0.8, -0.3), V3(-0.42, 0.9, -0.28), 0.08, '#9be05a', 0.4), coin(V3(-0.62, 0.72, -0.12), V3(-0.55, 0.85, -0.1), 0.06, GOLD, 0.4)]
    for g in (1, -1):
        for z in (-0.35,):
            body.append(lathe([(0.17, -0.06), (0.2, -0.04, 0.03), (0.2, 0.04, 0.03), (0.17, 0.06), (0, 0.06)], 14, '#5b4a6b', (g * 0.9, 0.2, z), axis='x', ry=0 if g > 0 else math.pi))
    face = [(-0.17, 0.52), (-0.1, 0.475), (0, 0.46), (0.1, 0.475), (0.17, 0.52)]
    mouth = chain([on(dome, x, y)[0] + V3(0, 0.01, 0.03) for x, y in face], [0.022, 0.03, 0.032, 0.03, 0.022], 0.002)
    cheek = [(egg(on(dome, g * 0.36, 0.56)[0] + V3(0, 0.015, 0.02), (0.075, 0.05, 0.03), ry=g * 0.45, rx=-0.5), '#ff9fc0', 0.4) for g in (1, -1)]
    bumper = both(0.02, cut(0.01, disc((0, 0.21, 0), 1.03, 0.085), disc((0, 0.21, 0), 0.94, 0.2)), brick((0, 0.2, 0.9), (0.62, 0.3, 0.45), 0.02))
    J = {'body': [(bumper, '#6b5877', 0.7), (mouth, INK, 0.5), *cheek], 'extra': extra}
    look, lids = [], []
    for g in (1, -1):
        ball = egg((g * 0.25, 0.82, 0.44), (0.215, 0.235, 0.2))
        look += [(ball, '#fffdf4', 1), (bow([(g * 0.25 + q * 0.13, 1.09 - 1.6 * (q * 0.13) ** 2, 0.5) for q in (-1, 0, 1)], [0.02, 0.032, 0.02], 4), '#2f9fbd', 0.4)]
        p = front(ball, g * 0.215, 0.87)
        look.append((egg(p, (0.105, 0.125, 0.045)), INK, 0.8))
        look += [(egg(p + V3(0.035, 0.045, 0.042), (0.036, 0.042, 0.014)), '#ffffff', 0.4), (egg(p + V3(-0.035, -0.05, 0.04), (0.018, 0.02, 0.01)), '#ffffff', 0.3)]
        w = []
        for i in range(5):
            a = i * TAU / 5
            d, s = V3(math.sin(a), 0, math.cos(a)), V3(math.cos(a), 0, -math.sin(a))
            c = V3(g * 0.6, 0.075, 0.62)
            w.append(blade([c + d * r + s * 0.05 * (r / 0.4) ** 2 - V3(0, 0.05 * r / 0.4, 0) for r in (0.05, 0.2, 0.32, 0.4)], [0.035, 0.05, 0.065, 0.05], '#ff5d7e' if i % 2 else '#fff6e6', 0.03, 0.1, 0.8))
        w.append(lathe([(0.1, 0.03), (0.1, 0.1, 0.02), (0.05, 0.14, 0.02), (0, 0.14)], 12, GOLD, (g * 0.6, 0.0, 0.62)))
        extra['brush' + ('L' if g > 0 else 'R')] = w
        J['brush' + ('L' if g > 0 else 'R')] = []
    J['eyes'] = look
    extra['body'] = body
    J['ant'] = [(egg((0, 1.4, -0.2), 0.09), '#ff5d4a', 0.5)]
    extra['ant'] = [helix((0, 0.95, -0.2), (0, 1.33, -0.2), 0.032, 5, 0.014, '#5b4a6b', 4, 6), bead((0.03, 1.44, -0.13), 0.02, '#ffffff', 5)]
    return J


# ---------- Your corner ----------
def sofa():
    R, D, L = '#ff7a6a', '#ee6456', '#ff9a88'
    frame = join(0.05, brick((0, 0.38, 0.0), (1.38, 0.2, 0.56), 0.09), pillow((0, 0.92, -0.45), (1.34, 0.56, 0.2), 4.5, rx=-0.1))
    skins = [(frame, R, 1.2)]
    for g in (1, -1):
        arm = join(0.06, pillow((g * 1.33, 0.55, 0.02), (0.17, 0.34, 0.6), 5), limb((g * 1.35, 0.86, -0.5), (g * 1.35, 0.86, 0.52), 0.17, 0.18))
        skins += [(arm, D, 1), (pillow((g * 0.575, 0.68, 0.1), (0.585, 0.17, 0.5), 4), L, 1.1), (pillow((g * 0.575, 1.06, -0.31), (0.565, 0.32, 0.14), 3.4, rx=-0.14), L, 1)]
        skins.append((pillow((g * 0.86, 1.05, -0.06), (0.27, 0.26, 0.11), 3, rx=-0.32, rz=g * 0.28), '#ffd23e' if g > 0 else '#4bd5f0', 0.8))
    extra = []
    for g in (1, -1):
        for z in (0.42, -0.42):
            extra.append(lathe([(0, 0), (0.05, 0, 0.01), (0.085, 0.2)], 9, DARK, (g * 1.2, 0, z)))
        extra.append(moved(lathe([(0.12, 0.0), (0.115, 0.03, 0.02), (0, 0.035)], 14, L, rx=H), (g * 1.35, 0.86, 0.69)))
        extra += [bead((g * 0.575 + x, 1.06, -0.165), (0.03, 0.03, 0.018), D, 6) for x in (-0.22, 0.22)]
    extra.append(moved(star(V3(0, 0, 0), V3(0, 0, 1), 0.15, CREAM, 0.25), (0.86, 1.07, 0.04), rx=-0.32, rz=0.2))
    def rug(u, v):  # a blanket over the arm rest
        a = (u - 0.5) * 2
        s = 1 if a > 0 else -1
        x = 0.205 * math.sin(min(abs(a) * 2.6, 1.571)) * s
        y = 0.86 + 0.2 * math.cos(min(abs(a) * 2.6, 1.571)) - max(0, abs(a) - 0.6) * 0.62
        return (-1.35 + x, y, -0.32 + v * 0.62 + 0.01 * math.sin(u * 9))
    extra.append(sheet(rug, 10, 5, 0.03, lambda i, j: (CREAM, '#7fd0c8', CREAM, '#ffd23e', CREAM)[j]))
    return {None: skins, 'extra': {None: extra}}


def petbed():
    extra = [lathe([(0, 0), (0.8, 0, 0.05), (0.78, 0.08)], 26, DARK)]
    for i, (R, y, r) in enumerate(((0.78, 0.09, 0.095), (0.85, 0.22, 0.095), (0.88, 0.35, 0.1))):  # woven rings
        m = 5
        V = [(R + r * math.cos(a), y + r * math.sin(a)) for a in np.linspace(-math.pi, math.pi, m + 1)]
        p = spin(V, 40, '#d39a58' if i % 2 else '#c98a4b', wave=lambda k, a, i=i: (0.02 * math.cos(a * 10 + i * math.pi), 0), limit=1.4)
        v, n, t, c = p
        a = np.arctan2(v[:, 0], v[:, 2])
        c = c * (0.9 + 0.13 * np.cos(a * 10 + i * math.pi))[:, None]
        extra.append((v, n, t, np.minimum(255, c)))
    dent = cut(0.25, pillow((0, 0.24, 0), (0.74, 0.2, 0.74), 2.6), egg((0, 0.62, 0.08), (0.5, 0.28, 0.5)))
    skins = [(dent, '#ff9fc8', 1.3), (pillow((0, 0.47, -0.42), (0.36, 0.13, 0.2), 3, rx=0.35), CREAM, 0.9)]
    skins += [(patch(dent, egg((x, 0.4, z), (r, 0.4, r * q)), 0.008), '#ffd0e4', 0.4) for x, z, r, q in ((0, 0.2, 0.13, 0.85), (-0.15, 0.03, 0.055, 1.2), (-0.055, -0.05, 0.055, 1.2), (0.055, -0.05, 0.055, 1.2), (0.15, 0.03, 0.055, 1.2))]
    extra += [lathe([(0, 0), (0.32, 0, 0.03), (0.27, 0.17, 0.03), (0.22, 0.17, 0.02), (0.2, 0.1), (0, 0.1)], 20, '#4bb0c9', (1.22, 0, 0.35)), *[bead((1.22 + math.sin(i * 2.4) * 0.05 * i ** 0.6, 0.13 + 0.03 * (i < 3), 0.35 + math.cos(i * 2.4) * 0.05 * i ** 0.6), 0.055, ('#c9682f', '#a8501f')[i % 2], 5) for i in range(8)]]
    bone = join(0.02, limb((0.98, 0.07, -0.5), (1.3, 0.07, -0.32), 0.045, 0.045), *[egg((x, 0.075, z), 0.068) for x, z in ((0.93, -0.47), (1.0, -0.57), (1.28, -0.24), (1.36, -0.34))])
    return {None: skins + [(bone, CREAM, 0.7)], 'extra': {None: extra}}


def telescope():
    body, tube_ = [], []
    top = V3(0, 1.45, 0)
    for i in range(3):
        a = i / 3 * TAU + 0.5
        d = V3(math.sin(a), 0, math.cos(a))
        body += [tube([top + d * 0.12 - V3(0, 0.02, 0), V3(0, 0.75, 0) + d * 0.41, d * 0.68 + V3(0, 0.05, 0)], [0.055, 0.062, 0.045], WOOD, 8), bead(d * 0.69 + V3(0, 0.045, 0), (0.07, 0.045, 0.07), INK, 8)]
        q = V3(0, 0.78, 0) + d * 0.4
        body += [hoop(0.066, 0.02, GOLD, q, 10, 4, rx=0, rz=0), tube([V3(0, 0.62, 0), V3(0, 0.62, 0) + d * 0.46], 0.022, DARK, 5)]
    body += [lathe([(0, 0.56), (0.09, 0.57, 0.02), (0.09, 0.67, 0.02), (0, 0.68)], 10, GOLD), lathe([(0.1, 1.33), (0.19, 1.36, 0.03), (0.19, 1.45, 0.03), (0.09, 1.49, 0.03), (0.08, 1.6)], 16, GOLD)]
    c, r = V3(0, 1.66, 0), H - 0.52
    def t(prof, col, n=20, **o):
        return moved(lathe(prof, n, col, **o), c, rx=r)
    tube_ += [t([(0.175, -0.85), (0.185, -0.1), (0.19, -0.02)], '#4a6fc0'), t([(0.185, -0.06), (0.225, 0.0, 0.02), (0.23, 0.5), (0.24, 0.62)], '#5a86dc'), t([(0.235, 0.58), (0.3, 0.62, 0.02), (0.3, 0.84, 0.03), (0.25, 0.85, 0.02), (0.24, 0.74)], GOLD, 22), t([(0.25, 0.76), (0.15, 0.795), (0, 0.81)], '#bfeaff', 18),
              t([(0.18, -0.05), (0.215, -0.04, 0.02), (0.215, 0.04, 0.02), (0.18, 0.06)], GOLD), t([(0.1, -1.0), (0.12, -0.98), (0.12, -0.84)], '#4a4152', 14), t([(0.12, -0.9), (0.2, -0.88, 0.02), (0.2, -0.8, 0.02), (0.17, -0.78)], GOLD), t([(0, -1.05), (0.1, -1.08, 0.02), (0.15, -1.02, 0.03), (0.11, -0.94)], '#2c2433', 14)]
    for i, (z, a, s) in enumerate(((0.36, H, 0.11), (0.18, H + 0.9, 0.07), (0.44, H - 0.9, 0.065), (0.36, -H, 0.11), (0.2, -H - 0.8, 0.07))):
        d = V3(math.sin(a), 0, math.cos(a))
        tube_.append(moved(star(d * 0.228 + V3(0, z, 0), d, s, '#ffe27a', 0.25), c, rx=r))
    tube_ += [moved(lathe([(0.045, -0.2), (0.05, 0.12), (0.06, 0.14), (0.06, 0.2, 0.01), (0, 0.2)], 10, GOLD), c + turn(r) @ V3(0, -0.4, -0.25), rx=r)]
    pile = [(pillow((0.86, 0.09, 0.28), (0.3, 0.085, 0.22), 7, ry=0.2), '#c0506a', 0.6), (pillow((0.88, 0.235, 0.27), (0.25, 0.065, 0.19), 7, ry=-0.25), '#4bb0a0', 0.6)]  # two star books and a mug
    body += [lathe([(0, 0.3), (0.07, 0.3, 0.01), (0.075, 0.44, 0.01), (0.06, 0.44, 0.005), (0.055, 0.4), (0, 0.4)], 12, '#fff6e6', (0.85, 0, 0.26)), hoop(0.04, 0.014, '#fff6e6', (0.945, 0.37, 0.26), 8, 4, rx=H)]
    return {'body': pile, 'tube': [], 'extra': {'body': body, 'tube': tube_}}


def plinth():
    M = '#efe4d2'
    extra = [lathe([(0, 0), (1.03, 0, 0.03), (1.03, 0.14, 0.05), (0.93, 0.17, 0.03), (0.93, 0.24, 0.04), (0.8, 0.3)], 26, M), lathe([(0.8, 0.28), (0.77, 0.4, 0.05), (0.76, 0.62, 0.05), (0.8, 0.74)], 26, '#f7efe2'),
             lathe([(0.79, 0.72), (0.9, 0.79, 0.04), (0.94, 0.82, 0.02), (0.94, 0.92, 0.02), (0.9, 0.94, 0.02), (0.8, 0.94)], 26, M), spin([(0.8, 0.94), (0, 0.94)], 26, '#e6d4c0'), hoop(0.815, 0.04, GOLD, (0, 0.3, 0), 26, 4), hoop(0.8, 0.035, GOLD, (0, 0.735, 0), 26, 4)]
    for i in range(6):
        a = i / 6 * TAU
        d = V3(math.sin(a), 0, math.cos(a))
        extra.append(star(d * 0.755 + V3(0, 0.52, 0), d, 0.17, GOLD, 0.3) if i % 2 == 0 else bead(d * 0.76 + V3(0, 0.52, 0), (0.07, 0.07, 0.07), '#ff8fc0', 8))
    return {'extra': {None: extra}}


def postbox():
    B, extra = '#4bb0c9', []
    box = join(0.02, brick((0, 1.22, 0), (0.41, 0.28, 0.52), 0.05), puck((0, 1.44, 0), 0.41, 0.52, 0.05, 2))
    skins = [(box, B, 1.4), (join(0.04, bow([(0, 0.02, 0), (0.02, 0.5, 0), (0, 1.0, 0)], [0.1, 0.085, 0.1], 5), brick((0, 0.95, 0), (0.2, 0.04, 0.3), 0.03)), DARK, 0.7)]
    door = puck((0, 1.44, 0.53), 0.33, 0.03, 0.02, 2)
    heart = both(0.02, join(0.03, egg((-0.075, 1.5, 0.56), (0.105, 0.105, 0.06), rz=0.5), egg((0.075, 1.5, 0.56), (0.105, 0.105, 0.06), rz=-0.5), egg((0, 1.42, 0.56), (0.09, 0.12, 0.055)), limb((0, 1.4, 0.56), (0, 1.32, 0.56), 0.05, 0.015)), brick((0, 1.45, 0.6), (0.4, 0.4, 0.05), 0.01))
    skins += [(door, '#eafbff', 0.8), (heart, '#ff5d7e', 0.8), (brick((0, 1.1, 0.525), (0.22, 0.03, 0.02), 0.012), INK, 0.4)]
    flag = join(0.01, brick((0.45, 1.68, -0.1), (0.022, 0.25, 0.035), 0.018), brick((0.455, 1.84, 0.06), (0.025, 0.09, 0.17), 0.02))
    skins += [(flag, GOLD, 0.6), (join(0.06, *[egg((x, 0.03, z), (r, 0.09, r)) for x, z, r in ((0, 0, 0.3), (0.2, 0.12, 0.2), (-0.2, 0.08, 0.2), (0.02, -0.2, 0.2))]), '#7cc46a', 0.9)]
    skins.append((join(0.02, brick((0.03, 1.13, 0.6), (0.17, 0.11, 0.012), 0.01, rx=-0.55, rz=0.1)), '#fffdf5', 0.4))  # a letter looks out
    extra += [bead((0.45, 1.46, -0.1), 0.05, '#e08a12', 7)]
    for i in range(6):
        a = i * 1.05 + 0.3
        p = V3(math.sin(a) * 0.3, 0.16, math.cos(a) * 0.28)
        extra += [flower(p, V3(math.sin(a) * 0.4, 1, math.cos(a) * 0.4 + 0.3), 0.105, ('#ffd23e', '#ff8fc0', '#ffffff')[i % 3], '#ff8a1f'), tube([p, p * V3(0.8, 0, 0.8)], 0.012, '#4f9440', 4)]
    return {None: skins, 'extra': {None: extra}}


def pebble(c, r, i, flat=0.72):
    a = i * 1.9
    return pillow(c, (r * (1 + 0.16 * math.sin(a)), r * flat, r * (1 + 0.16 * math.cos(a * 1.3))), 2.5, rx=0.14 * math.sin(a * 2), ry=a, rz=0.14 * math.cos(a * 3))


def stones(list_, cols, n=8):
    """Smooth stones, straight as finished pieces: an even net pushed onto the shape."""
    out = []
    for i, (c, r) in enumerate(list_):
        f = pebble(c, r, i)
        V, T = globe(egg(c, (r, r * 0.72, r), ry=i * 1.9), n)
        V = V + (V - np.array(c, float)) * 0.04
        V = settle(f, V, 3)
        out.append((V, out_of(f, V), T, np.tile(hue(cols[i % len(cols)]), (len(V), 1))))
    return out


def pond():
    ring_ = [((math.sin(a) * 1.5, 0.1, math.cos(a) * 1.21), 0.21 + 0.05 * ((i * 7) % 4) / 3) for i, a in enumerate(np.arange(17) / 17 * TAU)]
    extra = stones(ring_, ['#c9b8a8', '#b3a294', '#ddcfc0', '#bfb2aa'])
    v, n, t, c = spin([(1.5, 0.1), (1.46, 0.165), (1.1, 0.17), (0.6, 0.172), (0, 0.174)], 28, '#3fb0dc')
    c = np.where((np.hypot(v[:, 0], v[:, 2]) < 0.7)[:, None], hue('#2f98cc'), np.where((np.hypot(v[:, 0], v[:, 2]) > 1.3)[:, None], hue('#8fe0f2'), c))
    extra.append((v * V3(1, 1, 0.8), n, t, c))
    for x, z, r in ((0.55, 0.1, 0.42), (0.55, 0.1, 0.6)):
        extra.append(spin([(r, 0.176), (r - 0.025, 0.182), (r - 0.05, 0.176)][::1], 22, '#a9ebf8', (x, 0, z * 0.8)))
    G = '#57b85a'
    for x, z, r, a in ((0.72, -0.42, 0.3, 0.4), (-0.85, 0.32, 0.26, 2.2), (-0.45, 0.55, 0.18, 4.0), (0.3, 0.68, 0.17, 5.2)):  # lily pads with a notch
        w = lambda k, q, r=r, a=a: ((-r * 0.75 if abs((q - a + math.pi) % TAU - math.pi) < 0.12 else 0) if k in (0, 1) else 0, 0)
        extra.append(spin([(r * 0.94, 0.185), (r, 0.215), (r * 0.5, 0.205), (0, 0.2)], 20, G if r > 0.2 else '#74cc68', (x, 0, z), wave=w, limit=0.9))
    def lotus(x, y, z, s, col):
        out = []
        for m, up, l, cc in ((6, 0.35, 1.0, col), (4, 0.9, 0.8, '#ffd9ea')):
            for i in range(m):
                a = i / m * TAU + up
                d = V3(math.sin(a), 0, math.cos(a))
                out.append(petal(V3(x, y, z), d, up, 0.25 * s * l, 0.07 * s, cc))
        return out + [bead((x, y + 0.07 * s, z), 0.055 * s, '#ffd23e', 7)]
    extra += lotus(0.72, 0.23, -0.42, 1.15, '#ff8fc0') + lotus(-0.85, 0.22, 0.32, 0.75, '#ffffff')
    for i in range(4):
        b, x, z, h, l = [], -1.2 + i * 0.13, -0.78 - (i % 2) * 0.1, 0.95 + (i % 3) * 0.16, (i - 1.5) * 0.09
        extra += [tube([(x, 0.05, z), (x + l * 0.3, h * 0.5, z), (x + l, h, z)], 0.02, '#4f9440', 4), tube([(x + l, h - 0.02, z), (x + l * 1.05, h + 0.03, z), (x + l * 1.15, h + 0.2, z), (x + l * 1.2, h + 0.26, z)], [0.03, 0.062, 0.06, 0.03], DARK, 8), tube([(x + l * 1.2, h + 0.25, z), (x + l * 1.25, h + 0.36, z)], 0.012, '#d9b070', 4)]
        extra.append(blade([(x, 0.1, z + 0.05), (x - l * 0.6, 0.5, z + 0.1), (x - l * 2.2 - 0.05, 0.82, z + 0.16), (x - l * 4 - 0.1, 0.84, z + 0.24)], [0.03, 0.045, 0.035, 0.006], '#5fae4a', 0.012, 0.2))
    O = '#ff8a2e'
    body = join(0.05, egg((0.62, 0.27, 0.06), (0.15, 0.14, 0.28)), limb((0.62, 0.27, -0.12), (0.62, 0.28, -0.28), 0.08, 0.04))
    tail = join(0.02, *[bow([(0.62, 0.28, -0.26), (0.62 + g * 0.07, 0.31, -0.4), (0.62 + g * 0.13, 0.33, -0.5)], [0.03, 0.045, 0.02], 4) for g in (1, -1)])
    f = [(body, O, 1.4), (tail, '#ffc04a', 0.8), (bow([(0.62, 0.37, 0.1), (0.62, 0.46, -0.0), (0.62, 0.4, -0.12)], [0.03, 0.035, 0.015], 4), '#ffc04a', 0.6), (patch(body, egg((0.62, 0.43, 0.05), (0.09, 0.09, 0.1)), 0.006), CREAM, 0.6)]
    fe = []
    for g in (1, -1):
        fe += [bead((0.62 + g * 0.105, 0.325, 0.235), (0.03, 0.04, 0.032), INK, 7), bead((0.62 + g * 0.12, 0.34, 0.258), 0.011, '#ffffff', 4), bead((0.62 + g * 0.18, 0.24, 0.08), (0.09, 0.015, 0.05), '#ffc04a', 7, rz=-g * 0.2, ry=g * 0.5)]
    return {'body': [], 'fish': f, 'extra': {'body': extra, 'fish': fe}}


def petal(p, d, up, l, w, col):
    """A hollow petal that starts at p and leans outwards."""
    q = [p + d * l * t * math.cos(up * (0.6 + t * 0.5)) + V3(0, l * t * math.sin(up * (0.6 + t * 0.5)), 0) for t in (0.1, 0.6, 1.0)]
    return blade(q, [w * 0.6, w, w * 0.12], col, 0.012, -0.3, 0.85)


def bubbler():
    P, D = '#b98af0', '#8a5fd0'
    shell = join(0.08, pillow((0, 0.62, 0), (0.68, 0.46, 0.5), 5), disc((0, 1.08, 0), 0.4, 0.06))
    skins = [(shell, P, 1.4), (join(0.02, brick((0, 0.2, 0), (0.73, 0.075, 0.55), 0.06)), D, 0.8)]
    body = [lathe([(0.4, 1.08), (0.5, 1.13, 0.03), (0.52, 1.24, 0.03), (0.45, 1.25, 0.03), (0.41, 1.19)], 24, D), spin([(0.43, 1.2), (0.25, 1.205), (0, 1.21)], 20, '#a9ebff')]
    # a friendly front: a round window, eyes and a grin
    for g in (1, -1):
        p = on(shell, g * 0.24, 0.76)[0]
        body += [bead(p, (0.085, 0.1, 0.05), '#ffffff', 10), bead(p + V3(-g * 0.008, 0, 0.032), (0.052, 0.065, 0.03), INK, 8), bead(p + V3(0.012, 0.028, 0.055), 0.018, '#ffffff', 5), coin(on(shell, g * 0.44, 0.6)[0], (0, 0, 1), 0.06, '#ff8fc0', 0.3, 12)]
        body += [lathe([(0.1, -0.05), (0.13, -0.04, 0.02), (0.13, 0.04, 0.02), (0.1, 0.05), (0, 0.05)], 12, INK, (g * 0.5, 0.13, z), axis='x', ry=0 if g > 0 else math.pi) for z in (0.4, -0.4)]
    mouth = both(0.015, egg((0, 0.6, 0.47), (0.12, 0.1, 0.08)), brick((0, 0.5, 0.5), (0.3, 0.095, 0.3), 0.005))
    skins += [(mouth, '#5a2a6b', 0.6), (egg((0, 0.535, 0.515), (0.06, 0.035, 0.03)), '#ff7f9c', 0.4)]
    body += [star(on(shell, 0, 0.93)[0], V3(0, 0.6, 1), 0.09, GOLD, 0.3)]
    skins.append((bow([(0.36, 1.18, 0.0), (0.37, 1.42, 0), (0.25, 1.56, 0), (0.06, 1.55, 0)], [0.075, 0.06, 0.05, 0.05], 5), D, 0.7))
    wand = [lathe([(0.09, -0.07), (0.1, -0.05, 0.02), (0.1, 0.05, 0.02), (0.06, 0.08), (0, 0.08)], 12, GOLD, (0, 1.55, 0), axis='x', ry=math.pi)]
    for i in range(4):
        a = i * H
        d = V3(0, math.cos(a), math.sin(a))
        c = V3(-0.02, 1.55, 0)
        wand += [tube([c + d * 0.05, c + d * 0.54], [0.035, 0.026], CREAM, 6), moved(hoop(0.13, 0.03, ('#ff8fc0', '#ffd23e')[i % 2], n=14, m=5, rz=H), c + d * 0.68), moved(spin([(0.115, 0), (0, 0.012)], 12, '#d8f4ff', rz=H), c + d * 0.68)]
    for x, y, z, r in ((0.5, 2.2, 0.2, 0.17), (-0.4, 2.4, 0, 0.13), (0.1, 2.75, 0.1, 0.1), (-0.12, 1.24, 0.18, 0.1), (0.14, 1.24, 0.2, 0.08), (-0.26, 1.23, -0.02, 0.09)):
        body += [bead((x, y, z), r, '#d8f4ff', 10 if r > 0.12 else 8), bead((x - r * 0.4, y + r * 0.55, z + r * 0.6), r * 0.2, '#ffffff', 5)]
    return {'body': skins, 'wand': [], 'extra': {'body': body, 'wand': wand}}


def musicbox():
    R, Y = '#c0506a', '#ffd23e'
    case = brick((0, 0.44, 0), (0.74, 0.31, 0.57), 0.06)
    skins = [(case, R, 1.1), (brick((0, 0.1, 0), (0.81, 0.07, 0.64), 0.05), GOLD, 0.7), (brick((0, 0.765, 0), (0.79, 0.045, 0.61), 0.035), GOLD, 0.7)]
    body = [lathe([(0.55, 0.8), (0.54, 0.84, 0.01), (0.5, 0.85), (0, 0.85)], 26, '#ffe0ec', (0, 0, 0.05))]
    for i, (x, y, z) in enumerate(around(9, 0.5, 0.85)):
        body.append(bead((x, y, z + 0.05), 0.03, CREAM, 5))
    skins.append((bow([(0.72, 0.45, 0), (0.95, 0.45, 0), (1.02, 0.5, 0), (1.02, 0.66, 0)], [0.05, 0.045, 0.042, 0.035], 5), GOLD, 0.5))
    body += [bead((1.02, 0.72, 0), (0.08, 0.085, 0.08), CREAM, 9), lathe([(0.13, -0.02), (0.12, 0.03, 0.01), (0, 0.04)], 14, GOLD, (0.74, 0.45, 0), axis='x')]
    for x in (-0.45, 0, 0.45):
        body.append(star(V3(x, 0.43, 0.572), V3(0, 0, 1), 0.13 if x else 0.17, GOLD, 0.3))
    for g in (1, -1):
        body += [bead((g * x, 0.05, z), (0.09, 0.05, 0.09), '#e08a12', 8) for x, z in ((0.68, 0.5), (0.68, -0.5))]
    lid = join(0.0, pillow((0, 1.3, -0.72), (0.75, 0.075, 0.56), 7, rx=1.3))
    lids = [(lid, R, 1), (pillow((0, 1.31, -0.655), (0.62, 0.035, 0.43), 6, rx=1.3), '#ffb8d8', 0.7)]
    m = turn(1.3)
    seam = [star(V3(x, 1.31, -0.62) + V3(0, z, z * 0.2), V3(0, 0.2, 1), s, '#fff0f6', 0.2) for x, z, s in ((-0.36, 0.2, 0.1), (0.38, -0.12, 0.08), (0.3, 0.26, 0.07), (-0.3, -0.18, 0.06))]
    # the little dancer
    duck = join(0.06, egg((0, 1.1, 0.03), (0.21, 0.18, 0.26)), limb((0, 1.14, -0.14), (0, 1.27, -0.29), 0.09, 0.02), limb((0, 1.15, 0.12), (0, 1.35, 0.17), 0.12, 0.13))
    head = join(0.04, egg((0, 1.43, 0.18), (0.175, 0.17, 0.17)), bow([(0, 1.58, 0.16), (0.01, 1.65, 0.13), (0.03, 1.67, 0.08)], [0.03, 0.02, 0.008], 4))
    beak = join(0.02, egg((0, 1.4, 0.36), (0.085, 0.032, 0.085)), egg((0, 1.375, 0.345), (0.07, 0.028, 0.07)))
    top = [(duck, Y, 1.2), (head, Y, 1.1), (beak, '#ff8a2e', 0.7), *[(egg((g * 0.21, 1.14, 0.0), (0.045, 0.09, 0.15), rz=g * -0.5), '#ffb52e', 0.7) for g in (1, -1)]]
    tut = [bead(front(head, g * 0.08, 1.475), (0.034, 0.04, 0.024), INK, 7) for g in (1, -1)] + [bead(front(head, g * 0.08, 1.475) + V3(0.01, 0.017, 0.021), 0.011, '#ffffff', 4) for g in (1, -1)] + [lathe([(0.3, 0.84), (0.33, 0.86, 0.01), (0.32, 0.9, 0.01), (0.1, 0.92, 0.02), (0.06, 1.0)], 18, GOLD, (0, 0, 0.05)), spin([(0.16, 1.1), (0.3, 1.075), (0.39, 1.05), (0.38, 1.075), (0.28, 1.11), (0.14, 1.16)], 27, '#ff8fc0', (0, 0, 0.05), wave=lambda k, a: (0, 0.035 * math.sin(a * 9) * (1 if k in (2, 3) else 0.4 if k in (1, 4) else 0)), limit=1.2)]
    return {'body': skins, 'top': top, 'lid': lids, 'extra': {'body': body, 'top': tut, 'lid': seam}}


def teatable():
    B, extra, skins = '#8fd0ff', [], []
    extra += [lathe([(0, 0), (0.42, 0, 0.03), (0.4, 0.07, 0.04), (0.14, 0.14, 0.08), (0.075, 0.3, 0.1), (0.1, 0.5, 0.08), (0.07, 0.66, 0.05), (0.2, 0.84)], 16, DARK),
              spin([(0, 0.8), (0.8, 0.8)], 20, WOOD, flip=True),
              spin([(0.84, 0.7), (0.9, 0.72), (0.9, 0.84), (0.87, 0.905), (0.8, 0.925), (0, 0.93)], 30, CREAM, wave=lambda k, a: (0.02 * math.cos(a * 12) * (k < 3), (0.055 * abs(math.sin(a * 6)) if k < 2 else 0)), limit=1.0)]
    extra[-1] = tint(extra[-1], lambda v: (v[:, 1] < 0.8), '#ff9fc8')
    pot = join(0.05, egg((-0.32, 1.12, 0.18), (0.24, 0.2, 0.24)), bow([(-0.14, 1.08, 0.2), (0.0, 1.14, 0.22), (0.06, 1.26, 0.23)], [0.07, 0.045, 0.035], 5))
    pot = join(0.03, pot, bow([(-0.5, 1.22, 0.17), (-0.66, 1.23, 0.16), (-0.69, 1.12, 0.16), (-0.62, 1.03, 0.16), (-0.52, 1.05, 0.17)], [0.028] * 5, 4))
    skins += [(pot, B, 1.4), (join(0.02, egg((-0.32, 1.29, 0.18), (0.13, 0.05, 0.13)), egg((-0.32, 1.36, 0.18), 0.045)), '#5fb0ee', 0.6)]
    extra += [flower(on(pot, -0.32, 1.12)[0], V3(0, 0.05, 1), 0.085, '#ffffff', '#ffd23e'), lathe([(0.16, 0.925), (0.17, 0.945), (0, 0.95)], 14, '#5fb0ee', (-0.32, 0, 0.18))]
    c = (0.36, 0, -0.2)  # a cake on a stand
    extra += [lathe([(0, 0.93), (0.15, 0.93, 0.02), (0.05, 0.97, 0.02), (0.05, 1.02), (0.36, 1.05), (0.36, 1.08), (0, 1.08)], 16, '#e9f4fb', c), spin([(0.27, 1.07), (0.28, 1.2)], 18, '#ffe07a', c),
              lathe([(0.27, 1.13), (0.3, 1.15), (0.3, 1.2), (0.28, 1.27, 0.03), (0, 1.27)], 21, '#ff8fc0', c, wave=lambda k, a: (0, 0.045 * math.sin(a * 7) if k < 2 else 0), limit=1.2)]
    extra += [bead((0.36 + math.sin(i * TAU / 5) * 0.17, 1.3, -0.2 + math.cos(i * TAU / 5) * 0.17), 0.05, CREAM, 6) for i in range(5)] + [bead((0.36, 1.33, -0.2), 0.07, '#e8432f', 8)]
    for x, z, cc in ((0.32, 0.45, '#ffd23e'), (-0.38, -0.42, '#9be05a')):
        extra += [lathe([(0.09, 0.93), (0.18, 0.955), (0.17, 0.965), (0, 0.95)], 16, CREAM, (x, 0, z)), lathe([(0.05, 0.95), (0.1, 0.99, 0.02), (0.12, 1.1), (0.105, 1.1), (0.095, 1.07)], 14, cc, (x, 0, z)), spin([(0.1, 1.075), (0, 1.075)], 12, '#a8622e', (x, 0, z)), hoop(0.04, 0.014, cc, (x + 0.14, 1.03, z), 8, 4, rx=H)]
    for g in (1, -1):
        x = g * 1.27
        extra += [lathe([(0.2, 0), (0.22, 0.03, 0.02), (0.14, 0.2, 0.08), (0.25, 0.42)], 14, WOOD, (x, 0, 0.1)), bead((x, 0.545, 0.1), (0.03, 0.02, 0.03), '#ffffff', 5)]
        extra.append(lathe([(0.27, 0.37), (0.34, 0.42, 0.04), (0.33, 0.53, 0.06), (0, 0.56)], 14, '#ff8fc0' if g > 0 else '#7fc4f5', (x, 0, 0.1)))
    return {None: skins, 'extra': {None: extra}}


def hammock():
    skins, cloth, body = [], [], []
    for g in (1, -1):
        skins += [(join(0.05, bow([(g * 1.38, 0.08, 0), (g * 1.5, 0.6, 0), (g * 1.6, 1.15, 0), (g * 1.76, 1.68, 0)], [0.125, 0.115, 0.1, 0.075], 5), limb((g * 1.38, 0.09, -0.52), (g * 1.38, 0.09, 0.52), 0.085, 0.085)), WOOD, 1)]
        body += [bead((g * 1.765, 1.73, 0), 0.085, GOLD, 9), hoop(0.105, 0.03, CREAM, (g * 1.68, 1.4, 0), 12, 5, rz=-g * 0.25), hoop(0.11, 0.03, CREAM, (g * 1.67, 1.35, 0), 12, 5, rz=-g * 0.25)]
    skins.append((limb((-1.4, 0.1, 0), (1.4, 0.1, 0), 0.085, 0.085), DARK, 0.8))
    L = 1.17
    mid = lambda x: 0.62 + (x / L) ** 2 * 0.42
    def lie(u, v):
        x, z = (u * 2 - 1) * L, v * 2 - 1
        w = 0.5 - 0.13 * (x / L) ** 2
        return (x, mid(x) + 0.13 * z * z * (1 - 0.35 * (x / L) ** 2), z * w)
    C = ['#4bb0c9', CREAM, '#4bb0c9', CREAM, '#ffd23e', CREAM, '#4bb0c9', CREAM, '#4bb0c9', CREAM, '#ffd23e', CREAM, '#4bb0c9', CREAM, '#4bb0c9']
    cloth.append(sheet(lie, 15, 6, 0.035, lambda i, j: C[i]))
    for g in (1, -1):
        e, knot = 1 if g > 0 else 0, V3(g * 1.6, 1.37, 0)
        cloth.append(tube([lie(e, j / 4) for j in range(5)], 0.035, WOOD, 6))
        cloth += [tube([lie(e, v), (np.array(lie(e, v)) + knot) / 2 - V3(0, 0.03, 0), knot], 0.014, CREAM, 4) for v in (0, 0.25, 0.5, 0.75, 1)]
        for i in range(7):
            x = -0.9 + i * 0.3
            p = np.array(lie((x / L + 1) / 2, 0 if g < 0 else 1))
            cloth.append(tube([p, p - V3(0, 0.1, 0), p - V3(0, 0.15, 0)], [0.014, 0.034, 0.02], '#ff8fc0', 5))
    soft = pillow((-0.78, 0.96, 0), (0.24, 0.11, 0.33), 3, rz=-0.5)
    return {'body': skins, 'cloth': [(soft, '#ff8a6a', 0.7)], 'extra': {'body': body, 'cloth': cloth}}


def campfire():
    body = stones([((math.sin(a) * 0.82, 0.1, math.cos(a) * 0.82), 0.21 + 0.03 * (i % 3)) for i, a in enumerate(np.arange(11) / 11 * TAU)], ['#a99bb0', '#8d8198', '#bcaec0'])
    body.append(spin([(0.75, 0.0), (0.6, 0.06), (0, 0.09)], 16, '#4a3a42'))
    def log(a, b, r, bark, n=8):
        a, b = np.array(a, float), np.array(b, float)
        d = (b - a) / np.linalg.norm(b - a)
        u = [tube([a, a + (b - a) * 0.3, a + (b - a) * 0.7, b], [r * 0.95, r * 1.06, r, r * 0.95], bark, n)]
        return u + [coin(b, d, r * 0.8, '#eebf8a', 0.2, n), coin(a, -d, r * 0.8, '#eebf8a', 0.2, n)]
    for i in range(5):
        a = i / 5 * TAU + 0.3
        d = V3(math.sin(a), 0, math.cos(a))
        body += log(d * 0.56 + V3(0, 0.12, 0), d * -0.1 + V3(0, 0.62, 0), 0.085, (DARK, '#7a4b3a')[i % 2], 7)
    for x, z in ((1.35, 0.5), (-1.35, 0.5)):
        body += [lathe([(0.3, 0), (0.27, 0.1, 0.05), (0.26, 0.36), (0.27, 0.42, 0.02), (0.23, 0.43)], 20, '#a8703f', (x, 0, z), wave=lambda k, a: (0.012 * math.cos(a * 5), 0)), spin([(0.235, 0.43), (0.16, 0.435), (0, 0.435)], 16, '#f0c99a', (x, 0, z)), hoop(0.13, 0.008, '#d9a068', (x, 0.436, z), 14, 4)]
    body += [tube([(1.22, 0.47, 0.6), (0.85, 0.68, 0.55), (0.42, 0.86, 0.42)], [0.026, 0.022, 0.016], DARK, 5), lathe([(0, -0.1), (0.085, -0.095, 0.03), (0.085, 0.09, 0.03), (0, 0.095)], 10, '#fffaf0', (0.42, 0.86, 0.42), rz=1.1, ry=0), bead((0.36, 0.83, 0.42), (0.05, 0.06, 0.06), '#e8b070', 6)]
    def tongue(*p, r=0.3):
        return bow(p, [r * 0.75, r, r * 0.7, r * 0.34, 0.012], 6)
    big = join(0.1, tongue((0, 0.4, 0), (0.0, 0.58, 0.0), (0.05, 0.9, 0), (-0.03, 1.2, 0), (0.05, 1.48, 0), r=0.33), tongue((0.2, 0.35, 0.05), (0.26, 0.5, 0.05), (0.32, 0.72, 0.04), (0.27, 0.9, 0.03), (0.34, 1.08, 0.02), r=0.19), tongue((-0.2, 0.35, 0.03), (-0.26, 0.5, 0.03), (-0.31, 0.78, 0.02), (-0.27, 0.98, 0.02), (-0.36, 1.16, 0.0), r=0.19), tongue((0, 0.35, -0.2), (0, 0.5, -0.24), (0.04, 0.7, -0.27), (0, 0.85, -0.25), (0.04, 1.0, -0.28), r=0.18))
    mid_ = join(0.06, tongue((0, 0.4, 0.17), (0, 0.55, 0.2), (0.03, 0.76, 0.18), (-0.02, 0.95, 0.15), (0.04, 1.12, 0.12), r=0.21), tongue((0.16, 0.36, 0.16), (0.18, 0.48, 0.16), (0.2, 0.6, 0.15), (0.18, 0.7, 0.14), (0.21, 0.8, 0.13), r=0.12))
    core = tongue((0, 0.42, 0.28), (0, 0.52, 0.3), (0.01, 0.64, 0.29), (-0.01, 0.74, 0.27), (0.02, 0.84, 0.25), r=0.13)
    return {'body': [], 'flame': [(big, '#ff7a2a', 1.6), (mid_, '#ffb52e', 1.1), (core, '#fff0a0', 0.8)], 'extra': {'body': body}}


def plant(stage):
    B, L, G, extra, skins = '#5a8fd0', '#8fc0f2', '#5fc05a', [], []
    drip = lambda k, a: (0, (0.07 * math.sin(a * 6) + 0.03 * math.sin(a * 4 + 1)) if k < 2 else 0)
    extra += [lathe([(0, 0), (0.5, 0, 0.05), (0.66, 0.7)], 20, B), lathe([(0.585, 0.42), (0.625, 0.44), (0.675, 0.68), (0.77, 0.7, 0.03), (0.78, 0.85, 0.04), (0.67, 0.87, 0.04), (0.63, 0.76)], 30, L, wave=drip, limit=1.0), spin([(0.66, 0.77), (0.4, 0.8), (0, 0.84)], 18, '#6b4a3a')]
    for i in range(5):
        a = i * 2.4 + 0.6
        extra.append(bead((math.sin(a) * (0.2 + 0.07 * i), 0.8, math.cos(a) * (0.2 + 0.07 * i)), (0.06, 0.04, 0.05), ('#8a6450', '#a98a70')[i % 2], 5))
    pot = limb((0, 0, 0), (0, 0.7, 0), 0.5, 0.66)
    for g in (1, -1):  # the pot has a face: asleep at first
        p = V3(g * 0.17, 0.3, 0.545)
        if stage == 0:
            extra.append(tube([p + V3(x, 1.4 * abs(x) ** 1.5 * 3 - 0.02, 0.012 - abs(x) * 0.1) for x in (-0.06, -0.03, 0, 0.03, 0.06)], 0.014, INK, 4))
        else:
            extra += [bead(p, (0.045, 0.058, 0.025), INK, 8), bead(p + V3(0.012, 0.022, 0.02), 0.016, '#ffffff', 5)]
        extra.append(bead(V3(g * 0.29, 0.22, 0.485), (0.055, 0.035, 0.02), '#ff9fc0', 7, ry=g * 0.55))
    extra.append(tube([(x, 0.19 + 5 * x * x, 0.548 - abs(x) * 0.08) for x in (-0.06, -0.03, 0, 0.03, 0.06)], 0.013, INK, 4))
    h = (0.34, 0.95, 1.5, 1.72)[stage]
    sway = lambda t: V3(0.05 * math.sin(t * 5) * h, 0.8 + t * h, 0.0)
    extra.append(tube([sway(t) for t in np.linspace(0, 1, 7)], [0.085, 0.075, 0.07, 0.065, 0.06, 0.055, 0.05], '#4fa84e', 7))
    def leaf(t, a, l, w, col=G):
        p, d = sway(t), V3(math.sin(a), 0, math.cos(a))
        extra.append(blade([p, p + d * l * 0.3 + V3(0, l * 0.24, 0), p + d * l * 0.65 + V3(0, l * 0.32, 0), p + d * l * 0.9 + V3(0, l * 0.2, 0), p + d * l + V3(0, l * 0.08, 0)], [0.025, w * 0.8, w, w * 0.6, 0.01], col, 0.02, 0.35, 0.78))
    if stage == 0:
        leaf(1, H + 0.2, 0.52, 0.17), leaf(1, -H + 0.2, 0.52, 0.17), leaf(1, 0.2, 0.22, 0.08, '#8fdc6a')
    else:
        n = (0, 5, 7, 6)[stage]
        for i in range(n):
            leaf(0.12 + 0.72 * i / n, i * 2.4 + 0.5, 0.78 - i * 0.05, 0.2 - i * 0.012, (G, '#6fce62')[i % 2])
    top = sway(1)
    if stage == 1:
        skins.append((join(0.03, egg(top + V3(0, 0.08, 0), (0.12, 0.16, 0.12)), limb(top + V3(0, 0.1, 0), top + V3(0.01, 0.29, 0), 0.07, 0.015)), '#8fdc6a', 1))
        for i in range(3):
            a = i / 3 * TAU + 0.5
            extra.append(petal(top + V3(0, -0.03, 0), V3(math.sin(a), 0, math.cos(a)), 1.1, 0.26, 0.08, G))
    if stage == 2:  # a bud, about to open
        def bud(p):
            q = p - (top + V3(0, 0.34, 0))
            a = np.arctan2(q[..., 0], q[..., 2]) + q[..., 1] * 2.6
            e = np.linalg.norm(q / V3(0.29, 0.42, 0.29), axis=-1)
            return (e - 1) * 0.29 - 0.018 * np.cos(a * 5) * np.clip(q[..., 1] * 3 + 0.8, 0, 1)
        skins.append((F(bud, top - V3(0.33, 0.12, 0.33), top + V3(0.33, 0.8, 0.33)), '#ff8fc0', 1.3))
        for i in range(5):
            a = i / 5 * TAU
            d = V3(math.sin(a), 0, math.cos(a))
            extra.append(blade([top + V3(0, -0.08, 0), top + d * 0.24 + V3(0, 0.08, 0), top + d * 0.32 + V3(0, 0.28, 0), top + d * 0.36 + V3(0, 0.48, 0)], [0.04, 0.15, 0.11, 0.01], G, 0.025, 0.3))
    if stage == 3:
        parts, c = [], V3(0, 2.65, 0.12)
        face = join(0.03, egg((0, 0, 0.05), (0.42, 0.42, 0.17)))
        look = [(face, '#ffd23e', 1.2), *eyes(face, 0.14, 0.07, 0.062), smile(face, -0.06, 0.12, 0.055, 0.02, INK), *[(patch(face, egg((g * 0.27, -0.06, 0.2), (0.06, 0.045, 0.1)), 0.006), '#ff9a5c', 0.5) for g in (1, -1)]]
        m = turn(-0.35)
        def put(f):
            return F(lambda p: f((p - c) @ m), c - 0.55, c + 0.55)
        for f, col, *w in look:
            skins.append((put(f), col, *w))
        for n, r0, l, w, z, col in ((11, 0.3, 0.56, 0.2, -0.04, '#ff8fc0'), (11, 0.28, 0.4, 0.155, 0.045, '#ffb8d8')):
            for i in range(n):
                a = (i + (0.5 if l < 0.5 else 0)) / n * TAU
                d = V3(math.sin(a), math.cos(a), 0)
                s = V3(math.cos(a), -math.sin(a), 0)
                V, N, T = [], [], []
                for k, (t, ww, dz) in enumerate(((0, 0.55, 0), (0.5, 1.0, 0.05), (0.85, 0.82, 0.04), (1.0, 0.42, 0.0))):
                    for q in (-1, 0, 1):
                        V.append(d * (r0 + l * t) + s * q * w * ww + V3(0, 0, z + dz + (0.045 if q == 0 else 0))), N.append(V3(0, 0, 1) + s * q * 0.6 + d * (t - 0.4) * 0.5)
                    if k:
                        b = k * 3
                        for q in (0, 1):
                            T += [(b - 3 + q, b + q, b - 2 + q), (b - 2 + q, b + q, b + 1 + q)]
                V, N, T = np.array(V), np.array(N), np.array(T)
                e = np.cross(V[T[0][1]] - V[T[0][0]], V[T[0][2]] - V[T[0][0]])
                T = T if e[2] > 0 else T[:, ::-1]
                N /= np.linalg.norm(N, axis=1, keepdims=True)
                o = V - V3(0, 0, 0.03)
                V, N, T = np.vstack([V, o]), np.vstack([N, -N * V3(1, 1, 1)]), np.vstack([T, T[:, ::-1] + 12])
                parts.append((V, N, T, np.vstack([np.tile(hue(col), (12, 1)), np.tile(hue(col) * 0.85, (12, 1))])))
        extra += [((v @ m.T) + c, n @ m.T, t, k) for v, n, t, k in parts]
        extra.append(moved(lathe([(0.06, -0.2), (0.2, -0.08, 0.05), (0.3, 0.0)], 14, G, rx=H), c, rx=-0.35))
    return {None: skins, 'extra': {None: extra}}


SHAPES = dict(hatcone=cone, hatpan=pan, hatparty=party, hatlamp=lamp, hatbananas=bananas, hatpropeller=propeller, hatfish=fish, hatstars=stars, hatdisco=disco, hatcake=cake, hattrophy=trophy, hatphones=phones, hatdetective=detective, hatmayor=mayorhat, hardhat=hardhat,
              bee=bee, robot=robot, sofa=sofa, petbed=petbed, telescope=telescope, plinth=plinth, postbox=postbox, pond=pond, bubbler=bubbler, musicbox=musicbox, teatable=teatable, hammock=hammock, campfire=campfire,
              growa=lambda: plant(0), growb=lambda: plant(1), growc=lambda: plant(2), growd=lambda: plant(3))
import season_hats  # the hats of the seasons
SHAPES.update(season_hats.shapes(sys.modules[__name__]))
SCALE = {**{k: 1 for k in SHAPES if k.startswith('hat')}, **{k: 2.9 for k in ('sofa', 'petbed', 'telescope', 'pond', 'bubbler', 'musicbox', 'teatable', 'hammock', 'campfire')}, **{k: 2.3 for k in ('growa', 'growb', 'growc', 'growd')}, **dict(hardhat=2.8, bee=3.2, robot=1.9, plinth=2.6, postbox=2.5)}
LIFT = dict(bee=2.2)
BUDGET = {**{k: 1500 for k in SHAPES if k.startswith('hat')}, **{k: 2000 for k in SCALE if SCALE[k] > 1}, **dict(hatfish=1900, hardhat=1500, bee=1500, robot=3300, campfire=2700, musicbox=1900, hatcone=900, sofa=2600, petbed=2300)}


# ---------- The island, its garden and the house ----------
def cbox(c, half, col, r=0.05, rx=0, ry=0, rz=0):
    """A board with soft edges for 44 triangles: every side keeps its own flat light and the narrow edges blend between them."""
    h, m = np.array(half, float), turn(rx, ry, rz)
    r = min(r, h.min() * 0.6)
    V, N, T, at = [], [], [], {}
    for a in range(3):
        for s in (-1, 1):
            for u in (-1, 1):
                for w in (-1, 1):
                    p, n = np.zeros(3), np.zeros(3)
                    p[a], p[(a + 1) % 3], p[(a + 2) % 3], n[a] = s * h[a], u * (h[(a + 1) % 3] - r), w * (h[(a + 2) % 3] - r), s
                    k = np.zeros(3, int)
                    k[a], k[(a + 1) % 3], k[(a + 2) % 3] = s, u, w
                    at[a, tuple(k)] = len(V)
                    V.append(p), N.append(n)
    def add(*q):
        q = list(q)
        f = np.cross(V[q[1]] - V[q[0]], V[q[2]] - V[q[0]])
        if f @ sum(N[i] for i in q) < 0:
            q.reverse()
        T.extend([(q[0], q[i], q[i + 1]) for i in range(1, len(q) - 1)])
    for a in range(3):
        b, d = (a + 1) % 3, (a + 2) % 3
        def key(x, y, z):
            k = [0, 0, 0]
            k[a], k[b], k[d] = x, y, z
            return tuple(k)
        for s in (-1, 1):
            add(*[at[a, key(s, u, w)] for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
            for u in (-1, 1):  # the edge between side b and side d, along a
                add(at[b, key(-1, s, u)], at[b, key(1, s, u)], at[d, key(1, s, u)], at[d, key(-1, s, u)])
                for w in (-1, 1):
                    if a == 0:
                        add(*[at[q, key(s, u, w)] for q in range(3)])
    return np.array(V) @ m.T + np.array(c, float), np.array(N) @ m.T, np.array(T), np.tile(hue(col), (24, 1))


def netbox(c, half, seg, col, sides='xXyzZ'):
    """A big plain box with a net on every side, so that the baked shade stays where things touch it. seg: fields along x, y and z."""
    out = []
    for a, name in enumerate('xyz'):
        b, d = (a + 1) % 3, (a + 2) % 3
        for s in (-1, 1):
            if (name if s < 0 else name.upper()) not in sides:
                continue
            V, T, nb, nd = [], [], seg[b], seg[d]
            for i in range(nb + 1):
                for j in range(nd + 1):
                    p = np.array(c, float)
                    p[a] += s * half[a]
                    p[b] += (2 * i / nb - 1) * half[b]
                    p[d] += (2 * j / nd - 1) * half[d]
                    V.append(p)
                    if i and j:
                        k = i * (nd + 1) + j
                        q = [(k - nd - 2, k - 1, k), (k - nd - 2, k, k - nd - 1)]
                        T += q if s > 0 else [x[::-1] for x in q]
            n = np.zeros(3)
            n[a] = s
            out.append((np.array(V), np.tile(n, (len(V), 1)), np.array(T), np.tile(hue(col), (len(V), 1))))
    return out


def plate(line, half, col, at=(0, 0, 0), r=0.05, rx=0, ry=0, rz=0):
    """A board sawn after an outline (x, y) that goes around without dents; half: half its thickness."""
    P = np.array(line, float)
    n, mid, V, N, T = len(P), P.mean(0), [], [], []
    if sum(P[i][0] * P[(i + 1) % n][1] - P[(i + 1) % n][0] * P[i][1] for i in range(n)) < 0:
        P = P[::-1]
    out = []
    for i in range(n):
        a, b = P[i] - P[i - 1], P[(i + 1) % n] - P[i]
        q = np.array([a[1], -a[0]]) / np.linalg.norm(a) + np.array([b[1], -b[0]]) / np.linalg.norm(b)
        out.append(q / np.linalg.norm(q))
    for z, inn, nz in ((half, 1, 1), (half - r, 0, 0), (r - half, 0, 0), (-half, 1, -1)):
        for p, o in zip(P, out):
            q = p - o * r * inn
            V.append((q[0], q[1], z)), N.append((0, 0, nz) if nz else (o[0], o[1], 0))
    for k in range(3):
        for i in range(n):
            a, b = k * n + i, k * n + (i + 1) % n
            T += [(a, a + n, b), (b, a + n, b + n)]
    T += [(0, i, i + 1) for i in range(1, n - 1)] + [(3 * n, 3 * n + i + 1, 3 * n + i) for i in range(1, n - 1)]
    m = turn(rx, ry, rz)
    return np.array(V) @ m.T + np.array(at, float), np.array(N, float) @ m.T, np.array(T), np.tile(hue(col), (len(V), 1))


def oval(w, d, r, y, n=7):
    """The outline of a slab with round corners, seen from above."""
    a, b, out = w / 2 - r, d / 2 - r, []
    for cx, cz, s in ((a, b, 0), (-a, b, 1), (-a, -b, 2), (a, -b, 3)):
        out += [(cx + r * math.cos((s + i / (n - 1)) * H), y, cz + r * math.sin((s + i / (n - 1)) * H)) for i in range(n)]
        x1, z1 = out[-1][0], out[-1][2]
        x2, z2 = {0: (-a, b + r), 1: (-a - r, -b), 2: (a, -b - r), 3: (a + r, b)}[s]
        m = 5 if s % 2 == 0 else 3
        out += [(x1 + (x2 - x1) * i / m, y, z1 + (z2 - z1) * i / m) for i in range(1, m)]
    return np.array(out)


def layers(rings, col, at=(0, 0, 0), close=True, limit=1.0):
    """Outlines on top of each other become a skin; from the bottom to the top. close: a flat lid on the last one."""
    n = len(rings[0])
    V, T = np.concatenate(rings), []
    for k in range(len(rings) - 1):
        for i in range(n):
            a, b = k * n + i, k * n + (i + 1) % n
            T += [(a, a + n, b), (b, a + n, b + n)]
    if close:
        L = (len(rings) - 1) * n
        V = np.vstack([V, rings[-1].mean(0)])
        T += [(len(V) - 1, L + (i + 1) % n, L + i) for i in range(n)]
    v, nn, t = facets(V, np.array(T), limit)
    return v + np.array(at, float), nn, t, np.tile(hue(col), (len(v), 1))


def mat(x, z, r, y, col, seed, sq=1.0, n=16):
    """A soft-edged spot of other grass, flat on the ground."""
    k = lambda a: 1 + 0.07 * math.sin(a * 3 + seed) + 0.05 * math.sin(a * 5 + seed * 2)
    ring_ = lambda q, h: np.array([(math.cos(a) * r * q * k(a), h, math.sin(a) * r * q * k(a) * sq) for a in np.arange(n) / n * TAU])
    return layers([ring_(1, 0.0), ring_(0.95, y)], col, (x, 0, z), True, 1.3)


def tuft(x, z, h, turn_, col, y=0.0):
    """Three bent blades of grass."""
    out = []
    for i in range(3):
        a = turn_ + i * 2.1
        d, s, p = V3(math.sin(a), 0, math.cos(a)), V3(math.cos(a), 0, -math.sin(a)), V3(x, y, z) + V3(math.sin(a), 0, math.cos(a)) * 0.12
        q = h * (1, 0.75, 0.88)[i]
        V = np.array([p - s * 0.12, p + s * 0.12, p + V3(0, q * 0.6, 0) + d * 0.1 * q + s * 0.08, p + V3(0, q * 0.6, 0) + d * 0.1 * q - s * 0.08, p + V3(0, q, 0) + d * 0.38 * q])
        T = np.array([(0, 1, 2), (0, 2, 3), (3, 2, 4)])
        C = np.array([hue(col) * 0.8] * 2 + [hue(col)] * 2 + [np.minimum(255, hue(col) * 1.15)])
        N = np.tile(V3(0, 0.9, 0) + d * 0.4, (5, 1))
        out.append((np.vstack([V, V - d * 0.02]), np.vstack([N, N]), np.vstack([T, T[:, ::-1] + 5]), np.vstack([C, C])))
    return out


def leaflet(p, n, a, s, col):
    """One leaf that lies on a hedge, bent along the middle."""
    n = n / max(1e-9, np.linalg.norm(n))
    x = np.cross(n, V3(0.21, 0.3, 0.93))
    x /= np.linalg.norm(x)
    y = np.cross(n, x)
    d, w = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
    V = np.array([p - d * s * 0.5, p + w * s * 0.42 - n * s * 0.12, p + d * s * 0.75 - n * s * 0.12, p - w * s * 0.42 - n * s * 0.12, p + n * s * 0.16])
    T = np.array([(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)])
    if np.cross(V[1] - V[0], V[4] - V[0]) @ n < 0:
        T = T[:, ::-1]
    c = hue(col)
    return V, np.array([n - d * 0.35, n + w * 0.45, n + d * 0.45, n - w * 0.45, n]) / 1.1, T, np.array([c * 0.86, c, np.minimum(255, c * 1.1), c, c * 1.03]).clip(0, 255)


def leafy(f, count, size, cols, up=-0.25, seed=3, box=None):
    """Leaves strewn evenly over a skin."""
    rng, out, got = np.random.default_rng(seed), [], []
    lo, hi = box or (f.lo, f.hi)
    P = rng.uniform(lo, hi, (count * 60, 3))
    d = f(P)
    P = P[np.abs(d) < 0.45 * size + 0.1]
    for _ in range(3):
        P = P - f(P)[:, None] * out_of(f, P)
    N = out_of(f, P)
    for p, n in zip(P, N):
        if n[1] < up or p[1] < size * 0.3 or any(((p - q) ** 2).sum() < (size * 0.62) ** 2 for q in got):
            continue
        got.append(p)
        out.append(leaflet(p + n * size * 0.05, n, rng.uniform(0, TAU), size * rng.uniform(0.85, 1.15), cols[len(got) % len(cols)]))
        if len(got) >= count:
            break
    return out


def bloom(x, z, y, r, col, a0=0.0, stem=True):
    """A small garden flower: ten corners make five petals, a button in the middle."""
    V, T = [(0, 0.1 * r, 0)], []
    for i in range(10):
        a, q = a0 + i / 10 * TAU, r if i % 2 else r * 0.62
        V.append((math.sin(a) * q, (0.3 if i % 2 else 0.05) * r, math.cos(a) * q))
        T.append((0, i + 1, (i + 1) % 10 + 1))
    V, T = np.array(V), np.array(T)
    N, c = np.array([(v[0] * 0.5, r, v[2] * 0.5) for v in V]) / r, hue(col)
    C = np.array([c * 0.85] + [c] * 10)
    tilt = turn(0.35)
    out = [(np.vstack([V, V - V3(0, 0.06 * r, 0)]) @ tilt.T + V3(x, y, z), np.vstack([N, -N]) @ tilt.T, np.vstack([T, T[:, ::-1] + 11]), np.vstack([C, C * 0.8])), bead((x, y + 0.16 * r, z + 0.03 * r), (0.3 * r, 0.2 * r, 0.3 * r), '#ffe27a', 5)]
    if stem:
        out.append(rod([(x, 0, z), (x, y, z)], 0.045, '#4f9440', 3))
    return out


def isle():
    G, extra = '#86c25c', []
    wob = lambda w, d, r, y, s, k, amp: oval(w, d, r, y) * 1.0 + np.array([(math.sin(i * 1.7 + k) * s, math.sin(i * 2.3 + k) * amp, math.cos(i * 1.3 + k) * s) for i in range(len(oval(w, d, r, y)))])
    lip = oval(69.8, 46.8, 10.9, -1.35)
    lip[:, 1] += np.array([-0.55 if i % 2 else 0.15 for i in range(len(lip))])  # the grass hangs over the edge in tongues
    extra.append(layers([oval(66.5, 43.5, 10, -1.2), lip, oval(70, 47, 11, -0.55), oval(69.7, 46.7, 10.8, -0.14), oval(69, 46, 10.5, 0)], G, (0, 0, 1)))
    for a, b, col, k in ((((66, 43, 10, -4.7), 0.5), ((66.6, 43.6, 10.2, -1.0), 0.15), '#b67c50', 0), (((57, 35, 9, -7.6), 0.8), ((64.5, 41.5, 9.7, -4.4), 0.5), '#9a6442', 2), (((24, 11, 5, -11.2), 0.9), ((55, 33, 8.6, -7.2), 0.8), '#7f5038', 4)):
        lo, hi = wob(*a[0], a[1], k, 0.3), wob(*b[0], b[1], k + 2, 0.12)
        mid = (lo + hi) / 2 * V3(1.03, 1, 1.03)
        extra.append(layers([lo, mid, hi], col, (0, 0, 1), False, 1.3))
    extra.append(moved(layers([wob(24, 11, 5, -11.2, 0.9, 4, 0.3)[::-1]], '#6d4430', (0, 0, 1), True)))
    rng = np.random.default_rng(5)
    side = [((g * 33.4, -2.9, z), r) for g in (1, -1) for z, r in ((9, 1.1), (-7, 0.8))] + [((x, -3.0, 22.6), r) for x, r in ((-19, 1.2), (-6, 0.8), (11, 1.3), (23, 0.9))]
    extra += stones(side, ['#c9a88c', '#b3937c'], 7)
    for i in range(12):
        g, back = 1 if i % 2 else -1, i < 4
        extra.append(mat(g * (rng.uniform(10, 26) if back else rng.uniform(25, 28.6)), -15 if back else rng.uniform(-8, 19), rng.uniform(2.6, 4), 0.07 + 0.012 * i, '#92cc66' if i % 3 else '#7ab553', i, rng.uniform(0.6, 0.9), 14))
    extra += [layers([oval(43.2, 23.2, 8, 0), oval(43, 23, 8, 0.1), oval(42.6, 22.6, 7.8, 0.13)], '#c99a78', (0, 0, 3)), layers([oval(41.6, 21.6, 7.4, 0.1), oval(41.4, 21.4, 7.4, 0.17)], '#a87858', (0, 0, 3))]
    cols = ['#f0d3b2', '#e8c6a4', '#f5dcc0', '#e3bd9b']
    for x in range(-5, 6):
        for z in range(-3, 4):
            if abs(x) == 5 and abs(z) == 3 or x * x + z * z == 0:
                continue
            v, n, t, c = cbox((x * 3.7, 0.17, 3 + z * 3), (1.76, 0.08, 1.41), cols[int(rng.integers(4))], 0.14)
            v[:, 1] = np.where(v[:, 1] > 0.17, np.where(n[:, 1] > 0.5, 0.25, 0.2), 0.12)
            low = v[:, 1] < 0.13
            keep = ~low[t].all(1) & (n[t][:, :, 1].min(1) > -0.5)
            extra.append((v, n, t[keep], c))
    for i in range(4):
        extra.append(mat(0.5 if i % 2 else -0.4, -9.4 - i * 2.0, 1.55, 0.19, cols[i % 2 * 3], i * 1.7, 0.62, 16))
    extra += [spin([(3.42, 0.12), (3.38, 0.26), (3.25, 0.285), (2.85, 0.285)], 36, '#f5dcc0', (0, 0, 3), limit=0.8), spin([(2.85, 0.285), (2.8, 0.262), (0, 0.262)], 36, '#e8a070', (0, 0, 3), limit=0.8)]
    s = star(V3(0, 0, 0), V3(0, 0, 1), 2.5, '#ffe2a8', 0.03)
    extra.append(moved(s, (0, 0.262, 3), rx=-H))
    return {'extra': {None: extra}}


def green():
    extra, rng = [], np.random.default_rng(12)
    def fence(x, z, a, n):
        s, c = math.sin(a), math.cos(a)
        for i in range(n):
            q = (i - (n - 1) / 2) * 1.25
            extra.append(plate([(-0.31, 0), (0.31, 0), (0.31, 2.48), (0, 2.95), (-0.31, 2.48)], 0.14, CREAM if i % 3 else '#fbeeda', (x + c * q, 0, z - s * q), 0.055, ry=a))
        for y in (0.9, 1.8):
            extra.append(cbox((x, y, z), (n * 0.625, 0.13, 0.19), '#f0dcc4', 0.05, ry=a))
    fence(-33.6, 1.2, H, 21), fence(33.6, 1.2, H, 21), fence(-20.6, -21.3, 0, 11), fence(20.6, -21.3, 0, 11)
    for g in (-1, 1):
        fence(g * 30.4, -17.6, -g * 0.8, 6)
    skins = []
    for g in (-1, 1):  # one long hedge on each side of the way in
        balls = []
        for i in range(9):
            x, z = g * (7.5 + i * 2.5), 23 - max(0, i - 6) * 0.9
            balls += [egg((x, 0.5, z), (1.5, 0.95 + 0.07 * (i % 3), 1.3)), egg((x + g * 0.8, 0.98 + 0.12 * (i % 2), z + 0.25 * (-1) ** i), (0.8, 0.5, 0.75))]
        hedge = cut(0.05, join(0.35, *balls), brick((0, -1, 23), (40, 1.0, 8), 0.01))
        skins.append((hedge, '#57a453', 1))
        extra += leafy(hedge, 185, 0.62, ('#6fbf62', '#5fae5a', '#82cd70'), -0.1, 3 + g)
        for i in range(5):
            x = g * (8.6 + i * 4.3)
            y = np.linspace(2.4, 0.3, 500)
            z = 23.35 - max(0, abs(x) - 22.5) * 0.36
            q = V3(x, y[int(np.argmax(hedge(np.stack([np.full(500, x), y, np.full(500, z)], -1)) < 0))], z)
            extra += bloom(q[0], q[2], q[1] + 0.05, 0.27, ('#ffffff', '#ff8fc0')[i % 2], i, False)
    for i in range(74):
        x, z = rng.uniform(-31, 31), rng.uniform(-17, 21)
        if abs(x) < 23 and -10 < z < 16 or abs(x) < 14 and z < -13:
            continue
        if i % 2:
            extra.extend(tuft(x, z, rng.uniform(0.75, 1.25), rng.uniform(0, 6), ('#5fa548', '#74b957')[i % 4 // 2]))
        else:
            extra.extend(bloom(x, z, rng.uniform(0.6, 0.85), 0.36, ('#ff8fc0', '#ffd23e', '#ffffff', '#8fd0ff')[i // 2 % 4], i))
    extra.extend(stones([(((1 if i % 2 else -1) * rng.uniform(24, 30), 0.12, rng.uniform(-14, 19)), rng.uniform(0.5, 1)) for i in range(9)], ['#b9a596', '#cbbbad'], 7))
    return {None: skins, 'extra': {None: extra}}


def house():
    W, E, T_, skins = '#f6c99a', [], '#5fa08c', []
    # walls with a stone foot and corner boards
    E += [*netbox((0, 1.62, 0), (4.2, 1.5, 1.2), (18, 6, 4), W, 'xXZ'), *netbox((0, 1.62, 0), (4.2, 1.5, 1.2), (4, 2, 1), W, 'z'), plate([(1.15, 3.13), (0.45, 3.13), (-0.3, 3.13), (-1.15, 3.13), (-0.72, 3.72), (-0.3, 4.3), (0.42, 3.72)], 4.2, W, r=0.03, ry=-H)]
    for i in range(13):
        if i in (5, 6, 7):
            continue
        E.append(cbox((-3.96 + i * 0.66, 0.21, 1.14), (0.318, 0.205 - 0.012 * (i % 3), 0.13), ('#c98f74', '#d8a288', '#bd8268')[i * 5 % 3], 0.05))
    E += [cbox((0, 0.2, -0.06), (4.27, 0.2, 1.17), '#b98068', 0.05), cbox((0, 3.02, 0), (4.275, 0.08, 1.26), CREAM, 0.04)]
    E += [cbox((g * 4.14, 1.7, 1.17), (0.11, 1.3, 0.09), CREAM, 0.035) for g in (1, -1)]
    # the roof: rounded tiles, each row lies on the one below
    Q, reds = V3(0, 4.5, -0.3), ['#e0634e', '#d1523f', '#e8705a', '#d95a46']
    dn, up = V3(0, -0.6128, 0.79), V3(0, 0.79, 0.6128)
    E += [cbox((0, 3.7, 0.56), (4.47, 0.05, 1.22), '#b84634', 0.03, rx=0.66)]
    for k in range(6):
        for i in range(13 + k % 2):
            x = (i - (12 + k % 2) / 2) * 0.692
            w, tip = 0.34, 0.48 + 0.4 * k
            if abs(x) + w > 4.5:
                x = math.copysign(4.5 - w * 0.55, x)
                w *= 0.55
            line = [(-w, -0.84), (-w, -0.2), (-w * 0.62, -0.05), (0, 0), (w * 0.62, -0.05), (w, -0.2), (w, -0.84)]
            hgt = lambda s: 0.02 + 0.075 * (s + 0.84) / 0.84
            top = [Q + V3(x + a, 0, 0) + dn * max(0, tip + s) + up * hgt(s) for a, s in line]
            low = [p - up * 0.09 for p in top]
            mid_ = Q + V3(x, 0, 0) + dn * (tip - 0.3) + up * (hgt(-0.3) + 0.035)
            c, V, N, F_ = hue(reds[(i * 7 + k * 3) % 4]), top + [mid_], [], []
            for a, s in line:
                N.append(up + V3(a / w * 0.45, 0, 0) + dn * (0.5 if s > -0.1 else 0.1))
            N.append(up)
            F_ += [(7, q, (q + 1) % 7) for q in range(7)]
            for q in range(1, 5):  # the thick lower rim
                n = np.cross(top[q + 1] - top[q], up)
                n = n if n @ dn > 0 else -n
                b = len(V)
                V += [top[q], top[q + 1], low[q], low[q + 1]]
                N += [n / np.linalg.norm(n)] * 4
                F_ += [(b, b + 2, b + 1), (b + 1, b + 2, b + 3)]
            V, N, F_ = np.array(V), np.array(N), np.array(F_)
            f = np.cross(V[F_[:, 1]] - V[F_[:, 0]], V[F_[:, 2]] - V[F_[:, 0]])
            bad = (f * N[F_].sum(1)).sum(1) < 0
            F_[bad] = F_[bad][:, ::-1]
            C = np.tile(c, (len(V), 1))
            C[8:] *= 0.82
            E.append((V, N / np.linalg.norm(N, axis=1, keepdims=True), F_, C))
    for k in range(4):  # the back is simpler: four broad steps
        s = 0.22 + k * 0.46
        E.append(cbox(V3(0, 4.5, -0.3) + V3(0, -0.6128, -0.79) * s + V3(0, 0.79, -0.6128) * 0.02, (4.5, 0.05, 0.26), reds[k], 0.03, rx=-0.66 - 0.1))
    for i in range(12):  # ridge caps
        E.append(rod([(-4.52 + i * 0.753, 4.56, -0.3), (-4.52 + (i + 1) * 0.753 + 0.04, 4.55, -0.3)], [0.15, 0.125], reds[i % 2 + 1], 7))
    # the little window in the roof
    E += [*netbox((0, 3.8, 0.45), (0.92, 0.72, 0.64), (4, 4, 3), W, 'xXZ'), cbox((0, 4.46, 0.45), (1.0, 0.05, 0.74), CREAM, 0.03)]
    bell = spin([(1.5, 4.47), (1.56, 4.53), (1.18, 4.68), (0.72, 4.95), (0.32, 5.24), (0, 5.42)], 4, '#d1523f', limit=0.35, ry=0.7854)
    E += [(bell[0] * V3(1, 1, 0.85) + V3(0, 0, 0.45), *bell[1:]), bead((0, 5.43, 0.45), 0.075, GOLD, 7)]
    E += [hoop(0.4, 0.065, CREAM, (0, 3.95, 1.1), 20, 5, rx=H), spin([(0.4, 0), (0, 0.02)], 20, '#ffe9a3', (0, 3.95, 1.1), rx=H), cbox((0, 3.95, 1.13), (0.028, 0.38, 0.03), CREAM, 0.01), cbox((0, 3.95, 1.13), (0.38, 0.028, 0.03), CREAM, 0.01), cbox((0, 3.46, 1.15), (0.5, 0.045, 0.1), CREAM, 0.03)]
    # the door
    B = '#3f8fb0'
    E += [cbox((g * 0.66, 1.2, 1.2), (0.09, 1.15, 0.09), CREAM, 0.03) for g in (1, -1)] + [cbox((0, 2.29, 1.2), (0.78, 0.09, 0.1), CREAM, 0.03), cbox((0, 1.17, 1.2), (0.57, 1.02, 0.07), B, 0.03)]
    E += [*netbox((0, 1.75, 1.275), (0.42, 0.33, 0.02), (4, 3, 1), '#ffe9a3', 'Z'), cbox((0, 1.75, 1.29), (0.022, 0.33, 0.02), CREAM, 0.01)] + [cbox((g * 0.22, 0.72, 1.275), (0.17, 0.36, 0.025), '#4fa5c8', 0.02) for g in (1, -1)]
    E += [bead((0.44, 1.2, 1.32), 0.065, GOLD, 8), cbox((0, 0.07, 1.5), (0.98, 0.075, 0.36), '#d9b08c', 0.04), cbox((0, 0.17, 1.5), (0.5, 0.02, 0.2), '#e0776a', 0.015)]
    E.append(hoop(0.19, 0.055, '#4f9a4c', (0, 1.75, 1.35), 12, 5, rx=H))
    wreath = ring((0, 1.75, 1.35), 0.19, 0.055)
    E += [leaflet(V3(math.sin(a) * 0.2, 1.75 + math.cos(a) * 0.2, 1.4), V3(math.sin(a) * 0.4, math.cos(a) * 0.4, 1), a * 1.7, 0.12, ('#6fbf62', '#5fae5a')[i % 2]) for i, a in enumerate(np.arange(12) / 12 * TAU)]
    E += [bead((g * 0.07, 1.555, 1.41), (0.075, 0.05, 0.035), '#e8432f', 6, rz=g * 0.5) for g in (1, -1)] + [bead((0, 1.555, 1.43), 0.03, '#ff8a7a', 5)]
    # the awning: striped cloth with a scalloped edge
    cloth = lambda i, j: CREAM if i // 2 % 2 else '#ff8a5c'
    E.append(sheet(lambda u, v: (-1.12 + u * 2.24, 2.92 - v * 0.52, 1.24 + v * 0.86), 14, 1, 0.05, cloth))
    E.append(sheet(lambda u, v: (-1.12 + u * 2.24, 2.4 - v * (0.13 + 0.09 * abs(math.sin(u * 7 * math.pi))), 2.1 + 0.02 * v), 14, 1, 0.04, cloth))
    E += [rod([(g * 1.05, 2.1, 1.22), (g * 1.05, 2.4, 2.06)], 0.02, DARK, 4) for g in (1, -1)]
    # two windows with curtains, shutters and a flower box
    for g in (1, -1):
        x = g * 2.55
        E += [*netbox((x, 1.75, 1.2), (0.72, 0.6, 0.03), (6, 5, 1), '#ffe9a3', 'Z'), cbox((x, 2.41, 1.22), (0.88, 0.08, 0.1), CREAM, 0.03), cbox((x, 1.09, 1.24), (0.88, 0.06, 0.13), CREAM, 0.03)]
        E += [cbox((x + s * 0.76, 1.75, 1.22), (0.07, 0.62, 0.075), CREAM, 0.03) for s in (1, -1)] + [cbox((x, 1.75, 1.24), (0.035, 0.6, 0.035), CREAM, 0.015), cbox((x, 1.8, 1.24), (0.7, 0.035, 0.035), CREAM, 0.015)]
        for s in (1, -1):
            E.append(sheet(lambda u, v, s=s: (x + s * (0.7 - u * (0.24 + 0.3 * (1 - v) ** 2)), 2.33 - v * 1.1, 1.235 + 0.012 * math.cos(u * 3 * math.pi)), 3, 3, 0.008, '#ffb39a'))
            E.append(cbox((x + s * 1.04, 1.75, 1.23), (0.17, 0.7, 0.045), T_, 0.025))
            E += [cbox((x + s * 1.04, 1.75 + k * 0.22, 1.28), (0.12, 0.07, 0.018), '#78b8a4', 0.012, rx=-0.3) for k in (-2, -1, 0, 1, 2)]
        E.append(cbox((x, 0.92, 1.42), (0.85, 0.14, 0.18), DARK, 0.04))
        E += [cbox((x + s * 0.6, 0.76, 1.33), (0.05, 0.12, 0.1), '#6d4430', 0.02) for s in (1, -1)]
        bush = join(0.05, *[egg((x - 0.7 + i * 0.28, 1.07, 1.42), (0.18, 0.13 + 0.02 * (i % 2), 0.16)) for i in range(6)])
        skins.append((bush, '#4fa552', 0.7))
        for i in range(7):
            p = V3(x - 0.72 + i * 0.24, 1.24 + 0.05 * (i % 2), 1.54 - 0.09 * (i % 2))
            E += moved_all(bloom(0, 0, 0, 0.14, ('#ff6fae', '#ffd23e', '#ffffff')[i % 3], i, False), p, 0.5)
        E += [leaflet(V3(x - 0.75 + i * 0.17, 1.1 - 0.06 * (i % 2), 1.58), V3(0, 0.5, 1), i * 1.9, 0.16, ('#6fce62', '#57b85a')[i % 2]) for i in range(10)]
        # a lantern
        E += [cbox((g * 1.05, 2.16, 1.27), (0.035, 0.12, 0.07), INK, 0.02), lathe([(0, 1.86), (0.06, 1.88), (0.09, 1.93), (0.085, 2.07), (0, 2.08)], 8, '#ffe27a', (g * 1.05, 0, 1.4)), lathe([(0.13, 2.05), (0.05, 2.16), (0, 2.17)], 8, INK, (g * 1.05, 0, 1.4))]
    # chimney: brick by brick at the corners, with two pots
    E += [*netbox((2.9, 4.55, -0.6), (0.365, 0.62, 0.365), (2, 5, 2), '#c98f74', 'xXzZ'), cbox((2.9, 5.21, -0.6), (0.45, 0.085, 0.45), CREAM, 0.03)]
    E += [cbox((2.9 + 0.3 * (1 if (r + s) % 2 else -1) * (1 if s < 1 else 0.2), 4.36 + r * 0.17 + 0.1, -0.24), (0.1, 0.055, 0.025), '#b5745b' if r % 2 else '#dba78e', 0.015) for r in range(4) for s in (0, 1)]
    E += [lathe([(0.12, 5.28), (0.1, 5.4), (0.13, 5.44), (0.09, 5.45), (0.07, 5.36), (0, 5.36)], 10, '#b5745b', (2.9 + s * 0.17, 0, -0.6)) for s in (1, -1)]
    # ivy climbs the left corner
    ivy = join(0.12, *[egg((-4.05 + 0.13 * math.sin(i * 1.7) + 0.02 * i, 0.25 + i * 0.29, 1.18), (0.24 - 0.008 * i, 0.26, 0.13)) for i in range(10)])
    skins.append((ivy, '#4f9a4c', 0.9))
    E += leafy(ivy, 85, 0.17, ('#6fbf62', '#5fae5a', '#82cd70'), -0.6, 9, (V3(-4.5, 0.1, 1.2), V3(-3.5, 3.2, 1.4)))
    return {None: skins, 'extra': {None: E}}


def moved_all(pieces, at, rx=0):
    return [moved(p, at, rx=rx) for p in pieces]


def tramp():
    P, body, mat_ = '#ff5d7e', [], []
    cols = [P, '#ffd23e', P, '#4bd5f0']
    for i in range(16):  # stuffed pads around the rim
        V, N, T = [], [], []
        for w in range(4):
            a, b = (i + w / 3) / 16 * TAU, math.sin(w / 3 * math.pi)
            for k in range(7):
                e = -0.7 + k / 6 * (math.pi + 1.4)
                d = V3(math.sin(a) * math.cos(e), math.sin(e) * 0.75, math.cos(a) * math.cos(e))
                q = 0.112 + 0.014 * b
                V.append(V3(math.sin(a) * 0.93, 0.5, math.cos(a) * 0.93) + d * q), N.append(d + V3(math.cos(a), 0, -math.sin(a)) * (w / 1.5 - 1) * 0.3)
                if w and k:
                    c = w * 7 + k
                    T += [(c - 8, c - 7, c), (c - 8, c, c - 1)]
        V, N, T = np.array(V), np.array(N), np.array(T)
        f = np.cross(V[T[0][1]] - V[T[0][0]], V[T[0][2]] - V[T[0][0]])
        body.append((V, N / np.linalg.norm(N, axis=1, keepdims=True), T if f @ N[T[0][0]] > 0 else T[:, ::-1], np.tile(hue(cols[i % 4]), (28, 1))))
    body.append(hoop(0.9, 0.05, '#8390a5', (0, 0.43, 0), 24, 4))
    for i in range(6):
        a = i / 6 * TAU + 0.2
        d = V3(math.sin(a), 0, math.cos(a))
        body += [rod([d * 0.9 + V3(0, 0.43, 0), d * 0.95 + V3(0, 0.25, 0), d * 0.98 + V3(0, 0.05, 0)], [0.05, 0.045, 0.045], '#a4b0c4', 7), lathe([(0.075, 0), (0.09, 0.03), (0.07, 0.1), (0.045, 0.12)], 9, INK, d * 0.98), hoop(0.05, 0.018, GOLD, d * 0.945 + V3(0, 0.27, 0), 8, 4)]
    for i in range(24):  # springs
        a = i / 24 * TAU
        d = V3(math.sin(a), 0, math.cos(a))
        mat_.append(rod([d * r + V3(0, 0.505, 0) for r in (0.71, 0.75, 0.79, 0.87)], [0.012, 0.024, 0.024, 0.012], '#dfe4ee', 4))
    mat_ += [lathe([(0, 0.47), (0.71, 0.475), (0.735, 0.5), (0.715, 0.525), (0.66, 0.525), (0.3, 0.522), (0, 0.52)], 32, '#4a3f78'), spin([(0.66, 0.522), (0.645, 0.535), (0.62, 0.522)], 32, CREAM, limit=1.2), spin([(0.5, 0.521), (0.49, 0.528), (0.48, 0.521)], 32, '#7a6bb8', limit=1.2)]
    mat_.append(moved(star(V3(0, 0, 0), V3(0, 0, 1), 0.36, GOLD, 0.12), (0, 0.52, 0), rx=-H))
    return {'body': [], 'mat': [], 'extra': {'body': body, 'mat': mat_}}


SHAPES.update(cornerisle=isle, cornergreen=green, cornerhouse=house, tramp=tramp)
SCALE.update(cornerisle=1, cornergreen=1, cornerhouse=3.05, tramp=2.75)
BUDGET.update(cornerisle=5400, cornergreen=7200, cornerhouse=6200, tramp=2000)
