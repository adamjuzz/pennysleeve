# The details of eight zombies: bomber, lid, mole, coach, trench, nurse, gran and cook. See tools/blender_crowd.py.
# Everything they wear is worn out: dented tin, cloth with folds and torn edges, props with corners. Nothing of rigs.js is kept,
# it only says where the hands and the joints are.
import math
import numpy as np
import blender_people as B
from blender_people import A, BONE, INK, Hard, Soft, cone, cut, dim, ell, join, mix, path, rgb, smax, smin, smooth, step, unit
from blender_bosses import Kit, onto, rot

PI = math.pi
RUST, TIN = '#8a5236', '#7f8894'


def zig(x):
    return 2 * np.abs(2 * (x / (2 * PI) - np.floor(x / (2 * PI) + 0.5))) - 1


def crease(x):
    return 1 - np.abs(np.sin(x / 2))


def worn(col, seed=0, dirt=0.35, low=None, dark=0.45, size=11):
    """A colour with stains; low = (y0, y1): darker towards y0."""
    c = rgb(col)
    def f(V):
        s = np.sin(V[:, 0] * size * 1.2 + seed) * np.sin(V[:, 1] * size + seed * 2) * np.sin(V[:, 2] * size * 1.1 + 1 + seed)
        out = c * (1 - dirt * step(0.12, 0.6, s))[:, None]
        if low:
            out = out * (1 - dark * (1 - step(low[0], low[1], V[:, 1])))[:, None]
        return out
    return f


def rusty(col, seed=0, amount=0.8):
    def f(V):
        s = np.sin(V[:, 0] * 17 + seed) * np.sin(V[:, 1] * 19 + seed * 2) + 0.6 * np.sin(V[:, 2] * 23 + seed * 3)
        return rgb(col) + (rgb(RUST) - rgb(col)) * (amount * step(0.45, 0.95, s))[:, None]
    return f


def dents(c, *hits):
    """Pushes points towards c near every hit: [x, y, z, radius, how far]."""
    c = A(c, float)
    def w(V):
        V = A(V, float).copy()
        for x, y, z, r, much in hits:
            q = np.linalg.norm(V - [x, y, z], axis=1) / r
            V += unit(c - V) * [1, 0.35, 1] * (much * np.exp(-q * q * 1.6))[:, None]
        return V
    return w


def ripped(a0, y0, wa, hh, seed=0, n=6):
    """A hole with points: the angle and the height of its middle, half its size."""
    def f(p):
        q, v = ((np.arctan2(p[:, 0], p[:, 2]) - a0 + PI) % (2 * PI) - PI) / wa, (p[:, 1] - y0) / hh
        return (np.hypot(q, v) - 1 - 0.3 * zig(np.arctan2(v, q) * n + seed)) * hh * 0.75
    return f


def drape(k, joint, ys, rs, d, col, hem=0.07, folds=9, amp=0.03, th=0.014, points=8, holes=(), slit=None, want=600, cells=64, seed=0, z=0.0, tag='big', skew=0.0):
    """Loose cloth that hangs around the body, open below. slit: (angle, half width at the top, half width at the hem)."""
    ys, rs = A(ys, float), A(rs, float)
    lo, hi = ys[0], ys[-1]
    tt = np.linspace(lo, hi, 60)
    ss = smooth(ys, rs, tt)
    def f(p):
        a, y = np.arctan2(p[:, 0], (p[:, 2] - z) / d), p[:, 1]
        down = 1 - step(lo, hi - 0.02, y)
        r = np.hypot(p[:, 0], (p[:, 2] - z) / d)
        dd = r - np.interp(y, tt, ss) - amp * (crease(a * folds + 0.9 * np.sin(y * 7 + seed)) - 0.4) * (0.15 + 0.85 * down) - th  # solid: a thin skin falls apart with few triangles
        deep = r - np.interp(y, tt, ss) + 0.075
        dd = dd * 0.85
        rag = lo + hem * (0.5 + 0.5 * zig(a * points + seed) * (0.6 + 0.4 * np.sin(a * 3 + seed))) + skew * np.sin(a)
        dd = smax(smax(dd, (rag - y) * 0.75, 0.005), y - hi, 0.008)
        for h in holes:
            dd = smax(dd, -np.maximum(h(p), -deep), 0.005)
        if slit:
            q = np.abs((a - slit[0] + PI) % (2 * PI) - PI) * r
            dd = smax(dd, -np.maximum((q - slit[1] - (slit[2] - slit[1]) * down - 0.02 * zig(y * 38 + seed)) * 0.9, -deep), 0.006)
        return dd
    def shade(V):  # dark in the holes
        y = V[:, 1]
        r = np.hypot(V[:, 0], (V[:, 2] - z) / d)
        t = step(0.045, 0.068, np.interp(y, tt, ss) - r) if holes or slit else 0 * r
        c = col(V) if callable(col) else np.tile(rgb(col), (len(V), 1))
        return c + (rgb('#2a2233') - c) * (0.9 * t)[:, None]
    R = float(rs.max()) + amp + th + 0.02
    k.soft(joint, f, [-R, lo - 0.02 - abs(skew), z - R * d], [R, hi + 0.02, z + R * d], shade, want, cells, tag, under=lo + hem * 0.6)
    return f


def sleeves(k, col, reach=0.6, wide=1.25, long_=None, points=5, fat=1.1):
    """Sleeves that sit on the shoulder without corners that stick out. long_: how far down the forearm they reach, 0 to 1."""
    o = k.o
    at, ft = o['at'], o['ft']
    for kk, g in (('L', 1), ('R', -1)):
        a, e = k.arms[kk]
        k.S = [q for q in k.S if not (q.joint == 'arm' + kk and q.tag == 'big')]
        far = 1.0 if long_ is not None else reach + 0.08 * (g > 0)
        end = a[1] - o['al'] * far
        m = a + (e - a) * min(1, far + 0.1)
        base = join(0.05, ell(a + [-g * at * 0.3, 0.01, 0], at * A([1.4, 1.2, 1.32])), cone(a, m, at * fat, at * (wide if long_ is None else fat)))
        def f(p, base=base, end=end, e=e, a=a, g=g):
            b = np.arctan2(p[:, 0] - e[0], p[:, 2] - e[2])
            dd = base(p) - at * 0.1 * (crease(b * 3 + p[:, 1] * 20 + g) - 0.35) * (1 - step(a[1] - 0.08, a[1], p[:, 1]))
            return dd if long_ is not None else smax(dd, (end + at * 0.32 * zig(b * points + g) - p[:, 1]) * 0.7, 0.006)
        r = at * wide * 1.35 + 0.02
        c = col[kk] if isinstance(col, dict) else col
        k.soft('arm' + kk, f, [min(a[0], e[0]) - r, (e[1] - at * 1.3 if long_ is not None else end - at * 0.4), a[2] - r], [max(a[0], e[0]) + r, a[1] + at * 1.45, a[2] + r], c, 260 if long_ is not None else 380, 44, under=None if long_ is not None else end + 0.03, calm=(e if long_ is not None else a, at * 1.6))
        if long_ is not None:
            y1 = e[1] - o['fl'] * long_
            low = cone(e, [e[0], y1 - 0.03, e[2]], at * fat * 0.98, max(ft * 1.5, at * 1.05))
            def f2(p, low=low, y1=y1, e=e, g=g):
                b = np.arctan2(p[:, 0] - e[0], p[:, 2] - e[2])
                dd = low(p) - at * 0.13 * (crease(p[:, 1] * 80 + 1.3 * np.abs(b)) - 0.35) * (1 - step(e[1] - 0.05, e[1], p[:, 1]))
                return smax(dd, (y1 + 0.03 * zig(b * points + g) - p[:, 1]) * 0.7, 0.006)
            r = max(ft, at) * 1.9
            k.soft('fore' + kk, f2, [e[0] - r, y1 - 0.05, e[2] - r], [e[0] + r, e[1] + at * 1.3, e[2] + r], c, 190, 40, under=y1 + 0.03, calm=(e, at * 1.6))


def chunk(joint, c, r, col, seed=0, R=None):
    """A stone with flat sides."""
    r = A(np.broadcast_to(r, 3), float)
    rng = np.random.RandomState(seed)
    n = unit(rng.normal(size=(9, 3)))
    cut_ = 0.72 + 0.2 * rng.rand(9)
    f = ell([0, 0, 0], [1, 1, 1])
    def g(p):
        q = (p - A(c)) / r
        if R is not None:
            q = q @ R
        return smax(f(q), (q @ n.T - cut_).max(1), 0.04) * float(r.min())
    e = float(r.max()) * 1.1
    return Soft(joint, g, A(c) - e, A(c) + e, col, 60 + 260 * e, 22, '')


def seam(k, joint, g, y0, y1, wide, col):
    """A stripe down the outside of a sleeve, laid on the cloth."""
    f = [q for q in k.S if q.joint == joint and q.tag == 'big'][-1].f
    e = k.arms['L' if g > 0 else 'R'][1]
    x = np.linspace(0.3, 0, 151)
    pts = []
    for y in np.linspace(y0, y1, 5):
        d = f(np.stack([e[0] + g * (x - 0.05), 0 * x + y, 0 * x + e[2]], 1))
        pts.append([e[0] + g * (x[int(np.argmax(d < 0))] - 0.05), y, e[2], wide])
    k.tube(joint, pts, col, 0.6, 5)


def block(k, joint, c, top, low, col, R=None, rnd=0.012, want=90, cells=26, holes=()):
    """A box that gets narrower, with worn edges."""
    from blender_crowd import slab
    f = slab(c, top, low, rnd, R)
    for h in holes:
        f = cut(f, h, 0.006)
    e = float(np.linalg.norm(np.maximum(A(top), [low[0], 0, low[1]])))
    k.soft(joint, f, A(c) - e, A(c) + e, col, want, cells, '')
    return f


def shirt(k, want=760):
    o = k.o
    next(q for q in k.S if q.joint == 'body' and q.tag == 'big').want = want
    for i, q in enumerate(k.S):
        if q.joint == 'body' and q.tag == '' and getattr(q, 'want', 0) == 620:  # the ribs: only the bit behind each rip, so they can't poke out elsewhere
            spots = [(a, o['hip'] + (o['chest'] - o['hip']) * u, wa * 1.5, hh * 1.5) for a, u, wa, hh in o['rips']]
            def bits(p, f=q.f):
                m = np.full(len(p), 9.0)
                for a0, y, wa, hh in spots:
                    a = (np.arctan2(p[:, 0], p[:, 2]) - a0 + PI) % (2 * PI) - PI
                    m = np.minimum(m, (np.hypot(a / wa, (p[:, 1] - y) / hh) - 1) * hh * 0.8)
                return smax(f(p), m, 0.005)
            v = q.raw[0]
            k.S[i] = Soft('body', bits, v.min(0) - 0.03, v.max(0) + 0.03, q.col, 170 * len(spots), 62, '')
    return next(q for q in k.S if q.joint == 'body' and q.tag == 'big').f


def feather(k, joint, a, b, r, col, bend=(0, 0, 0)):
    """A tuft: thick at one end, a point at the other."""
    a, b = A(a, float), A(b, float)
    k.tube(joint, [[*a, r], [*((a + b) / 2 + A(bend)), r * 0.75], [*b, r * 0.08]], col, 0.8, 4)


def goggles(k, x, y, z, r, rim, glass, cracked=1, n=9):
    for g in (1, -1):
        c, R = k.U(g * x, y, z), rot(0, g * 0.22, 0) @ rot(PI / 2, 0, 0)
        h = k.h
        k.spin('head', [[0, -0.1 * h], [r * h, -0.12 * h], [r * 1.08 * h, 0.1 * h], [r * 0.95 * h, 0.17 * h], [r * 0.74 * h, 0.17 * h], [r * 0.7 * h, 0.1 * h]], rim, c, n, R=R, bevel=0.008)
        k.spin('head', [[r * 0.76 * h, 0.1 * h], [0, 0.1 * h]], glass, c, n, R=R, bevel=0)
        k.spin('head', [[r * 0.26 * h, 0.108 * h], [0, 0.108 * h]], INK, c + [-g * 0.02 * h, -0.01 * h, 0], 7, R=R, bevel=0)
        if g == cracked:
            for p, q in (((-0.5, 0.5), (0.1, 0.05)), ((0.1, 0.05), (0.55, -0.2)), ((0.1, 0.05), (-0.1, -0.6))):
                k.tube('head', [[*(c + R @ A([p[0] * r * h, 0.112 * h, p[1] * r * h])), 0.006], [*(c + R @ A([q[0] * r * h, 0.112 * h, q[1] * r * h])), 0.005]], INK, 0.6, 3)
    k.tube('head', [[*k.U(-x + r * 0.8, y, z + 0.08), 0.02], [*k.U(x - r * 0.8, y, z + 0.08), 0.02]], rim, 0.7, 4)


# ---------- the bomber: rockets strapped to a scorched jacket, a dented pot and a lit fuse ----------
def bomber(o, joints, S):
    k = Kit('bomber', o, joints, S)
    f = shirt(k)
    sleeves(k, worn(o['shirt'], 2, 0.5), 0.5, 1.2)
    for y, w in ((0.6, 0.032), (0.83, 0.028)):
        k.strip('body', f, [[a, y + 0.02 * math.sin(a * 2), w] for a in np.linspace(-PI, PI, 9)], 0.02, '#4a3226', 20, True)
    cols = ['#d9a527', '#3f9fb5', '#cfc4a8', '#b8322a', '#d9a527', '#3f9fb5']
    # no two the same: each its own length, tilt and nose
    for i, (a, y, r, l, lean) in enumerate(((0.32, 0.7, 0.082, 0.38, 0.12), (-0.42, 0.73, 0.095, 0.46, -0.16), (1.12, 0.68, 0.078, 0.32, 0.3), (-1.2, 0.72, 0.072, 0.4, -0.25))):
        p, R = k.spot(f, a, y, r * 0.8)
        R = R @ rot(0, 0, lean)
        k.spin('body', [[0, -l / 2], [r * 0.7, -l / 2], [r, -l / 2 + 0.03], [r, l / 2 - 0.02], [0, l / 2]], (lambda c, R=R, p=p, l=l: lambda V: np.where((np.abs(((V - p) @ R)[:, 1] * 9 % 1.4 - 0.7) < 0.22)[:, None], rgb('#e6dcc0') * 0.9, rgb(c) * 0.95))(cols[i]), p, 8, R=R, bevel=0.01)
        k.spin('body', [[r * 0.6, l / 2 - 0.01], [r * 1.25, l / 2], [r * 0.5, l / 2 + r * 1.3], [0, l / 2 + r * 2.0]], '#b8322a' if i != 3 else '#4a3d58', p, 7, R=R, bevel=0.006)
        q = p + R @ A([0, -l / 2, 0])
        k.tube('body', [[*q, 0.012], [*(q + R @ A([0.02, -0.06, 0.03])), 0.011], [*(q + R @ A([-0.03, -0.1, 0.05])), 0.009]], '#cfc4a8', 0.7, 4)
    # one that is far too big, on the back
    p, R = A([-0.03, 0.98, -0.45]), rot(-0.1, 0, 0.42)
    k.spin('body', [[0, -0.42], [0.1, -0.42], [0.135, -0.38], [0.135, 0.3], [0, 0.32]], (lambda V: np.where((np.floor(((V - p) @ R)[:, 1] * 6.5) % 2 == 0)[:, None], rgb('#b8322a'), rgb('#cfc4a8')) * (1 - 0.35 * (1 - step(-0.42, -0.2, ((V - p) @ R)[:, 1])))[:, None]), p, 10, R=R, bevel=0.012)
    k.spin('body', [[0.1, 0.29], [0.18, 0.31], [0.1, 0.5], [0, 0.66]], '#d9a527', p, 8, R=R, bevel=0.008)
    for i in range(4):
        Q = R @ rot(0, PI / 4 + i * PI / 2, 0)
        k.box('body', p + Q @ A([0.19, -0.35, 0]), [0.15, 0.2, 0.025], '#4a3d58', Q @ rot(0, 0, -0.45), 0.008)
    k.tube('body', [[*(p + R @ A([0, -0.42, 0])), 0.018], [*(p + R @ A([0.06, -0.56, -0.03])), 0.016], [*(p + R @ A([-0.05, -0.64, 0.02])), 0.013]], '#cfc4a8')
    # goggles and the pot
    goggles(k, 0.4, 0.1, 0.86, 0.36, '#6b4a34', '#f3dc7a')
    k.strip('head', next(q for q in k.S if q.joint == 'head').f, [[a, k.C[1] + 0.04 * k.h, 0.028] for a in np.linspace(0.55, 2 * PI - 0.55, 9)], 0.016, '#3f2c24', 14, z0=k.C[2])
    h, c = k.h, k.C
    at = c + [0, 0, -0.02]
    w = dents(at + [0, 0.3 * h, 0], (at[0] + 0.33, at[1] + 0.32, at[2] + 0.2, 0.17, 0.11), (at[0] - 0.36, at[1] + 0.2, at[2] - 0.05, 0.14, 0.07), (at[0] - 0.05, at[1] + 0.5, at[2] + 0.1, 0.17, 0.05))
    k.spin('head', [[1.0 * h, 0.27 * h], [1.17 * h, 0.27 * h], [1.17 * h, 0.35 * h], [1.08 * h, 0.4 * h], [1.08 * h, 0.7 * h], [1.06 * h, 0.95 * h], [0.98 * h, 1.18 * h], [0.6 * h, 1.24 * h], [0, 1.25 * h]], rusty('#4a5263', 3, 0.7), at, 22, R=rot(-0.12, 0, 0.1), warp=w, bevel=0.012)
    for g in (1, -1):
        y = 0.78 + 0.1 * g
        k.tube('head', [[*(at + rot(-0.12, 0, 0.1) @ A([g * u * h, (y - v * (g > 0)) * h, z * h])), 0.024] for u, v, z in ((0.98, 0, 0.24), (1.34, 0, 0.2), (1.34, 0.12, -0.2), (0.98, 0, -0.24))], '#2f2b38', 0.8, 5)
    k.tube('head', [[*k.U(0.02, 1.22, 0), 0.03], [*k.U(0.12, 1.45, 0.02), 0.026], [*k.U(-0.04, 1.65, 0.0), 0.024], [*k.U(0.16, 1.86, 0.03), 0.02]], '#cfc4a8', 1, 5)
    s = k.U(0.18, 1.93, 0.03)
    k.ball('head', s, 0.05, '#fff3a0', n=0.7)
    for i in range(7):
        a = i * 2 * PI / 7 + 0.3
        l = (0.2, 0.13, 0.17)[i % 3]
        d = A([math.sin(a), math.cos(a), 0.25 * math.sin(i * 2.2)])
        k.tube('head', [[*(s + d * 0.03), 0.026], [*(s + d * l), 0.002]], '#ff9a1f' if i % 2 else '#ffd23e', 0.6, 4)
    return k.S


# ---------- the dustman: a crushed bucket, a battered dustbin lid, a rake and torn reflecting bands ----------
def lid(o, joints, S):
    k = Kit('lid', o, joints, S)
    f = shirt(k, 1250)
    sleeves(k, worn(o['shirt'], 4, 0.45), 0.55, 1.2)
    band = lambda V: mix('#c9d63a', '#e9eee6', (np.abs(np.sin(V[:, 1] * 52)) < 0.35)[:, None].astype(float)) * 0.92
    for g in (1, -1):
        k.strip('body', f, [[g * 0.55, 1.05, 0.05], [g * 0.5, 0.9, 0.05], [g * 0.62, 0.72, 0.048], [g * 0.7, 0.6, 0.03]], 0.018, '#c9d63a', 8)
    k.strip('body', f, [[a, 0.79 + 0.035 * math.sin(a), 0.05] for a in np.linspace(-1.25, 2.1, 7)], 0.022, band, 16)
    k.strip('body', f, [[a, 0.79 + 0.035 * math.sin(a), 0.05] for a in np.linspace(2.5, 2 * PI - 1.7, 5)], 0.022, band, 8)
    h = k.h
    at, T = k.C + [0, 0, -0.01], rot(-0.1, 0, -0.13)
    w = dents(at + [0, 0.35 * h, 0], (at[0] - 0.3, at[1] + 0.4, at[2] + 0.22, 0.17, 0.13), (at[0] + 0.35, at[1] + 0.25, at[2] + 0.05, 0.13, 0.07), (at[0] + 0.1, at[1] + 0.52, at[2], 0.2, 0.06))
    k.spin('head', [[1.02 * h, 0.27 * h], [1.22 * h, 0.27 * h], [1.23 * h, 0.35 * h], [1.13 * h, 0.4 * h], [1.09 * h, 0.66 * h], [1.13 * h, 0.7 * h], [1.08 * h, 0.76 * h], [1.03 * h, 1.05 * h], [0.99 * h, 1.4 * h], [0.93 * h, 1.45 * h], [0.9 * h, 1.36 * h], [0, 1.36 * h]], rusty('#cf9428', 1, 0.9), at, 24, R=T, warp=w, bevel=0.008)
    k.tube('head', [[*k.U(-1.16, 0.5, 0.1), 0.016], [*k.U(-0.95, 0.1, 0.85), 0.016], [*k.U(-0.1, 0.36, 1.32), 0.016], [*k.U(0.9, 0.62, 0.95), 0.016], [*k.U(1.18, 0.55, 0.1), 0.016]], '#8f959c', 0.8, 4)
    # yesterday's fish hangs over the edge
    a, b = k.U(0.55, 1.46, 0.35), k.U(1.35, 0.95, 0.5)
    k.tube('head', [[*a, 0.02], [*((a + b) / 2 + [0.02, 0.07, 0]), 0.018], [*b, 0.014]], BONE, 0.8, 4)
    for t in (0.45, 0.62, 0.79):
        m = a + (b - a) * t + [0, 0.08 * math.sin(t * PI), 0]
        k.tube('head', [[*(m + [-0.055, -0.065, 0]), 0.008], [*m, 0.013], [*(m + [0.06, 0.07, 0]), 0.008]], BONE, 0.6, 4)
    k.tube('head', [[*(b + [-0.01, 0.01, 0]), 0.05], [*(b + [0.04, -0.05, 0]), 0.042], [*(b + [0.075, -0.095, 0]), 0.012]], BONE, 0.8, 5)
    # the lid of the bin: rings, ribs, a bent rim with a bite out of it
    c = A([0.2, 0.36, 0.02])
    def bent(V):
        V = A(V, float).copy()
        q = V - c
        a, r = np.arctan2(q[:, 0], q[:, 2]), np.hypot(q[:, 0], q[:, 2])
        out = step(0.35, 0.62, r)
        V[:, 1] += out * (0.035 * np.sin(a * 2 + 0.7) + 0.035 * np.exp(-((a - 1.9) / 0.3) ** 2) - 0.05 * np.exp(-((a + 0.7) / 0.35) ** 2))
        V[:, [0, 2]] -= q[:, [0, 2]] * (out * (0.17 * np.exp(-((a - 1.9) / 0.22) ** 2) + 0.12 * np.exp(-((a + 0.7) / 0.2) ** 2)))[:, None]
        V[:, 1] -= 0.012 * (r < 0.5) * (r > 0.2) * np.maximum(0, np.cos(a * 8)) ** 3
        return V
    pts = [[0, 0.1], [0.17, 0.095], [0.21, 0.04], [0.3, 0.035], [0.33, 0.075], [0.38, 0.075], [0.41, 0.03], [0.53, 0.02], [0.6, 0.055], [0.635, 0.055], [0.655, 0.02], [0.66, -0.035], [0.61, -0.045], [0.55, -0.01], [0.42, -0.02], [0.4, -0.05], [0.2, -0.075], [0.18, -0.1], [0, -0.105]]
    k.spin('lid', pts[::-1], rusty(TIN, 5, 0.95), c, 28, warp=bent, bevel=0.004)
    k.tube('lid', [[*(c + [-0.14, -0.08, 0]), 0.03], [*(c + [-0.11, -0.19, 0]), 0.032], [*(c + [0.11, -0.19, 0]), 0.032], [*(c + [0.14, -0.08, 0]), 0.03]], '#3d3546', 0.8, 5)
    rake(k)
    return k.S


def rake(k):
    x, y = k.arms['R'][1][0], k.wy - 0.1
    k.tube('foreR', [[x, y, -0.28, 0.028], [x + 0.012, y + 0.01, 0.05, 0.03], [x, y, 0.46, 0.026]], '#7a5436', 0.8, 6)
    k.box('foreR', [x, y, 0.48], [0.36, 0.05, 0.05], rusty('#8c2f26', 2), rot(0, 0, 0.08), 0.01)
    for i in range(5):
        u = (i - 2) * 0.078
        if i != 3:
            k.tube('foreR', [[x + u, y + u * 0.08, 0.49, 0.017], [x + u, y - 0.03, 0.58, 0.015], [x + u * 1.05, y - 0.14, 0.6, 0.004]], '#a9a48f', 0.6, 4)


# ---------- the mole: a long snout, a miner's helmet, claws like spades, a pickaxe on the back ----------
def mole(o, joints, S):
    k = Kit('mole', o, joints, S)
    f, h = shirt(k), k.h
    fur = o['skin']
    # the snout grows out of the face
    head = next(q for q in k.S if q.joint == 'head')
    old, oldc = head.f, head.col
    snout = path([[*k.U(0, -0.12, 0.5), h * 0.5], [*k.U(0, -0.2, 1.1), h * 0.34], [*k.U(0, -0.22, 1.62), h * 0.17]])
    mouth = lambda p: np.maximum(ell(k.U(0, -0.62, 1.1), h * A([0.5, 0.2, 0.62]))(p), -9)
    def face(p):
        q = (p - k.C) / h
        d = smin(old(p), snout(p), h * 0.14)
        d = cut(lambda _: d, mouth, h * 0.04)(p)
        return d - 0.012 * crease(q[:, 1] * 26 + np.abs(q[:, 0]) * 9 + q[:, 2] * 12) * (1 - step(1.2, 1.4, q[:, 2]))
    def face_c(V):
        q = (V - k.C) / h
        out = oldc(V)
        out = out + (rgb('#b59a94') - out) * (0.85 * step(1.05, 1.5, q[:, 2]))[:, None]
        return out + (rgb('#3a1626') - out) * (0.95 * (1 - step(0.0, 0.05, mouth(V) / h)))[:, None]
    k.S = [q for q in k.S if q is not head]
    k.S.append(Soft('head', face, k.U(-1.4, -1.08, -1.1), k.U(1.4, 1.02, 1.85), face_c, 1150, 76, 'big'))
    for i in range(6):  # a nose with feelers
        a = i / 6 * 2 * PI + 0.3
        p = k.U(0, -0.22, 1.74)
        d = A([math.cos(a), math.sin(a), 0.35])
        k.tube('head', [[*p, h * 0.09], [*(p + d * h * 0.2), h * 0.045]], '#b8617a', 0.6, 5)
    for g in (1, -1):
        k.tube('head', [[*k.U(g * 0.1, -0.42, 1.36), 0.034], [*k.U(g * 0.09, -0.62, 1.42), 0.03], [*k.U(g * 0.07, -0.86, 1.4), 0.008]], '#d9c48a', 0.8, 5)
        for y, u in ((-0.18, 0.12), (-0.28, -0.1)):
            k.tube('head', [[*k.U(g * 0.2, y, 1.35), 0.008], [*k.U(g * 0.75, y + u, 1.3), 0.006], [*k.U(g * 1.0, y + u * 0.4 - 0.1, 1.15), 0.003]], INK, 0.5, 3)
        for i, (y, z) in enumerate(((-0.2, 0.3), (-0.45, 0.2), (-0.66, 0.3))):
            feather(k, 'head', k.U(g * 0.7, y, z), k.U(g * (1.12 - i * 0.12), y - 0.32, z - 0.2), h * 0.16, dim(fur, 0.8))
    goggles(k, 0.34, 0.2, 0.8, 0.27, '#39323f', '#bfe7d8', cracked=-1, n=8)
    # helmet: a ridge, a chipped brim, a lamp in a cage
    c = k.C + [0, 0, -0.03]
    w = dents(c + [0, 0.3 * h, 0], (c[0] - 0.28, c[1] + 0.33, c[2] + 0.15, 0.15, 0.09), (c[0] + 0.3, c[1] + 0.3, c[2] - 0.2, 0.15, 0.06))
    k.spin('head', [[1.02 * h, 0.4 * h], [1.32 * h, 0.36 * h], [1.33 * h, 0.42 * h], [1.1 * h, 0.52 * h], [1.03 * h, 0.8 * h], [0.86 * h, 1.12 * h], [0.5 * h, 1.3 * h], [0, 1.33 * h]], rusty('#2c7f70', 6, 0.55), c, 20, (0.95, 1, 1.08), rot(-0.12, 0, 0.05), w, 0.01)
    k.tube('head', [[*k.U(0, 0.62, 1.04), 0.03], [*k.U(0, 1.1, 0.72), 0.036], [*k.U(0, 1.36, -0.05), 0.038], [*k.U(0, 1.15, -0.8), 0.036], [*k.U(0, 0.66, -1.12), 0.03]], '#1f5c52', 0.9, 4)
    L, R = k.U(0, 0.86, 1.12), rot(PI / 2 - 0.25)
    k.spin('head', [[0, -0.07], [0.085, -0.07], [0.115, 0.05], [0.1, 0.06], [0.085, 0.045]], '#3a3a44', L, 9, R=R, bevel=0.006)
    k.spin('head', [[0.09, 0.045], [0, 0.055]], '#fff0a0', L, 9, R=R, bevel=0)
    for u in (-0.04, 0.04):
        k.tube('head', [[*(L + R @ A([u, 0.066, -0.1])), 0.008], [*(L + R @ A([u, 0.075, 0.1])), 0.008]], '#3a3a44', 0.5, 4)
    k.tube('head', [[*k.U(0.12, 0.8, 1.0), 0.014], [*k.U(0.8, 0.78, 0.75), 0.014], [*k.U(1.12, 0.55, -0.2), 0.014]], INK, 0.7, 4)
    # dungarees: one strap is torn off and hangs down
    cloth = '#7a4a30'
    k.strip('body', f, [[0, 0.5, 0.2], [0, 0.62, 0.18], [0, 0.78, 0.15]], 0.024, worn(cloth, 1, 0.4), 6)
    k.strip('body', f, [[0.02, 0.6, 0.085], [0.02, 0.7, 0.08]], 0.045, dim(cloth, 0.75), 3)
    k.strip('body', f, [[0.3, 0.76, 0.034], [0.5, 0.92, 0.036], [1.1, 0.99, 0.036]], 0.03, cloth, 8)
    p = onto(f, A([-0.32]), A([0.77]))[0]
    k.tube('body', [[*(p + [0, 0, 0.02]), 0.02], [*(p + [-0.08, -0.05, 0.09]), 0.022], [*(p + [-0.1, -0.2, 0.05]), 0.022], [*(p + [-0.13, -0.26, 0.07]), 0.008]], cloth, 0.7, 4)
    k.disc('body', f, 0.3, 0.77, 0.036, 0.05, '#a9853a', n=7)
    # pickaxe
    p, R = A([0.02, 0.86, -0.42]), rot(-0.12, 0, -0.6)
    k.tube('body', [[*(p + R @ A([0, -0.5, 0])), 0.032], [*(p + R @ A([0.01, 0.1, 0])), 0.03], [*(p + R @ A([0, 0.56, 0])), 0.034]], '#76512f', 0.8, 6)
    k.tube('body', [[*(p + R @ A([-0.42, 0.33, 0])), 0.006], [*(p + R @ A([-0.22, 0.46, 0])), 0.036], [*(p + R @ A([0, 0.51, 0])), 0.055], [*(p + R @ A([0.22, 0.46, 0])), 0.036], [*(p + R @ A([0.42, 0.32, 0])), 0.006]], rusty('#6b737d', 2), 0.9, 5)
    # claws like spades
    for kk, g in (('L', 1), ('R', -1)):
        x, n = k.arms[kk][1][0], o['hand']
        for i in (-1, 0, 1):
            z = 0.02 + i * n * 0.62
            k.tube('fore' + kk, [[x + g * 0.01, k.wy - n * 0.95, z, 0.04], [x + g * n * 0.2, k.wy - n * 1.6, z + i * n * 0.18 + 0.02, 0.042], [x - g * n * 0.25, k.wy - n * 2.35, z + i * n * 0.2 + n * 0.25, 0.005]], '#d9c9a0', 0.8, 5)
    # the heap: cracked earth, stones and roots
    earth = join(0.05, *[ell([math.sin(a) * r, 0.0, math.cos(a) * r], [q, q * t, q]) for a, r, q, t in ((0.3, 0.33, 0.27, 0.8), (1.5, 0.36, 0.23, 1.15), (2.6, 0.34, 0.27, 0.75), (3.8, 0.35, 0.24, 1.2), (5.0, 0.36, 0.25, 0.85), (5.75, 0.33, 0.2, 1.25), (0, 0, 0.42, 0.9))])
    def heap(p):
        a = np.arctan2(p[:, 0], p[:, 2])
        d = earth(p) + 0.03 * crease(a * 11 + 3 * np.sin(p[:, 1] * 14)) * step(0.0, 0.06, p[:, 1]) - 0.025 * zig(p[:, 0] * 24 + 2) * zig(p[:, 2] * 22) * zig(p[:, 1] * 25)
        return smax(d, -0.005 - p[:, 1], 0.01)
    def soil(V):
        a = np.arctan2(V[:, 0], V[:, 2])
        t = crease(a * 11 + 3 * np.sin(V[:, 1] * 14))
        return mix('#86604a', '#3f2c28', step(0.45, 0.9, t)[:, None]) * (0.75 + 0.3 * step(0.0, 0.25, V[:, 1]))[:, None]
    k.S = [q for q in k.S if q.joint != 'mound']
    k.soft('mound', heap, [-0.66, -0.02, -0.66], [0.66, 0.5, 0.66], soil, 900, 64)
    for i, (a, r, q) in enumerate(((0.75, 0.55, 0.1), (2.2, 0.56, 0.12), (4.4, 0.56, 0.1), (5.6, 0.5, 0.075), (-0.15, 0.6, 0.065))):
        k.S.append(chunk('mound', [math.sin(a) * r, q * 0.55, math.cos(a) * r], [q, q * 0.8, q * 0.95], worn('#8d8580', i, 0.3), i + 3))
    for a, u in ((1.15, 0.12), (3.3, -0.1), (5.3, 0.1)):
        s, c_ = math.sin(a), math.cos(a)
        k.tube('mound', [[s * 0.45, 0.12, c_ * 0.45, 0.02], [s * 0.6 + u * 0.4, 0.27, c_ * 0.6, 0.015], [s * 0.7 + u, 0.24, c_ * 0.7 + u, 0.004]], '#5f4636', 0.7, 4)
    return k.S


# ---------- the coach: an open tracksuit, a bent cap, a whistle and a cracked megaphone ----------
def coach(o, joints, S):
    k = Kit('coach', o, joints, S)
    f, h = shirt(k), k.h
    red, white = o['shirt'], '#cfc9ba'
    sleeves(k, worn(red, 3), long_=0.45)
    for kk, g in (('L', 1), ('R', -1)):  # stripes down the sleeves
        a, e = k.arms[kk]
        seam(k, 'arm' + kk, g, a[1] - 0.05, a[1] - o['al'] * 0.85, 0.024, white)
        seam(k, 'fore' + kk, g, e[1] - 0.03, e[1] - o['fl'] * 0.36, 0.022, white)
    # the front hangs open over a dirty vest
    vest = Soft('body', lambda p: np.maximum(f(p) - 0.006, np.abs(p[:, 0]) - 0.075 - 0.05 * step(0.7, 1.05, p[:, 1]) - 0.01 * zig(p[:, 1] * 40)), [-0.2, 0.58, 0.05], [0.2, 1.1, 0.5], worn('#b9b39c', 5, 0.4), 150, 40, '')
    k.S.append(vest)
    for g in (1, -1):
        k.strip('body', f, [[g * 0.26, 0.56, 0.03], [g * 0.3, 0.8, 0.034], [g * 0.5, 1.0, 0.045], [g * 0.75, 1.1, 0.04]], 0.035, dim(red, 0.8), 8)
        k.strip('body', f, [[g * 1.35, 0.56, 0.045], [g * 1.4, 0.75, 0.045], [g * 1.45, 0.95, 0.04]], 0.012, white, 5)
    # a big number that is coming off
    for x in (-0.045, 0.045):
        k.strip('body', f, [[PI + x * 3.2, 0.72, 0.028], [PI + x * 3.4, 0.95, 0.03]], 0.016, white, 4)
    # whistle on a cord
    a, b = onto(f, A([0.55]), A([1.08]))[0], onto(f, A([-0.55]), A([1.08]))[0]
    w = onto(f, A([0.05]), A([0.84]))[0] + [0, 0, 0.045]
    for p in (a, b):
        k.tube('body', [[*p, 0.013], [*((p + w) / 2 + [0, 0, 0.05]), 0.013], [*(w + [0, 0.05, 0]), 0.012]], '#d9a527', 0.6, 4)
    k.spin('body', [[0, -0.032], [0.06, -0.032], [0.06, 0.032], [0, 0.032]], '#9aa1a8', w, 9, R=rot(0, 0, PI / 2), bevel=0.008)
    k.box('body', w + [0, 0.035, 0.07], [0.055, 0.045, 0.12], '#9aa1a8', rot(-0.15), 0.01)
    # cap with six panels, pushed back, a long bent peak
    c = k.C + [0, 0, -0.03]
    navy = '#33466f'
    R = rot(-0.16, 0, 0.09)
    def panels(V):
        q = (V - c) @ R
        a = np.arctan2(q[:, 0], q[:, 2])
        return worn(navy, 2, 0.3)(V) * (1 - 0.5 * step(0.9, 0.97, np.abs(np.cos(a * 3))))[:, None]
    wp = dents(c + [0, 0.4 * h, 0], (c[0] - 0.22, c[1] + 0.42, c[2] + 0.1, 0.16, 0.08))
    k.spin('head', [[1.0 * h, 0.3 * h], [1.08 * h, 0.32 * h], [1.08 * h, 0.55 * h], [1.0 * h, 0.85 * h], [0.72 * h, 1.12 * h], [0.3 * h, 1.24 * h], [0, 1.25 * h]], panels, c, 22, R=R, warp=wp, bevel=0.008)
    def peak(p):
        q = ((p - c) @ R) / h
        d = np.hypot(q[:, 0] / 0.92, (q[:, 2] - 0.72) / 1.05) - 1
        y = q[:, 1] - 0.36 + 0.24 * q[:, 0] ** 2 + 0.16 * np.maximum(0, q[:, 2] - 1) + 0.05 * q[:, 0]
        d = np.maximum(np.maximum(d * 0.8, 0.8 - q[:, 2]), -(np.hypot(q[:, 0] - 0.7, q[:, 2] - 1.55) - 0.16))
        return smax(d * h, (np.abs(y) - 0.045) * h, 0.008)
    k.soft('head', peak, c + h * A([-1.1, -0.1, 0.6]), c + h * A([1.1, 0.75, 2.0]), worn('#c99a2c', 4, 0.35), 220, 50, '')
    k.box('head', c + R @ A([0, 0.72 * h, 1.05 * h]), [0.13, 0.13, 0.03], white, R @ rot(-0.35, 0, 0.1), 0.008)
    k.spin('head', [[0, -0.02], [0.045, -0.02], [0, 0.03]], '#c99a2c', c + R @ A([0, 1.26 * h, 0]), 6, R=R, bevel=0)
    # megaphone: eight sides, a dent, tape
    x, y = k.arms['R'][1][0], k.wy - 0.12
    p = A([x, y, 0.12])
    wm = dents(p + [0, 0, 0.3], (x - 0.16, y + 0.1, 0.52, 0.13, 0.07), (x + 0.12, y - 0.12, 0.4, 0.1, 0.04))
    def tape(V):
        z = V[:, 2]
        return np.where(((z > 0.3) & (z < 0.36))[:, None], rgb('#5a5560'), np.where((z > 0.52)[:, None], rgb(white), worn('#c99a2c', 7, 0.35)(V)))
    k.spin('foreR', [[0.055, -0.1], [0.075, -0.08], [0.075, 0.06], [0.11, 0.2], [0.17, 0.34], [0.27, 0.46], [0.29, 0.46], [0.28, 0.49], [0.23, 0.47], [0.1, 0.25], [0, 0.2]], lambda V: np.where((np.hypot(V[:, 0] - x, V[:, 1] - y) < 0.2 * step(0.28, 0.6, V[:, 2]) + 0.02 * (V[:, 2] > 0.35))[:, None], rgb('#2a2330'), tape(V)), p, 16, R=rot(PI / 2), warp=wm, bevel=0.006)
    k.box('foreR', p + [0, 0.02, -0.04], [0.15, 0.17, 0.12], '#8f2f28', None, 0.02)
    return k.S


# ---------- the one in the long coat: tails, a high collar, half a pair of glasses, and somebody inside ----------
def trench(o, joints, S):
    k = Kit('trench', o, joints, S)
    f, h = shirt(k), k.h
    coat = o['shirt']
    sleeves(k, worn(coat, 6, 0.35), long_=0.62)
    tails = drape(k, 'body', [0.17, 0.4, 0.62, 0.86], [0.45, 0.4, 0.345, 0.315], 0.86, worn(coat, 6, 0.35, (0.17, 0.5), 0.5), 0.13, 7, 0.045, 0.014, 6, [ripped(2.2, 0.38, 0.22, 0.1, 1), ripped(-1.75, 0.33, 0.2, 0.09, 2)], (0.0, 0.03, 0.12), 760, 74, 8)
    dark = B.turned([0.3, 0.42, 0.66, 0.82], [0.27, 0.31, 0.29, 0.25], 0.86)
    k.soft('body', dark, [-0.33, 0.28, -0.3], [0.33, 0.84, 0.3], '#1f1828', 150, 30)
    # whoever that is, they look out
    for g in (1, -1):
        p = A([g * 0.065 + 0.01, 0.55 + 0.012 * g, 0.275])
        k.ball('body', p, [0.046, 0.032, 0.03], '#ffe14a', rot(0, 0, g * 0.3), 0.8)
        k.ball('body', p + [0, 0, 0.024], [0.012, 0.024, 0.01], INK, n=0.5)
        for i in range(3):
            y = 0.4 + i * 0.045
            k.tube('body', [[g * 0.13, y + 0.01, 0.31, 0.02], [g * 0.17, y + 0.015, 0.385, 0.022], [g * 0.215, y - 0.02, 0.37, 0.006]], '#6f9a4c', 0.6, 4)
    # belt with a loose end, collar like two wings, flaps
    k.strip('body', f, [[a, 0.82 + 0.015 * math.sin(a * 2), 0.038] for a in np.linspace(-PI, PI, 9)], 0.034, '#5c3d26', 20, True)
    p, R = k.spot(f, 0.12, 0.82, 0.035)
    for q, s in (((0, 0.05), (0.14, 0.022, 0.03)), ((0, -0.05), (0.14, 0.022, 0.03)), ((0.06, 0), (0.022, 0.12, 0.03)), ((-0.06, 0), (0.022, 0.12, 0.03))):
        k.box('body', p + R @ A([*q, 0]), s, '#b08a35', R, 0.006)
    k.tube('body', [[*(p + [-0.08, 0, 0.0]), 0.02], [*(p + [-0.15, -0.1, 0.04]), 0.026], [*(p + [-0.13, -0.25, 0.05]), 0.024], [*(p + [-0.17, -0.31, 0.06]), 0.006]], '#5c3d26', 0.8, 4)
    dk = dim(coat, 0.78)
    for g in (1, -1):
        k.strip('body', f, [[g * 0.12, 0.9, 0.03], [g * 0.36, 1.08, 0.085], [g * 0.62, 1.27, 0.1]], 0.028, dk, 8)
        for y in (0.94, 1.1):
            k.disc('body', f, g * 0.45, y - 0.02, 0.03, 0.035, '#3f2a1c', n=7)
    def collar(p):
        a = np.arctan2(p[:, 0], p[:, 2] - 0.02)
        r = np.hypot(p[:, 0], p[:, 2] - 0.02)
        y = p[:, 1]
        t = (y - 1.33) / 0.3
        d = np.abs(r - 0.2 - 0.12 * np.clip(t, 0, 1.2)) - 0.013
        up_ = 1.44 + 0.2 * step(0.25, 0.9, np.abs(a)) - 0.03 * step(1.3, 3, np.abs(a)) + 0.025 * zig(a * 7 + 1)
        return smax(smax(smax(d * 0.9, y - up_, 0.006), 1.3 - y, 0.01), (0.42 - np.abs(a)) * r, 0.006)
    k.soft('body', collar, [-0.38, 1.29, -0.36], [0.38, 1.7, 0.4], worn(dk, 3, 0.3), 330, 54)
    # hat: a pinched crown, a brim with a bite
    c, R = k.C + [0, 0.02, 0], rot(0.1, 0, -0.09)
    brown = '#5f4129'
    def brim(p):
        q = ((p - c) @ R) / h
        a, r = np.arctan2(q[:, 0], q[:, 2]), np.hypot(q[:, 0], q[:, 2] / 1.05)
        rim = 1.62 + 0.05 * np.sin(a * 5) + 0.05 * zig(a * 9) * step(1.2, 2.4, np.abs(a))
        y = q[:, 1] - 0.46 - 0.24 * np.abs(np.sin(a)) ** 2 * step(0.9, 1.7, r) + 0.18 * np.maximum(0, np.cos(a)) * step(1.0, 1.7, r)
        d = smax((r - rim) * 0.9, np.abs(y) - 0.062, 0.03)
        return smax(d, -(np.hypot((a - 1.0) * 1.4, r - 1.72) - 0.22), 0.01) * h
    k.soft('head', brim, c + h * A([-1.85, 0.0, -1.85]), c + h * A([1.85, 1.0, 1.85]), worn(brown, 2, 0.3), 460, 72)
    def pinch(V):
        q = (V - c) @ R / h
        t = step(0.75, 1.35, q[:, 1])
        q[:, 0] *= 1 - 0.36 * t * step(-0.5, 0.75, q[:, 2])
        q[:, 1] -= 0.26 * t * np.exp(-(q[:, 0] / 0.2) ** 2)
        return (q * h) @ R.T + c
    k.spin('head', [[1.0 * h, 0.42 * h], [1.05 * h, 0.5 * h], [1.05 * h, 0.66 * h], [0.98 * h, 0.8 * h], [0.94 * h, 1.1 * h], [0.86 * h, 1.36 * h], [0.6 * h, 1.45 * h], [0.25 * h, 1.45 * h], [0, 1.45 * h]], lambda V: np.where((((V - c) @ R)[:, 1] < 0.7 * h)[:, None], rgb('#8f2a26'), worn(brown, 2, 0.3)(V)), c, 22, R=R, warp=pinch, bevel=0.008)
    # one glass is gone, and what is behind it glows
    for g in (1, -1):
        p, Q = k.U(g * 0.37, 0.1, 0.94), rot(0, g * 0.3, g * 0.08)
        if g > 0:
            k.box('head', p, [0.21, 0.145, 0.035], '#17121f', Q, 0.02)
            k.tube('head', [[*(p + Q @ A([-0.06, 0.03, 0.022])), 0.006], [*(p + Q @ A([0.0, 0.0, 0.022])), 0.007], [*(p + Q @ A([0.05, -0.05, 0.022])), 0.005]], '#8f8aa0', 0.5, 3)
        else:
            for q, s in (((0, 0.066), (0.21, 0.02, 0.03)), ((0, -0.066), (0.21, 0.018, 0.03)), ((0.1, 0), (0.018, 0.14, 0.03)), ((-0.1, 0), (0.018, 0.14, 0.03))):
                k.box('head', p + Q @ A([*q, 0]), s, '#17121f', Q, 0.005)
            k.ball('head', k.U(-0.37, 0.09, 0.8), [0.075, 0.055, 0.06], '#ffe14a', rot(0, 0, 0.3), 0.8)
            k.ball('head', k.U(-0.36, 0.08, 0.97), [0.016, 0.028, 0.012], INK, n=0.6)
        k.tube('head', [[*k.U(g * 0.66, 0.14, 0.86), 0.013], [*k.U(g * 0.98, 0.14, 0.1), 0.012]], '#17121f', 0.6, 4)
        # a moustache that droops
        k.tube('head', [[*k.U(g * 0.02, -0.27, 1.02), 0.035], [*k.U(g * 0.26, -0.3, 1.02), 0.048], [*k.U(g * 0.5, -0.46, 0.92), 0.034], [*k.U(g * 0.56, -0.82, 0.86), 0.005]], '#35251b', 0.9, 5)
    k.box('head', k.U(0, 0.15, 1.0), [0.09, 0.025, 0.03], '#17121f', None, 0.006)
    return k.S


# ---------- the nurse: a torn uniform, bandages that came loose, a first aid case ----------
def heart(k, joint, p, r, col, R=None, d=0.4):
    p, R = A(p, float), np.eye(3) if R is None else R
    for g in (1, -1):
        k.tube(joint, [[g * r * 0.55, r * 0.15, 0, r * 0.68], [g * r * 0.42, -r * 0.45, 0, r * 0.6], [0, -r * 1.35, 0, r * 0.08]], col, 0.7, 5, p, R, (1, 1, d))


def nurse(o, joints, S):
    k = Kit('nurse', o, joints, S)
    f, h = shirt(k, 1150), k.h
    cloth, pink, gauze = o['shirt'], '#c4567f', '#ddd3b8'
    sleeves(k, worn(cloth, 3, 0.35), 0.5, 1.2)
    drape(k, 'body', [0.33, 0.5, 0.66], [0.4, 0.34, 0.28], 0.88, worn(cloth, 3, 0.35, (0.33, 0.55), 0.5), 0.13, 8, 0.04, 0.013, 7, [ripped(-0.7, 0.45, 0.2, 0.07, 1)], (1.0, 0.01, 0.05), 440, 64, 9)
    # a stained apron, only a pocket and one strap are left of it
    k.strip('body', f, [[0.02, 0.62, 0.17], [0.0, 0.78, 0.15], [-0.02, 0.96, 0.12]], 0.02, worn(pink, 2, 0.4), 6)
    k.strip('body', f, [[-0.3, 0.94, 0.03], [-0.55, 1.05, 0.03]], 0.026, pink, 4)
    k.strip('body', f, [[a, 0.625 + 0.012 * math.sin(a * 3), 0.034] for a in np.linspace(-PI, PI, 9)], 0.028, dim(pink, 0.8), 18, True)
    p, R = k.spot(f, 0.0, 0.82, 0.035)
    heart(k, 'body', p, 0.062, '#e6ddc8', R @ rot(0, 0, 0.15))
    # stethoscope
    a, b, m = (onto(f, A([t]), A([y]))[0] for t, y in ((0.75, 1.07), (-0.75, 1.07), (0.35, 0.8)))
    k.tube('body', [[*a, 0.016], [*(m + [0.03, 0.12, 0.04]), 0.016], [*(m + [0.0, 0, 0.05]), 0.016]], '#35303f', 0.7, 5)
    k.tube('body', [[*b, 0.016], [*((b + m) / 2 + [0, -0.05, 0.09]), 0.016], [*(m + [0, 0.05, 0.05]), 0.016]], '#35303f', 0.7, 5)
    k.spin('body', [[0, -0.02], [0.05, -0.02], [0.055, 0.01], [0.03, 0.025], [0, 0.025]], '#9aa1a8', m + [0, -0.03, 0.06], 9, R=rot(PI / 2 - 0.1), bevel=0.005)
    # hair in sharp strands around a folded cap
    violet = '#5d3270'
    for g in (1, -1):
        for x, z, y1, z1, r in ((0.86, 0.5, -0.62, 0.62, 0.2), (1.0, 0.1, -0.85, 0.12, 0.24), (0.9, -0.4, -0.75, -0.6, 0.25)):
            feather(k, 'head', k.U(g * x, 0.35, z), k.U(g * (x + 0.12), y1 - 0.1 * (g > 0), z1), h * r, violet, (g * 0.05, 0, 0))
    c, R = k.C, rot(-0.12, 0, 0.1)
    def cap(p):
        q = ((p - c) @ R) / h
        a = np.arctan2(q[:, 0], q[:, 2])
        t = (q[:, 1] - 0.62) / 0.7
        r = np.hypot(q[:, 0], (q[:, 2] - 0.05) / 0.72)
        tall = 0.74 + 0.5 * step(1.5, 0.35, np.abs(a)) - 0.09 * step(0.25, 0.0, np.abs(a)) + 0.012 * zig(a * 9)
        d = np.abs(r - 0.86 - 0.26 * t) - 0.075 - 0.02 * crease(a * 7)
        return smax(smax(d, q[:, 1] - tall, 0.02), 0.5 + 0.1 * np.abs(q[:, 2]) - q[:, 1], 0.02) * h * 0.9
    k.soft('head', cap, c + h * A([-1.4, 0.2, -1.1]), c + h * A([1.4, 1.6, 1.2]), worn('#ddd9cc', 4, 0.3), 380, 56)
    p = onto(cap, A([0.0]), A([c[1] + 0.9 * h]), c[2])[0]
    heart(k, 'head', p + [0, 0.02, 0.0], 0.062, '#b8322a', R @ rot(-0.35))
    # bandages: around the head over one cheek, around an arm, with ends that hang
    face = next(q for q in k.S if q.joint == 'head').f
    k.strip('head', face, [[-1.7, c[1] + 0.3 * h, 0.04], [-1.0, c[1] - 0.12 * h, 0.042], [-0.62, c[1] - 0.24 * h, 0.036]], 0.018, gauze, 7, z0=c[2])
    for kk, g, ys_ in (('L', 1, (0.25, 0.42, 0.6)), ('R', -1, (0.3,))):
        a, e = k.arms[kk]
        for i, u in enumerate(ys_):
            k.ring('fore' + kk, [e[0] + g * 0.004, e[1] - o['fl'] * u, e[2]], o['ft'] * (1.1 - u * 0.25), 0.024, worn(gauze, i, 0.3), rot(PI / 2 + 0.25 * (-1) ** i, 0.2, 0))
        q = A([e[0] + g * 0.08, e[1] - o['fl'] * ys_[-1], e[2]])
        k.tube('fore' + kk, [[*q, 0.018], [*(q + [g * 0.05, -0.1, -0.04]), 0.02], [*(q + [g * 0.02, -0.2, -0.08]), 0.018], [*(q + [g * 0.06, -0.27, -0.06]), 0.005]], gauze, 0.6, 4)
    # a roll of plaster and the case
    x, y = k.arms['L'][1][0], k.wy - 0.13
    k.spin('foreL', [[0.07, -0.07], [0.17, -0.075], [0.175, 0.065], [0.07, 0.07]], lambda V: np.where((np.hypot(V[:, 1] - y, V[:, 2] - 0.05) < 0.1)[:, None], rgb('#8f5a6a'), rgb('#c9a27c')), [x, y, 0.05], 12, R=rot(0, 0, PI / 2), bevel=0.01)
    k.tube('foreL', [[x, y - 0.12, 0.18, 0.03], [x + 0.01, y - 0.22, 0.24, 0.034], [x, y - 0.31, 0.2, 0.01]], '#c9a27c', 0.7, 4)
    x = k.arms['R'][1][0]
    y = k.wy - 0.25
    block(k, 'foreR', [x, y, 0.03], [0.1, 0.115, 0.17], [0.115, 0.185], worn('#a62f2a', 5, 0.35), rot(0.05, 0, 0.04), 0.015, 150)
    for z in (-0.1, 0.16):
        k.box('foreR', [x, y + 0.02, z], [0.225, 0.25, 0.025], '#6d1f22', None, 0.008)
    k.tube('foreR', [[x, y + 0.1, -0.06, 0.016], [x, y + 0.19, -0.04, 0.02], [x, y + 0.19, 0.1, 0.02], [x, y + 0.1, 0.12, 0.016]], '#2f2838', 0.8, 5)
    heart(k, 'foreR', [x, y + 0.015, 0.225], 0.05, '#e6ddc8')
    heart(k, 'foreR', [x - 0.12, y + 0.015, 0.03], 0.055, '#e6ddc8', rot(0, -PI / 2, 0))
    return k.S


# ---------- the old lady: bent double, a shawl in shreds, needles in her bun ----------
def gran(o, joints, S):
    k = Kit('gran', o, joints, S)
    f, h = shirt(k), k.h
    plum, wool, grey = o['pants'], '#8f7fa6', '#b9b4c0'
    next(q for q in k.S if q.joint == 'body' and q.tag == 'big').want = 420  # under the shawl
    sleeves(k, worn(o['shirt'], 1, 0.35), long_=0.3)
    drape(k, 'body', [0.1, 0.3, 0.48, 0.63], [0.42, 0.36, 0.305, 0.262], 0.9, (lambda V: worn(plum, 2, 0.35, (0.1, 0.4), 0.5)(V) * (0.86 + 0.28 * (np.sin(np.arctan2(V[:, 0], V[:, 2]) * 10) > 0.55))[:, None]), 0.12, 8, 0.045, 0.014, 7, [ripped(0.75, 0.28, 0.24, 0.08, 1), ripped(-2.4, 0.33, 0.24, 0.09, 2)], None, 500, 70, 4)
    drape(k, 'body', [0.06, 0.2, 0.34], [0.37, 0.33, 0.3], 0.9, worn('#c9c1ad', 1, 0.3, (0.06, 0.2), 0.3), 0.09, 6, 0.03, 0.011, 10, (), None, 200, 60, 2)
    # shawl: a triangle over the shoulders, with a fringe, tied in front
    def shawl(p):
        a, y = np.arctan2(p[:, 0], p[:, 2] + 0.03), p[:, 1]
        low = 0.8 - 0.1 * step(1.6, 3.1, np.abs(a)) + 0.07 * step(0.9, 0.2, np.abs(a)) + 0.05 * zig(a * 14)
        d = f(p) - 0.05 - 0.022 * crease(a * 7 + y * 10)
        return smax(smax(smax(d, (low - y) * 0.6, 0.006), y - 1.03 - 0.02 * np.abs(np.sin(a)), 0.01), (0.09 - np.abs(p[:, 0]) + 0.5 * (0.9 - y)) * step(0, 0.05, p[:, 2]) - 1e-3 - 9 * (p[:, 2] <= 0), 0.006)
    knit = lambda V: worn(wool, 3, 0.25)(V) * (0.8 + 0.3 * (np.sin(V[:, 1] * 60 + np.abs(np.sin(np.arctan2(V[:, 0], V[:, 2]) * 9)) * 3) > 0))[:, None]
    k.soft('body', shawl, [-0.5, 0.62, -0.52], [0.5, 1.12, 0.5], knit, 620, 66)
    p = onto(f, A([0.0]), A([0.84]))[0] + [0, 0, 0.05]
    k.box('body', p, [0.1, 0.09, 0.07], dim(wool, 0.8), rot(0, 0, 0.5), 0.02)
    for g in (1, -1):
        k.tube('body', [[*p, 0.03], [*(p + [g * 0.06, -0.09, 0.03]), 0.036], [*(p + [g * 0.1, -0.23, 0.02]), 0.012]], wool, 0.7, 4)
    k.strip('body', f, [[a, 0.62, 0.028] for a in np.linspace(-PI, PI, 9)], 0.03, '#4a2d42', 18, True)
    # hair: thin strands pulled into a knot, two needles through it
    b = k.U(0, 1.12, -0.42)
    def bun(p):
        q = (p - b) / h
        a = np.arctan2(q[:, 0], q[:, 1])
        return (np.linalg.norm(q / [1.05, 0.95, 0.9], axis=1) - 0.46 - 0.05 * crease(a * 6 + q[:, 2] * 12)) * h * 0.85
    k.soft('head', bun, b - h * 0.62, b + h * 0.62, lambda V: rgb(grey) * (0.7 + 0.35 * crease(np.arctan2((V - b)[:, 0], (V - b)[:, 1]) * 6 + (V - b)[:, 2] / h * 12))[:, None], 240, 40)
    for g in (1, -1):
        d = unit(A([g * 0.85, 0.5, 0.1]))
        k.tube('head', [[*(b - d * h * 1.0), 0.004], [*(b - d * h * 0.7), 0.017], [*(b + d * h * 0.95), 0.017]], '#a8466e' if g > 0 else '#3f8f94', 0.6, 5)
        k.ball('head', b + d * h * 1.0, 0.036, '#a8466e' if g > 0 else '#3f8f94', n=0.6)
        feather(k, 'head', k.U(g * 0.85, 0.3, 0.45), k.U(g * 1.08, -0.6, 0.6), h * 0.13, grey, (g * 0.04, 0, 0))
        feather(k, 'head', k.U(g * 0.9, 0.2, 0.0), k.U(g * 1.2, -0.5, -0.1), h * 0.15, dim(grey, 0.85), (g * 0.05, 0, 0))
        feather(k, 'head', k.U(g * 0.3, 1.0, 0.1), k.U(g * 0.62, 1.3, 0.35), h * 0.08, grey, (0, 0.03, 0))
        # glasses with corners, crooked
        c, R = k.U(g * 0.42, 0.1 + 0.04 * g, 1.02), rot(0, g * 0.25, 0.08) @ rot(PI / 2)
        k.spin('head', [[0.27 * h, -0.02], [0.35 * h, -0.02], [0.35 * h, 0.02], [0.27 * h, 0.02], [0.27 * h, -0.02]], '#a9853a', c, 8, R=R, bevel=0)
        k.tube('head', [[*k.U(g * 0.76, 0.14, 0.94), 0.013], [*k.U(g * 1.02, 0.1, 0.0), 0.012]], '#a9853a', 0.6, 4)
    c, R = k.U(-0.42, 0.06, 1.05), rot(0, -0.25, 0.08)
    for a, b_ in (((-0.09, 0.06), (0.0, 0.0)), ((0.0, 0.0), (0.09, 0.02)), ((0.0, 0.0), (0.02, -0.09))):
        k.tube('head', [[*(c + R @ A([*a, 0.0])), 0.005], [*(c + R @ A([*b_, 0.0])), 0.005]], '#e8e4da', 0.5, 3)
    k.tube('head', [[*k.U(-0.1, 0.1, 1.06), 0.014], [*k.U(0, 0.18, 1.12), 0.014], [*k.U(0.1, 0.16, 1.06), 0.014]], '#a9853a', 0.6, 4)
    # rolling pin with a crack, and a handbag that snaps
    x, y = k.arms['R'][1][0], k.wy - 0.12
    k.spin('foreR', [[0, -0.36], [0.035, -0.35], [0.045, -0.26], [0.03, -0.22], [0.085, -0.21], [0.092, 0.0], [0.085, 0.21], [0.03, 0.22], [0.045, 0.26], [0.035, 0.35], [0, 0.36]], worn('#a87a4c', 2, 0.45, size=17), [x, y, 0.1], 10, R=rot(PI / 2, 0, 0.0), warp=dents([x, y, 0.1], (x + 0.07, y + 0.05, 0.22, 0.07, 0.03)), bevel=0.006)
    x, y = k.arms['L'][1][0], k.wy - 0.27
    block(k, 'foreL', [x, y, 0.02], [0.05, 0.09, 0.12], [0.085, 0.18], worn('#8c2f2a', 3, 0.35), None, 0.015, 150)
    for g in (1, -1):
        k.box('foreL', [x + g * 0.03, y + 0.095, 0.02], [0.022, 0.035, 0.27], '#a9853a', rot(0, 0, g * -0.5), 0.006)
    for i in range(4):
        k.tube('foreL', [[x + 0.02 * (-1) ** i, y + 0.1, -0.08 + i * 0.065, 0.016], [x, y + 0.145, -0.08 + i * 0.065, 0.003]], BONE, 0.5, 4)
    k.tube('foreL', [[x, y + 0.08, -0.1, 0.014], [x, y + 0.2, -0.05, 0.016], [x, y + 0.2, 0.09, 0.016], [x, y + 0.08, 0.14, 0.014]], '#4f1d22', 0.7, 5)
    return k.S


# ---------- the cook: a crushed tower of a hat, a stained jacket, an apron in strips, a pie ----------
def cook(o, joints, S):
    k = Kit('cook', o, joints, S)
    f, h = shirt(k), k.h
    white = o['shirt']
    stain = lambda V: worn(white, 4, 0.0)(V) * np.where((np.sin(V[:, 0] * 14 + 1) * np.sin(V[:, 1] * 12 + 2) * np.sin(V[:, 2] * 9 + 1) > 0.3)[:, None], A([0.86, 0.72, 0.45]), 1.0)
    sleeves(k, worn(white, 5, 0.25), long_=0.32)
    drape(k, 'body', [0.24, 0.42, 0.6, 0.7], [0.47, 0.455, 0.43, 0.41], 0.9, lambda V: stain(V) * A([0.8, 0.86, 0.95]) * (1 - 0.4 * (1 - step(0.24, 0.45, V[:, 1])))[:, None], 0.15, 7, 0.035, 0.014, 6, [ripped(0.5, 0.42, 0.17, 0.08, 3)], (PI, 0.16, 0.32), 700, 70, 5)
    k.strip('body', f, [[a, 0.67, 0.03] for a in np.linspace(-PI, PI, 9)], 0.04, '#5a6070', 18, True)
    # the flap of the jacket, with buttons: one is missing, one hangs by a thread
    k.strip('body', f, [[-0.3, 0.74, 0.02], [-0.3, 0.9, 0.022], [-0.2, 1.04, 0.022]], 0.026, dim(white, 0.75), 6)
    for g in (1, -1):
        for i, y in enumerate((0.76, 0.88, 1.0)):
            if (g, i) != (1, 0):
                k.disc('body', f, g * 0.22, y, 0.034, 0.03, '#8f2a26', n=7)
    # neckerchief: folds, a knot, two ends
    red = '#a62f2a'
    def scarf(p):
        q = p - [0, 1.125, 0.05]
        a = np.arctan2(q[:, 0], q[:, 2])
        r = np.hypot(q[:, 0], q[:, 2])
        d = np.hypot((r - 0.2) * 0.8, q[:, 1] + 0.12 * np.maximum(0, q[:, 2])) - 0.05
        return d - 0.018 * crease(a * 8 + q[:, 1] * 50)
    k.soft('body', scarf, [-0.32, 1.0, -0.26], [0.32, 1.24, 0.36], worn(red, 2, 0.3), 280, 46)
    p = A([0.0, 1.05, 0.33])
    k.box('body', p, [0.09, 0.08, 0.07], dim(red, 0.8), rot(0, 0, 0.4), 0.02)
    for g, l in ((1, 0.21), (-1, 0.15)):
        k.tube('body', [[*p, 0.026], [*(p + [g * 0.05, -l * 0.5, 0.05]), 0.042], [*(p + [g * 0.09, -l, 0.05]), 0.006]], red, 0.7, 4)
    # the hat: a band, a pleated tower that leans, and a crushed top
    c, R = k.C + [0, 0, -0.03], rot(-0.1, 0, 0.1)
    T = c + R @ A([0.1 * h, 1.55 * h, -0.05 * h])
    puff = join(h * 0.14, *[ell(T + h * A([math.sin(a) * r, y, math.cos(a) * r]), h * A([q, q * 0.72, q])) for a, r, y, q in ((0.2, 0.55, 0.12, 0.5), (1.4, 0.62, -0.05, 0.52), (2.5, 0.55, 0.16, 0.48), (3.7, 0.6, 0.0, 0.52), (4.9, 0.66, 0.2, 0.5))], ell(T, h * A([0.75, 0.42, 0.75])))
    def tower(p):
        q = (p - c) @ R / h
        a = np.arctan2(q[:, 0], q[:, 2])
        lean = np.clip(q[:, 1] - 0.5, 0, 1.2) * 0.09
        r = np.hypot(q[:, 0] - lean, q[:, 2])
        wall = smax((r - 0.99 - 0.1 * np.clip(q[:, 1] - 0.5, 0, 1)) * h, (np.abs(q[:, 1] - 0.95) - 0.6) * h, 0.02)
        v = (p - T) / h
        d = smin(wall, puff(p), h * 0.06)
        return d - 0.03 * h * 1.6 * (crease(a * 12 + 0.8 * np.sin(q[:, 1] * 5)) - 0.4) * step(0.55, 0.7, q[:, 1]) + 0.05 * h * np.exp(-((np.hypot(v[:, 0] + 0.2, v[:, 2] - 0.3)) / 0.35) ** 2) * step(0.1, 0.3, v[:, 1])
    def hat_c(V):
        q = (V - c) @ R / h
        a = np.arctan2(q[:, 0], q[:, 2])
        s = 1 - 0.3 * step(0.25, 0.0, crease(a * 12 + 0.8 * np.sin(q[:, 1] * 5))) * step(0.55, 0.7, q[:, 1])
        return stain(V) * s[:, None]
    k.soft('head', tower, c + h * A([-1.45, 0.25, -1.45]), c + h * A([1.65, 2.6, 1.45]), hat_c, 720, 76)
    k.spin('head', [[0.98 * h, 0.3 * h], [1.07 * h, 0.3 * h], [1.08 * h, 0.52 * h], [0.98 * h, 0.54 * h]], worn(red, 3, 0.35), c, 18, R=R, bevel=0.008)
    # a moustache in three strands a side
    for g in (1, -1):
        for y, x1, y1, r in ((-0.25, 0.86, -0.02, 0.05), (-0.29, 0.8, -0.32, 0.046), (-0.32, 0.6, -0.55, 0.036)):
            k.tube('head', [[*k.U(g * 0.02, -0.24, 1.04), 0.034], [*k.U(g * 0.36, y - 0.04, 1.02), r], [*k.U(g * x1, y1, 0.86), 0.005]], '#33241a', 0.8, 5)
    # the pie: a crust with a wavy edge, cream in peaks, a bite missing
    x, y = k.arms['R'][1][0] - 0.05, k.wy - 0.17
    p = A([x, y, 0.1])
    def crust(q_):
        q = q_ - p
        a, r = np.arctan2(q[:, 0], q[:, 2]), np.hypot(q[:, 0], q[:, 2])
        d = smax(r - 0.19 - 0.06 * np.clip((q[:, 1] + 0.05) / 0.1, 0, 1) - 0.012 * crease(a * 12), np.abs(q[:, 1]) - 0.05, 0.01)
        return d
    k.soft('foreR', crust, p - [0.3, 0.07, 0.3], p + [0.3, 0.07, 0.3], worn('#a87436', 2, 0.4, size=20), 210, 46)
    def cream(q_):
        q = q_ - p
        a, r = np.arctan2(q[:, 0], q[:, 2]), np.hypot(q[:, 0], q[:, 2])
        top = 0.05 + 0.09 * np.clip(1 - (r / 0.21) ** 2, 0, 1) + 0.03 * (zig(a * 7 + r * 30)) * step(0.02, 0.1, r)
        d = np.maximum((q[:, 1] - top) * 0.6, np.maximum(r - 0.205 - 0.02 * zig(a * 7), -q[:, 1]))
        return d
    k.soft('foreR', cream, p + [-0.25, 0.0, -0.25], p + [0.25, 0.2, 0.25], '#ddd2b4', 260, 46)
    k.S.append(chunk('foreR', p + [0.01, 0.17, 0], 0.05, '#8f1f2a', 3))
    # a ladle
    x = k.arms['L'][1][0]
    y = k.wy - 0.12
    k.tube('foreL', [[x, y + 0.02, -0.2, 0.016], [x, y, 0.1, 0.02], [x, y - 0.02, 0.38, 0.018]], '#6b737d', 0.8, 5)
    k.spin('foreL', [[0, -0.06], [0.07, -0.05], [0.1, 0.0], [0.105, 0.04], [0.09, 0.04], [0.07, -0.01], [0, -0.03]], rusty(TIN, 4), [x, y - 0.04, 0.46], 11, R=rot(0.2), bevel=0)
    return k.S


ALL = lambda q: True
DROP = {n: ALL for n in 'bomber lid mole coach trench nurse gran cook'.split()}
MORE = dict(bomber=bomber, lid=lid, mole=mole, coach=coach, trench=trench, nurse=nurse, gran=gran, cook=cook)
TUNE = {
    'bomber': dict(rips=[[2.4, 0.55, 0.4, 0.1]], bone='L', knee='R', tris=5000, headSize=0.74),
    'lid': dict(rips=[[-0.95, 0.42, 0.42, 0.09], [2.6, 0.42, 0.3, 0.08]], nose='hook', hunch=0.05),
    'mole': dict(skin='#7c707c', rips=[[-1.0, 0.42, 0.35, 0.08], [2.8, 0.35, 0.35, 0.1]], bone='', hunch=0.16, lean=0.12, noScar=True, headSize=0.76, tris=5000),
    'coach': dict(rips=[[-1.0, 0.4, 0.4, 0.1]], bone='R', knee='L', nose='stub'),
    'trench': dict(rips=[], bone='', leg=1.24, lean=0.07, nose='hook', headSize=0.76, tris=5000),
    'nurse': dict(rips=[[1.05, 0.45, 0.36, 0.1], [-2.6, 0.6, 0.36, 0.1]], bone='', nose='hole', noScar=True, tris=4650),
    'gran': dict(eyes=[[-0.42, 0.07, 0.76, 0.21], [0.42, 0.09, 0.76, 0.24]], rips=[], hunch=0.22, lean=0.2, bone='R', nose='hook', tris=4550, collar=False, noScar=True,
                 hair={'c': '#b9b4c0', 'f': 0.55, 's': 0.12, 'b': -0.72, 'r': 1.13, 'comb': 0.03, 'tris': 480, 'wave': [0.05, 9]}),
    'cook': dict(rips=[[-0.95, 0.62, 0.36, 0.09], [2.5, 0.6, 0.4, 0.11]], bone='', gaunt=0.5, noScar=False, collar=False, tris=4750),
}
