# What frog, sheet, courier, trolley, paster, washer, ladder and hush wear and carry. See the top of blender_crowd.py.
# Everything is worn, dented or torn, with real folds and edges. The old things from rigs.js are all left out and made again here.
import math
import numpy as np
import blender_crowd as Z  # still loading when this file is read: only use it inside functions
from blender_people import A, INK, cone, cut, dim, ell, fine, join, mix, path, rgb, smax, smin, step, surface, turned, unit
from blender_bosses import PI, SIDES, Kit, bands, beard, onto, rbox, rot

ALL = lambda q: True
DROP = {n: ALL for n in 'frog sheet courier trolley paster washer ladder hush'.split()}
TIN, RUST, PAPER, WOOD = '#8d97a3', '#8a5a40', '#d8ceb2', '#8f6238'

TUNE = {
    'frog': dict(tris=4850, belly=0.32, w=0.29, foot=1.0, gaunt=1.0, headSize=0.74, rips=[[-1.15, 0.66, 0.4, 0.11]], nose='hole', noScar=True, laces=False, brow=None, leg=1.25,
                 face=dict(mouth='open', ears=0, toes=0.18, tilt=0.05)),
    'sheet': dict(tris=4350, bare=[], eyes=1, mouth=True, noHem=True, rips=[], gaunt=1.0, w=0.24, belly=0.24, sh=0.31, headSize=0.76, hand=0.125, nose='hole', noScar=True, knee='', bone='', leg=1.2, lean=0.13, collar=False,
                  face=dict(mouth='moan', ears=0, tilt=0.09)),
    'courier': dict(tris=4800, w=0.225, belly=0.225, gaunt=1.0, headSize=0.74, lean=0.13, nose='hook', brow=None, noHem=False, hem=0.08, rips=[[0.75, 0.42, 0.42, 0.1], [2.6, 0.5, 0.3, 0.1]]),
    'trolley': dict(tris=4500, eyes=1, belly=0.27, w=0.26, gaunt=1.0, leg=1.2, headSize=0.74, nose='stub', bareShin=1, knee='R', noScar=True, face=dict(mouth='grin', ears=0.9)),
    'paster': dict(tris=4800, belly=0.3, gaunt=0.6, headSize=0.76, brow='#4a3528', nose='hook', noScar=True, rips=[[2.6, 0.72, 0.36, 0.1]]),
    'washer': dict(tris=4750, w=0.25, belly=0.25, gaunt=1.0, headSize=0.76, hair=None, brow=None, nose='hook', noScar=True, rips=[[-0.75, 0.7, 0.34, 0.1]], face=dict(mouth='frown', tilt=0.06), foot=1.1, leg=1.22),
    'ladder': dict(shirt='#d8d0b8', tris=4800, belly=0.26, w=0.27, gaunt=1.0, headSize=0.74, nose='stub', noScar=True, brow='#4f3820', rips=[[0.95, 0.42, 0.42, 0.11], [-2.5, 0.6, 0.36, 0.1]], hem=0.07, noHem=False),
    'hush': dict(tris=4700, eyes=1, w=0.2, belly=0.2, sh=0.27, gaunt=1.0, headSize=0.76, leg=1.12, lean=0.12, brow=None, noScar=True, nose='hook', knee='', bone='L', hair=None, rips=[[-1.45, 0.55, 0.4, 0.11]],
                 face=dict(mouth='frown', ears=0.7, tilt=-0.05)),
}


def grime(c, lo, hi, seed=1, low=0.55):
    """A colour with stains, darker towards the lower edge."""
    c = rgb(c)
    def f(V):
        t = step(lo, hi, V[:, 1])
        s = step(0.2, 0.75, np.sin(V[:, 0] * 12 + seed) * np.sin(V[:, 1] * 10 + seed * 2) * np.sin(V[:, 2] * 11 + 1))
        return c * ((low + (1 - low) * t) * (1 - 0.25 * s))[:, None]
    return f


def tear(a0, y0, wa, hh, n=0, k=6):
    """A jagged hole around an upright body: angle, height, half width in radians, half height."""
    def f(p):
        a = (np.arctan2(p[:, 0], p[:, 2]) - a0 + PI) % (2 * PI) - PI
        q, v = a / wa, (p[:, 1] - y0) / hh
        return (np.hypot(q, v) - 1 - 0.3 * Z.zig(np.arctan2(v, q) * k + n)) * hh * 0.8
    return f


def skin(k, joint, P, col, holes=(), wall=0.012, inside=0.33, shade=None, closed=True):
    """Cloth from rows of points P[row][column], going around: an outside, a dark inside, and holes cut out of it."""
    m, n = P.shape[:2]
    V = P.reshape(-1, 3).copy()
    T = []
    for r in range(m - 1):
        for i in range(n if closed else n - 1):
            q, w = r * n + i, r * n + (i + 1) % n
            T += [(q, w, w + n), (q, w + n, q + n)] if (r + i) % 2 else [(q, w, q + n), (w, w + n, q + n)]
    T = A(T)
    for h in holes:
        T = T[h(V[T].mean(1)) > 0]
        v = h(V)
        g = np.stack([(h(V + e) - h(V - e)) / 0.004 for e in np.eye(3) * 0.002], 1)
        go = (v < 0) & np.isin(np.arange(len(V)), T)
        V[go] -= (np.clip(v / np.maximum((g * g).sum(1), 0.05), -0.05, 0)[:, None] * g)[go]
    F = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    mid = P.reshape(-1, 3).mean(0) if closed else P.reshape(-1, 3).mean(0) - [0, 0, 0.3]
    if (F * (V[T].mean(1) - mid)).sum() < 0:
        T, F = T[:, ::-1], -F
    N = np.zeros_like(V)
    for i in range(3):
        np.add.at(N, T[:, i], F)
    N = unit(N)
    C = col(V) if callable(col) else np.tile(rgb(col), (len(V), 1))
    if shade is not None:
        C = C * shade.reshape(-1)[:, None]
    for g, c in ((1, C), (-1, C * inside))[:2 if wall else 1]:
        W = V if g > 0 else V - N * wall
        k.hard(joint, lambda D, W=W, g=g: (W, N * g, T if g > 0 else T[:, ::-1]), lambda _, c=c: c)


def robe(k, ys, rs, d, rag, folds, amp, seed, col, holes=(), rows=6, per=4, top=0.0):
    """Cloth that hangs down: sharp deep folds, a torn edge, hollow inside. rag: how deep the points are."""
    lo, hi = ys[0], ys[-1]
    j = np.arange(folds * per) * 2 * PI / per
    v = np.linspace(0, 1, rows + 1)[:, None]
    edge = lo + rag * (0.5 + 0.5 * Z.zig(j * 1.5 + seed) * (0.65 + 0.35 * np.sin(j * 0.7 + seed)))
    y = edge + (hi + top * Z.zig(j * 2) - edge) * v
    a = (j - 1.0 * np.sin(y * 5 + seed)) / folds
    w = (1 - step(lo + 0.05, hi, y)) * 0.85 + 0.15
    fold = Z.crease(j)[None, :]
    r = np.interp(y, ys, rs) + amp * (fold - 0.4) * w * (0.8 + 0.4 * np.sin(j * 0.31 + seed))
    skin(k, 'body', np.stack([np.sin(a) * r, y, np.cos(a) * r * d], -1), col, holes, shade=1 - 0.32 * w * (1 - np.clip(fold * 1.4, 0, 1)))
    return turned([lo - 0.05, *ys], [rs[0], *rs], d)


def patch(k, joint, f, a0, y0, ra, ry, col, n=18, lift=0.014, bite=0.05, dz=0.0):
    """A piece of cloth sewn on: an oval that lies on a field."""
    t = np.arange(n) / n * 2 * PI
    rows = []
    for s, l in ((1.0, 0.0), (0.96, lift), (0.55, lift), (0.001, lift)):
        q = s * (1 + bite * Z.zig(np.arange(n) * PI))
        p = onto(lambda x: f(x + [0, 0, dz]), a0 + np.sin(t) * q * ra, y0 + np.cos(t) * q * ry)
        out = unit(p * [1, 0, 1])
        rows.append(p + out * l + [0, 0, dz])
    skin(k, joint, A(rows), col, wall=0)


def rag(k, joint, top, down, wide, col, n=5, seed=0, sag=(0, 0, 0), m=4, cut_=0.25, th=0.012):
    """A loose torn piece of cloth: from the points in `top` along `down`, ending in points. Two sides."""
    top, down, sag = A(top, float), A(down, float), A(sag, float)
    src = np.linspace(0, 1, len(top))
    nor = unit(np.cross(top[-1] - top[0], down))
    def fn(u, v):
        w = (u % 1) * 2
        v = np.clip(v, 0, 1)
        s = np.where(w <= 1, w, 2 - w)
        side = np.where(w <= 1, 1.0, -1.0) * np.clip(np.minimum(s, 1 - s) * 20, 0, 1)
        P = np.stack([np.interp(s, src, top[:, i]) for i in range(3)], -1)
        L = 1 - cut_ * (0.5 + 0.5 * Z.zig(s * n * 2 * PI + seed)) * (0.7 + 0.3 * np.sin(s * 5 + seed))
        fold = 0.03 * wide * (Z.crease(s * n * 2 * PI + seed) - 0.5) * (0.3 + v)
        return P + down * (v * L)[..., None] + sag * (v * v)[..., None] + nor * (fold + side * th)[..., None]
    def make():
        k.grid(joint, fn, max(16, n * 6), m, col, True)
    make()


def seam(k, joint, f, pts, col=INK, size=0.03, r=0.007, lift=0.006):
    """Stitches across a line that lies on a field, seen from the front: points [x, y, z]."""
    p = A(pts, float)
    for i in range(len(p)):
        t = unit(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])
        n = unit(np.cross(t, [0, 0, 1.0])) * size
        q = [surface(f, p[i] + n * s + [0, 0, 0.2], lift if s == 0 else 0.001) + [r] for s in (-1, 0, 1)]
        k.tube(joint, q, col, 0.7, 4)


def slats(k, joint, c, size, col, R=None):
    k.box(joint, c, size, col, R, r=0.004)


def swap(k, i, **more):
    for a, b in more.items():
        setattr(k.S[i], a, b)


def find(k, joint, n=0):
    return [i for i, s in enumerate(k.S) if s.joint == joint and type(s).__name__ == 'Soft'][n]


def bootless(k, y):
    """Leaves out the shoes: everything of the shins that belongs to the feet."""
    k.S = [s for s in k.S if not (s.joint.startswith('shin') and getattr(s, 'turn', None))]


# ---------- the frog: somebody's party costume, slept in for a year ----------
def frog(k):
    o, h, U, face = k.o, k.h, k.U, k.S[find(k, 'head')].f
    G, D, B, O = '#4c9152', '#2f6b3f', '#cdbf7c', '#c96f2a'
    i = find(k, 'body')
    top = k.S[i].f
    solid = turned([0.38, 0.5, 0.75, 1.0, 1.1], [0.25, 0.3, 0.32, 0.28, 0.2], o['d'])
    patch(k, 'body', lambda p: smin(top(p), solid(p) + 0.03, 0.02), 0, 0.68, 0.72, 0.25, grime(B, 0.42, 0.75, 2, 0.6))
    for g in (1, -1):  # the belly is sewn on, badly
        seam(k, 'body', top, [[g * 0.2 * math.sin(a), 0.68 + 0.25 * math.cos(a), 0.1] for a in (0.4, 0.85, 1.35, 1.9)], INK, 0.028, 0.008, 0.02)
    # the hood: a frog that bites the head. Its upper jaw sticks out over the face, the face looks out of the mouth
    hood = join(h * 0.1, ell(U(0, 0.1, -0.14), h * A([1.12, 1.06, 1.08])), Z.slab(U(0, 0.52, 0.5), h * A([0.86, 0.14, 0.72]), h * A([0.95, 0.62]), h * 0.09),
                *[ell(U(g * 0.52, 0.98, 0.18), h * A([0.33, 0.34, 0.33])) for g in (1, -1)])
    mouth = lambda p: smax(np.hypot((p[:, 0] - k.C[0]) / (h * 0.84), (p[:, 1] - k.C[1] + h * 0.33) / (h * 0.74)) - 1 - 0.07 * Z.zig(np.arctan2(p[:, 0], p[:, 1] - k.C[1] + h * 0.3) * 9), -(p[:, 2] - k.C[2] - h * 0.1) * 3, 0.03) * h * 0.6
    hole = ell(U(0.55, 0.42, -0.72), h * A([0.3, 0.3, 0.3]))
    shell = lambda p: smax(smax(smax(hood(p), -mouth(p), 0.01), -np.maximum(hole(p), -(face(p) - 0.004)), 0.006), (k.C[1] - h * 0.98 + h * 0.12 * Z.zig(np.arctan2(p[:, 0], p[:, 2] - k.C[2]) * 6) - p[:, 1]) * 0.7, 0.008)
    def hc(V):
        q = (V - k.C) / h
        spots = step(0.3, 0.6, np.sin(q[:, 0] * 5 + 1) * np.sin(q[:, 1] * 5) * np.sin(q[:, 2] * 4 + 2))
        out = rgb(G) + (rgb(D) - rgb(G)) * spots[:, None]
        inside = (1 - step(0.0, 0.03, mouth(V))) * (q[:, 2] > 0.05)
        return out + (rgb('#5a2434') - out) * np.clip(inside, 0, 1)[:, None] * 0.9
    k.soft('head', shell, U(-1.25, -1.15, -1.3), U(1.25, 1.4, 1.35), hc, 820, 66)
    for x in (-0.62, -0.31, 0.0, 0.31, 0.62):  # felt teeth, one is gone
        if x != 0.31:
            z = 1.17 - 0.22 * x * x
            k.spin('head', [[0, -h * 0.24], [h * 0.09, 0], [0, h * 0.02]], '#cfc7a8', U(x, 0.42, z - 0.08), 4, (1, 1, 0.45), bevel=0)
    # one eye is a big scratched button, the other one hangs on a thread
    at, R = U(-0.54, 1.02, 0.46), rot(-0.25, -0.2, 0)
    k.spin('head', [[0, 0], [h * 0.25, 0], [h * 0.27, 0.012], [h * 0.25, 0.026], [0, 0.026]], '#d8d2bb', at, 11, R=R @ rot(PI / 2), bevel=0)
    for r in (0.8, -0.8):
        slats(k, 'head', at + R @ A([0, 0, 0.03]), [h * 0.36, h * 0.07, 0.012], INK, R @ rot(0, 0, r))
    k.spin('head', [[0, 0], [h * 0.2, 0], [h * 0.1, 0.014], [0, 0.006]], '#d9d2bd', U(0.54, 1.02, 0.44), 7, R=rot(PI / 2 - 0.25), bevel=0)  # stuffing where it was
    k.tube('head', [[*U(0.56, 1.0, 0.5), 0.008], [*U(0.86, 0.85, 0.75), 0.007], [*U(0.98, 0.42, 0.8), 0.007]], INK, 0.7, 4)
    k.spin('head', [[0, 0], [h * 0.23, 0], [h * 0.25, 0.012], [h * 0.23, 0.024], [0, 0.024]], '#d8d2bb', U(0.98, 0.2, 0.8), 11, R=rot(0.1, 0.5, 0) @ rot(PI / 2), bevel=0)
    k.spin('head', [[0, 0], [h * 0.11, 0], [0, 0.014]], INK, U(0.98, 0.2, 0.8) + A([0.012, 0, 0.022]), 7, R=rot(0.1, 0.5, 0) @ rot(PI / 2), bevel=0)
    # a zip that burst, a crest of rags down the back
    for y, x in ((1.02, 0.0), (0.95, 0.012)):
        slats(k, 'body', onto(top, A([0.0]), A([y]))[0] + [x, 0, 0.004], [0.05, 0.018, 0.014], TIN)
    for j, y in enumerate((0.95, 0.82, 0.69)):
        p = onto(top, A([PI]), A([y]))[0]
        k.spin('body', [[0.045, 0], [0.0, 0.12]], D, p + [0, 0, 0.012], 4, (0.5, 1, 1.4), rot(-1.9), bevel=0)
    for a, y, r in ((2.5, 0.92, 0.075), (-2.45, 0.78, 0.08), (2.45, 0.7, 0.05)):  # frog spots, cut out of felt
        patch(k, 'body', lambda p: smin(top(p), solid(p) + 0.03, 0.02), a, y, r / 0.26, r, D, 12, 0.014, 0.04)
    for a, y, r in ((2.4, 0.75, 0.3), (-2.7, 0.25, 0.36), (-1.75, 0.55, 0.22)):
        patch(k, 'head', hood, a, k.C[1] + h * y, r, h * r, D, 12, 0.014, 0.04, k.C[2])
    # flippers: three webbed toes with ragged skin between them
    bootless(k, 0)
    for kk, g in SIDES:
        x = g * o['w'] * 0.54
        R = rot(0, g * 0.3, 0)
        def fan(p, x=x, R=R):
            q = (p - [x, 0, 0]) @ R
            a, r = np.arctan2(q[:, 0], q[:, 2] + 0.1), np.hypot(q[:, 0], q[:, 2] + 0.1)
            long = 0.35 + 0.075 * Z.zig(a * 10 + PI) * (np.abs(a) < 0.95)
            up = 0.012 + 0.034 * Z.crease(a * 10) + 0.05 * step(0.24, 0.1, r)
            return smax(smax(r - long, np.abs(a) * 0.3 - 0.235, 0.02), np.abs(q[:, 1] - 0.012) - up, 0.012)
        ankle = Z.slab([x, 0.1, -0.02], [0.062, 0.09, 0.07], [0.085, 0.1], 0.03)
        f = join(0.04, fan, ankle)
        k.soft('shin' + kk, lambda p, f=f: smax(f(p), 0.004 - p[:, 1], 0.006), [x - 0.24, 0, -0.16], [x + 0.24, 0.22, 0.4], grime(O, 0.0, 0.1, 3, 0.7), 260, 46)


# ---------- the sheet: a bed sheet, and what is under it ----------
def sheet(k):
    o, h, U = k.o, k.h, k.U
    W = '#d8d3c6'
    face = k.S[find(k, 'head')].f
    chest = o['chest']
    k.S = [s for s in k.S if s.joint != 'body']
    holes = [tear(-0.55, 0.72, 0.36, 0.13, 1), tear(1.1, 0.44, 0.3, 0.1, 2), tear(2.7, 0.8, 0.4, 0.14, 3)]
    ribs = lambda p: ell([0, 0.86, 0], [0.235, 0.27, 0.19])(p) + 0.012 - 0.024 * Z.crease((p[:, 1] - np.abs(p[:, 0]) * 0.3) * 2 * PI / 0.085) * step(0.03, 0.07, np.abs(p[:, 0]))
    k.soft('body', ribs, [-0.26, 0.56, -0.22], [0.26, 1.16, 0.22], lambda V: rgb('#2f2a3c') + (rgb('#cfc7a4') - rgb('#2f2a3c')) * step(0.35, 0.75, Z.crease((V[:, 1] - np.abs(V[:, 0]) * 0.3) * 2 * PI / 0.085))[:, None], 520, 50)
    c0 = grime(W, 0.2, 0.75, 6, 0.6)
    def cb(V):
        out, r = c0(V), np.arange(len(V)) // 36
        out[(r == 1) | (r == 2)] *= A([0.55, 0.74, 0.95])
        return out
    out = robe(k, [0.2, 0.42, 0.7, 0.92, 1.05, 1.14, 1.2], [0.43, 0.36, 0.3, 0.3, 0.31, 0.25, 0.12], 0.88, 0.2, 9, 0.09, 6, cb, holes, 8, 4)
    # bony shoulders push up from below, and the cloth hangs in a loop over the chest
    for g in (1, -1):
        k.soft('body', join(0.05, cone([g * 0.12, chest + 0.03, -0.02], [g * 0.32, chest - 0.03, -0.01], 0.085, 0.07), cone([g * 0.31, chest - 0.02, 0], [g * 0.345, chest - 0.3, 0.0], 0.06, 0.012)), [min(g * 0.05, g * 0.44), chest - 0.33, -0.13], [max(g * 0.05, g * 0.44), chest + 0.14, 0.13], c0, 120, 34)
    # over the head: holes for one eye and for a scream, and a long rip where the real face looks out
    base = join(h * 0.12, ell(U(0, 0.14, -0.06), h * A([1.03, 0.98, 1.06])), Z.slab(U(0.1, 0.92, -0.35), h * A([0.4, 0.2, 0.35]), h * A([0.7, 0.6]), h * 0.1))
    under = join(h * 0.1, base, lambda p: face(p) - 0.01)
    def spot(x, y, a, b, n, t=0.0):
        def f(p):
            q = (p - k.C) / h
            X, Y = q[:, 0] - x, q[:, 1] - y
            X, Y = (X * math.cos(t) + Y * math.sin(t)) / a, (Y * math.cos(t) - X * math.sin(t)) / b
            return np.maximum((np.hypot(X, Y) - 1 - 0.16 * Z.zig(np.arctan2(Y, X) * 6 + n)) * min(a, b) * h, -(q[:, 2] - 0.1) * h)
        return f
    cuts = [spot(-0.42, 0.05, 0.26, 0.29, 1, 0.2), spot(0.42, 0.05, 0.28, 0.32, 2, -0.2), spot(0.02, -0.55, 0.48, 0.32, 3, 0.1)]
    n, rows = 38, 13
    t = np.arange(n) / n * 2 * PI
    a = t - 0.45 * np.sin(t)  # closer together in front
    P = []
    for r in range(rows + 1):
        v = r / rows
        if v < 0.68:  # rays out of the middle of the head
            e = PI / 2 * (1 - v / 0.68 * 1.25)
            D_ = np.stack([np.sin(a) * math.cos(e), np.full(n, math.sin(e)), np.cos(a) * math.cos(e)], 1)
            lo_, hi_ = np.full(n, 0.2 * h), np.full(n, 2.2 * h)
            for _ in range(18):
                m_ = (lo_ + hi_) / 2
                ins = under(k.C + D_ * m_[:, None]) < 0
                lo_, hi_ = np.where(ins, m_, lo_), np.where(ins, hi_, m_)
            f_ = (Z.crease(a * 5 + 2.2 * math.sin(e * 2)) - 0.45) * step(0.12, 0.45, v) * (np.cos(a) < 0.55)
            P.append(k.C + D_ * (lo_ + 0.014 + h * 0.3 * np.maximum(f_, 0))[:, None])
            last = P[-1]
        else:  # and from there it hangs
            w = (v - 0.68) / 0.32
            fold = Z.crease(a * 9 + 1.3) - 0.4
            q = last - k.C
            rad = np.hypot(q[:, 0], q[:, 2])
            grow = (np.maximum(rad, h * 0.86) + h * w * (0.12 + 0.2 * fold)) / rad
            P.append(k.C + np.stack([q[:, 0] * grow, q[:, 1] - h * w * (0.8 + 0.2 * Z.zig(a * 9 + 1.3)), q[:, 2] * grow], 1))
    P = A(P)
    v = np.linspace(0, 1, rows + 1)[:, None]
    e = np.min([c(P.reshape(-1, 3)) for c in cuts], 0).reshape(rows + 1, n)
    def hc(V):  # a blue band along the edge, like on the lower edge
        out = grime(W, k.C[1] - h * 1.3, k.C[1] + h * 0.4, 4, 0.72)(V)
        r = np.arange(len(V)) // n
        out[(r == rows - 1) | (r == rows - 2)] *= A([0.55, 0.74, 0.95])
        return out
    skin(k, 'head', P, hc, cuts, shade=(1 - 0.35 * step(0.5, 1, v) * (1 - np.clip(1.4 * Z.crease(a * 9 + 1.3), 0, 1))[None, :]) * (0.6 + 0.4 * step(0.0, 0.035, e)))
    for a_, y_, c in ((-0.75, 0.72, '#b8708c'), (0.55, 0.78, '#c08a3e'), (1.75, 0.25, '#5f9aa8'), (-2.3, 0.4, '#c08a3e'), (3.0, 0.6, '#b8708c')):
        D_ = A([math.sin(a_) * math.cos(y_), math.sin(y_), math.cos(a_) * math.cos(y_)])
        t_ = next(t for t in np.linspace(2.2 * h, 0.5 * h, 160) if under((k.C + D_ * t)[None])[0] < 0)
        u_ = unit(np.cross([0, 1, 0], D_))
        k.star('head', k.C + D_ * (t_ + 0.022), 0.06, 0.006, c, np.stack([u_, np.cross(D_, u_), D_], 1))
    # the arms carry the cloth: it hangs down when they reach forward, so here it points backwards
    for kk, g in SIDES:
        a, e = k.arms[kk]
        slv = join(0.04, ell(a, o['at'] * 1.12), cone(a, e, o['at'] * 1.05, o['at'] * 0.98))
        k.drop('arm' + kk)
        k.soft('arm' + kk, lambda p, f=slv, a=a: f(p) - 0.016 * (Z.crease(p[:, 1] * 60 + p[:, 2] * 25) - 0.3), a - [0.16, o['al'] + 0.12, 0.16], a + [0.16, 0.15, 0.16], dim(W, 0.93), 130, 32)
        k.drop('arm' + kk, 'Hard')
        rag(k, 'arm' + kk, [a + [0, 0.02, -0.05], e + [0, 0.02, -0.05]], [0, 0, -0.3], 0.3, dim(W, 0.88), 3, g + 1, m=3)
        low = lambda p, e=e, g=g: smax(cone(e, [e[0], k.wy, e[2]], o['ft'] * 1.24, o['ft'] * 1.3)(p) - 0.01 * Z.crease(p[:, 1] * 80 + p[:, 2] * 20), (k.wy + 0.07 + 0.035 * Z.zig(np.arctan2(p[:, 0] - e[0], p[:, 2] - e[2]) * 5 + g) - p[:, 1]) * 0.7, 0.006)
        k.soft('fore' + kk, low, [e[0] - 0.16, k.wy, e[2] - 0.16], [e[0] + 0.16, e[1] + 0.13, e[2] + 0.16], dim(W, 0.9), 130, 32)
        rag(k, 'fore' + kk, [e + [0, 0.02, -0.06], [e[0], k.wy + 0.08, e[2] - 0.06]], [0, 0, -0.36], 0.3, dim(W, 0.84), 3, g + 3, m=3, cut_=0.45)
    # faded flowers from the pattern, and a patch
    for a, y, c in ((0.35, 0.86, '#b8708c'), (-1.35, 0.6, '#5f9aa8'), (0.15, 0.5, '#c08a3e')):
        p, R = k.spot(out, a, y, 0.004)
        k.star('body', p, 0.062, 0.006, c, R)


# ---------- the courier ----------
def crushed(c, size, seed, low=0.9, amp=0.035):
    """A box that has been dropped a few times."""
    f = Z.slab(c, A(size) / 2, [size[0] / 2 * low, size[2] / 2 * low], 0.012)
    s = max(size)
    return lambda p: f(p) + amp * s * (np.maximum(0, np.sin((p[:, 0] - c[0]) * 7 / s + seed) * np.sin((p[:, 1] - c[1]) * 8 / s + seed * 2) * np.sin((p[:, 2] - c[2]) * 7 / s + seed * 3)) * 3)


def courier(k):
    o, h, U = k.o, k.h, k.U
    Y, N, OR = '#c99a2a', '#2b3454', '#c85f30'
    i = find(k, 'body')
    top = k.S[i].f
    solid = turned([0.5, 0.7, 0.95, 1.06, 1.12], [0.24, 0.225, 0.235, 0.2, 0.12], o['d'])
    # a racing helmet: long, pointed at the back, with slots, a crack and a chip out of the rim
    shape = join(h * 0.1, ell(U(0, 0.3, -0.04), h * A([1.04, 0.84, 1.14])), path([[*U(0, 0.62, -0.5), h * 0.5], [*U(0, 0.42, -1.25), h * 0.2], [*U(0, 0.36, -1.5), h * 0.06]]))
    def helm(p):
        q = (p - k.C) / h
        d = shape(p)
        for x in (-0.56, 0.0, 0.56):
            d = smax(d, -Z.slab(U(x * (1 - 0.0), 0.95, -0.1), h * A([0.1, 0.62, 0.72]), h * A([0.1, 0.72]), h * 0.04)(p), h * 0.03) if x else smax(d, -Z.slab(U(0, 1.05, -0.05), h * A([0.1, 0.32, 0.7]), h * A([0.1, 0.7]), h * 0.04)(p), h * 0.03)
        edge = 0.3 - 0.1 * q[:, 2] * (q[:, 2] < 0) + 0.12 * (q[:, 2] > 0) - 0.2 * step(-0.2, -1.0, q[:, 2])
        d = smax(d, (edge - q[:, 1]) * h, h * 0.03)
        return smax(d, -ell(U(0.72, 0.3, 0.75), h * A([0.22, 0.26, 0.3]))(p), h * 0.02)
    slot = lambda V: np.minimum.reduce([np.abs((V[:, 0] - k.C[0]) / h - x) for x in (-0.56, 0, 0.56)])
    k.soft('head', helm, U(-1.2, 0.0, -1.7), U(1.2, 1.35, 1.25), lambda V: rgb(OR) * (0.35 + 0.65 * step(0.06, 0.14, np.where(shape(V) < -h * 0.05, 0, 1)))[:, None] * (1 - 0.3 * step(0.3, 0.7, np.sin(V[:, 0] * 25) * np.sin(V[:, 2] * 21)))[:, None], 620, 62)
    visor = [[*U(-0.7, 0.42, 0.75)], [*U(-0.3, 0.44, 1.08)], [*U(0.25, 0.44, 1.1)], [*U(0.62, 0.42, 0.84)]]
    rag(k, 'head', visor, A([0, -0.03, 0.1]), 0.1, N, 2, 1, m=2, cut_=0.35, th=0.01)
    for g, end in ((1, -1.15), (-1, -0.75)):  # the strap is open
        k.tube('head', [[*U(g * 0.97, 0.3, 0.1), 0.012], [*U(g * 1.0, -0.3, 0.22), 0.012], [*U(g * 0.8, end, 0.36), 0.012]], N, 0.7, 4)
    k.box('head', U(0.8, -1.2, 0.36), [0.035, 0.045, 0.02], INK)
    # the bag on the back: soft corners, a flap that no longer closes, things that stick out
    c = [0.0, 0.93, -0.4]
    bag = crushed(c, [0.52, 0.56, 0.32], 2, 0.86)
    f = lambda p: smax(bag(p), -Z.slab([0, 1.22, -0.4], [0.2, 0.08, 0.1], [0.2, 0.1], 0.02)(p), 0.01) - 0.012 * Z.crease(p[:, 1] * 38 + p[:, 0] * 9)
    k.soft('body', f, [-0.31, 0.6, -0.62], [0.31, 1.26, -0.2], grime(Y, 0.6, 1.0, 3, 0.6), 420, 50)
    rag(k, 'body', [[-0.25, 1.21, -0.55], [0.25, 1.19, -0.55]], [0.02, -0.17, -0.09], 0.5, dim(Y, 0.78), 4, 2, sag=(0, -0.05, 0.02), m=3)
    k.box('body', [0, 0.86, -0.585], [0.17, 0.17, 0.02], '#cfc8b4', rot(0.0, 0, 0.12))
    k.box('body', [-0.004, 0.86, -0.597], [0.1, 0.03, 0.01], '#a83a2c', rot(0, 0, 0.95))
    k.box('body', [-0.13, 1.3, -0.41], [0.2, 0.26, 0.16], '#a87f52', rot(0.05, 0.3, 0.22), r=0.008)
    k.box('body', [-0.132, 1.305, -0.41], [0.04, 0.27, 0.168], '#d3c39a', rot(0.05, 0.3, 0.22), r=0.004)
    k.spin('body', [[0.03, 0], [0.05, 0.0], [0.045, 0.2], [0.055, 0.46], [0.03, 0.44]], '#cbbf9f', [0.13, 1.08, -0.4], 8, R=rot(-0.15, 0, -0.3), bevel=0)  # a poster tube, bent
    belt = join(0.02, solid, lambda p: top(p))
    k.strip('body', belt, [[-0.75, 1.1, 0.034], [-0.2, 0.95, 0.036], [0.55, 0.72, 0.036], [1.3, 0.58, 0.034]], 0.022, dim(Y, 0.9), 14)
    k.box('body', onto(belt, A([0.12]), A([0.865]))[0] + [0, 0, 0.02], [0.09, 0.07, 0.024], TIN, rot(0, 0.1, -0.75))
    p, R = k.spot(belt, -0.55, 0.86, 0.008)
    slats(k, 'body', p, [0.1, 0.075, 0.012], '#cfc8b4', R @ rot(0, 0, 0.3))
    # the parcel under his arm: crushed on one corner, the tape has come off
    x, y = k.arms['L'][1][0], k.wy - 0.17
    q = [x + 0.0, y, 0.1]
    lean_ = rot(0.05, 0.08, -0.07)
    def crush(V):  # two corners are pushed in
        for c, m in (((0.17, -0.15, 0.14), 0.075), ((-0.17, 0.15, 0.14), 0.045), ((0.17, 0.15, -0.14), 0.05)):
            c = A(q) + lean_ @ A(c)
            V = V + (A(q) - c) / np.linalg.norm(A(q) - c) * (m * np.exp(-(((V - c) / 0.1) ** 2).sum(1)))[:, None]
        return V
    k.hard('foreL', lambda D: Z.B.boxy(0.34, 0.3, 0.28, D, 0.008), grime('#96402f', y - 0.14, y + 0.05, 2, 0.7), q, lean_, warp=crush)
    for c, size, cc in (((0.02, 0, 0.143), (0.055, 0.29, 0.008), '#cdbb84'), ((0.02, 0, -0.143), (0.055, 0.29, 0.008), '#cdbb84'), ((0.02, 0.153, 0), (0.055, 0.008, 0.28), '#cdbb84'), ((-0.085, -0.03, 0.144), (0.1, 0.09, 0.009), '#d8d0ba')):
        k.hard('foreL', lambda D, size=size: Z.B.boxy(*size, D, 0.002), cc, A(q) + lean_ @ A(c), lean_, warp=crush)
    rag(k, 'foreL', [[x - 0.13, y + 0.12, 0.225], [x + 0.12, y + 0.13, 0.225]], [0.0, 0.07, 0.09], 0.25, '#7e3527', 3, 1, m=2, th=0.007)


# ---------- the shopper: a colander, one good goggle and a trolley that lost a fight ----------
def trolley(k):
    o, h, U = k.o, k.h, k.U
    face = k.S[find(k, 'head')].f
    # colander: a dented bowl, rows of holes, one handle torn off
    dent = lambda V: V
    def bend(V):
        q = V.copy()
        w = np.exp(-(((V - U(0.55, 0.95, 0.45)) / (h * 0.42)) ** 2).sum(1))
        q -= unit(A([0.55, 0.8, 0.4])) * (w * h * 0.34)[:, None]
        return q
    R = rot(-0.1, 0, -0.13)
    at = U(0.02, 0.26, -0.03)
    r = h * 1.13
    k.spin('head', [[r * 0.97, 0.0], [r * 1.16, 0.008], [r * 1.17, 0.026], [r, 0.03], [r * 0.97, 0.1], [r * 0.84, 0.2], [r * 0.64, 0.275], [r * 0.4, 0.31], [r * 0.38, 0.335], [0, 0.335]], lambda V: rgb(TIN) + (rgb(RUST) - rgb(TIN)) * (0.75 * step(0.2, 0.6, np.sin(V[:, 0] * 19 + 1) * np.sin(V[:, 1] * 17) * np.sin(V[:, 2] * 15 + 2)))[:, None], at, 22, R=R, warp=bend, bevel=0)
    for row, (rr, yy, n) in enumerate(((0.985, 0.085, 12), (0.86, 0.19, 9))):
        for j in range(n):
            a = (j + 0.5 * row) / n * 2 * PI
            p = bend((A([[math.sin(a) * r * rr, yy, math.cos(a) * r * rr]]) @ R.T) + at)[0]
            nn = unit(p - U(0, 0.2, 0))
            u = unit(np.cross(nn, [0, 1, 0.01]))
            k.hard('head', lambda D: (A([[0, .017, .004], [.015, -.009, .004], [-.015, -.009, .004]]), A([[0, 0, 1.0]] * 3), A([[0, 2, 1]])), INK, p, np.stack([u, np.cross(nn, u), nn], 1))
    k.tube('head', [[*(at + R @ A([-r * 1.1, 0.02, 0.07])), 0.014], [*(at + R @ A([-r * 1.42, 0.03, 0.05])), 0.014], [*(at + R @ A([-r * 1.42, 0.0, -0.06])), 0.014], [*(at + R @ A([-r * 1.1, 0.02, -0.07])), 0.014]], TIN, 0.8, 5)
    # welding goggles: one glass left
    for g in (-1, 1):
        c = U(g * 0.37, 0.07, 0.84)
        R2 = rot(0, g * 0.22, 0) @ rot(PI / 2)
        k.spin('head', [[h * 0.29, 0], [h * 0.35, 0.0], [h * 0.34, h * 0.24], [h * 0.27, h * 0.24], [h * 0.26, h * 0.05]], '#5f4632', c, 9, R=R2, bevel=0)
        if g > 0:
            k.spin('head', [[0, h * 0.18], [h * 0.27, h * 0.17]][::-1], '#8fc3c4', c, 9, R=R2, bevel=0)
            for a, b in (((-0.6, 0.7), (0.05, 0.05)), ((0.05, 0.05), (0.75, 0.3)), ((0.05, 0.05), (0.2, -0.8))):
                k.tube('head', [[*(c + R2 @ A([a[0] * h * 0.25, h * 0.2, a[1] * h * 0.25])), 0.005], [*(c + R2 @ A([b[0] * h * 0.25, h * 0.2, b[1] * h * 0.25])), 0.004]], '#e4eee8', 0.6, 4)
    k.box('head', U(0, 0.1, 1.0), [h * 0.18, h * 0.08, 0.02], '#5f4632')
    # a scarf in one wrap, the end flies behind and is torn
    c_ = A([0, 1.14, 0.045])
    sc = lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - c_[2]) * 1.05) - 0.17, (p[:, 1] - c_[1] + (p[:, 2] - c_[2]) * 0.35) * 0.72) - 0.05 - 0.016 * Z.crease(np.arctan2(p[:, 0], p[:, 2]) * 3 + p[:, 1] * 95)
    k.soft('body', sc, [-0.27, 0.98, -0.22], [0.27, 1.3, 0.3], lambda V: np.where((np.sin(np.arctan2(V[:, 0], V[:, 2] - c_[2]) * 5) > 0)[:, None], rgb('#b9812f'), rgb('#8d3346')), 300, 44)
    for z0, z1, cc in ((0, 0.24, '#b9812f'), (0.24, 0.44, '#8d3346')):
        rag(k, 'tail', [[-0.045, 1.15 - z0 / 7, -0.17 - z0], [0.13, 1.16 - z0 / 7, -0.17 - z0]], [0.0, -0.04, -(z1 - z0) - 0.02], 0.2, cc, 1, 1, m=3, cut_=0.02)
    rag(k, 'tail', [[-0.045, 1.08, -0.6], [0.13, 1.09, -0.6]], [0.0, -0.05, -0.34], 0.2, '#b9812f', 2, 1, m=3, cut_=0.6)
    # the trolley. Below the hip everything gets stretched, so wheels are flat here to end up round
    L = o['leg']
    C, D = '#8b95a1', '#646d78'
    wire = lambda pts, r=0.013, c=C: k.tube('cart', [[*p, r] for p in pts], c, 0.6, 4)
    zf, zb, yt, yb = 1.5, 0.66, 0.8, 0.44
    low = lambda z: 0.26 + 0.06 * (1 - (z - zb) / (zf - zb))
    # rims: the front corner is pushed in
    wire([[0.34, yt, zb], [0.35, yt - 0.02, 1.1], [0.27, yt - 0.09, zf - 0.09], [-0.02, yt - 0.05, zf - 0.02], [-0.33, yt - 0.01, zf], [-0.36, yt, 1.1], [-0.34, yt, zb], [0.34, yt, zb]], 0.02, D)
    wire([[0.28, yb, zb + 0.06], [0.28, yb, zf - 0.16], [-0.28, yb, zf - 0.1], [-0.28, yb, zb + 0.06], [0.28, yb, zb + 0.06]], 0.017, D)
    wire([[0.32, 0.62, zb + 0.02], [0.32, 0.61, 1.1], [0.27, 0.57, zf - 0.13], [-0.3, 0.6, zf - 0.05], [-0.32, 0.62, zb + 0.02]], 0.012)
    for g in (1, -1):
        for j in range(5 if g < 0 else 4):
            z = zb + 0.08 + j * 0.17
            wire([[g * 0.345, yt - 0.01, z], [g * (0.32 + 0.03 * math.sin(j * 3 + g)), 0.62, z + 0.012], [g * 0.28, yb, z]], 0.01)
        wire([[g * 0.34, yt, zb], [g * 0.31, 0.6, zb - 0.02], [g * 0.29, 0.2, zb + 0.02], [g * 0.29, 0.13, zf - 0.1]], 0.024, D)
        wire([[g * 0.34, yt, zb], [g * 0.33, yt + 0.04, 0.55]], 0.022, D)
    for j in range(4):
        x = -0.24 + j * 0.15
        wire([[x * 1.15, yt - 0.045 - 0.02 * j, zf - 0.02 * j], [x, yb, zf - 0.11]], 0.01)
    for j in range(5):
        slats(k, 'cart', [0, yb, zb + 0.12 + j * 0.15], [0.56, 0.012, 0.014], C)
    k.tube('cart', [[-0.35, yt + 0.04, 0.55, 0.028], [0.0, yt + 0.03, 0.54, 0.03], [0.35, yt + 0.045, 0.55, 0.028]], '#9e3a2c', 0.8, 6)
    for n, (g, z) in enumerate(((1, zb + 0.02), (-1, zb + 0.02), (1, zf - 0.12), (-1, zf - 0.12))):
        yaw = (0.1, -0.15, 0.75, 0.05)[n]  # one wheel never points the right way
        R3, sc3 = rot(0, yaw, 0) @ rot(0, 0, PI / 2), None
        flat = lambda V: V * [1, 1 / L, 1]
        k.spin('cart', [[0, -0.03], [0.085, -0.03], [0.098, -0.015], [0.098, 0.015], [0.085, 0.03], [0, 0.03]], INK, [g * 0.29, 0.1, z], 12, R=R3, warp=flat, bevel=0)
        k.spin('cart', [[0, -0.038], [0.04, -0.034], [0.04, 0.034], [0, 0.038]], TIN, [g * 0.29, 0.1, z], 6, R=R3, warp=flat, bevel=0)
    # what is in it: a leaking box, a dead plant, a tin, a table leg, a fish bone
    c = [-0.1, 0.63, 0.88]
    k.soft('cart', crushed(c, [0.3, 0.34, 0.2], 3, 0.9, 0.05), [-0.29, 0.43, 0.74], [0.09, 0.84, 1.02], grime('#3f8792', 0.5, 0.8, 2, 0.6), 130, 32)
    k.spin('cart', [[0, 0], [0.1, 0], [0.135, 0.18], [0.15, 0.18], [0.15, 0.215], [0.12, 0.21], [0, 0.17]], '#9a5636', [-0.13, 0.46, 1.27], 10, R=rot(0.12, 0, 0.12), bevel=0)
    for a, l, b in ((0.2, 0.34, 0.09), (2.1, 0.3, 0.15), (3.6, 0.27, 0.1), (5.0, 0.36, 0.17)):
        x, z = -0.15 + math.sin(a) * 0.04, 1.27 + math.cos(a) * 0.04
        k.tube('cart', [[x, 0.62, z, 0.016], [x + math.sin(a) * b * 0.5, 0.62 + l * 0.7, z + math.cos(a) * b * 0.5, 0.03], [x + math.sin(a) * b * 1.5, 0.62 + l * 0.75, z + math.cos(a) * b * 1.5, 0.004]], '#5f7a3c', 0.6, 4, sc=(1, 1, 1))
    k.spin('cart', [[0, 0], [0.095, 0], [0.095, 0.012], [0.088, 0.02], [0.084, 0.13], [0.09, 0.25], [0.097, 0.26], [0.097, 0.275], [0.08, 0.262], [0, 0.262]], '#a94a5e', [0.14, 0.46, 1.16], 11, R=rot(0.1, 0, -0.16), bevel=0)
    k.tube('cart', [[0.19, 0.47, 0.8, 0.022], [0.17, 0.72, 0.85, 0.04], [0.16, 0.8, 0.87, 0.024], [0.13, 1.06, 0.95, 0.04]], WOOD, 0.8, 6)
    k.box('cart', [-0.02, 0.625, zf - 0.035], [0.3, 0.15, 0.012], '#c8ae58', rot(0.1, 0.05, 0.1), r=0.003)


# ---------- the paper hanger ----------
def paster(k):
    o, h, U = k.o, k.h, k.U
    W, d = '#cfc8b2', o['d']
    i = find(k, 'body')
    top = k.S[i].f
    paint = ('#b84a62', '#3f93a8', '#c99a30', '#7fa04e')
    # dungarees with stiff bib, creases, splashes of paint
    dung = robe(k, [0.4, 0.5, 0.6, 0.72, 0.82], [0.35, 0.35, 0.342, 0.33, 0.315], d, 0.1, 9, 0.03, 5, grime(W, 0.42, 0.72, 5, 0.6), [tear(-1.05, 0.58, 0.3, 0.09, 2)], 4, 4, 0.02)
    solid = turned([0.6, 0.8, 1.0, 1.1], [0.32, 0.31, 0.29, 0.22], d)
    on = lambda p: smin(top(p), solid(p) + 0.03, 0.02)
    u, v = np.meshgrid(np.linspace(-1, 1, 7), np.linspace(0, 1, 5))
    q = onto(on, (u * (0.62 - 0.14 * v)).reshape(-1), (0.76 + v * (0.24 - 0.03 * u) + 0.012 * Z.zig(u * 9) * (v == 1)).reshape(-1)).reshape(5, 7, 3)
    skin(k, 'body', q + unit(q * [1, 0, 1]) * (0.024 + 0.014 * (np.arange(7) % 2))[None, :, None], dim(W, 0.96), shade=0.82 + 0.18 * (np.arange(35) % 7 % 2), closed=False)
    drops = [(0.35, 0.62, 0.05, 0), (-0.25, 0.56, 0.06, 1), (0.9, 0.55, 0.05, 2), (0.12, 0.9, 0.04, 2), (-0.3, 0.84, 0.03, 3)]
    for a0, y0, r, c in drops:  # splashes with a run below
        f = dung if y0 < 0.7 else on
        p, R = k.spot(f, a0, y0, 0.034 if y0 < 0.7 else 0.045)
        def splash(D, r=r, a0=a0):
            t = np.arange(14) / 14 * 2 * PI
            l = r * (0.8 + 0.25 * np.sin(t * 3 + a0 * 9) + 0.07 * np.sin(t * 5 + a0))
            l = np.where(np.abs(t - PI) < 0.3, r * 2.0, l)
            V = np.concatenate([[[0, 0, 0]], np.stack([np.sin(t) * l, np.cos(t) * l, 0 * t], 1)])
            return V, np.tile([0, 0, 1.0], (15, 1)), A([(0, (i + 1) % 14 + 1, i + 1) for i in range(14)])
        k.hard('body', splash, paint[c], p, R)
    k.strip('body', on, [[0.42, 0.98, 0.032], [0.7, 1.09, 0.03]], 0.02, dim(W, 0.75), 5)
    k.strip('body', on, [[-0.45, 0.97, 0.03], [-0.62, 0.88, 0.028], [-0.8, 0.77, 0.026]], 0.02, dim(W, 0.75), 6)  # this one has snapped
    k.disc('body', dung, 0.4, 0.975, 0.03, 0.02, '#b08a35', n=7)
    # a hat folded from an old newspaper, one side has come open
    def hat(u, v):
        s, v = u * 2 * PI, np.clip(v, 0, 1)
        x, z = np.sin(s), np.cos(s)
        r = h * (1.12 - 0.92 * np.abs(z) * v)
        y = h * (0.3 + 0.95 * v * (1 - 0.8 * np.abs(x) ** 1.5)) + h * 0.05 * np.sin(s * 3)
        return np.stack([x * h * 1.12 * (1 - 0.1 * v), y, z * h * 1.1 * (1 - v ** 2.4)], -1) + k.C
    k.grid('head', hat, 24, 3, lambda V: rgb(PAPER) * (0.8 + 0.2 * np.sign(np.sin(V[:, 1] * 170)))[:, None], True, lambda P: P.reshape(-1, 3).mean(0) - [0, 0.1, 0])
    def brim(u, v):
        s = u * 2 * PI
        lift = 0.3 + 0.34 * np.sin(v * PI / 2) * (0.75 + 0.35 * np.abs(np.cos(s))) - 0.05 * Z.zig(s * 7) * v
        r = 1.1 + 0.17 * v
        return np.stack([np.sin(s) * h * r * (1 + 0.32 * np.abs(np.sin(s)) ** 3 * v), h * lift, np.cos(s) * h * r], -1) + k.C
    u, v = np.meshgrid(np.arange(28) / 28, np.linspace(0, 1, 3))
    skin(k, 'head', brim(u, v), dim(PAPER, 0.92), inside=0.8)
    for j in range(3):
        slats(k, 'head', U(0.05 + 0.02 * j, 0.47 + j * 0.09, 1.31 + 0.0 * j), [h * (0.7 - 0.13 * j), 0.012, 0.008], '#6d675c', rot(-0.05, 0, 0.04))
    for g in (1, -1):  # a moustache with paste in it
        beard(k, 'head', [[[g * 0.05, -0.2, 1.05, 0.1], [g * 0.32, -0.27, 1.0, 0.13], [g * 0.6, -0.5, 0.82, 0.08], [g * 0.66, -0.78, 0.74, 0.015]], [[g * 0.2, -0.26, 1.04, 0.08], [g * 0.36, -0.5, 0.96, 0.02]]], '#4a3528', '#8a7a5c', 90, 0.015, 30)
    # the bucket: a dent, a bent handle, paste running over
    x, y = k.arms['L'][1][0], k.wy - 0.36
    y = max(y, 0.05)
    push = lambda V, x=x, y=y: V - A([0.6, 0, 0.8]) * (0.055 * np.exp(-(((V - [x + 0.11, y + 0.13, 0.17]) / 0.09) ** 2).sum(1)))[:, None]
    k.spin('foreL', [[0, 0], [0.13, 0], [0.135, 0.015], [0.185, 0.23], [0.2, 0.235], [0.2, 0.255], [0.175, 0.25], [0.165, 0.2], [0, 0.21]], lambda V, x=x, y=y: np.where(((V[:, 1] > y + 0.19) & (np.hypot(V[:, 0] - x, V[:, 2] - 0.03) < 0.172))[:, None], rgb('#cfc391'), rgb('#6d7885') * (0.7 + 0.3 * step(y, y + 0.16, V[:, 1]))[:, None]), [x, y, 0.03], 18, warp=push, bevel=0)
    k.tube('foreL', [[x, y + 0.24, -0.16, 0.012], [x + 0.01, y + 0.38, -0.1, 0.012], [x, y + 0.42, 0.03, 0.014], [x - 0.01, y + 0.36, 0.17, 0.012], [x, y + 0.24, 0.22, 0.012]], '#3f4650', 0.8, 5)
    for a, l in ((0.5, 0.17), (0.95, 0.1), (2.0, 0.2), (-0.7, 0.13)):
        q = [x + math.sin(a) * 0.196, y + 0.245, 0.03 + math.cos(a) * 0.196]
        b = 1 - l * 0.24 / 0.2
        k.tube('foreL', [[*q, 0.024], [x + math.sin(a) * 0.185, y + 0.245 - l * 0.6, 0.03 + math.cos(a) * 0.185, 0.014], [x + math.sin(a) * 0.17, y + 0.245 - l, 0.03 + math.cos(a) * 0.17, 0.018]], '#cfc391', 0.7, 5)
    # the brush: splayed bristles, glued together
    x, y = k.arms['R'][1][0], k.wy - 0.11
    k.tube('foreR', [[x, y, -0.07, 0.03], [x, y, 0.1, 0.024], [x, y, 0.36, 0.034]], WOOD, 0.8, 6)
    k.box('foreR', [x, y, 0.4], [0.3, 0.075, 0.1], '#8a3a2c', r=0.012)
    for j in range(7):
        t = (j - 3) / 3
        b = 0.15 + 0.04 * math.sin(j * 2.3)
        k.hard('foreR', lambda D: Z.B.boxy(0.045, 0.06, 1.0, 0.6, 0.01), dim('#cdbf90', 0.8 + 0.2 * (j % 2)), [x + t * 0.14, y - 0.012 * (j % 3), 0.44 + b / 2], rot(0.1 * math.sin(j * 1.9), t * 0.35, 0), (1, 1, b))
    # rolls on the back, one has come undone and drags behind
    for x, c, r, y0, l in ((-0.17, '#a86a80', 0.24, 0.72, 0.72), (0.0, '#b9a04c', 0.03, 0.7, 0.86), (0.16, '#5f99a6', -0.2, 0.68, 0.7)):
        k.spin('body', [[0.03, 0.01], [0.035, 0], [0.07, 0.0], [0.074, l * 0.5], [0.07, l], [0.035, l], [0.03, l - 0.02], [0, l - 0.02]], lambda V, c=c: rgb(c) * (0.72 + 0.28 * np.sign(np.sin(np.arctan2(V[:, 0], V[:, 2] + 0.33) * 5)))[:, None], [x, y0, -0.33], 9, R=rot(0, 0, r), bevel=0)
    rag(k, 'body', [[-0.02, 1.4, -0.4], [0.15, 1.4, -0.4]], [0.06, -0.85, -0.1], 0.3, '#c2ab5e', 2, 1, sag=(0, 0, -0.1), m=6, cut_=0.18)
    k.strip('body', lambda p: np.hypot(p[:, 0] / 0.29, (p[:, 2] + 0.18) / 0.24) * 0.24 - 0.24, [[PI - 1.3, 0.9, 0.025], [PI, 0.92, 0.025], [PI + 1.3, 0.9, 0.025]], 0.02, '#5a4030', 8, z0=-0.18)


# ---------- the washer: a bathrobe, a towel around the head, pegs ----------
def washer(k):
    o, h, U = k.o, k.h, k.U
    P, P2, T, W = '#b86a86', '#8f4a66', '#6fa3ad', '#c9c1b2'
    top = k.S[find(k, 'body')].f
    face = k.S[find(k, 'head')].f
    f = robe(k, [0.24, 0.4, 0.55, 0.66, 0.72], [0.4, 0.345, 0.29, 0.255, 0.14], 0.9, 0.15, 9, 0.06, 3, grime(P, 0.24, 0.6, 4, 0.6), [lambda p: np.maximum(np.abs(p[:, 0] - 0.08) - 0.15 * step(0.62, 0.24, p[:, 1]), 0.05 - p[:, 2]), tear(-1.25, 0.42, 0.28, 0.09, 1)], 6, 4)
    both = lambda p: smin(top(p), f(p), 0.02)
    # a sash with a knot, lapels, a pocket that hangs off
    k.strip('body', both, [[a, 0.655 + 0.012 * math.sin(a * 2), 0.042] for a in np.linspace(-PI, PI, 9)], 0.026, P2, 22, True)
    R = rot(0.1, 0, 0.2)
    q = onto(both, A([0.25]), A([0.655]))[0]
    k.box('body', q + [0, 0, 0.035], [0.085, 0.075, 0.05], dim(P2, 1.1), R, r=0.018)
    rag(k, 'body', [q + [-0.05, -0.01, 0.045], q + [0.0, -0.02, 0.05]], [-0.05, -0.27, 0.06], 0.1, P2, 1, 1, m=3, cut_=0.3)
    rag(k, 'body', [q + [0.02, -0.02, 0.05], q + [0.07, -0.01, 0.045]], [0.06, -0.19, 0.06], 0.1, P2, 1, 2, m=3, cut_=0.3)
    for g in (1, -1):
        k.strip('body', top, [[g * 0.72, 1.06, 0.03], [g * 0.42, 0.93, 0.05], [g * 0.12, 0.74, 0.03]], 0.024, W, 8)
    rag(k, 'body', [onto(f, A([-0.72]), A([0.55]))[0] + [0, 0, 0.012], onto(f, A([-0.3]), A([0.53]))[0] + [0, 0, 0.012]], [0, -0.13, 0.05], 0.15, P2, 2, 1, m=2, cut_=0.2)
    # towel: wound around the head with sharp folds, twisted to a horn that falls over, one end hangs down
    def turban(p):
        q = (p - k.C) / h
        a = np.arctan2(q[:, 0], q[:, 2])
        d = ell(U(0, 0.46, -0.08), h * A([1.16, 0.66, 1.16]))(p)
        d = smax(d, (0.24 + 0.1 * np.abs(np.sin(a / 2 + 0.4)) - q[:, 1]) * h, h * 0.05)
        return d - h * 0.13 * (Z.crease((q[:, 1] * 2.6 + q[:, 0] * 1.1) * 5.5) - 0.35)
    horn = path(fine([[*U(-0.1, 0.8, 0.0), h * 0.5], [*U(0.05, 1.12, 0.1), h * 0.4], [*U(0.42, 1.25, 0.2), h * 0.3], [*U(0.85, 1.05, 0.25), h * 0.24], [*U(1.18, 0.62, 0.2), h * 0.2], [*U(1.25, 0.2, 0.16), h * 0.1]]))
    def tw(p):
        q = (p - k.C) / h
        a = np.arctan2(q[:, 0] - 0.1, q[:, 2] + 0.2)
        return smin(turban(p), horn(p) - h * 0.1 * (Z.crease(a * 3 + q[:, 1] * 7) - 0.4), h * 0.06)
    def tc(V):
        q = (V - k.C) / h
        band = step(0.55, 0.8, np.abs(np.sin(q[:, 1] * 3.2 + q[:, 0] * 1.4 + 0.5)))
        return (rgb(T) + (rgb(W) - rgb(T)) * 0.55 * band[:, None]) * (0.72 + 0.28 * step(-0.05, 0.06, turban(V) / h + 0.03 + (q[:, 1] > 0.9)))[:, None]
    k.soft('head', tw, U(-1.35, 0.1, -1.35), U(1.6, 1.8, 1.25), tc, 900, 70)
    rag(k, 'head', [U(-1.12, 0.45, 0.05), U(-1.0, 0.45, -0.5)], A([-0.03, -0.42, -0.02]), 0.2, dim(T, 0.85), 2, 1, m=4, cut_=0.3)
    for s in (1, -1):  # wet hair that got out
        k.tube('head', [[*U(s * 0.86, 0.3, 0.5), h * 0.07], [*U(s * 0.98, -0.2, 0.52), h * 0.05], [*U(s * 0.86, -0.75, 0.6), h * 0.008]], '#4a5a5f', 0.7, 5)
    # a peg on the nose, pegs on the robe
    def peg(joint, c, R, s=1.0):
        for g in (1, -1):
            k.box(joint, c + R @ A([g * 0.019 * s, 0, 0]), [0.026 * s, 0.17 * s, 0.045 * s], dim('#b98a52', 1 if g > 0 else 0.85), R @ rot(0, 0, g * 0.13), r=0.004)
        k.box(joint, c + R @ A([0, 0.01, 0]), [0.08 * s, 0.016 * s, 0.05 * s], '#59616b', R, r=0.002)
    peg('head', U(0.02, 0.0, 1.32), rot(0.25, 0, 0.15), 1.1)
    for a, y, r in ((0.62, 1.0, 0.4), (-0.6, 1.01, -0.3), (-0.95, 0.9, 0.2)):
        p, R = k.spot(top, a, y, 0.03)
        peg('body', p, R @ rot(0, 0, r), 0.75)
    # soapy slippers, open sleeves that hang from the arms when they hold the line
    for kk, g in SIDES:
        a, e = k.arms[kk]
        c = grime(P, k.wy, e[1], 2, 0.75)
        fl = lambda p, e=e, g=g: smax(smax(cone(e + [0, 0.03, 0], [e[0], k.wy, e[2] - 0.03], o['ft'] * 1.25, o['ft'] * 1.9)(p) - 0.014 * Z.crease(np.arctan2(p[:, 0] - e[0], p[:, 2] - e[2]) * 6), -cone(e, [e[0], k.wy, e[2] - 0.03], o['ft'] * 1.0, o['ft'] * 1.62)(p), 0.008), (k.wy + 0.1 + 0.03 * Z.zig(np.arctan2(p[:, 0] - e[0], p[:, 2] - e[2]) * 5 + g) - p[:, 1]) * 0.7, 0.006)
        k.soft('fore' + kk, fl, [e[0] - 0.2, k.wy + 0.03, e[2] - 0.22], [e[0] + 0.2, e[1] + 0.12, e[2] + 0.2], c, 240, 42)
        rag(k, 'fore' + kk, [e + [0, -0.03, -0.09], [e[0], k.wy + 0.12, e[2] - 0.13]], [0, -0.02, -0.17], 0.2, dim(P, 0.8), 2, g, m=2, cut_=0.4)


# ---------- the window cleaner ----------
def ladder(k):
    o, h, U = k.o, k.h, k.U
    i = find(k, 'body')
    s = k.S[i]
    top, old, d = s.f, s.col, o['d']
    hip, chest = o['hip'], o['chest']
    solid = turned([0.4, 0.6, 0.8, 1.0, 1.1], [0.27, 0.26, 0.265, 0.28, 0.2], d)
    on = lambda p: smin(top(p), solid(p) + 0.025, 0.03)
    gaps = [tear(a, hip + q * (chest - hip), wa, hh, 1) for a, q, wa, hh in o['rips']]
    yt = chest - 0.13
    swap(k, i, f=lambda p: smax(top(p), yt - 0.06 - p[:, 1], 0.004))
    k.S[i] = type(k.S[i])('body', k.S[i].f, [-0.42, yt - 0.08, -0.36], [0.42, chest + 0.14, 0.36], old, 420, 60, 'big')
    t = np.arange(22) / 22 * 2 * PI
    rows, cols, y0 = [], [], hip - 0.07
    for r in range(7):  # wide stripes, every one with its own colour right to the edge
        for e in (0, 1):
            y = y0 + (yt - y0) * (r + e) / 7
            rag_ = 0.035 * Z.zig(np.arange(22) * PI * 0.75) if r + e == 0 else 0.008 * np.sin(t * 3 + r + e)
            q = onto(on, t, np.full(22, y) + rag_)
            rows.append(q + unit(q * [1, 0, 1]) * (0.014 + 0.012 * Z.zig(np.arange(22) * PI + r))[:, None])
            cols.append(np.tile(rgb(('#33657f', '#cfc7ae')[r % 2]), (22, 1)))
    C = np.concatenate(cols) * (0.85 + 0.15 * np.tile(np.arange(22) % 2, 14))[:, None]
    skin(k, 'body', A(rows), lambda V: C, gaps)
    # braces: one holds, one flaps
    RED = '#a33a2c'
    k.strip('body', lambda p: on(p) - 0.024, [[0.38, 0.64, 0.03], [0.42, 0.85, 0.03], [0.6, 1.08, 0.028]], 0.02, RED, 9)
    k.strip('body', lambda p: on(p) - 0.024, [[2.75, 0.66, 0.03], [2.7, 0.9, 0.03], [2.4, 1.1, 0.028]], 0.02, RED, 8)
    p = onto(on, A([-0.42]), A([0.63]))[0] + [0, 0, 0.02]
    rag(k, 'body', [p + [-0.03, 0, 0.02], p + [0.03, 0, 0.03]], [-0.07, -0.27, 0.05], 0.1, RED, 1, 1, m=4, cut_=0.25)
    # a tool belt that hangs crooked
    belt = turned([0.45, 0.55, 0.65, 0.75], [0.31, 0.3, 0.275, 0.26], d)
    k.strip('body', belt, [[a, 0.6 + 0.035 * math.sin(a), 0.048] for a in np.linspace(-PI, PI, 9)], 0.03, '#5f4029', 22, True)
    p, R = k.spot(belt, 0.12, 0.605, 0.03)
    k.box('body', p, [0.11, 0.1, 0.025], '#a88434', R, r=0.006)
    k.box('body', p + [0, 0, 0.008], [0.06, 0.05, 0.026], '#4b3522', R, r=0.004)
    p, R = k.spot(belt, -0.95, 0.52, 0.07)
    k.soft('body', Z.slab(p, [0.09, 0.1, 0.055], [0.07, 0.04], 0.015, R), p - 0.17, p + 0.17, grime('#7d5433', 0.4, 0.6, 1, 0.6), 100, 28)
    k.box('body', p + [0, 0.11, 0], [0.03, 0.2, 0.03], '#a33a2c', R @ rot(0, 0, 0.2), r=0.008)
    k.box('body', p + R @ A([0.05, 0.12, 0.0]), [0.05, 0.16, 0.012], TIN, R @ rot(0, 0, -0.15), r=0.003)
    p, R = k.spot(belt, 0.95, 0.56, 0.035)
    rag(k, 'body', [p + R @ A([-0.09, 0, 0]), p + R @ A([0.09, 0, 0])], [0.03, -0.27, 0.02], 0.2, '#b98c3c', 3, 1, m=3, cut_=0.35)  # a wet cloth
    # a flat cap, creased, with a torn peak
    def cap(p):
        q = (p - k.C) / h
        d = Z.plane(ell(U(0, 0.4, -0.1), h * A([1.15, 0.74, 1.24])), [0, 1, -0.32], U(0, 1.04, 0) @ unit(A([0, 1, -0.32])), h * 0.08)(p)
        a = np.arctan2(q[:, 0], q[:, 2] + 0.1)
        d = d - h * 0.07 * (Z.crease(a * 6 + 1) - 0.4) * step(0.3, 0.5, q[:, 1])
        d = smax(d, (0.4 - 0.06 * q[:, 2] - q[:, 1]) * h, h * 0.05)
        return d
    k.soft('head', cap, U(-1.3, 0.1, -1.45), U(1.3, 1.5, 1.3), lambda V: grime('#6b5b4a', k.C[1] + h * 0.3, k.C[1] + h * 0.6, 2, 0.65)(V) * np.where(np.sin(V[:, 0] * 42) * np.sin(V[:, 2] * 42) > 0, 1.0, 0.86)[:, None], 480, 50)
    def peak(p):
        q = (p - U(0, 0.47, 0.8)) / h
        return smax(np.hypot(q[:, 0] / 0.85, q[:, 2] / 0.72) - 1 - 0.07 * Z.zig(np.arctan2(q[:, 0], q[:, 2]) * 7), (np.abs(q[:, 1] + 0.28 * q[:, 2] + 0.12 * q[:, 0] ** 2) - 0.055) * 1.5, 0.05) * h * 0.7
    k.soft('head', peak, U(-0.95, -0.05, 0.4), U(0.95, 0.66, 1.6), '#4d4136', 130, 44)
    for g in (1, -1):  # whiskers
        beard(k, 'head', [[[g * 0.9, 0.22, 0.32, 0.12], [g * 0.88, -0.2, 0.42, 0.14], [g * 0.76, -0.62, 0.52, 0.02]]], '#4f3820', None, 60, 0.02, 24)
    # a squeegee: the rubber is hanging off
    x, y = k.arms['R'][1][0], k.wy - 0.11
    k.tube('foreR', [[x, y, -0.09, 0.03], [x, y, 0.08, 0.026], [x, y + 0.01, 0.34, 0.03]], '#b98c3c', 0.8, 6)
    k.box('foreR', [x, y + 0.01, 0.37], [0.46, 0.045, 0.05], TIN, rot(0, 0.1, 0.05), r=0.006)
    k.tube('foreR', [[x - 0.23, y - 0.01, 0.43, 0.018], [x + 0.08, y + 0.01, 0.4, 0.018], [x + 0.21, y - 0.03, 0.4, 0.016], [x + 0.29, y - 0.13, 0.41, 0.012]], INK, 0.7, 4)
    # the ladder: rails that split, one rung gone, one broken, one tied on with rope
    E = '#a5753a'
    tint = lambda c, s: (lambda V: rgb(c) * (0.78 + 0.22 * np.sin(V[:, 1] * 9 + s) * np.sin(V[:, 1] * 23 + s * 2))[:, None])
    for g, y1 in ((1, 2.62), (-1, 2.36)):
        pts = [[g * 0.25, 0.0], [g * 0.245, 0.7], [g * 0.235, 1.5], [g * 0.225, 2.1], [g * 0.22, y1]]
        P = A([[[x - 0.036, y, -0.315], [x + 0.036, y, -0.315], [x + 0.036, y, -0.4], [x - 0.036, y, -0.4]] for x, y in pts])
        P = P + np.stack([0 * P[..., 0], 0 * P[..., 0], 0.03 * np.sin(P[..., 1] * 2.2 + g)], -1)
        P[-1, :, 1] += A([0.12, -0.05, 0.06, -0.09]) * (1 if g < 0 else 0.4)  # splinters
        def rail(D, P=P):
            V, N, T = [], [], []
            for j in range(4):
                a, b = P[:, j], P[:, (j + 1) % 4]
                n = A([[0, 0, 1.0], [1, 0, 0], [0, 0, -1], [-1, 0, 0]][j])
                m = len(V) * len(P) * 2
                for r in range(len(P) - 1):
                    T += [(m + r * 2, m + r * 2 + 1, m + r * 2 + 2), (m + r * 2 + 1, m + r * 2 + 3, m + r * 2 + 2)]
                V.append(np.stack([a, b], 1).reshape(-1, 3)), N.append(np.tile(n, (len(P) * 2, 1)))
            m = len(P) * 8
            V.append(P[-1]), N.append(np.tile([0, 1.0, 0], (4, 1))), T.extend([(m, m + 1, m + 2), (m, m + 2, m + 3)])
            return Z.B.face(np.concatenate(V), np.concatenate(N), A(T))
        k.hard('steps', rail, tint(E, g))
        k.box('steps', [g * 0.25, 0.04, -0.355], [0.095, 0.11, 0.11], '#3a3340', r=0.01)
    for j in range(8):
        y, c = 0.2 + j * 0.29, dim(E, 0.72 + 0.16 * (j % 2))
        if j == 5:
            continue
        if j == 3:  # snapped
            k.tube('steps', [[-0.23, y, -0.36, 0.028], [-0.1, y - 0.03, -0.35, 0.026], [-0.01, y - 0.08, -0.34, 0.006]], c, 0.7, 5)
            k.tube('steps', [[0.23, y, -0.36, 0.028], [0.12, y - 0.05, -0.36, 0.024], [0.06, y - 0.11, -0.35, 0.005]], c, 0.7, 5)
            continue
        tilt = 0.05 * math.sin(j * 2.4)
        k.tube('steps', [[-0.25, y - tilt, -0.36, 0.028], [0.25, y + tilt, -0.36, 0.028]], c, 0.7, 6)
        if j in (1, 6):
            for r in (-0.4, 0.4):
                k.ring('steps', [0.24, y + tilt, -0.36], 0.062, 0.011, '#b8ab84', rot(0, PI / 2 + r, 0.5 * r), (1, 1, 1))


# ---------- the librarian ----------
def plank(k, joint, c, size, col, R):
    """A box with sharp edges: twelve triangles."""
    k.hard(joint, lambda D: Z.B.boxy(*size, 0.1, 0), col, c, R)


def book(k, joint, c, size, col, R, seed=0):
    """A book that has been read to pieces: bent boards, pages that slide out."""
    w, t, l = size
    c = A(c, float)
    for g in (1, -1):
        k.box(joint, c + R @ A([0, g * (t / 2 - 0.007), 0]), [w, 0.014, l], col, R @ rot(0, 0, g * 0.045 + 0.03 * math.sin(seed + g)), r=0.004)
    plank(k, joint, c + R @ A([-w / 2 + 0.006, 0, 0]), [0.014, t, l], dim(col, 0.75), R)
    plank(k, joint, c + R @ A([0.012, 0, 0.004]), [w * 0.93, t - 0.028, l * 0.94], '#c9bd9a', R)
    plank(k, joint, c + R @ A([0.05, 0.004, 0.012]), [w * 0.9, 0.007, l * 0.93], '#dacfae', R @ rot(0, 0.14 + 0.1 * math.sin(seed), 0))


def hush(k):
    o, h, U = k.o, k.h, k.U
    P, S_, HA, C = '#2f2c4a', '#6d3560', '#38304a', '#cfc7b4'
    top = k.S[find(k, 'body')].f
    face = k.S[find(k, 'head')].f
    hip, chest, d = o['hip'], o['chest'], o['d']
    # a long narrow skirt with sharp pleats, slit and torn at the hem
    f = robe(k, [0.16, 0.36, 0.56, 0.7, 0.79], [0.33, 0.28, 0.245, 0.215, 0.1], 0.94, 0.2, 12, 0.05, 2, grime('#3c3763', 0.16, 0.6, 5, 0.6), [tear(0.9, 0.42, 0.34, 0.13, 1), lambda p: np.maximum(np.abs(p[:, 0] + 0.1) - 0.09 * step(0.5, 0.16, p[:, 1]), 0.04 - p[:, 2])], 6, 3)
    k.strip('body', lambda p: smin(top(p), f(p), 0.02), [[a, 0.775, 0.026] for a in np.linspace(-PI, PI, 9)], 0.018, INK, 20, True)
    # a high collar, a cameo, a blouse front with torn frills
    c = A([0, chest + 0.05, 0.035])
    col_ = lambda p: smax(np.abs(np.hypot(p[:, 0], (p[:, 2] - c[2]) * 1.02) - 0.128 - 0.25 * (p[:, 1] - c[1])) - 0.012, np.abs(p[:, 1] - c[1] - 0.012 * Z.zig(np.arctan2(p[:, 0], p[:, 2]) * 7)) - 0.075, 0.008)
    k.soft('body', col_, c - [0.2, 0.12, 0.2], c + [0.2, 0.12, 0.2], C, 170, 40)
    for j, y in enumerate((1.2, 1.08, 0.96)):
        for g in (1, -1):
            a = onto(top, A([g * -0.02]), A([y]))[0] + [0, 0, 0.014]
            b = onto(top, A([g * (0.85 - 0.1 * j)]), A([y + 0.03]))[0] + [0, 0, 0.008]
            rag(k, 'body', [a, b], [0, -0.12, 0.028], 0.2, dim(C, 0.98 - 0.08 * j), 2, j + g, m=2, cut_=0.4, th=0.006)
    p = onto(top, A([0.0]), A([1.27]))[0]
    k.spin('body', [[0, 0], [0.034, 0], [0.026, 0.014], [0, 0.02]], '#a3392e', [0, chest + 0.0, c[2] + 0.125], 8, (1, 1, 1.25), rot(PI / 2), bevel=0)
    # hair: scraped back hard into a knot with pencils through it, strands that got loose
    def hair_(p):
        q = (p - k.C) / h
        a = np.arctan2(q[:, 0], q[:, 2])
        e = ell(U(0, 0.14, -0.1), h * A([1.02, 0.96, 1.05]))(p) - h * 0.045 * (Z.crease(q[:, 0] * 22) - 0.4)
        line = np.interp(np.abs(a) / PI, [0, 0.18, 0.36, 0.5, 0.62, 1], [0.52, 0.56, 0.42, 0.1, -0.4, -0.72]) + 0.05 * Z.zig(a * 9)
        return smax(e, (line - q[:, 1]) * h * 0.8, h * 0.03)
    knot = join(h * 0.05, ell(U(0.0, 1.36, -0.5), h * A([0.46, 0.38, 0.42])), cone(U(0, 0.8, -0.4), U(0, 1.2, -0.48), h * 0.4, h * 0.34), *[path([[*U(0.38 * math.sin(a), 1.36 + 0.32 * math.cos(a), -0.45), h * 0.11], [*U(0.74 * math.sin(a + 0.3), 1.36 + 0.66 * math.cos(a + 0.3), -0.55), h * 0.015]]) for a in (0.4, 1.5, 2.6, 3.9, 5.2)])
    k.soft('head', join(h * 0.025, hair_, lambda p: knot(p) - h * 0.05 * Z.crease((p[:, 0] + p[:, 1]) / h * 14)), U(-1.2, -0.85, -1.3), U(1.2, 2.1, 1.15), lambda V: rgb(HA) * (0.7 + 0.5 * step(-0.2, 1.2, ((V - k.C) / h)[:, 1]))[:, None], 700, 66)
    for g, x, e in ((1, 0.95, -0.95), (-1, 0.98, -1.25), (-1, 0.8, -0.7)):
        k.tube('head', [[*U(g * x, 0.2, 0.25), h * 0.075], [*U(g * (x + 0.12), -0.35, 0.3), h * 0.05], [*U(g * (x - 0.05), e, 0.42), h * 0.006]], HA, 0.7, 5)
    for r, c1 in ((0.75, '#b98c3c'), (-0.65, '#8a3a2c')):
        R = rot(0, 0, r)
        q = U(0, 1.36, -0.45)
        k.tube('head', [[*(q + R @ A([0, -0.27, 0])), 0.013], [*(q + R @ A([0, 0.25, 0])), 0.013]], c1, 0.6, 5)
        k.tube('head', [[*(q + R @ A([0, -0.27, 0])), 0.012], [*(q + R @ A([0, -0.33, 0])), 0.001]], '#d8c49a', 0.6, 5)
    # cat eye glasses: hard corners, one glass cracked, a chain
    G = '#a8406e'
    for g in (1, -1):
        c = U(g * 0.39, 0.06, 1.0)
        pts = [(-0.3, 0.12), (0.12, 0.23), (0.52, 0.4), (0.36, 0.0), (0.16, -0.24), (-0.18, -0.22), (-0.3, 0.12)]
        w = [[c[0] + g * h * x, c[1] + h * y, c[2] - h * 0.3 * max(0, x) - 0.0, 0.016 if y > 0.05 else 0.012] for x, y in pts]
        for a, b in zip(w, w[1:]):
            k.tube('head', [a, b], G, 0.6, 4)
        k.tube('head', [[c[0] + g * h * 0.5, c[1] + h * 0.34, c[2] - h * 0.14, 0.012], [*U(g * 1.0, 0.18, 0.2), 0.011]], G, 0.6, 4)
        k.tube('head', [[*U(g * 0.96, 0.14, 0.45), 0.006], [*U(g * 1.06, -0.55, 0.62), 0.006], [*U(g * 0.72, -1.0, 0.45), 0.006]], '#b59a4a', 0.6, 4)
    k.tube('head', [[*U(-0.1, 0.12, 1.04), 0.013], [*U(0, 0.17, 1.1), 0.013], [*U(0.1, 0.12, 1.04), 0.013]], G, 0.6, 4)
    for a, b in (((0.2, 0.2), (0.38, 0.05)), ((0.38, 0.05), (0.66, 0.2)), ((0.38, 0.05), (0.42, -0.14))):
        k.tube('head', [[*U(a[0], a[1], 1.02), 0.004], [*U(b[0], b[1], 0.99), 0.003]], '#dfe6df', 0.5, 4)
    # the long finger that says: quiet
    x, y = k.arms['R'][1][0], k.wy - o['hand'] * 0.8
    k.tube('foreR', [[x + 0.03, y + 0.06, 0.05, 0.03], [x + 0.03, y - 0.05, 0.075, 0.03], [x + 0.03, y - 0.13, 0.07, 0.022], [x + 0.03, y - 0.2, 0.06, 0.024]], o['skin'], 0.8, 6)
    k.tube('foreR', [[x + 0.03, y - 0.185, 0.06, 0.02], [x + 0.03, y - 0.29, 0.085, 0.002]], '#2f2733', 0.8, 5)
    # a pile of books on the arm
    x, y = k.arms['L'][1][0], k.wy
    for j, (c1, w, l, r) in enumerate((('#2f6b62', 0.33, 0.4, 0.1), ('#3b6f8c', 0.3, 0.38, -0.22), ('#a5602a', 0.27, 0.33, 0.25), ('#7a3340', 0.24, 0.3, -0.05))):
        book(k, 'foreL', [x + 0.02, y + 0.015 + j * 0.088, 0.17 + 0.012 * math.sin(j * 2)], [w, 0.084, l], c1, rot(0, r, 0.03 * math.sin(j * 3)), j)


MADE = dict(frog=frog, sheet=sheet, courier=courier, trolley=trolley, paster=paster, washer=washer, ladder=ladder, hush=hush)


def more(o, joints, S):
    k = Kit(o['name'], o, joints, S)
    MADE[o['name']](k)
    return k.S


MORE = {n: more for n in MADE}
