# The neighbours, the joggers, the mover and the spitter: what makes each of them somebody. See blender_crowd.py for how this is used.
import math
import numpy as np
import blender_people as B
import blender_crowd as K
from blender_people import A, BONE, INK, Hard, Soft, cone, cut, dim, ell, join, mix, path, rgb, smax, smin, step, surface, tube, unit

PI = math.pi
# blender_crowd.py loads this file before it has read its own functions, so they are looked up when they are used
crease, plane, slab, zig = (lambda *a, _n=n, **k: getattr(K, _n)(*a, **k) for n in ('crease', 'plane', 'slab', 'zig'))
R_ = lambda rx=0, ry=0, rz=0: B.matrix(0, 0, 0, dict(rx=rx, ry=ry, rz=rz))[0]


class Kit:
    def __init__(s, o, joints, S):
        s.o, s.joints, s.S, s.h = o, joints, S, o['head']
        s.C = A([0, o['hy'], o['hz']])
        s.shirt = next(q for q in S if q.joint == 'body' and q.tag == 'big')
        s.arm = {k: joints['fore' + k][1] for k in 'LR'}
        s.wy = o['chest'] - 0.04 - o['al'] - o['fl']

    def U(s, x, y, z):
        return s.C + s.h * A([x, y, z], float)

    def soft(s, j, f, lo, hi, col, want, cells=50, tag=''):
        q = Soft(j, f, lo, hi, col, want, cells, tag)
        s.S.append(q)
        return q

    def head(s, f, lo, hi, col, want, cells=60, tilt=(0, 0, 0), at=(0, 0, 0), tag='big'):
        """f in heads, around a middle that is tilted."""
        R, t = R_(*tilt), s.U(*at)
        lo, hi = A(lo, float), A(hi, float)
        c = A([[(lo, hi)[i >> k & 1][k] for k in range(3)] for i in range(8)]) @ R.T * s.h + t
        loc = lambda p: ((p - t) / s.h) @ R
        s.soft('head', lambda p: f(loc(p)) * s.h, c.min(0), c.max(0), (lambda V: col(loc(V))) if callable(col) else col, want, cells, tag)

    def tube(s, j, pts, col, k=1.0, lo=5):
        s.S.append(Hard(j, lambda D: tube(pts, min(D, 0.9), k, lo), col))

    def ribbon(s, f, pts, col, th=0.016, j='body', back=False):
        """A strip of cloth on the body: rows of x, y, half width, and how far it stands off. The last row may be jagged."""
        P = []
        sg = -1 if back else 1
        g = (lambda p: f(p * [1, 1, -1])) if back else f
        for x, y, w, off in pts:
            zs = [surface(g, [x + u * w, y, 0], 0)[2] for u in (-1, 0, 1)]
            zs = [max(z, max(zs) - w * 1.2) for z in zs]
            P.append([[x + u * w, y, sg * (z + e)] for u, z, e in ((-1, zs[0], off - 0.01), (-1, zs[0], off + th * 0.7), (0, zs[1], off + th * 1.4), (1, zs[2], off + th * 0.7), (1, zs[2], off - 0.01))])
        P = A(P)
        c = P.mean(1, keepdims=True) - [0, 0, sg * 0.03]
        N = unit(P - c)
        s.S.append(Hard(j, lambda D: B.rings(P, N, False), col))

    def shell(s, over, inside, col, want, lo, hi, cells=60, th=0.014, j='body', tag='big'):
        """A second layer of cloth on the shirt, where `inside` is negative."""
        f = s.plain
        return s.soft(j, lambda p: smax(f(p) - over, smax(inside(p), -(f(p) - over + th * 2.2), 0.004), 0.006), lo, hi, col, want, cells, tag)

    def sheet(s, j, P, cols, closed=True):
        """An exact skin through rows of points; what goes up on the outside faces outwards. A colour for every row, or for every point."""
        P = A(P, float)
        d = lambda q: np.roll(q, -1, 1) - np.roll(q, 1, 1) if closed else np.gradient(q, axis=1)
        # rows that lie on each other are a sharp edge between two colours
        N, a = np.zeros_like(P), 0
        for i in range(1, len(P) + 1):
            if i == len(P) or np.abs(P[i] - P[i - 1]).max() < 1e-9:
                if i - a > 1:
                    N[a:i] = np.cross(d(P[a:i]), np.gradient(P[a:i], axis=0))
                a = i
        N = unit(N)
        C = A([np.broadcast_to(rgb(c) if isinstance(c, str) else c, (P.shape[1], 3)) for c in cols]).reshape(-1, 3)
        s.S.append(Hard(j, lambda D: B.rings(P, N, closed), lambda V: C))

    def headsheet(s, P, cols, tilt=(0, 0, 0), at=(0, 0, 0), closed=True):
        s.sheet('head', A(P, float) @ R_(*tilt).T * s.h + s.U(*at), cols, closed)

    def rad(s, f, a, y):
        """The points of the body in the directions a, at the heights y."""
        a, y = np.broadcast_arrays(A(a, float), A(y, float))
        t = np.linspace(0.05, 0.75, 141)
        P = np.stack([np.sin(a)[..., None] * t, np.broadcast_to(y[..., None], (*y.shape, 141)), np.cos(a)[..., None] * t], -1)
        d = f(P.reshape(-1, 3)).reshape(*y.shape, 141)
        r = t[141 - 1 - np.argmax(d[..., ::-1] < 0, -1)]
        return np.stack([np.sin(a) * r, y, np.cos(a) * r], -1), np.stack([np.sin(a), 0 * a, np.cos(a)], -1)

    def belt(s, f, line, half, col, n=40, off=0.008):
        """A stripe around the body. line(a): its height"""
        a = np.arange(n) / n * 2 * PI
        rows = []
        for u, e in ((-1, -0.01), (-1, off), (1, off), (1, -0.01)):
            q, out = s.rad(f, a, line(a) + u * half)
            rows.append(q + out * e)
        s.sheet('body', rows, [col] * 4)

    def leaf(s, f, a0, y0, r, points, col, seed=0, off=0.007):
        """A ragged star printed on the shirt."""
        t = np.arange(points * 2) / (points * 2) * 2 * PI + seed
        k_ = r * np.where(np.arange(points * 2) % 2, 0.42, 1 + 0.15 * np.sin(np.arange(points * 2) * 2.3 + seed))
        q, out = s.rad(f, np.append(a0 + np.sin(t) * k_ / 0.27, a0), np.append(y0 + np.cos(t) * k_, y0))
        q, n = q + out * off, len(t)
        s.S.append(Hard('body', lambda D: B.face(q, out, A([(n, i, (i + 1) % n) for i in range(n)])), col))

    def bandage(s, k, y0, y1, r, col='#d9cfb8', tail=True):
        x, _, z = s.arm[k]
        g = 1 if k == 'L' else -1
        def f(p):
            a = np.arctan2(p[:, 0] - x, p[:, 2] - z)
            y = p[:, 1]
            return smax(np.hypot(p[:, 0] - x, p[:, 2] - z) - r * (1 + 0.3 * (y - y0) / (y1 - y0)) - 0.014 * crease((y * 2 * PI / 0.045) + a), np.abs(y - (y0 + y1) / 2 - 0.018 * np.sin(a * 2 + 1)) - (y1 - y0) / 2, 0.006)
        s.soft('fore' + k, f, [x - r * 1.7, y0 - 0.04, z - r * 1.7], [x + r * 1.7, y1 + 0.04, z + r * 1.7], lambda V: rgb(col) * (0.72 + 0.28 * crease(V[:, 1] * 2 * PI / 0.045 + np.arctan2(V[:, 0] - x, V[:, 2] - z)))[:, None], 170, 40)
        if tail:
            s.tube('fore' + k, [[x + g * r * 0.9, y0 + 0.02, z + r * 0.5, 0.018], [x + g * r * 1.5, y0 - 0.05, z + r * 0.8, 0.02], [x + g * r * 1.35, y0 - 0.14, z + r * 0.7, 0.006]], dim(col, 0.85), 1, 4)




def kit(o, joints, S):
    k = Kit(o, joints, S)
    k.plain = k.shirt.f
    for q in S:  # sleeves keep their round shoulder
        if q.joint.startswith('arm') and q.tag == 'big':
            q.want *= 1.8
    if o['name'].startswith('runner'):  # thin hips: the trousers stay inside the shirt
        q = [q for q in S if q.joint == 'body' and q.tag == 'big'][1]
        q.f = (lambda f: lambda p: f(p) + 0.03 * step(o['hip'] - 0.09, o['hip'] - 0.03, p[:, 1]))(q.f)
        q.raw = B.nets(q.f, [-0.3, o['hip'] - 0.18, -0.26], [0.3, o['hip'] + 0.07, 0.26], 0.018)
    return k


grime = lambda c, amt=0.3, k=9: (lambda V: rgb(c) * (1 - amt * step(0.1, 0.7, np.sin(V[:, 0] * k + 1) * np.sin(V[:, 1] * k * 1.2 + 2) + 0.5 * np.sin(V[:, 2] * k)))[:, None])


def drop(*rules):
    return lambda q: any(r(q) for r in rules)


J = lambda *j: (lambda q: q['joint'] in j)
is_ = lambda j, *kinds: (lambda q: q['joint'].startswith(j) and q['kind'] in kinds)
col_ = lambda j, c: (lambda q: q['joint'].startswith(j) and q['col'] == c)


def straw(k, R, rise, wide, band, droop, bite, seed, tilt, at, n=24, straw_='#d3b06a'):
    """A straw hat after a bad year: a wavy frayed brim with a piece gone, a crown that was sat on."""
    a = np.arange(n) / n * 2 * PI
    gone = np.clip(1.25 - np.abs(((a - bite + PI) % (2 * PI)) - PI) / 0.36, 0, 1)
    edge = R * (1 + 0.05 * np.where(np.arange(n) % 2, 1, -1) + 0.05 * np.sin(a * 2 + seed)) * (1 - gone) + (wide + 0.12) * gone
    sag = lambda r: -droop * (1 - 0.75 * np.clip(np.cos(a), 0, 1)) * np.clip((r - wide) / (R - wide), 0, 1.2) ** 1.4 * (0.75 + 0.6 * np.sin(a * 2 + seed) + 0.2 * np.sin(a * 5))
    ring = lambda r, y: np.stack([np.sin(a) * r, np.broadcast_to(y, (n,)), np.cos(a) * r], 1)
    mid = (wide + edge) / 2
    c, d = rgb(straw_), rgb(straw_) * [0.8, 0.75, 0.6]
    rows = [ring(wide * 0.95 + 0 * a, -0.03), ring(mid, sag(mid) - 0.03), ring(edge, sag(edge) - 0.02), ring(edge, sag(edge) - 0.02), ring(edge, sag(edge) + 0.02), ring(mid, sag(mid) + 0.045), ring(wide + 0.02 + 0 * a, 0.03)]
    odd = np.where(np.arange(n) % 2, 1.0, 0.86)[:, None]
    k.headsheet(rows, [d * 0.6, d * 0.6, d * 0.6, d * odd, d * odd, c * odd, c * 0.75], tilt, at)
    w = lambda t: wide * (1 - 0.17 * t) * (1 + 0.05 * np.sin(a * 3 + seed) * t)
    top = rise * (1 - 0.3 * np.exp(-(np.sin(a) ** 2) / 0.12) * 0.6 - 0.16 * np.cos(a + seed))
    b0, b1 = 0.03 + 0.02 * np.sin(a * 3), 0.2 + 0.03 * np.sin(a * 2 + 1)
    k.headsheet([ring(w(0.1) + 0.035, b0), ring(w(0.2) + 0.03, b1)], [band, band], tilt, at)
    k.headsheet([ring(w(0.1), b1 - 0.03), ring(w(0.6), top * 0.62), ring(w(1), top * 0.92), ring(w(1) * 0.8, top + 0.04), ring(w(1) * 0.4, top * 0.86), ring(0.01 + 0 * a, rise * 0.72)], [c * odd * 0.85, c * odd, c * (1.86 - odd), c, d, d * 0.8], tilt, at)


# ---------- the neighbours ----------
def walker(o, joints, S):
    k = kit(o, joints, S)
    f = k.shirt.f
    # the tie: pulled loose, creased, the end torn off
    k.ribbon(f, [(0.005, 1.085, 0.036, 0.02), (0.012, 1.03, 0.05, 0.03), (0.018, 1.0, 0.034, 0.02)], '#c93a2b', 0.028)
    k.ribbon(f, [(0.018, 1.0, 0.03, 0.014), (0.05, 0.9, 0.05, 0.02), (0.03, 0.8, 0.055, 0.012), (0.075, 0.71, 0.062, 0.03), (0.06, 0.63, 0.066, 0.045), (0.1, 0.56, 0.02, 0.06)], '#c93a2b', 0.018)
    k.ribbon(f, [(0.05, 0.86, 0.046, 0.026), (0.042, 0.835, 0.05, 0.026)], '#8f2620', 0.014)
    for g, y in ((1, 1.075), (-1, 1.085)):  # collar points, one turned up
        k.tube('body', [[g * 0.03, y + 0.01, 0.235, 0.03], [g * 0.1, y - (0.045 if g > 0 else 0.02), 0.235, 0.034], [g * 0.17, y - (0.09 if g > 0 else -0.04), 0.2, 0.008]], '#c4d3e6', 1, 5)
    k.bandage('R', 0.56, 0.69, 0.082)
    # an identity card that hangs by one corner
    k.S.append(Hard('body', lambda D: B.move(B.boxy(0.085, 0.115, 0.014, D), [0.2, 0.93, surface(f, [0.2, 0.93, 0], 0.012)[2]]), '#d8d6c8'))
    k.S.append(Hard('body', lambda D: B.move(B.boxy(0.045, 0.04, 0.012, D), [0.2, 0.945, surface(f, [0.2, 0.93, 0], 0.024)[2]]), '#6f8f5a'))
    return S


def walker2(o, joints, S):
    k = kit(o, joints, S)
    straw(k, 1.42, 0.62, 0.86, '#2f93ab', 0.28, 0.75, 4.0, (-0.24, 0, 0.12), (0, 0.5, -0.12))
    # big faded leaves on the shirt
    for i, (a0, y0, r, c) in enumerate(((-0.62, 0.97, 0.085, '#ddd0a8'), (0.66, 0.68, 0.1, '#d3a636'), (-0.45, 0.66, 0.085, '#3b867e'), (-1.7, 0.74, 0.1, '#ddd0a8'), (1.75, 0.96, 0.08, '#d3a636'), (2.75, 0.72, 0.11, '#ddd0a8'), (-2.75, 0.98, 0.1, '#d3a636'), (0.75, 0.98, 0.07, '#3b867e'))):
        k.leaf(k.shirt.f, a0, y0, r, 5, c, i * 0.7)
    # the camera on a strap across the chest, its lens cracked and hanging
    f = k.shirt.f
    k.ribbon(f, [(0.2, 1.07, 0.02, 0.012), (0.13, 0.96, 0.02, 0.012), (0.06, 0.87, 0.02, 0.016)], '#4a3a30', 0.012)
    k.ribbon(f, [(-0.2, 1.07, 0.02, 0.012), (-0.1, 0.96, 0.02, 0.012), (-0.04, 0.87, 0.02, 0.016)], '#4a3a30', 0.012)
    z = surface(f, [0.01, 0.8, 0], 0)[2]
    T, t = R_(0.1, 0.12, 0.16), A([0.01, 0.8, z + 0.045])
    def put(m, at, sc=(1, 1, 1), R=T):
        return lambda D: (lambda q: ((q[0] * A(sc) + A(at)) @ R.T + t, q[1] @ R.T, q[2]))(m(D))
    S.append(Hard('body', put(lambda D: B.boxy(0.22, 0.13, 0.085, D, 0.016), [0, 0, 0]), '#37303f'))
    S.append(Hard('body', put(lambda D: B.boxy(0.2, 0.035, 0.088, D, 0.006), [0, 0.03, 0.002]), '#9a9ba6'))
    S.append(Hard('body', put(lambda D: B.boxy(0.07, 0.03, 0.05, D, 0.006), [-0.03, 0.078, 0]), '#37303f'))
    X = R_(PI / 2)
    for r0, r1, l, z_, c in ((0.058, 0.066, 0.07, 0.07, '#5b5a66'), (0.05, 0.05, 0.012, 0.106, '#7fc4d6')):
        S.append(Hard('body', lambda D, r0=r0, r1=r1, l=l, z_=z_: (lambda q: ((q[0] @ X.T + [0.02, -0.01, z_]) @ T.T + t, q[1] @ X.T @ T.T, q[2]))(B.solid_turn([[0, -l / 2], [r1, -l / 2], [r0, l / 2], [0, l / 2]], D, r0)), c))
    return S


def walker3(o, joints, S):
    k = kit(o, joints, S)
    f, hip, chest = k.shirt.f, o['hip'], o['chest']
    straw(k, 1.5, 1.15, 0.8, '#3f6b3c', 0.6, -2.3, 3.6, (-0.26, 0, -0.14), (0, 0.5, -0.12), 24, '#94824f')
    k.tube('head', [[*k.U(-0.8, 0.7, 0.1), 0.02], [*k.U(-1.15, 1.25, 0.0), 0.034], [*k.U(-1.2, 1.8, -0.2), 0.004]], '#33283c', 1, 4)  # a crow's feather
    # a long beard in dirty strands
    for i, (x, y, l, r) in enumerate(((0, -0.8, 1.2, 0.2), (-0.22, -0.76, 0.95, 0.18), (0.24, -0.76, 0.8, 0.18), (-0.45, -0.6, 0.7, 0.16), (0.46, -0.6, 0.8, 0.16), (-0.64, -0.25, 0.6, 0.12), (0.64, -0.25, 0.55, 0.12))):
        z = 0.92 - abs(x) * 0.6
        pts = [[*k.U(x * 0.95, y + 0.05, z - 0.05), k.h * r * 1.0], [*k.U(x * 1.2, y - l * 0.45, z + 0.12), k.h * r * 1.1], [*k.U(x * 0.8 + 0.12 * math.sin(i * 2.6), y - l, z + 0.06), 0.004]]
        k.tube('head', pts, dim('#b5aea6', (1, 0.8, 0.86, 0.9, 0.78, 0.95, 0.85)[i]), 1, 5)
    # dungarees: a bib with worn edges, one strap undone
    D_ = '#476f79'
    bib = lambda p: np.where(p[:, 2] > 0, np.maximum(p[:, 1] - 0.965 - 0.014 * zig(p[:, 0] * 70), (np.abs(p[:, 0]) - 0.17 - 0.5 * np.clip(0.8 - p[:, 1], 0, 1)) * 0.8), 1)
    low = lambda p: p[:, 1] - 0.72 - 0.05 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 2) - 0.008 * zig(p[:, 0] * 80)
    k.shell(0.02, lambda p: np.minimum(low(p), bib(p)), lambda V: grime(D_, 0.35, 12)(V) * (1 - 0.35 * step(0.02, 0.0, np.abs(V[:, 1] - 0.72)))[:, None], 420, [-0.4, hip - 0.04, -0.4], [0.4, 0.99, 0.42], 64)
    k.ribbon(f, [(0.12, 0.95, 0.03, 0.022), (0.15, 1.02, 0.03, 0.016), (0.17, 1.09, 0.03, 0.012)], D_, 0.014)
    k.ribbon(f, [(-0.13, 0.965, 0.03, 0.03), (-0.16, 0.9, 0.032, 0.05), (-0.2, 0.83, 0.03, 0.055), (-0.18, 0.76, 0.012, 0.045)], D_, 0.014)
    for x in (0.12, -0.13):
        S.append(Hard('body', lambda D, x=x: B.move(B.boxy(0.045, 0.035, 0.02, D), [x, 0.95, surface(f, [x, 0.95, 0], 0.048)[2]]), '#c9a040'))
    k.ribbon(f, [(0.0, 0.9, 0.085, 0.026), (0.0, 0.84, 0.088, 0.032), (0.0, 0.775, 0.075, 0.026)], dim(D_, 0.75), 0.016)
    # a carrot with a bite out, and its leaves
    z = surface(f, [0.03, 0.92, 0], 0.045)[2]
    k.tube('body', [[0.03, 0.85, z, 0.03], [0.035, 0.93, z + 0.01, 0.04], [0.045, 0.985, z + 0.015, 0.036]], '#d9762a', 1, 6)
    for x in (-0.05, 0.0, 0.05):
        k.tube('body', [[0.045, 0.98, z + 0.015, 0.014], [0.045 + x, 1.05, z + 0.03, 0.018], [0.045 + x * 2.2, 1.09, z + 0.03, 0.004]], '#4d8a48', 1, 4)
    # a garden fork, two of its teeth bent
    x, _, zz = k.arm['R']
    y = k.wy - 0.12
    k.tube('foreR', [[x, y + 0.02, zz - 0.14, 0.022], [x, y - 0.01, zz + 0.2, 0.024]], '#8a6238', 1, 6)
    k.tube('foreR', [[x, y - 0.01, zz + 0.2, 0.02], [x, y - 0.02, zz + 0.3, 0.016]], '#6f7682', 1, 5)
    k.tube('foreR', [[x - 0.1, y - 0.02, zz + 0.31, 0.016], [x + 0.1, y - 0.02, zz + 0.31, 0.016]], '#6f7682', 1, 5)
    for u, l, b in ((-0.09, 0.2, 0.0), (-0.03, 0.2, 0.01), (0.035, 0.13, 0.05), (0.095, 0.19, -0.04)):
        k.tube('foreR', [[x + u, y - 0.02, zz + 0.31, 0.015], [x + u + b * 0.3, y - 0.05, zz + 0.31 + l * 0.6, 0.013], [x + u + b, y - 0.035, zz + 0.31 + l, 0.004]], '#8b939e', 1, 4)
    return S


def walker4(o, joints, S):
    k = kit(o, joints, S)
    f = k.shirt.f
    # a knitted hat that hangs to one side, ribs, a thick rolled edge, a ragged tassel
    n = 28
    a = np.arange(n) / n * 2 * PI
    rib = np.where(np.arange(n) % 2, 1.0, 0.9)
    shade = np.where(np.arange(n) % 2, 1.0, 0.66)[:, None]
    Bl, Wh = rgb('#3f74b0'), rgb('#d8d2c0')
    T = (-0.06, 0, 0)
    rows, last = [], None
    for x, y, r, lie in ((0, 0.5, 0.98, 0), (0.0, 0.74, 0.96, 0.05), (-0.04, 0.95, 0.8, 0.25), (-0.2, 1.12, 0.56, 0.6), (-0.5, 1.18, 0.38, 1.2), (-0.84, 1.0, 0.25, 2.0), (-1.06, 0.72, 0.1, 2.5)):
        q = np.stack([np.sin(a) * r * rib, 0 * a, np.cos(a) * r * rib], 1) @ R_(0, 0, lie).T
        rows.append(q + [x, y, -0.08])
    k.headsheet(rows[:3] + rows[2:], [Bl * shade, Bl * shade, Bl * shade] + [Wh * shade] * 2 + [Bl * shade] * 3, T)
    cuff = [np.stack([np.sin(a) * (r + 0.05 * (rib - 0.9) * 10 * o_), y + 0.03 * np.sin(a * 2), np.cos(a) * (r + 0.05 * (rib - 0.9) * 10 * o_) - 0.05], 1) for r, y, o_ in ((0.95, 0.27, 0), (1.05, 0.25, 1), (1.08, 0.4, 1), (1.05, 0.56, 1), (0.93, 0.58, 0))]
    k.headsheet(cuff, [Wh * 0.6 * shade, Wh * shade, Wh * shade, Wh * shade, Wh * 0.7 * shade], T)
    # a scarf in two loose turns, one end long and frayed
    Y = '#d9a425'
    def scarf(p):
        a = np.arctan2(p[:, 0], p[:, 2] - 0.05)
        r, y = np.hypot(p[:, 0], (p[:, 2] - 0.05) * 1.02), p[:, 1] + (p[:, 2] - 0.05) * 0.3
        d1 = np.hypot(r - 0.215 - 0.02 * np.sin(a * 2 + 1), (y - 1.09 - 0.02 * np.sin(a + 0.6)) * 0.85) - 0.062
        d2 = np.hypot(r - 0.19, (y - 1.17 - 0.03 * np.sin(a + 2.6)) * 0.85) - 0.056
        return smin(d1, d2, 0.008) - 0.014 * (crease(y * 95 + 2.5 * np.sin(a * 2)) - 0.4)
    k.soft('body', scarf, [-0.32, 0.94, -0.27], [0.32, 1.32, 0.38], lambda V: rgb(Y) * (0.68 + 0.32 * crease(V[:, 1] * 95))[:, None], 420, 56, 'big')
    k.ribbon(f, [(0.12, 1.06, 0.055, 0.05), (0.14, 0.96, 0.07, 0.035), (0.11, 0.86, 0.066, 0.03), (0.16, 0.76, 0.074, 0.03), (0.15, 0.67, 0.08, 0.04), (0.17, 0.62, 0.076, 0.05)], Y, 0.024)
    k.ribbon(f, [(0.155, 0.72, 0.082, 0.05), (0.15, 0.68, 0.083, 0.05)], '#b85a22', 0.018)
    for i in range(4):
        x = 0.105 + i * 0.043
        z = surface(f, [0.15, 0.64, 0], 0.055)[2]
        k.tube('body', [[x, 0.635, z, 0.016], [x + 0.01 * math.sin(i * 3), 0.58, z + 0.01, 0.014], [x + 0.02 * math.sin(i * 3), 0.52 + 0.02 * (i % 2), z, 0.004]], Y, 1, 4)
    k.ribbon(f, [(0.02, 1.08, 0.05, 0.06), (0.0, 0.99, 0.05, 0.03), (0.02, 0.92, 0.055, 0.03), (0.0, 0.88, 0.01, 0.03)], dim(Y, 0.85), 0.018)
    # the pattern of the jumper: a zigzag with rows of stitches
    line = lambda y: (lambda a: y + 0.028 * zig(a * 8))
    k.belt(f, line(0.735), 0.02, '#cfc8b4')
    k.belt(f, line(0.67), 0.011, '#4f8a58')
    return S


# ---------- the joggers ----------
def shorts(k, col, y0, stripe=None, r=1.28):
    o = k.o
    w, hip, lt = o['w'], o['hip'], o['lt']
    for K_, g in (('L', 1), ('R', -1)):
        x = g * w * 0.53
        def f(p, x=x, g=g):
            a = np.arctan2(p[:, 0] - x, p[:, 2])
            d = cone([x, hip, 0], [x, y0, 0], lt * 1.12, lt * r)(p) - 0.018 * (crease(a * 5 + g) - 0.3) * step(hip, y0 + 0.02, p[:, 1])
            return smax(d, (y0 + 0.02 + 0.026 * zig(a * 5 + g) - p[:, 1]) * 0.7, 0.006)
        def c(V, x=x, g=g):
            out = grime(col, 0.3, 14)(V) * (0.75 + 0.25 * step(y0, y0 + 0.1, V[:, 1]))[:, None]
            if stripe:
                a = np.abs(np.arctan2(V[:, 0] - x, V[:, 2]) - g * PI / 2)
                out[a < 0.3] = rgb(stripe)
            return out
        k.soft('leg' + K_, f, [x - lt * 1.7, y0 - 0.02, -lt * 1.7], [x + lt * 1.7, hip + lt, lt * 1.7], c, 150, 36, 'limb').under = y0 + 0.04


def runner(o, joints, S):
    k = kit(o, joints, S)
    f = k.shirt.f
    Rr = '#c4452a'
    # a wild mane that flies behind, in blades
    blades = []
    for a, b, c, d, r in (((0, 0.6, -0.85), (0, 1.15, -1.35), (0.1, 1.05, -2.0), (0.2, 0.55, -2.55), 0.27), ((0, 0.6, -0.85), (-0.2, 1.0, -1.35), (-0.4, 0.6, -1.95), (-0.45, 0.0, -2.2), 0.24), ((0, 0.55, -0.85), (0.25, 0.8, -1.35), (0.45, 0.2, -1.75), (0.35, -0.5, -1.85), 0.22), ((0, 0.6, -0.85), (0.05, 1.3, -1.2), (-0.15, 1.6, -1.7), (-0.2, 1.55, -2.25), 0.18)):
        blades.append(path([[*a, r * 0.6], [*b, r], [*c, r * 0.65], [*d, 0.015]]))
    k.head(lambda q: join(0.08, *blades)(q) - 0.02 * crease(q[:, 0] * 40 + q[:, 1] * 6), [-0.7, -0.6, -2.65], [0.7, 1.85, -0.65], lambda q: rgb(Rr) * (0.68 + 0.32 * crease(q[:, 0] * 40 + q[:, 1] * 6))[:, None], 380, 64)
    # sweatband: creased cloth with two loose ends
    def band(q):
        a = np.arctan2(q[:, 0], q[:, 2])
        return np.maximum(np.abs(np.hypot(q[:, 0], q[:, 2] / 1.02) - 1.0) - 0.05, np.abs(q[:, 1] - 0.36 - 0.03 * np.sin(a * 2)) - 0.1 - 0.015 * zig(a * 9)) - 0.02 * crease(q[:, 1] * 50 + a * 2)
    k.head(band, [-1.15, 0.15, -1.15], [1.15, 0.6, 1.15], lambda q: rgb('#d8d0bd') * np.where(np.abs(q[:, 1] - 0.36) < 0.035, 0.55, 0.95)[:, None], 260, 74, (-0.1, 0, 0.05), (0, 0, -0.03))
    # the number: one corner torn loose
    k.ribbon(f, [(-0.01, 1.0, 0.115, 0.012), (0.0, 0.94, 0.12, 0.014), (0.0, 0.86, 0.12, 0.014), (0.02, 0.79, 0.1, 0.022), (0.05, 0.765, 0.06, 0.05)], '#dcd8ca', 0.01)
    for x, y0, y1, w in ((-0.05, 0.965, 0.83, 0.018), (0.045, 0.965, 0.9, 0.018), (0.05, 0.885, 0.83, 0.02)):
        k.ribbon(f, [(x, y0, w, 0.028), (x + 0.004, (y0 + y1) / 2, w, 0.028), (x, y1, w, 0.028)], INK, 0.006)
    shorts(k, '#2c4176', 0.46, '#d8d0bd')
    k.bandage('L', 0.585, 0.65, 0.06, '#3aa3b8', False)
    # socks that slid down, one lower than the other
    for K_, g, y in (('L', 1, 0.24), ('R', -1, 0.19)):
        x = g * o['w'] * 0.54
        k.soft('shin' + K_, lambda p, x=x, y=y: smax(np.hypot(p[:, 0] - x, p[:, 2]) - 0.056 - 0.02 * crease(p[:, 1] * 130), np.abs(p[:, 1] - y + 0.03) - 0.05, 0.01), [x - 0.1, y - 0.1, -0.1], [x + 0.1, y + 0.04, 0.1], lambda V, y=y: np.where((np.abs(V[:, 1] - y + 0.005) < 0.012)[:, None], rgb('#c4475f'), rgb('#cfc8b4')), 90, 30)
    return S


def runner2(o, joints, S):
    k = kit(o, joints, S)
    f = k.shirt.f
    # a skate helmet with slots, a rim and a big crack
    def helm(q):
        a = np.arctan2(q[:, 0], q[:, 2])
        d = ell([0, 0.1, -0.06], [1.1, 1.0, 1.16])(q)
        for n, far in (([0, 1, 0.35], 1.0), ([0, 1, -0.5], 0.98), ([1, 0.35, 0], 1.03), ([-1, 0.35, 0], 1.03)):
            d = smax(d, q @ unit(A(n, float)) - far, 0.06)
        line = 0.36 - 0.42 * step(0.25, 0.5, np.abs(a) / PI) + 0.05 * step(0.8, 1.0, np.abs(a) / PI)
        d = smax(d, line - q[:, 1], 0.03)
        d = smin(d, smax(ell([0, 0.1, -0.06], [1.17, 1.07, 1.23])(q), np.abs(q[:, 1] - line - 0.05) - 0.06, 0.02), 0.01)
        for x in (-0.44, 0.44):  # slots
            d = smax(d, -slab([x, 0.95, -0.1], [0.075, 0.4, 0.42], [0.075, 0.42], 0.03)(q), 0.02)
        d = smin(d, slab([0, 1.0, -0.1], [0.11, 0.12, 0.72], [0.16, 0.85], 0.04)(q), 0.02)
        crack = np.abs(q[:, 0] - 0.62 - 0.09 * zig(q[:, 1] * 14)) - 0.03
        return smax(d, -np.maximum(np.maximum(crack, -q[:, 2]), 0.36 - q[:, 1]), 0.01)
    def helm_c(q):
        out = grime('#d9a425', 0.35, 5)(q)
        out[np.abs(q[:, 0]) < 0.13 * (q[:, 1] > 0.95)] = rgb('#bd3b2c')
        out[(np.abs(q[:, 0] - 0.62 - 0.09 * zig(q[:, 1] * 14)) < 0.05) & (q[:, 2] > 0) & (q[:, 1] > 0.4)] = rgb('#3a2c22')
        return out
    k.head(helm, [-1.3, -0.3, -1.4], [1.3, 1.25, 1.25], helm_c, 760, 78, (-0.12, 0, 0.09), (0, 0.06, 0))
    k.tube('head', [[*k.U(0.98, 0.0, 0.12), 0.014], [*k.U(0.95, -0.55, 0.2), 0.014], [*k.U(1.0, -1.1, 0.42), 0.012], [*k.U(0.96, -1.32, 0.5), 0.018]], INK, 1, 4)
    k.tube('head', [[*k.U(-0.98, 0.0, 0.12), 0.014], [*k.U(-1.0, -0.4, 0.14), 0.014], [*k.U(-1.08, -0.72, 0.2), 0.01]], INK, 1, 4)
    # hard pads with an edge and a strap
    PAD = '#3a3346'
    for K_, g in (('L', 1), ('R', -1)):
        x, y = g * o['w'] * 0.54, o['hip'] * 0.52
        cap = plane(plane(slab([x, y, 0.105], [0.07, 0.085, 0.035], [0.058, 0.028], 0.02), [0, 0.5, 1], 0.5 * y + 0.128, 0.01), [0, -0.5, 1], -0.5 * y + 0.128, 0.01)
        k.soft('shin' + K_, cap, [x - 0.09, y - 0.1, 0.05], [x + 0.09, y + 0.1, 0.16], lambda V, y=y: np.where((np.abs(V[:, 1] - y) < 0.022)[:, None], rgb('#8d8c98'), rgb(PAD)), 90, 26)
        for u in (0.045, -0.05):
            k.soft('shin' + K_, lambda p, x=x, y=y + u: np.maximum(np.abs(np.hypot(p[:, 0] - x, p[:, 2] - 0.005) - o['lt'] * 1.12) - 0.012, np.abs(p[:, 1] - y) - 0.016), [x - 0.14, y + u - 0.03, -0.14], [x + 0.14, y + u + 0.03, 0.14], INK, 50, 34)
        ex, ey, ez = k.arm[K_]
        k.soft('fore' + K_, plane(slab([ex + g * 0.012, ey, ez - 0.065], [0.055, 0.075, 0.03], [0.045, 0.024], 0.018), [0, 0, -1], 0.07, 0.008), [ex - 0.08, ey - 0.09, ez - 0.12], [ex + 0.09, ey + 0.09, ez], PAD, 60, 24)
    # a star of tape on the chest, one point gone
    k.leaf(f, 0.0, 0.88, 0.15, 5, '#d9a425', 0.15, 0.01)
    # the board, tied on the back
    T, t = R_(0.08, 0, 0.5), A([0.02, 0.93, -0.3 - o.get('hunch', 0.05)])
    loc = lambda p: (p - t) @ T
    def deck(p):
        q = loc(p)
        bend = 0.05 * np.clip(np.abs(q[:, 1]) - 0.29, 0, 1) / 0.1
        r = np.hypot(np.maximum(np.abs(q[:, 1]) - 0.31, 0), q[:, 0]) - 0.105 - 0.01 * (np.abs(q[:, 1]) > 0.38)
        bite = np.hypot(q[:, 0] - 0.1, q[:, 1] - 0.4) - 0.055
        return np.maximum(np.maximum(np.maximum(r, np.abs(q[:, 1]) - 0.41), np.abs(q[:, 2] - bend * -1) - 0.016), -bite)
    def deck_c(V):
        q = loc(V)
        out = np.tile(rgb('#b85a22'), (len(V), 1))
        out[q[:, 2] > 0.0] = rgb('#33283c')
        m = np.abs(q[:, 0] - 0.05 * zig(q[:, 1] * 26)) < 0.03
        out[m & (q[:, 2] <= 0.0)] = rgb('#d8d0bd')
        return out
    k.soft('body', deck, t - 0.46, t + 0.46, deck_c, 230, 84)
    for y in (0.24, -0.24):
        k.tube('body', [[*(t + T @ A([-0.095, y, -0.055])), 0.014], [*(t + T @ A([0.095, y, -0.055])), 0.014]], '#8d8c98', 1, 4)
        for x in (-0.09, 0.09):
            c0 = t + T @ A([x, y, -0.06])
            S.append(Hard('body', lambda D, c0=c0: (lambda q: (q[0] @ (T @ R_(0, 0, PI / 2)).T + c0, q[1] @ (T @ R_(0, 0, PI / 2)).T, q[2]))(B.solid_turn([[0, -0.022], [0.038, -0.022], [0.038, 0.022], [0, 0.022]], min(D, 0.9), 0.038)), '#ddd6c4'))
    k.ribbon(f, [(0.2, 1.06, 0.022, 0.012), (0.1, 0.99, 0.022, 0.012), (-0.1, 0.78, 0.022, 0.012), (-0.2, 0.68, 0.022, 0.012)], '#8a6238', 0.012)
    return S


def runner3(o, joints, S):
    k = kit(o, joints, S)
    f = k.shirt.f
    c1, c2 = '#2f93ab', '#23677f'
    # a cap: the crown dented, the peak bent and torn
    n = 22
    a = np.arange(n) / n * 2 * PI
    T, at = (-0.34, 0.3, 0.1), (0, 0.16, -0.04)
    ring = lambda r, y, m=1.0: np.stack([np.sin(a) * r, np.broadcast_to(y, (n,)), np.cos(a) * r * m], 1)
    dent = 0.13 * np.clip(np.cos(a - 0.5), 0, 1)
    seam = np.where(np.arange(n) % 4 == 0, 0.62, 1.0)[:, None]
    q1 = rgb(c1)
    k.headsheet([ring(1.0, 0.2), ring(1.05, 0.2), ring(1.05, 0.33), ring(1.05, 0.33), ring(1.04, 0.52), ring(0.93, 0.78 - dent), ring(0.62, 0.97 - dent * 1.6), ring(0.3, 1.0 - dent), ring(0.01, 1.02)], [c2, c2, c2, q1 * seam, q1 * seam, q1 * seam, q1 * seam * 0.95, q1 * seam * 0.9, q1 * 0.8], T, at)
    # the peak: bent like a roof, a corner torn off
    u = np.linspace(-1, 1, 11)
    far = np.sqrt(np.maximum(1 - (u * 0.93) ** 2, 0)) * 0.78 * A([1, 1, 0.55, 0.8, 0.62, 1, 1, 1, 1, 1, 1])
    def peak(t, e):
        z = np.sqrt(np.maximum(1.08 - (u * 0.98) ** 2, 0.02)) * 0.98 + far * t
        return np.stack([u * 0.98, 0.3 + e - 0.42 * u * u * (0.4 + t * 0.6) - 0.16 * t, z], 1)
    k.headsheet([peak(0, -0.03), peak(1, -0.03), peak(1, -0.03), peak(1, 0.03), peak(1, 0.03), peak(0.5, 0.05), peak(0, 0.03)], [rgb(c2) * 0.5, rgb(c2) * 0.5, c2, c2, c2, c2, c2], T, at, False)
    S.append(Hard('head', lambda D: B.move(B.boxy(0.055, 0.03, 0.05, D), k.U(0.02, 1.06, -0.1)), c2))
    # the bag: dented, split open at the top, tape over the holes, straps that hold
    T, t = R_(0.06, 0.1, 0.07), A([0.01, 0.98, -0.5])
    loc = lambda p: (p - t) @ T
    def bag(p):
        q = loc(p)
        d = slab([0, 0, 0], [0.27, 0.27, 0.2], [0.24, 0.18], 0.025)(q)
        d = d + 0.03 * np.exp(-((q[:, 0] - 0.12) ** 2 + (q[:, 1] + 0.08) ** 2) / 0.008) * (q[:, 2] < 0) + 0.025 * np.exp(-((q[:, 1] - 0.05) ** 2 + (q[:, 2]) ** 2) / 0.006)
        d = d - 0.012 * (np.maximum(np.abs(np.abs(q[:, 0]) - 0.235), 0) < 0.02) * (np.abs(q[:, 1]) < 0.24)  # seams
        return np.maximum(d, -slab([0, 0.27, 0], [0.225, 0.12, 0.155], [0.21, 0.145], 0.01)(q))
    k.soft('body', bag, t - 0.4, t + 0.4, lambda V: (lambda q: np.where((q[:, 1] > 0.17)[:, None] & (np.maximum(np.abs(q[:, 0]) - 0.225, np.abs(q[:, 2]) - 0.155) < 0.004)[:, None], rgb('#1c3a40'), grime('#2a8f87', 0.35, 11)(q) * (0.8 + 0.2 * step(-0.27, -0.05, q[:, 1]))[:, None]))(loc(V)), 420, 72, 'big')
    # the lid, flipped half off
    L, l = T @ R_(-0.75, 0, 0.12), t + T @ A([0, 0.34, -0.2])
    S.append(Hard('body', lambda D: (lambda q: (q[0] @ L.T + l, q[1] @ L.T, q[2]))(B.boxy(0.54, 0.045, 0.42, D, 0.012)), '#d8d2c0'))
    # what is inside: a box and a bottle
    for at, sz, c in (([0.06, 0.2, 0.02], (0.26, 0.2, 0.22), '#b98a4e'), ([-0.15, 0.24, 0.04], (0.09, 0.26, 0.09), '#b8412f')):
        P, G = t + T @ A(at), T @ R_(0.1, 0.4, -0.15)
        S.append(Hard('body', lambda D, P=P, G=G, sz=sz: (lambda q: (q[0] @ G.T + P, q[1] @ G.T, q[2]))(B.boxy(*sz, D, 0.01)), c))
    for x, y, w, h_, r in ((0.02, 0.02, 0.16, 0.17, 0.12), (-0.14, -0.14, 0.16, 0.05, -0.5)):
        P, G = t + T @ A([x, y, -0.2]), T @ R_(0, 0, r)
        S.append(Hard('body', lambda D, P=P, G=G, w=w, h_=h_: (lambda q: (q[0] @ G.T + P, q[1] @ G.T, q[2]))(B.boxy(w, h_, 0.02, D, 0.004)), '#d9a425' if h_ > 0.1 else '#a8a294'))
    P, G = t + T @ A([0.02, 0.02, -0.215]), T
    S.append(Hard('body', lambda D: (lambda q: (q[0] @ (T @ R_(PI / 2, 0, 0)).T + P, q[1] @ (T @ R_(PI / 2, 0, 0)).T, q[2]))(B.solid_turn([[0, -0.01], [0.05, -0.01], [0.05, 0.01], [0, 0.01]], 0.7, 0.05)), '#b8412f'))
    for g in (1, -1):
        k.ribbon(f, [(g * 0.17, 1.09, 0.028, 0.012), (g * 0.14, 1.0, 0.028, 0.012), (g * 0.15, 0.88, 0.028, 0.012), (g * 0.185, 0.78, 0.028, 0.008)], '#1d6b66', 0.014)
    k.ribbon(f, [(0.0, 0.93, 0.125, 0.018), (0.0, 0.905, 0.125, 0.018)], '#1d6b66', 0.012)
    return S


# ---------- the mover ----------
def brute(o, joints, S):
    k = kit(o, joints, S)
    f, hip = k.shirt.f, o['hip']
    skin, P_ = o['skin'], '#4d4078'
    # the hump: a bent spine that has come through the shirt
    hump = join(0.08, ell([0.03, 1.2, -0.3], [0.33, 0.17, 0.17]), ell([-0.2, 1.17, -0.24], [0.2, 0.15, 0.16]), ell([0.24, 1.16, -0.24], [0.17, 0.13, 0.15]))
    k.soft('body', lambda p: hump(p) - 0.012 * crease(p[:, 0] * 40 + 2 * np.sin(p[:, 1] * 12)), [-0.45, 0.98, -0.52], [0.46, 1.42, -0.02], lambda V: rgb(skin) * (0.68 + 0.32 * step(1.1, 1.32, V[:, 1]))[:, None], 230, 50, 'big')
    for y, z, l in ((1.37, -0.24, 0.12), (1.31, -0.4, 0.17), (1.2, -0.48, 0.16), (1.08, -0.47, 0.13)):
        n = unit(A([0.0, 0.55 if y > 1.25 else 0.15, -1]))
        a = A([0.02, y, z])
        k.tube('body', [[*(a - n * 0.04), 0.055], [*(a + n * l * 0.4), 0.042], [*(a + n * l + [0, 0.03, 0]), 0.006]], BONE, 1, 5)
    # dungarees: patched, the bib hangs from one strap
    low = lambda p: p[:, 1] - 0.79 - 0.06 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 2) - 0.01 * zig(p[:, 0] * 60)
    bib = lambda p: np.where(p[:, 2] > 0, np.maximum(p[:, 1] - 1.06 - p[:, 0] * 0.14 - 0.012 * zig(p[:, 0] * 50), (np.abs(p[:, 0]) - 0.27) * 0.8), 1)
    k.shell(0.026, lambda p: np.minimum(low(p), bib(p)), lambda V: grime(P_, 0.4, 8)(V), 560, [-0.72, hip - 0.04, -0.6], [0.72, 1.13, 0.62], 72, 0.018)
    k.ribbon(f, [(0.2, 1.05, 0.05, 0.03), (0.23, 1.12, 0.05, 0.024), (0.25, 1.19, 0.05, 0.02)], P_, 0.02)
    k.ribbon(f, [(-0.2, 1.01, 0.05, 0.05), (-0.23, 0.92, 0.05, 0.075), (-0.27, 0.82, 0.045, 0.07), (-0.25, 0.74, 0.015, 0.06)], P_, 0.02)
    k.ribbon(f, [(0.0, 0.93, 0.14, 0.036), (0.0, 0.85, 0.15, 0.042), (0.01, 0.77, 0.12, 0.036)], dim(P_, 0.7), 0.02)
    k.ribbon(f, [(0.27, 0.72, 0.08, 0.032), (0.28, 0.63, 0.085, 0.032), (0.27, 0.6, 0.07, 0.032)], '#8d6f3c', 0.014)
    for x, y in ((0.2, 1.045), (-0.2, 1.0)):
        S.append(Hard('body', lambda D, x=x, y=y: B.move(B.boxy(0.085, 0.06, 0.03, D), [x, y, surface(f, [x, y, 0], 0.07)[2]]), '#c9a040'))
    # a rope over the shoulder with a hook of the removal firm
    pts = []
    for x, y in ((0.43, 1.2), (0.3, 1.08), (0.1, 0.95), (-0.12, 0.8), (-0.33, 0.68), (-0.47, 0.6)):
        pts.append(surface(f, [x, y, 0], 0.045) + [0.032])
    def rope(D):
        return tube(pts, D, 1, 6)
    S.append(Hard('body', rope, lambda V: rgb('#b0905a') * (0.6 + 0.4 * crease((V[:, 0] - V[:, 1]) * 90))[:, None]))
    # shackles: broken iron, one with links that still hang
    for K_, g in (('L', 1), ('R', -1)):
        x, _, z = k.arm[K_]
        y, r = k.wy + 0.1, 0.19
        def cuff(p, x=x, y=y, z=z, g=g):
            a = np.arctan2(p[:, 0] - x, p[:, 2] - z)
            rr = np.hypot(p[:, 0] - x, p[:, 2] - z)
            d = np.maximum(np.abs(rr - r) - 0.022, np.abs(p[:, 1] - y) - 0.05)
            d = np.minimum(d, np.maximum(np.abs(rr - r) - 0.034, np.abs(np.abs(p[:, 1] - y) - 0.045) - 0.013))
            return np.maximum(d, -(np.abs(((a - g * 0.7 + PI) % (2 * PI)) - PI) * r - 0.03 - 0.015 * zig(p[:, 1] * 70)))
        k.soft('fore' + K_, cuff, [x - 0.25, y - 0.08, z - 0.25], [x + 0.25, y + 0.08, z + 0.25], grime('#5d5a68', 0.4, 14), 220, 54, 'big')
        for i in range(3 if g > 0 else 1):
            at = A([x + g * 0.23, y - 0.03 - 0.085 * i, z + 0.02 * i])
            G = R_(0, PI / 2 * (i % 2) + 0.3, 0)
            S.append(Hard('fore' + K_, lambda D, at=at, G=G: (lambda q: ((q[0] * [0.75, 1.2, 1]) @ G.T + at, q[1] @ G.T, q[2]))(B.torus(0.042, 0.014, 0.6)), '#8b8895'))
    # tusks that are not a pair
    for g, l, r in ((1, 0.56, 0.05), (-1, 0.34, 0.056)):
        a = k.U(g * 0.42, -0.42, 0.92)
        k.tube('jaw', [[*(a - [0, 0.05, 0.02]), r], [*(a + [g * 0.03, 0.31 * l * 0.6, 0.03]), r * 0.72], [*(a + [g * 0.01, 0.31 * l * 1.2, 0.0]), 0.006]], BONE, 1, 6)
    return S


# ---------- the spitter ----------
def spitter(o, joints, S):
    k = kit(o, joints, S)
    f, hip = k.shirt.f, o['hip']
    G1, G2, SL = '#2a8571', '#1f6657', '#a4cf3a'
    # the coat: a skirt in torn strips
    n = 33
    a = np.linspace(-0.12 + 0.1, 2 * PI - 0.12 - 0.1, n)
    fold = np.where(np.arange(n) % 2, 1.0, -0.4)
    low_ = np.where(np.arange(n) % 4 == 2, 0.46, np.where(np.arange(n) % 2, 0.36, 0.29)) + 0.03 * np.sin(a * 3)
    def row(t, e):
        y = 0.7 + (low_ - 0.7) * t
        r = 0.31 + 0.17 * t + 0.03 * fold * t + e
        b = a + 0.28 * t * np.cos(np.clip((a + 0.12) / (2 * PI), 0, 1) * PI)
        return np.stack([np.sin(b) * r, y, np.cos(b) * r * 0.86], 1)
    sh = np.where(np.arange(n) % 2, 1.0, 0.7)[:, None]
    k.sheet('body', [row(0, -0.012), row(0.6, -0.012), row(1, -0.01), row(1, -0.01), row(1, 0.0), row(0.55, 0.004), row(0, 0.004)][::1], [rgb(G2) * 0.45] * 3 + [rgb(G2) * 0.55, rgb(G2) * 0.6 * sh, rgb(G1) * 0.95 * sh, rgb(G1) * 0.95], False)
    # a hood that is down, stiff and cracked
    hood = lambda p: smax(ell([0, 1.11, -0.17], [0.32, 0.17, 0.2])(p) - 0.018 * crease(p[:, 0] * 45 + p[:, 1] * 20), -ell([0, 1.24, -0.12], [0.24, 0.15, 0.16])(p), 0.02)
    k.soft('body', hood, [-0.36, 0.9, -0.42], [0.36, 1.3, 0.06], grime(G2, 0.35, 11), 190, 46, 'big')
    for y in (0.98, 0.84, 0.7):  # toggles on one side
        z = surface(f, [0.05, y, 0], 0.012)[2]
        k.tube('body', [[-0.01, y + 0.012, z, 0.013], [0.11, y - 0.012, surface(f, [0.11, y, 0], 0.012)[2], 0.013]], '#d8c79a', 1, 5)
    # the throat: a stretched bag of skin with folds, veins and light in it
    U = k.U
    sac = join(0.05, ell(U(0.05, -0.8, 0.5), k.h * A([0.76, 0.6, 0.62])), ell(U(-0.42, -0.95, 0.42), k.h * A([0.4, 0.46, 0.44])), ell(U(0.36, -1.12, 0.62), k.h * A([0.3, 0.3, 0.3])))
    seams = lambda p: crease((np.abs(p[:, 0] - 0.02) * 1.0 + 0.25 * p[:, 1]) * 60)
    k.soft('jaw', lambda p: sac(p) + 0.018 * (1 - seams(p)) ** 2, U(-1.0, -1.6, -0.3), U(1.0, -0.15, 1.35), lambda V: rgb('#6f9427') + (rgb('#cbe860') - rgb('#6f9427')) * (seams(V) * (0.4 + 0.6 * step(0.2, 0.45, V[:, 2])))[:, None], 420, 56, 'big')
    # a puckered snout with teeth around it
    at = U(0, -0.27, 0.9)
    T = R_(0.25)
    def snout(p):
        q = (p - at) @ T
        a, r = np.arctan2(q[:, 0], q[:, 1]), np.hypot(q[:, 0], q[:, 1])
        d = cone([0, 0, -0.1], [0, 0, 0.1], 0.15, 0.1)(q) - 0.016 * crease(a * 8)
        return smax(d, -np.maximum(r - 0.06, 0.0 - q[:, 2]), 0.012)
    k.soft('head', snout, at - 0.24, at + 0.24, lambda V: (lambda q: np.where((np.hypot(q[:, 0], q[:, 1]) < 0.07)[:, None] & (q[:, 2] > -0.02)[:, None], rgb('#33420f'), rgb(o['skin']) * (0.6 + 0.35 * crease(np.arctan2(q[:, 0], q[:, 1]) * 8))[:, None]))((V - at) @ T), 260, 44)
    for i in range(7):
        a = i / 7 * 2 * PI + 0.2
        p0, p1 = [at + T @ A([math.sin(a) * r, math.cos(a) * r, z]) for r, z in ((0.085, 0.09), (0.045, 0.2 if i % 2 else 0.165))]
        k.tube('head', [[*p0, 0.018], [*p1, 0.004]], '#d9cf9a', 1, 4)
    # slime, in strings
    for x, y, l, r in ((0.0, -0.4, 0.75, 0.032), (0.16, -0.5, 0.45, 0.024), (-0.17, -0.48, 0.55, 0.022)):
        a = U(x, y, 1.12)
        z1 = max(a[2] + 0.02, surface(sac, [a[0], a[1] - l * 0.12, 0], 0.02)[2])
        k.tube('jaw', [[*a, r * 0.6], [a[0], a[1] - l * 0.14, z1, r * 0.5], [a[0] + 0.01, a[1] - l * 0.34, z1 + 0.02, r], [a[0] + 0.01, a[1] - l * 0.42, z1 + 0.015, 0.006]], SL, 1, 5)
    # growths: craters with ragged rims, one of them burst
    lumps = ((-0.55, 0.72, 0.1, 0.27, 1.0), (0.18, 0.92, -0.05, 0.34, 1.2), (0.7, 0.5, -0.3, 0.24, 0.8), (-0.1, 0.72, -0.62, 0.3, 1.1), (-0.8, 0.2, -0.42, 0.22, 0.9), (0.45, 0.6, 0.45, 0.17, 0.6))
    cs = [(A(q[:3]), unit(A(q[:3])), q[3], q[4]) for q in lumps]
    def grow(q):
        d = np.full(len(q), 9.0)
        for c, n, r, tall in cs:
            v = q - c
            along = v @ n
            side = np.linalg.norm(v - along[:, None] * n, axis=1)
            u = v - along[:, None] * n
            a = np.arctan2(u[:, 0] + u[:, 1] * 0.5, u[:, 2])
            g = np.maximum(side - r * (1 - 0.55 * np.clip(along / (r * tall), 0, 1)) - 0.03 * crease(a * 5), np.abs(along - r * tall * 0.3) - r * tall * 0.7 - 0.03 * zig(a * 6)) * 0.85
            g = smax(g, -np.maximum(side - r * 0.3, r * tall * 0.55 - along), 0.02)
            d = smin(d, g, 0.05)
        return d
    def grow_c(q):
        out = np.tile(rgb(o['skin']) * 0.72, (len(q), 1))
        for c, n, r, tall in cs:
            v = q - c
            along = v @ n
            side = np.linalg.norm(v - along[:, None] * n, axis=1)
            t = np.clip((along / (r * tall) - 0.1) / 0.8, 0, 1) * (side < r * 1.3)
            out = out + (rgb('#c8e85a') - out) * t[:, None]
        return out
    k.head(grow, [-1.15, 0.0, -1.0], [1.05, 1.45, 0.75], grow_c, 620, 72)
    return S


TUNE = {
    'walker': dict(rips=[[-0.95, 0.42, 0.42, 0.1], [2.5, 0.6, 0.36, 0.1]], bone='L', scar=[0.4, 0.36, 0.86, 0.62, 0.4, 0.76]),
    'walker2': dict(rips=[[0.95, 0.35, 0.4, 0.1], [-2.5, 0.6, 0.36, 0.1]], gaunt=0.5, nose='hook', noScar=True, lean=0.07),
    'walker3': dict(brow=None, rips=[[2.4, 0.75, 0.3, 0.07]], nose='hook', noScar=True, lean=0.17, leg=1.24),
    'walker4': dict(rips=[[-0.8, 0.5, 0.42, 0.11], [2.6, 0.6, 0.4, 0.1]], gaunt=0.8, noScar=True, nose='stub'),
    'runner': dict(rips=[[-1.35, 0.35, 0.45, 0.09], [2.3, 0.62, 0.4, 0.1]], leg=1.42, lean=0.17, gaunt=0.5, noScar=True, headSize=0.7),
    'runner2': dict(rips=[[1.0, 0.3, 0.45, 0.08]], leg=1.34, lean=0.13, gaunt=0.5, noScar=True),
    'runner3': dict(hair=dict(c='#3b3150', under=0.35, f=0.2, s=-0.12, b=-0.5, r=1.05, tris=150, wave=[0.06, 12]), rips=[[-0.95, 0.3, 0.42, 0.08]], leg=1.36, lean=0.09, gaunt=0.6, noScar=True),
    'brute': dict(rips=[[-1.15, 0.72, 0.3, 0.12]], leg=1.12, headSize=0.86, lean=0.16, gaunt=0.5, scar=[0.35, 0.45, 0.85, 0.7, 0.72, 0.5]),
    'spitter': dict(rips=[[-0.9, 0.5, 0.35, 0.09]], leg=1.3, lean=0.13, noScar=True, gaunt=0.7),
}
DROP = {
    'walker': drop(col_('body', '#e8432f'), col_('body', '#dcebff'), J('foreR')),
    'walker2': drop(J('head', 'body')),
    'walker3': drop(J('head', 'body', 'foreR')),
    'walker4': drop(J('head', 'body')),
    'runner': lambda q: True,
    'runner2': lambda q: True,
    'runner3': lambda q: True,
    'brute': drop(J('body', 'jaw', 'foreL', 'foreR')),
    'spitter': lambda q: True,
}
MORE = {n: globals()[n] for n in TUNE}
