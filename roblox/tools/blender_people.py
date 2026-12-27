# The zombies and the bosses, made in Blender. tools/blender-models.py calls build() for every name in tools/people.json,
# which tools/export-models.js writes from the numbers in tools/rigs.js.
#   1. a body is modelled as a soft field (like metaballs, but with exact shapes): head, clothes, arms, hands, legs, shoes
#   2. the field becomes a fine skin, what nobody can see is cut away, and Blender's decimate brings it down to the budget
#   3. hats, tools and patches keep the sizes of rigs.js, but get round edges, thickness, and bend around the body
# Everything is in metres, y up, looking at +z.
import json, math, os, re, sys
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
FILE = os.path.join(HERE, 'people.json')
SCALE = 2.9
BOSS = set('foreman tyreking frost ringmaster dj captain queen professor mayor gong purl suds'.split())
INK, BONE, MOUTH = '#2c1a33', '#fff3d6', '#4a1228'
A = np.array


def names():
    return set(json.load(open(FILE))) if os.path.exists(FILE) else set()


# ---------- colours ----------
def rgb(c):
    return A([int(c[i:i + 2], 16) for i in (1, 3, 5)], float) if isinstance(c, str) else np.asarray(c, float)


def dim(c, f):
    return rgb(c) * f


def mix(a, b, t):
    return rgb(a) + (rgb(b) - rgb(a)) * t


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------- soft fields: distance to a surface, negative inside ----------
def ell(c, r, rot=None):
    c, r = A(c, float), A(np.broadcast_to(r, 3), float)
    def f(p):
        q = p - c
        if rot is not None:
            q = q @ rot
        a, b = np.linalg.norm(q / r, axis=1), np.linalg.norm(q / (r * r), axis=1)
        return a * (a - 1) / np.maximum(b, 1e-6)
    return f


def cone(a, b, ra, rb):
    a, b = A(a, float), A(b, float)
    ab = b - a
    L = max(ab @ ab, 1e-9)
    def f(p):
        t = np.clip((p - a) @ ab / L, 0, 1)
        return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)
    return f


def path(points):
    """A bent limb: [x, y, z, radius] and so on."""
    parts = [cone(p[:3], q[:3], p[3], q[3]) for p, q in zip(points, points[1:])]
    return lambda p: np.min([g(p) for g in parts], 0)


def turned(ys, rs, d, z=0):
    """Turned on a lathe around y, with a smooth outline; d squeezes it from front to back."""
    ys, rs = A(ys, float), A(rs, float)
    ts = np.linspace(ys[0], ys[-1], 60)
    s = smooth(ys, rs, ts)
    slope = np.gradient(s, ts)
    def f(p):
        r = np.hypot(p[:, 0], (p[:, 2] - z) / d)
        y = p[:, 1]
        g = np.interp(y, ts, slope)
        side = (r - np.interp(y, ts, s)) / np.sqrt(1 + np.minimum(g * g, 6)) * (0.5 + 0.5 * min(1, d))
        return smax(side, np.maximum(ys[0] - y, y - ys[-1]), 0.05)
    return f


def smooth(x, y, t):
    """A smooth line through points that never overshoots."""
    h, d = np.diff(x), np.diff(y) / np.diff(x)
    m = np.zeros(len(x))
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(x) - 1):
        m[i] = 0 if d[i - 1] * d[i] <= 0 else 2 / (1 / d[i - 1] + 1 / d[i])
    k = np.clip(np.searchsorted(x, t) - 1, 0, len(h) - 1)
    s = (t - x[k]) / h[k]
    return y[k] * (1 + 2 * s) * (1 - s) ** 2 + h[k] * m[k] * s * (1 - s) ** 2 + y[k + 1] * s * s * (3 - 2 * s) + h[k] * m[k + 1] * s * s * (s - 1)


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k / 4


def smax(a, b, k):
    return -smin(-a, -b, k)


def join(k, *fs):
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            d = smin(d, g(p), k)
        return d
    return f


def cut(f, g, k=0.012):
    return lambda p: smax(f(p), -g(p), k)


def nets(f, lo, hi, h):
    """The skin of a field, as triangles (surface nets)."""
    lo, hi = A(lo, float) - h * 1.5, A(hi, float) + h * 1.5
    n = np.ceil((hi - lo) / h).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * h for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
    D = np.concatenate([f(G[i:i + 60000]) for i in range(0, len(G), 60000)]).reshape(n)
    S = D < 0
    m = n - 1
    total, count = np.zeros((*m, 3)), np.zeros(m)
    at = lambda a, o: a[o[0]:o[0] + m[0], o[1]:o[1] + m[1], o[2]:o[2] + m[2]]
    for d in range(3):
        for u in (0, 1):
            for v in (0, 1):
                o = [0, 0, 0]
                o[(d + 1) % 3], o[(d + 2) % 3] = u, v
                e = list(o)
                e[d] = 1
                a, b = at(D, o), at(D, e)
                w = (a < 0) != (b < 0)
                t = np.where(w, a / np.where(w, a - b, 1), 0)
                for q in range(3):
                    total[..., q] += w * (t if q == d else o[q])
                count += w
    use = count > 0
    idx = -np.ones(m, int)
    idx[use] = np.arange(use.sum())
    cell = np.stack(np.nonzero(use), -1)
    V = lo + (cell + total[use] / count[use][:, None]) * h
    T = []
    for d in range(3):
        u, v = (d + 1) % 3, (d + 2) % 3
        a = np.take(S, range(n[d] - 1), d)
        b = np.take(S, range(1, n[d]), d)
        q = np.stack(np.nonzero(a != b), -1)
        q = q[(q[:, u] > 0) & (q[:, v] > 0) & (q[:, u] < m[u]) & (q[:, v] < m[v])]
        c = []
        for du, dv in ((1, 1), (0, 1), (0, 0), (1, 0)):
            r = q.copy()
            r[:, u] -= du
            r[:, v] -= dv
            c.append(idx[r[:, 0], r[:, 1], r[:, 2]])
        c = np.stack(c, 1)
        out = a[q[:, 0], q[:, 1], q[:, 2]]
        c = np.where(out[:, None], c, c[:, ::-1])
        T += [c[:, [0, 1, 2]], c[:, [0, 2, 3]]]
    return V, np.concatenate(T)


def slope(f, V, e=0.002):
    g = np.stack([f(V + A(o) * e) - f(V - A(o) * e) for o in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1) / (2 * e)
    return g


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def fewer(V, T, want):
    """Blender's decimate."""
    if len(T) <= want or len(T) < 8:
        return V, T
    m = bpy.data.meshes.new('m')
    m.from_pydata(V.tolist(), [], T.tolist())
    o = bpy.data.objects.new('o', m)
    bpy.context.scene.collection.objects.link(o)
    d = o.modifiers.new('d', 'DECIMATE')
    d.ratio = want / len(T)
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    e.calc_loop_triangles()
    V2, T2 = np.zeros(len(e.vertices) * 3), np.zeros(len(e.loop_triangles) * 3, np.int32)
    e.vertices.foreach_get('co', V2)
    e.loop_triangles.foreach_get('vertices', T2)
    bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.meshes.remove(m)
    return V2.reshape(-1, 3), T2.reshape(-1, 3).astype(int)


# ---------- shapes ----------
class Soft:
    """A shape from a field. want: triangles at detail 1."""
    def __init__(s, joint, f, lo, hi, col, want, cells=40, tag=''):
        s.joint, s.f, s.col, s.want, s.tag = joint, f, col, want, tag
        lo, hi = A(lo, float), A(hi, float)
        s.raw = nets(f, lo, hi, float(np.max(hi - lo)) / cells)
        s.turn = None
        s.under = s.calm = None
        s.part = 1.0  # how much of it can be seen

    def mesh(s, D):
        V, T = fewer(*s.raw, max(16, int(s.want * D * D / s.part)))
        g = slope(s.f, V)
        q = np.maximum((g * g).sum(1), 0.2)
        V = V - np.clip(s.f(V) / q, -0.02, 0.02)[:, None] * g
        N = unit(slope(s.f, V, 0.005))
        C = np.array(np.broadcast_to(s.col(V) if callable(s.col) else rgb(s.col), (len(V), 3)))
        if s.under:  # the inside of a sleeve is dark
            C[(N[:, 1] < -0.75) & (V[:, 1] < s.under)] *= 0.5
        return V, N, T, C

    def draft(s):
        return s.raw


class Hard:
    """A shape from numbers: make(detail) gives points, normals, triangles."""
    def __init__(s, joint, make, col, tag=''):
        s.joint, s.make, s.col, s.tag, s.calm = joint, make, col, tag, None

    def mesh(s, D):
        V, N, T = s.make(D)
        C = np.array(np.broadcast_to(s.col(V) if callable(s.col) else rgb(s.col), (len(V), 3)))
        return V, unit(N), T, C

    def draft(s):
        V, _, T = s.make(1)
        return V, T


def sides(D, r, k=8.0, lo=6, hi=30):
    if r > 0.07:
        lo = max(lo, 9)
    return int(np.clip(round(D * k * math.sqrt(max(r, 1e-4) / 0.1)), lo, hi))


def rings(P, N, closed=True):
    """Points in rows and columns, joined into triangles."""
    r, c = P.shape[:2]
    V, NN = P.reshape(-1, 3), N.reshape(-1, 3)
    T = []
    for i in range(r - 1):
        for j in range(c if closed else c - 1):
            a, b, d, e = i * c + j, i * c + (j + 1) % c, (i + 1) * c + j, (i + 1) * c + (j + 1) % c
            T += [(a, d, b), (b, d, e)]
    T = A(T)
    x, y, z = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    n = np.cross(y - x, z - x)
    ok = np.linalg.norm(n, axis=1) > 1e-9
    flip = (n * (NN[T[:, 0]] + NN[T[:, 1]] + NN[T[:, 2]])).sum(1) < 0
    T[flip] = T[flip][:, ::-1]
    return V, NN, T[ok]


def turn_profile(prof, n, flute=None):
    """[radius, height, normal out, normal up] rows around y."""
    a = np.arange(n) / n * 2 * math.pi
    P, N = [], []
    for r, y, nr, ny in prof:
        P.append(np.stack([np.sin(a) * r, np.full(n, y), np.cos(a) * r], 1))
        N.append(np.stack([np.sin(a) * nr, np.full(n, ny), np.cos(a) * nr], 1))
    return rings(A(P), A(N))


def soften(pts, bevel=0.02, close=False):
    """Corners of an outline become small rounds. Gives [radius, height, normal out, normal up]."""
    pts = [A(p, float) for p in pts]
    seg = [q - p for p, q in zip(pts, pts[1:])]
    L = [max(np.linalg.norm(s), 1e-9) for s in seg]
    nor = [A([s[1], -s[0]]) / l for s, l in zip(seg, L)]
    out = [(*pts[0], *nor[0])]
    for i in range(1, len(pts) - 1):
        ang = math.acos(np.clip(nor[i - 1] @ nor[i], -1, 1))
        if ang > 0.55:
            b = min(bevel, L[i - 1] * 0.4, L[i] * 0.4)
            out.append((*(pts[i] - seg[i - 1] / L[i - 1] * b), *nor[i - 1]))
            out.append((*(pts[i] + seg[i] / L[i] * b), *nor[i]))
        else:
            out.append((*pts[i], *unit(nor[i - 1] + nor[i])))
    out.append((*pts[-1], *nor[-1]))
    return out


def lathe(pts, D, seg, flute=0):
    pts = [list(p) for p in pts]
    big = max(p[0] for p in pts)
    # cloth and tin have thickness: an open edge turns inwards
    lip = min(0.03, big * 0.12)
    if pts[0][0] > 0.03:
        pts = [[pts[0][0] - lip, pts[0][1] + (0.004 if pts[1][1] >= pts[0][1] else 0)]] + pts
    if pts[-1][0] > 0.03:
        pts = pts + [[pts[-1][0] - lip, pts[-1][1] - 0.004]]
    # long gentle parts get a point in the middle
    more = [pts[0]]
    for i in range(1, len(pts)):
        if D > 0.75 and 1 < i < len(pts) - 1:
            a, b, c, d = (A(pts[k]) for k in (i - 2, i - 1, i, i + 1))
            u, v, w = unit(b - a), unit(c - b), unit(d - c)
            if np.linalg.norm(c - b) > 0.09 and 0.12 < math.acos(np.clip(u @ v, -1, 1)) + math.acos(np.clip(v @ w, -1, 1)) and u @ v > 0.8 and v @ w > 0.8:
                more.append(list((-a + 9 * b + 9 * c - d) / 16))
        more.append(pts[i])
    prof = soften(more, 0.022 if big > 0.2 else big * 0.1)
    n = sides(D, big, 9.5 if big > 0.28 else 8.5, 7, 34)
    V, N, T = turn_profile(prof, n)
    if flute:  # folds that open towards the lower edge
        k = 7 if big < 0.45 else 9
        lo, hi = min(p[1] for p in pts), max(p[1] for p in pts)
        a = np.arctan2(V[:, 0], V[:, 2])
        w = flute * (1 - step(lo, lo + (hi - lo) * 0.85, V[:, 1]))
        g = np.cos(a * k + 0.6 * np.sin(a * 2))
        r = np.maximum(np.hypot(V[:, 0], V[:, 2]), 1e-6)
        V = V * np.stack([1 + w * g / r, np.ones(len(V)), 1 + w * g / r], 1)
        s = w * k * np.sin(a * k + 0.6 * np.sin(a * 2)) / r
        N = N + np.stack([np.cos(a), 0 * a, -np.sin(a)], 1) * s[:, None]
    return V, N, T


def ball(r, D, sc=(1, 1, 1)):
    big = r * max(sc)
    n = sides(D, big, 8.5, 6, 24)
    m = max(4, round(n * 0.55))
    t = np.linspace(0, math.pi, m + 1)
    return turn_profile([(math.sin(a) * r, -math.cos(a) * r, math.sin(a), -math.cos(a)) for a in t], n)


def torus(R, t, D, arc=2 * math.pi, sc=1):
    full = arc > 6.28
    n = max(7, int(round(sides(D, R * sc, 10.5, 13 if R * sc > 0.1 else 9, 34) * (1 if full else arc / 6.283 + 0.1))))
    m = min(9, sides(D, min(0.069, t * 1.4), 7, 5, 9))
    a = np.linspace(0, arc, n, endpoint=False) if full else np.linspace(0, arc, n)
    b = np.arange(m) / m * 2 * math.pi
    N = np.stack([np.cos(a)[:, None] * np.cos(b), np.sin(a)[:, None] * np.cos(b), np.tile(np.sin(b), (n, 1))], -1)
    P = np.stack([np.cos(a), np.sin(a), 0 * a], 1)[:, None] * R + N * t
    if full:
        P, N = np.concatenate([P, P[:1]]), np.concatenate([N, N[:1]])
    else:
        P = np.concatenate([P[:1] * 0 + P[0].mean(0), P, P[:1] * 0 + P[-1].mean(0)])
        N = np.concatenate([N[:1], N, N[-1:]])
    return rings(P, N)


def tube(points, D, k=1.0, lo=5):
    """A smooth bent rod with round ends through [x, y, z, radius]."""
    p = A(points, float)
    if len(p) > 2:
        out = []
        for i in range(len(p) - 1):
            a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, len(p) - 1)]
            for t in ((0, 0.5) if D > 0.7 else (0,)):
                out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        p = A(out + [p[-1]])
    q, r = p[:, :3], np.maximum(p[:, 3], 0.001)
    n = sides(D, r.max(), 9 * k, lo, 14)
    d = unit(np.gradient(q, axis=0))
    ref = A([0, 0, 1.0]) if abs(d[0][2]) < 0.8 else A([1.0, 0, 0])
    P, N = [], []
    a = np.arange(n) / n * 2 * math.pi
    def ring(c, rad, t, tip=0):
        nonlocal ref
        u = unit(np.cross(t, ref))
        v = np.cross(u, t)
        ref = v if abs(v @ v) > 0.1 else ref
        o = np.cos(a)[:, None] * u + np.sin(a)[:, None] * v
        P.append(c + o * rad), N.append(unit(o * (1 - abs(tip)) + t * tip))
    ring(q[0] - d[0] * r[0], 1e-5, d[0], -0.999), ring(q[0] - d[0] * r[0] * 0.6, r[0] * 0.75, d[0], -0.55)
    for c, rad, t in zip(q, r, d):
        ring(c, rad, t)
    ring(q[-1] + d[-1] * r[-1] * 0.6, r[-1] * 0.75, d[-1], 0.55), ring(q[-1] + d[-1] * r[-1], 1e-5, d[-1], 0.999)
    return rings(A(P), A(N))


def rod(r, l, D):
    return tube([[0, -l / 2, 0, r], [0, l / 2, 0, r]], D)


def boxy(w, h, d, D, r=None):
    """A box with soft edges: flat sides keep their direction, so light rolls around the corner."""
    s = A([w, h, d]) / 2
    r = min(r if r else 0.05, s.min() * 0.75, max(0.012, s.min() * 0.55))
    if np.sort(s)[1] < 0.026:
        g = A([[1 if c >> k & 1 else -1 for k in range(3)] for c in range(8)], float)
        T = A([(0, 1, 3), (0, 3, 2), (4, 5, 7), (4, 7, 6), (0, 1, 5), (0, 5, 4), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 3, 7), (1, 7, 5)])
        return face(g * s, unit(g * np.where(s > 0.05, 0.3, 1)), T)
    pos, nor, T = [], [], []
    if s.max() < 0.022 / D:  # a speck
        r = 0
    for c in range(8):
        for a in range(3):
            g = A([1 if c >> k & 1 else -1 for k in range(3)], float)
            pos.append(g * (s - r * (np.arange(3) != a)))
            nor.append(g * (np.arange(3) == a))
    i = lambda c, a: c * 3 + a
    q = lambda a, b, c, d: T.extend([(a, b, c), (b, d, c)])
    for a in range(3):
        u, v = 1 << (a + 1) % 3, 1 << (a + 2) % 3
        for k in (0, 1 << a):
            q(i(k, a), i(k | u, a), i(k | v, a), i(k | u | v, a))
    if r:
        for a in range(3):
            b, u = (a + 1) % 3, 1 << (a + 2) % 3
            for k in (0, 1 << a, 1 << b, 1 << a | 1 << b):
                q(i(k, a), i(k | u, a), i(k, b), i(k | u, b))
        T += [(i(c, 0), i(c, 1), i(c, 2)) for c in range(8)]
    return face(A(pos), A(nor), A(T))


def face(V, N, T):
    n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    f = (n * (N[T[:, 0]] + N[T[:, 1]] + N[T[:, 2]])).sum(1) < 0
    T = T.copy()
    T[f] = T[f][:, ::-1]
    return V, N, T


def star(r, d, D):
    a = np.arange(10) * math.pi / 5
    k = np.where(np.arange(10) % 2, r * 0.52, r)
    o = np.stack([np.sin(a) * k, np.cos(a) * k, 0 * a], 1)
    side = unit(o * [1, 1, 0])
    up = A([0, 0, 1.0])
    P = [o, o + up * d * 0.6, o * 0.84 + up * d, o * 0 + up * d * 1.35]
    return rings(A(P), A([side, side, unit(side * 0.35 + up), np.tile(up, (10, 1))]))


def cloth(top, low, h, n, bite, sz, seed, D):
    """A strip of cloth with a ragged lower edge, folds and thickness."""
    c = max(10, min(int(n * 2), sides(D, low, 13, 10, 30)))
    c += c % 2
    a = np.arange(c) / c * 2 * math.pi
    j = np.arange(c)
    lift = np.where(j % 2, bite * (0.55 + 0.45 * np.sin(j * 2.7 + seed)), bite * 0.12 * (1 + np.sin(j * 1.9 + seed)))
    fold = np.where(j % 2, -1, 1) * low * 0.035
    P, N = [], []
    for t, inn in ((0, 0), (0.45, 0), (1, 0), (1, 1), (0.5, 1)):
        r = top + (low - top) * t ** 1.2 + fold * t - inn * 0.022
        y = h + (lift - h) * t + (0.004 if inn else 0)
        P.append(np.stack([np.sin(a) * r, y, np.cos(a) * r * sz], 1))
        w = -1 if inn and t < 1 else 1
        N.append(np.stack([np.sin(a) * w, np.full(c, (low - top) / max(h, 0.05) * 0.8 if not inn else -0.6), np.cos(a) * w], 1))
    return rings(A(P), A(N))


def lump(r, seed, amt, D):
    V, N, T = ball(r, D * 1.4 if r < 0.16 else D * 1.15)
    u = V / r
    f = 1 + amt * 0.7 * (np.sin(u[:, 0] * 5 + seed) + np.sin(u[:, 1] * 6 + seed * 2.3) + np.sin(u[:, 2] * 5.5 + seed * 1.7))
    N = u + amt * 2.4 * np.stack([np.cos(u[:, 0] * 5 + seed), np.cos(u[:, 1] * 6 + seed * 2.3), np.cos(u[:, 2] * 5.5 + seed * 1.7)], 1)
    return V * f[:, None], N, T


def disc(c, r, d, ang, D, lift, n=12):
    """A round patch that lies on a ball: an iris or a pupil."""
    n = int(np.clip(round(n * D), 6, 16))
    d = unit(A(d, float))
    u = unit(np.cross(d, [0, 1, 0.01]))
    v = np.cross(u, d)
    a = np.arange(n) / n * 2 * math.pi
    o = np.cos(a)[:, None] * u + np.sin(a)[:, None] * v
    rim = d * math.cos(ang) + o * math.sin(ang)
    V = np.concatenate([[d], rim]) * (r * lift) + A(c)
    return face(V, np.concatenate([[d], rim]), A([(0, i + 1, (i + 1) % n + 1) for i in range(n)]))


def lid(c, r, n, open_, D):
    """An eyelid: part of a ball that is a little bigger, with a thick rim."""
    n = unit(A(n, float))
    u = unit(np.cross(n, [0.01, 0, 1]))
    v = np.cross(u, n)
    k = int(np.clip(round(13 * D), 8, 18))
    a = np.arange(k) / k * 2 * math.pi
    o = np.cos(a)[:, None] * u + np.sin(a)[:, None] * v
    top = math.acos(np.clip(open_, -0.9, 0.95))
    P, N = [], []
    for t, q, w in ((0.02, 1.1, 0), (0.45, 1.12, 0), (0.85, 1.14, 0), (1.0, 1.1, 0.6), (1.0, 0.97, 1)):
        d = n * math.cos(top * t) + o * math.sin(top * t)
        P.append(A(c) + d * r * q), N.append(unit(d * (1 - w) - n * w))
    return rings(A(P), A(N))


def matrix(x, y, z, o):
    a, b, c = o.get('rx', 0), o.get('ry', 0), o.get('rz', 0)
    X = A([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    Y = A([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    Z = A([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return X @ Y @ Z, A([o.get('sx', 1), o.get('sy', 1), o.get('sz', 1)], float), A([x, y, z], float)


# ---------- the body ----------
def body(o, joints, held):
    """Everything a zombie is made of before it gets its own things."""
    S = []
    g_ = o.get
    skin, shirt, pants, shoes = o['skin'], o['shirt'], o['pants'], o['shoes']
    hip, w, belly, d, chest, sh = (o[k] for k in ('hip', 'w', 'belly', 'd', 'chest', 'sh'))
    al, fl, at, ft, lt, h, hz, hy, hand = (o[k] for k in ('al', 'fl', 'at', 'ft', 'lt', 'head', 'hz', 'hy', 'hand'))
    sleeve, bare, knee, jaw, seed = o['sleeve'], o['bareShin'], hip * 0.52, o['jaw'], g_('seed', 1)
    F = {'tilt': 0, 'mouth': 'open', 'lids': [0.55, 0.35], 'roll': [-0.2, 0.12], 'gaze': [0.1, -0.05], 'ears': 1, 'teeth': 5, 'cheek': 1, 'nose': 1, **g_('face', {})}
    mean = o['name'] not in BOSS  # the crowd: narrow glowing eyes under one angry brow, a wide jagged mouth, clean clothes
    if mean:
        F['roll'], F['lids'] = [-0.42, 0.42], [min(0.5, F['lids'][0]) * 0.55 + 0.2, min(0.5, F['lids'][-1]) * 0.55 + 0.2]
        F['gaze'], F['mouth'] = [0, -0.03], {'open': 'open', 'frown': 'snarl', 'moan': 'open', 'smirk': 'snarl', 'wonky': 'snarl', 'grin': 'grin'}[F['mouth']]
        F['teeth'], F['bags'], F['browSize'], F['tilt'] = 9, 0, F.get('browSize', 1) * 1.25, F['tilt'] * 0.6
        c = rgb(o['skin'])
        if c[0] > c[1] > c[2]:  # nobody looks like a living person
            o['skin'] = mix(o['skin'], '#7fb45a', 0.65)
        grey = float(rgb(o['skin']).mean())
        skin = o['skin'] = '#%02x%02x%02x' % tuple(int(v) for v in np.clip((rgb(o['skin']) * 0.84 + grey * 0.16) * 1.02, 0, 255))  # sick, not candy
    low, hem = dim(skin, 0.8), dim(shirt, 0.84)
    warm = np.clip(rgb(skin) * [1.08, 0.93, 0.9] + [14, 0, 0], 0, 255)
    heavy = jaw and o['name'] != 'spitter'
    C = A([0, hy, hz])
    U = lambda x, y, z: C + h * A([x, y, z], float)
    slim = o.get('w') < 0.26

    # ----- shirt: chest, belly and shoulders in one skin, a back that bends, folds, a ragged hem -----
    H = chest - hip
    hunch = g_('hunch', 0.05)
    nohem = g_('noHem', False)
    lo = hip - (0.02 if nohem else 0.07)
    big = max(w, belly)
    ys = [lo - 0.06, hip - 0.02, hip + H * 0.3, hip + H * 0.62, chest - 0.1, chest - 0.01, chest + 0.055]
    rs = [w * 0.93 if nohem else big * 1.1 + 0.02, w * 0.93 if nohem else big * 1.05 + 0.01, belly * 0.99, (belly + w) * 0.5, w * 0.97, w * 0.74, 0.12]
    trunk = turned(ys, rs, d)
    back = ell([0, chest - 0.2, -w * d * 0.45], [w * 0.8, 0.24, w * d * 0.62 + hunch])
    neck_r = 0.115 + h * 0.07
    parts = [trunk, back]
    for g in (1, -1):
        parts.append(cone([g * w * 0.45, chest - 0.03, 0], [g * (sh - at * 0.25), chest - 0.055, 0.015], at * 1.15, at * 1.12))
    soft = join(0.1, *parts)
    col = [0, chest + 0.035, hz * 0.42]
    if g_('collar', True):
        ring = lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - col[2]) * 1.02) - (neck_r + 0.028), (p[:, 1] - col[1] + (p[:, 2] - col[2]) * 0.22) * 0.8) - 0.03
        top = join(0.035, soft, ring)
    else:
        top = soft
    n_f = 7
    def shirt_f(p):
        a = np.arctan2(p[:, 0], p[:, 2])
        dd = top(p)
        y = p[:, 1]
        # folds: they hang from the shoulders, and open at the hem
        dd = dd - 0.012 * np.cos(a * n_f + 1.3 * np.sin(y * 7 + seed)) * (1 - step(lo, lo + H * 0.55, y)) * (0.4 if nohem else 1.25)
        dd = dd - 0.007 * np.sin((y * 0.9 + np.abs(p[:, 0]) * 1.5) * 26 + seed) * step(chest - 0.42, chest - 0.2, y) * (1 - step(chest - 0.16, chest - 0.04, y))
        if nohem:
            return smax(dd, lo - y, 0.02)
        rag = lo + 0.016 * np.sin(a * 2 + seed)
        return smax(dd, rag - y, 0.02)
    def shirt_c(V):
        t = 1 - step(lo + 0.02, lo + 0.13, V[:, 1])
        dirt = 0.22 * step(0.4, 0.8, np.sin(V[:, 0] * 13 + seed) * np.sin(V[:, 1] * 11 + seed * 2) * np.sin(V[:, 2] * 12 + 1)) if mean else 0 * t
        return rgb(shirt) * (1 - 0.2 * t[:, None] * (0 if nohem else 1)) * (1 - dirt)[:, None]
    X = max(big * 1.2 + 0.03, sh)
    zz = big * d * 1.2 + 0.1
    S.append(Soft('body', shirt_f, [-X, lo - 0.02, -zz], [X, chest + 0.13, zz], shirt_c, 480, 46, 'big'))
    if not nohem:
        S[-1].under = lo + 0.09

    # ----- hips -----
    ys = [hip - 0.17, hip - 0.1, hip - 0.02, hip + 0.045]
    slack = 1 if nohem else 0.95
    r0 = [w * 0.6, w * 0.86, w * 0.965 * slack, w * 0.955 * slack]
    seat = turned(ys, r0, d)
    belt = lambda p: np.hypot(np.hypot(p[:, 0], p[:, 2] / d) - w * 0.955 * slack, (p[:, 1] - hip - 0.03) * 0.8) - 0.022
    S.append(Soft('body', join(0.02, seat, belt), [-w * 1.1, hip - 0.18, -w * d * 1.1], [w * 1.1, hip + 0.07, w * d * 1.1], pants, 170, 30, 'big'))

    # ----- neck -----
    nb, nt = A([0, chest - 0.06, 0.0]), A([0, chest + 0.12, hz * 0.62])
    S.append(Soft('body', cone(nb, nt, neck_r * 1.05, neck_r * 0.92), nb - neck_r * 1.2, nt + neck_r * 1.2, lambda V: rgb(skin) * 0.9, 90, 22))

    # ----- head -----
    eyes = g_('eyes', 1)
    E = []
    if eyes:
        spec = eyes if isinstance(eyes, list) else [[-0.37, 0.1, 0.78, 0.27], [0.37, 0.1, 0.78, 0.27]] if mean else [[-0.4, 0.13, 0.77, 0.355], [0.4, 0.13, 0.77, 0.3]]
        E = [(U(*e[:3]), h * e[3]) for e in spec]
    m_y, bend, slant, m_w, m_h = {'open': (-0.45, 0.10, 0.0, 0.47, 0.19), 'grin': (-0.42, 0.34, 0.0, 0.56, 0.15), 'frown': (-0.40, -0.30, 0.0, 0.46, 0.14), 'wonky': (-0.44, 0.12, 0.28, 0.48, 0.17), 'moan': (-0.47, 0.0, 0.0, 0.30, 0.27), 'smirk': (-0.44, 0.22, -0.3, 0.46, 0.12), 'snarl': (-0.38, -0.22, 0.1, 0.52, 0.17)}[F['mouth']]
    has_mouth = g_('mouth', True) is not False
    curve = lambda x: m_y + bend * x * x + slant * x  # height of the lips, in heads
    def lips(p, grow, z, depth):
        q = (p - C) / h
        q = np.stack([q[:, 0] / (m_w + grow), (q[:, 1] - curve(q[:, 0])) / (m_h + grow), (q[:, 2] - z) / depth], 1)
        a = np.linalg.norm(q, axis=1)
        return (a - 1) * h * min(m_h + grow, depth) * 0.8
    skull = ell(U(0, 0.0, 0), [h * 0.98, h * 0.95, h])
    chin = ell(U(0, -0.47, 0.3), [h * 0.78, h * 0.42, h * 0.72])
    cheeks = [ell(U(g * 0.5, -0.2, 0.66), h * A([0.27, 0.22, 0.24])) for g in (1, -1)]
    ridge = path([[*U(-0.62, 0.36, 0.66), h * 0.1], [*U(-0.2, 0.42, 0.9), h * 0.12], [*U(0.2, 0.42, 0.9), h * 0.12], [*U(0.62, 0.36, 0.66), h * 0.1]])
    ears = []
    for g in (1, -1):
        rot = matrix(0, 0, 0, {'rz': g * -0.28, 'ry': g * 0.45})[0]
        e = ell(U(g * 1.0, 0.02, -0.06), h * A([0.11, 0.34, 0.24]) * F['ears'], rot)
        e = cut(e, ell(U(g * 1.1, 0.03, 0.02), h * A([0.07, 0.2, 0.13]) * F['ears'], rot), h * 0.07)
        if g == (1 if seed % 2 else -1):  # a bite out of one ear
            e = cut(e, ell(U(g * 1.16, 0.33, -0.1), h * A([0.2, 0.09, 0.13])), h * 0.03)
        ears.append(e)
    nose = join(h * 0.08, ell(U(0.01, -0.13, 1.0), h * A([0.15, 0.13, 0.15]) * F['nose']), cone(U(0, 0.1, 0.93), U(0.01, -0.08, 1.0), h * 0.06, h * 0.08))
    lip = lambda p: smax(lips(p, 0.09, 0.93, 0.2), -(p[:, 2] - C[2] - h * 0.3), 0.02)
    face = [skull, *cheeks] + ([] if jaw else [chin])
    if eyes:
        face.append(ridge)
    if has_mouth and not jaw:
        face.append(lip)
    face = join(h * 0.22, *face)
    if has_mouth and jaw:
        face = join(h * 0.12, face, lambda p: np.maximum(lips(p, 0.09, 0.9, 0.2), (C[1] + h * m_y - p[:, 1])))
    if F['nose']:
        face = join(h * 0.07, face, nose)
    if F['ears']:
        face = join(h * 0.06, face, *ears)
    for c, r in E:
        face = cut(face, ell(c, r * 1.02), h * 0.05)
    if F.get('crown'):  # flat under a hat that sits deep
        face = (lambda f: lambda p: smax(f(p), p[:, 1] - C[1] - h * F['crown'], h * 0.1))(face)
    if has_mouth:
        hole = lambda p: lips(p, 0.0, 0.95, 0.34)
        face = cut(face, hole, h * 0.05)
    def head_c(V):
        q = (V - C) / h
        out = np.tile(rgb(skin), (len(V), 1))
        def tint(c, t):
            nonlocal out
            out = out + (rgb(c) - out) * np.clip(t, 0, 1)[:, None]
        for c, r in E:
            t = np.linalg.norm(V - c, axis=1)
            tint(dim(skin, 0.42 if mean else 0.7), (0.95 if mean else 0.75) * (1 - step(r * 1.05, r * (1.75 if mean else 1.55), t)))
        if F['cheek']:
            for g in (1, -1):
                tint(warm, 0.75 * (1 - step(0.12, 0.42, np.linalg.norm((q - [g * 0.6, -0.25, 0.75]) * [1, 1.15, 0.7], axis=1))))
        tint(warm, 0.8 * (1 - step(0.1, 0.26, np.linalg.norm(q - [0.01, -0.13, 1.06], axis=1))))
        tint(low, 0.7 * step(0.97, 1.12, np.abs(q[:, 0])))
        if has_mouth:
            tint(dim(skin, 0.72), 0.65 * (1 - step(0.0, 0.1, lips(V, 0.03, 0.95, 0.4) / h)) * step(0.5, 0.75, q[:, 2]))
        tint(low, 0.6 * (1 - step(-0.95, -0.6, q[:, 1])))
        if mean:
            tint(dim(skin, 0.72), 0.7 * step(0.45, 0.8, np.sin(q[:, 0] * 5 + seed) * np.sin(q[:, 1] * 6 + seed * 2) * np.sin(q[:, 2] * 5 + 1)))
        return out
    e = 1.32
    S.append(Soft('head', face, U(-e, -1.0, -1.05), U(e, 1.05, 1.25), head_c, 760, 56, 'big'))
    J = 'jaw' if jaw else 'head'
    if has_mouth:
        back_ = lambda p: smax(lips(p, 0.06, 0.62, 0.26), -(p[:, 2] - C[2] - h * 0.3), 0.01)
        S.append(Soft('head', back_, U(-0.75, -0.95, 0.25), U(0.75, 0.1, 1.0), lambda V: mix(MOUTH, '#1d0714', step(0.25, 0.0, ((V - C) / h)[:, 1] - m_y)[:, None]), 70, 26))
        if F['mouth'] in ('open', 'moan', 'wonky') and not o.get('noTongue'):
            S.append(Hard(J, lambda D: move(ball(h * 0.2, D * 0.8), U(0.05, m_y - m_h * 0.75, 0.82), [1.0, 0.45, 0.75]), '#c9506a'))
        rows = [(-0.62, 0.105, -1), (-0.1, 0.085, -1), (0.45, 0.12, -1), (-0.38, 0.09, 1), (0.3, 0.1, 1), (0.02, 0.08, 1)][:F['teeth']]
        if mean:
            rows = [(-0.7, 0.085, -1), (-0.42, 0.11, -1), (-0.12, 0.075, -1), (0.14, 0.08, -1), (0.44, 0.115, -1), (0.72, 0.08, -1), (-0.5, 0.1, 1), (-0.18, 0.075, 1), (0.16, 0.08, 1), (0.5, 0.11, 1)]
        for x, r, s_ in rows:
            x = x * m_w
            y = curve(x) - s_ * m_h * 0.92 * math.sqrt(max(0.1, 1 - (x / m_w) ** 2))
            z = 0.99 - 0.55 * x * x - (0.03 if s_ > 0 else 0)
            if s_ > 0 and jaw:
                z -= 0.02
            L = r * (1.9 if s_ < 0 else 1.7)
            a, b = U(x, y, z), U(x * 1.02, y + s_ * L, z + 0.03)
            pts = [[*(a - (b - a) * 0.35), h * r], [*(a + (b - a) * 0.45), h * r * 0.92], [*b, h * r * (0.1 if mean else 0.45)]]
            S.append(Hard(J if s_ > 0 else 'head', lambda D, pts=pts: tooth(pts, D), BONE))
    if jaw:
        # a jaw of its own, that can drop: a bowl with a lip, and dark inside
        bowl = join(h * 0.12, ell(U(0, -0.56, 0.36), [h * 0.8, h * 0.4, h * 0.72]), lambda p: lips(p, 0.09, 0.88, 0.2))
        if has_mouth:
            under = lambda p: smax(bowl(p), (p[:, 1] - (C[1] + h * (curve((p[:, 0]) / h) - m_h * 0.1))), h * 0.05)
            under = cut(under, lambda p: lips(p, 0.0, 0.9, 0.42), h * 0.05)
        else:
            under = lambda p: smax(bowl(p), p[:, 1] - (C[1] - h * 0.34), h * 0.06)
        S.append(Soft('jaw', under, U(-1.0, -1.1, -0.45), U(1.0, 0.1, 1.2), lambda V: head_c(V) * 0.96, 260, 40))
    gz = F['gaze']
    for i, (c, r) in enumerate(E):
        side = -1 if c[0] < 0 else 1
        S.append(Hard('head', lambda D, c=c, r=r: move(ball(r, D * 0.95), c, [1, 1, 0.94]), g_('glow', '#ffe14a') if mean else '#fffbe4'))
        look = A([gz[0] * (1 if i else 0.4) - side * (0.05 if mean else 0.12), gz[1] * (1 if i else -0.6) - 0.02, 1.0])
        px = g_('pupil', '#c3202f')
        S.append(Hard('head', lambda D, c=c, r=r, look=look: disc(c, r, look, 0.34 if mean else 0.47, D, 1.0, 14), px))
        S.append(Hard('head', lambda D, c=c, r=r, look=look: disc(c, r, look, 0.17 if mean else 0.25, D, 1.035, 11), INK))
        S.append(Hard('head', lambda D, c=c, r=r, look=look: disc(c, r, look + [-0.17, 0.2, 0], 0.11, D, 1.05, 7), '#ffffff'))
        op, ro = F['lids'][i % len(F['lids'])], -F['roll'][i % len(F['roll'])]
        if op < 0.95:
            S.append(Hard('head', lambda D, c=c, r=r, op=op, ro=ro: lid(c, r, [math.sin(ro), math.cos(ro), -0.12], op, D), dim(skin, 0.86)))
        if heavy or F.get('bags'):
            S.append(Hard('head', lambda D, c=c, r=r: lid(c, r, [0, -1, -0.05], 0.72, D * 0.8), dim(skin, 0.76)))
        if F.get('brow', 1):
            t = -side * ro
            y0 = c[1] + r * (1.0 + 0.32 * op)
            bw = max(r * 0.85, h * 0.26)
            pts = []
            for u, th in ((-1, 0.55), (-0.35, 1), (0.35, 1), (1, 0.5)):
                x = c[0] * 0.94 + u * bw
                y = y0 - math.sin(ro) * u * bw * 1.1 + r * 0.1 * (1 - u * u)
                pts.append(surface(face, A([x, y, C[2] + h * 0.6]), h * 0.03) + [h * 0.085 * th * F.get('browSize', 1)])
            S.append(Hard('head', lambda D, pts=pts: tube(pts, min(D * 0.85, 0.69 if D < 1 else 2)), g_('brow') or dim(skin, 0.6)))

    if g_('hair'):
        S += hair(o['hair'], C, h, face, seed)

    # ----- arms -----
    for k, g in (('L', 1), ('R', -1)):
        x, y, z = g * sh, chest - 0.04, 0.02
        ex, ey = g * (sh + 0.02), y - al
        wy = ey - fl
        er = ft * 1.08
        cuff = y - al * (0.86 if sleeve >= 1 else 0.6)
        rag = 0.5 + 0.5 * (g + 1)
        if sleeve:
            s_out = join(0.06, ell([x, y - 0.005, z], [at * 1.24, at * 1.18, at * 1.24]), cone([x, y, z], [ex, cuff - 0.05, z], at * 1.14, at * 1.38))
            def sl(p, s_out=s_out, cx=ex, cuff=cuff, rag=rag):
                a = np.arctan2(p[:, 0] - cx, p[:, 2] - z)
                dd = s_out(p) - 0.008 * np.cos(a * 5 + p[:, 1] * 22) * (1 - step(cuff, y, p[:, 1]))
                dd = smax(dd, cuff + 0.006 * np.sin(a + rag * 3 + seed) - p[:, 1], 0.014)
                return dd
            r = at * 1.55
            S.append(Soft('arm' + k, sl, [min(x, ex) - r, cuff - 0.02, z - r], [max(x, ex) + r, y + at * 1.4, z + r], lambda V, cuff=cuff: rgb(shirt) * (1 - 0.18 * (1 - step(cuff + 0.02, cuff + 0.08, V[:, 1])))[:, None], 150, 34, 'big'))
            S[-1].under = cuff + 0.06
        a0 = at * (1.3 if not sleeve else 0.95)
        upper = join(0.05, cone([x, y - 0.005, z], [ex, ey, z], a0 if sleeve else at * 0.95, er * 0.9), ell([x + g * at * 0.15, y - al * 0.42, z + at * 0.12], [at * 0.95, al * 0.3, at * 0.98]))
        if not sleeve:
            upper = join(0.05, upper, ell([x, y - 0.01, z], at * 1.22))
        r = at * 1.45
        top_y = y + at * 1.3 if not sleeve else cuff + 0.06
        S.append(Soft('arm' + k, (lambda p, u=upper: np.maximum(u(p), p[:, 1] - cuff - 0.06)) if sleeve else upper, [min(x, ex) - r, ey - er * 1.1, z - r], [max(x, ex) + r, top_y, z + r], skin if sleeve else (lambda V: np.tile(rgb(skin), (len(V), 1))), 70 if sleeve else 130, 30, 'limb'))
        S[-1].calm = ([ex, ey, z], er * 1.9)

        # forearm and hand in one skin
        wr = ft * o.get('wrist', 0.85) * 0.93
        fore = join(0.05, cone([ex, ey, z], [ex, wy, z], er, wr), ell([ex + g * ft * 0.12, ey - fl * 0.3, z - 0.005], [ft * 1.13, fl * 0.34, ft * 1.16]))
        n = hand
        palm = ell([ex, wy - n * 0.38, z], [n * 0.46, n * 0.72, n * 0.72])
        fist = k in held
        fingers = []
        for f in (-1, 0, 1):
            zf = z + f * n * 0.47
            if fist:
                fingers.append(path([[ex + g * n * 0.32, wy - n * 0.45, zf, n * 0.25], [ex + g * n * 0.42, wy - n * 0.95, zf, n * 0.25], [ex - g * n * 0.05, wy - n * 1.22, zf, n * 0.24], [ex - g * n * 0.45, wy - n * 0.92, zf, n * 0.22]]))
            else:
                L = 1.95 if f == 0 else 1.78
                sp = 1 + 0.35 * (f != 0)
                fingers.append(path([[ex + g * n * 0.05, wy - n * 0.7, zf, n * 0.24], [ex + g * n * 0.12, wy - n * 1.25, z + f * n * 0.5 * sp, n * 0.235], [ex - g * n * (0.12 + 0.1 * (f + 1)), wy - n * L * (1.12 if mean else 1), z + f * n * 0.5 * sp + n * 0.08, n * (0.07 if mean else 0.2)]]))
        if fist:
            thumb = path([[ex - g * n * 0.05, wy - n * 0.2, z + n * 0.5, n * 0.24], [ex - g * n * 0.45, wy - n * 0.5, z + n * 0.72, n * 0.22], [ex - g * n * 0.35, wy - n * 0.95, z + n * 0.62, n * 0.2]])
        else:
            thumb = path([[ex, wy - n * 0.2, z + n * 0.42, n * 0.25], [ex - g * n * 0.12, wy - n * 0.55, z + n * 0.95, n * 0.225], [ex - g * n * 0.3, wy - n * 1.05, z + n * 1.12, n * (0.08 if mean else 0.2)]])
        paw = join(n * 0.16, join(n * 0.35, fore, palm), join(n * 0.05, *fingers), thumb)
        gl = g_('glove')  # colour, how far up the arm
        def paw_c(V, wy=wy):
            t = step(wy - n * 1.1, wy - n * 1.8, V[:, 1])[:, None]
            return rgb(skin) * (1 - 0.2 * t)
        r = max(ft * 1.35, n * 0.8)
        if gl:
            fat = 0.02
            mitt = o.get('mitten')
            if mitt:
                paw = join(n * 0.3, join(n * 0.35, fore, palm), path([[ex, wy - n * 0.6, z, n * 0.55], [ex - g * n * 0.05, wy - n * 1.25, z + 0.01, n * 0.52]]), thumb)
            cy = wy + gl[1]
            wide = np.interp(cy, [wy, ey - fl * 0.3], [wr, ft * 1.2]) + 0.02
            cuff_ = cone([ex, cy, z], [ex, wy, z], wide * 1.12, wr + 0.012)
            glove = lambda p, paw=paw, cuff_=cuff_, cy=cy: smax(smin(paw(p) - fat, cuff_(p), 0.03), p[:, 1] - cy, 0.012)
            S.append(Soft('fore' + k, glove, [ex - r - 0.05, wy - n * 2.4, z - max(r, n * 1.1) - 0.04], [ex + r + 0.05, cy + 0.02, z + max(r, n * 1.4) + 0.04], gl[0], 260, 46, 'big'))
            S.append(Soft('fore' + k, lambda p, fore=fore, cy=cy: np.maximum(fore(p), cy - 0.06 - p[:, 1]), [ex - r, cy - 0.07, z - r], [ex + r, ey + er * 1.1, z + r], skin, 80, 26, 'limb'))
            S[-1].calm = ([ex, ey, z], er * 1.9)
        else:
            S.append(Soft('fore' + k, paw, [ex - r, wy - n * 2.5, z - max(r, n * 1.1)], [ex + r, ey + er * 1.1, z + max(r, n * 1.4)], paw_c, 340, 50, 'limb'))
            S[-1].calm = ([ex, ey, z], er * 1.9)

        # ----- legs -----
        lx, kx = g * w * 0.52, g * w * 0.54
        b = bare == 2 or bare == 1 and g > 0
        thigh = join(0.05, cone([lx, hip, 0], [kx, knee, 0], lt * 1.16, lt * 0.99), ell([lx, hip - (hip - knee) * 0.35, 0.01], [lt * 1.14, (hip - knee) * 0.5, lt * 1.16]))
        fold = lambda f, amp=0.006: (lambda p: f(p) - amp * np.sin(p[:, 1] * 62 + np.arctan2(p[:, 0] - kx, p[:, 2]) * 1.0 + seed) * (0.4 + 0.6 * np.sin(p[:, 1] * 17 + g)))
        r = lt * 1.35
        S.append(Soft('leg' + k, fold(thigh), [lx - r, knee - lt, -r], [lx + r, hip + lt * 1.25, r], pants, 100, 26, 'limb'))
        S[-1].calm = ([kx, knee, 0], lt * 1.6)
        s = o.get('foot') or 1
        tuck = not b and lt < 0.115 * s  # thin legs go into the shoe, wide ones over it
        end = knee - 0.04 * hip if b else 0.19 * s if tuck else 0.13 * max(1, s * 0.9)
        cuffy = cone([kx, knee, 0], [kx, end - 0.06, 0], lt * 0.985, lt * 1.18 if b else min(lt * 0.85, 0.09 * s) if tuck else max(lt * 1.2, 0.136 * s))
        def leg(p, kx=kx, end=end, cuffy=cuffy, b=b):
            a = np.arctan2(p[:, 0] - kx, p[:, 2])
            dd = cuffy(p) - 0.007 * np.sin(p[:, 1] * 58 + a) * (1 - step(knee - 0.03, knee, p[:, 1])) - 0.006 * np.cos(a * 5 + seed)* (1 - step(end, end + 0.1, p[:, 1]))
            dd = smax(dd, end + 0.006 * np.sin(a + seed + g) - p[:, 1], 0.014)
            return dd
        r = max(lt * 1.4, 0.16 * s)
        S.append(Soft('shin' + k, leg, [kx - r, end - 0.03, -r], [kx + r, knee + lt * 1.05, r], lambda V, end=end: rgb(pants) * (1 - 0.18 * (1 - step(end + 0.01, end + 0.07, V[:, 1])))[:, None], 120, 32, 'limb'))
        S[-1].calm = ([kx, knee, 0], lt * 1.6)
        S[-1].under = end + 0.05
        yaw = g * F.get('toes', 0.2)
        spin = lambda m, kx=kx, yaw=yaw: yawed(m, kx, 0.0, yaw)
        if b:
            calf = join(0.04, cone([kx, end + 0.06, 0], [kx, 0.13 * s, -0.005], lt * 0.72, lt * 0.52), ell([kx, 0.14 * s + (knee - 0.14 * s) * 0.58, -lt * 0.14], [lt * 0.68, (knee - 0.1) * 0.27, lt * 0.72]))
            S.append(Soft('shin' + k, calf, [kx - lt, 0.1 * s, -lt], [kx + lt, end + 0.1, lt], skin, 80, 26))
            sock = o.get('sock')
            if end > 0.29 * s:
                S.append(Hard('shin' + k, lambda D, kx=kx, r=lt * 0.66, s=s: move(turn_profile([(r * 0.98, 0, 1, 0), (r * 1.15, 0.055 * s, 1, 0.1), (r * 1.15, 0.085 * s, 1, 0.3), (r * 0.9, 0.095 * s, 0.1, 1)], sides(D, r, 9, 7, 14)), [kx, 0.16 * s, -0.004]), sock or '#f4efe2'))
        # a shoe with a heel, a waist and a round toe, on a sole that follows it
        toe = ell([kx + g * 0.004, 0.088 * s, 0.175 * s], A([0.122, 0.078, 0.118]) * s)
        heel = ell([kx, 0.092 * s, -0.035 * s], A([0.098, 0.088, 0.1]) * s)
        inst = cone([kx, 0.165 * s, -0.012 * s], [kx, 0.098 * s, 0.15 * s], 0.088 * s, 0.07 * s)
        shoe = join(0.055 * s, toe, heel, inst)
        rim = lambda p, kx=kx: np.hypot(np.hypot(p[:, 0] - kx, p[:, 2] + 0.012 * s) - 0.085 * s, (p[:, 1] - 0.212 * s) * 0.8) - 0.022 * s
        shoe = join(0.02, shoe, rim)
        S.append(Soft('shin' + k, (lambda p, f=shoe: smax(f(p), 0.032 - p[:, 1], 0.01)), [kx - 0.15 * s, 0.02, -0.16 * s], [kx + 0.15 * s, 0.27 * s, 0.32 * s], lambda V: rgb(shoes) * (0.86 + 0.14 * step(0.05, 0.12 * s, V[:, 1]))[:, None], 190, 34))
        S[-1].turn = spin
        S.append(Hard('shin' + k, lambda D, kx=kx, s=s, g=g: sole(kx, s, g, D), g_('sole') or dim(shoes, 0.6)))
        S[-1].turn = spin
        if o.get('laces', not b or True) and s < 1.45 and o['name'] != 'frog':
            for i in range(2 if o['name'] in BOSS else 1):
                yy, zz_ = (0.166 - 0.032 * i) * s, (0.098 + 0.05 * i) * s
                S.append(Hard('shin' + k, lambda D, kx=kx, yy=yy, zz=zz_, s=s: tube([[kx - 0.052 * s, yy - 0.016 * s, zz, 0.011 * s], [kx, yy, zz + 0.012 * s, 0.012 * s], [kx + 0.052 * s, yy - 0.016 * s, zz, 0.011 * s]], min(D, 0.69), 1, 4), g_('lace') or '#f6efe0'))
                S[-1].turn = spin
    return S, F


def tooth(pts, D):
    n = 6 if D > 0.95 else 5
    a = np.arange(n) / n * 2 * math.pi
    p = A(pts, float)
    P = [np.stack([x + np.sin(a) * r, np.full(n, y), z + np.cos(a) * r * 0.8], 1) for x, y, z, r in p]
    d = np.sign(p[-1][1] - p[0][1])
    o = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
    P.append(np.tile(p[-1][:3] + [0, d * p[-1][3] * 0.7, 0], (n, 1)))
    up = A([0, d, 0])
    return rings(A(P), A([o, o + up * 0.15, o + up * 0.7, np.tile(up, (n, 1))]))


def sole(kx, s, g, D):
    n = int(np.clip(round(16 * D), 12, 22))
    a = np.arange(n) / n * 2 * math.pi
    zz = np.cos(a)
    # wide at the ball of the foot, narrow in the middle, round at the heel
    wide = 0.118 + 0.022 * np.sin(zz * 1.9 + 0.2)
    wide = np.where(zz < 0, 0.108, 0.108 + 0.026 * np.sin(np.clip(zz, 0, 1) * math.pi * 0.62))
    x, z = np.sin(a) * wide * s, (0.07 + zz * 0.228) * s
    P, N = [], []
    up = 0.02 * s * np.clip(zz, 0, 1) ** 4
    for k, y, nr, ny in ((0.0, 0.004, 0, -1), (0.94, 0.004, 0.2, -1), (1.0, 0.016, 1, -0.1), (1.0, 0.044 * min(s, 1.25), 1, 0.2), (0.9, 0.056 * min(s, 1.25), 0.1, 1), (0.0, 0.056 * min(s, 1.25), 0, 1)):
        P.append(np.stack([kx + x * k, y + up * k, 0.07 * s + (z - 0.07 * s) * k], 1))
        N.append(np.stack([np.sin(a) * nr, np.full(n, float(ny)), np.cos(a) * nr], 1))
    return rings(A(P), A(N))


def yawed(m, x, z, a):
    V, N, T = m[:3]
    R = matrix(0, 0, 0, {'ry': a})[0]
    c = A([x, 0, z])
    return ((V - c) @ R.T + c, N @ R.T, T, *m[3:])


def surface(f, p, out):
    """The nearest spot on a field, seen from the front."""
    p = A(p, float)
    z = np.linspace(p[2] + 0.5, p[2] - 0.5, 200)
    d = f(np.stack([np.full(200, p[0]), np.full(200, p[1]), z], 1))
    hit = np.nonzero(d < 0)[0]
    return [p[0], p[1], float(z[hit[0]] if len(hit) else p[2]) + out]


def move(m, at, sc=(1, 1, 1)):
    V, N, T = m
    return V * A(sc) + A(at), N / A(sc), T


def hair(q, C, h, face, seed):
    """A cap of hair with a clean edge. Numbers are in heads: f front, s sides, b back edge; locks [x,y,z, x,y,z, radius, bend]."""
    fr, sd, bk, r = q.get('f', 0.5), q.get('s', 0.05), q.get('b', -0.5), q.get('r', 1.11)
    wave, n = q.get('wave', [0.05, 8])
    U = lambda x, y, z: C + h * A([x, y, z], float)
    capp = ell(U(0, q.get('y', 0.05), q.get('z', -0.07)), h * r * A([0.98, 0.97, 0.98]))
    locks = []
    for l in q.get('locks', []):
        a, b, rr, be = A(l[:3], float), A(l[3:6], float), l[6], l[7] if len(l) > 7 else 0.12
        m = (a + b) / 2 + unit(a) * be
        locks.append(path([[*U(*a), h * rr], [*U(*m), h * rr * 0.72], [*U(*b), h * rr * 0.12]]))
    top = q.get('top')
    def f(p):
        u = (p - C) / h
        a = np.arctan2(u[:, 0], u[:, 2])
        t = np.abs(a) / math.pi
        line = np.interp(t, [0, 0.2, 0.36, 0.47, 0.62, 1], [fr, fr - 0.02, (fr + sd) / 2 + 0.06, sd, (sd + bk) / 2 - 0.04, bk]) + wave * np.sin(a * n / 2 + seed)
        d = smax(capp(p), (line - u[:, 1]) * h * 0.85, h * 0.1)
        if q.get('under'):
            d = smax(d, (u[:, 1] - q['under']) * h, h * 0.05)
        if top is not None:
            d = smax(d, -ell(U(0, 1.0, 0.1), h * A([0.62, 1.0 - top, 0.95]))(p), h * 0.05)
        d = d - h * q.get('comb', 0.012) * np.sin(a * 16 + u[:, 1] * 3)
        for g in locks:
            d = smin(d, g(p), h * 0.12)
        return d
    c = rgb(q['c'])
    lo, hi = A([-1.25, min(bk, sd) - 0.1, -1.3]), A([1.25, 1.2, 1.2])
    for l in q.get('locks', []):
        for e in (l[:3], l[3:6]):
            lo, hi = np.minimum(lo, A(e) - 0.2), np.maximum(hi, A(e) + 0.2)
    return [Soft('head', f, U(*lo), U(*hi), lambda V: c * (0.86 + 0.24 * step(-0.3, 1.1, ((V - C) / h)[:, 1]))[:, None], q.get('tris', 330), 48, 'big')]


# ---------- hats, tools and patches ----------
def own(parts):
    """Turns the parts of rigs.js into shapes. Round things of one colour that touch become one skin."""
    S, round_, flat = [], {}, []
    for q in parts:
        R, sc, t = matrix(q['x'], q['y'], q['z'], q['o'])
        kind, a, j, c = q['kind'], q['args'], q['joint'], q['col']
        def put(make, tag='', R=R, sc=sc, t=t):
            def f(D):
                V, N, T = make(D)
                return (V * sc) @ R.T + t, unit(N / sc) @ R.T, T
            S.append(Hard(j, f, c, tag))
        q.update(R=R, sc=sc, t=t)
        ms = float(np.min(sc))
        if j == 'body' and (kind == 'star' or kind == 'ball' and a[0] * ms < 0.09 or kind == 'cyl' and a[2] < 0.1 and max(a[:2]) < 0.25) and not q['o'].get('flat'):
            flat.append((q, -1))
            continue
        if kind == 'ball' or kind == 'cap' or kind == 'tube' or kind == 'cyl' and len(a) > 3 and a[3] > 4 and min(a[0], a[1]) < 0.3 * max(a[0], a[1]) < 0.045:
            if kind == 'ball':
                f, rad, ext, make = ell(t, a[0] * sc, R), a[0] * ms, [t], (lambda D, a=a, sc=sc: ball(a[0], D, sc))
                pad = a[0] * float(sc.max())
            elif kind == 'tube':
                pts = a[0]
                k_ = path(fine(pts))
                f = lambda p, k_=k_, R=R, sc=sc, t=t, ms=ms: k_(((p - t) @ R) / sc) * ms
                rad, ext, make = max(p[3] for p in pts) * 0.7 * ms, [(A(p[:3]) * sc) @ R.T + t for p in pts], (lambda D, pts=pts: tube(pts, D))
                pad = max(p[3] for p in pts) * float(sc.max())
            else:
                if kind == 'cap':
                    e = [[0, -a[1] / 2, 0, a[0]], [0, a[1] / 2, 0, a[0]]]
                else:
                    e = [[0, -a[2] / 2, 0, max(a[1], a[0] * 0.14)], [0, a[2] / 2, 0, max(a[0], a[1] * 0.14)]]
                k_ = path(e)
                f = lambda p, k_=k_, R=R, sc=sc, t=t, ms=ms: k_(((p - t) @ R) / sc) * ms
                rad, ext, pad = max(e[0][3], e[1][3]) * ms, [(A(p[:3]) * sc) @ R.T + t for p in e], max(e[0][3], e[1][3]) * float(sc.max())
                make = lambda D, e=e: tube(e, D)
            it = dict(f=f, r=rad, ext=ext, pad=pad, make=make, put=put, q=q, lo=np.min(ext, 0) - pad, hi=np.max(ext, 0) + pad)
            round_.setdefault((j, c), []).append(it)
        elif kind == 'cyl':
            rt, rb, hh = a[:3]
            b = max(rt, rb)
            pr = [[0, -hh / 2], [max(rb, b * 0.12), -hh / 2], [max(rt, b * 0.12), hh / 2], [0, hh / 2]]
            put(lambda D, pr=pr, b=b: solid_turn(pr, D, b))
        elif kind == 'lathe':
            put(lambda D, a=a, q=q: lathe(a[0], D, 16, q['o'].get('fold', 0)), 'big')
        elif kind == 'tor':
            put(lambda D, a=a, sc=sc: torus(a[0], a[1], D, a[2] if len(a) > 2 and a[2] and a[2] < 6.3 else 2 * math.pi, float(sc.max())), 'big')
        elif kind == 'box':
            s = sorted(a[:3])
            thin = int(np.argmin(a[:3]))
            if j in ('body', 'armL', 'armR', 'legL', 'legR') and s[0] <= 0.075 and s[1] >= 0.05 and 0.1 <= s[2] <= 1.1 and not q['o'].get('flat') and abs(R[1, thin]) < 0.65:
                flat.append((q, thin))
            else:
                put(lambda D, a=a: boxy(*a[:3], D, a[3] if len(a) > 3 else None), 'big' if s[0] > 0.2 else '')
        elif kind == 'star':
            put(lambda D, a=a: star(a[0], a[1], D))
        elif kind == 'blob':
            put(lambda D, a=a: lump(a[0], a[1], a[2], D), 'big')
        elif kind == 'torn':
            put(lambda D, a=a: cloth(*a[:3], a[3], a[4], a[5], a[6], D))
        else:
            V, N, T = A(a[0], float).reshape(-1, 3), A(a[1], float).reshape(-1, 3), A(a[2], int).reshape(-1, 3)
            put(lambda D, V=V, N=N, T=T: (V, N, T))
    for (j, c), items in round_.items():
        while items:
            bunch, grown = [items.pop(0)], True
            while grown:
                grown = False
                for it in items[:]:
                    if any(np.all(it['lo'] < b['hi']) and np.all(it['hi'] > b['lo']) and touch(it, b) for b in bunch):
                        bunch.append(it)
                        items[:] = [x for x in items if x is not it]
                        grown = True
            if len(bunch) == 1:
                b = bunch[0]
                b['put'](b['make'], 'big' if b['r'] > 0.12 else '')
                continue
            def f(p, bunch=bunch):
                d = bunch[0]['f'](p)
                for b in bunch[1:]:
                    d = smin(d, b['f'](p), max(0.008, 0.4 * min(b['r'], bunch[0]['r'])))
                return d
            lo, hi = np.min([b['lo'] for b in bunch], 0), np.max([b['hi'] for b in bunch], 0)
            want = sum(24 + 420 * math.sqrt(b['pad'] * max(b['pad'], float(np.max(b['hi'] - b['lo'])) / 2)) for b in bunch) * 1.25
            small = min(b['r'] for b in bunch)
            S.append(Soft(j, f, lo, hi, c, want, int(np.clip(float(np.max(hi - lo)) / max(small * 0.45, 0.004), 30, 70)), 'big' if max(b['r'] for b in bunch) > 0.12 else ''))
    return S, flat


def fine(pts):
    p, out = A(pts, float), []
    if len(p) < 3:
        return pts
    for i in range(len(p) - 1):
        a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, len(p) - 1)]
        for t in (0, 0.34, 0.67):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [p[-1]]


def touch(a, b):
    n = 9
    for x, y in ((a, b), (b, a)):
        e = A(x['ext'])
        pts = e if len(e) == 1 else np.concatenate([e[i] + (e[i + 1] - e[i]) * np.linspace(0, 1, n)[:, None] for i in range(len(e) - 1)])
        if (y['f'](pts) < x['r'] * 0.8).any():
            return True
    return False


def solid_turn(pr, D, b):
    h = abs(pr[-1][1] - pr[0][1])
    prof = soften(pr, min(0.02, h * 0.3, b * 0.22))
    return turn_profile(prof, sides(D, b, 8.5, 6, 32))


def stud(q, D, tree):
    """A button, a badge or a star: on the cloth, not in it and not in front of it."""
    a, R, sc, t, kind = q['args'], q['R'], q['sc'], q['t'], q['kind']
    n = R @ A([0, 1.0, 0] if kind == 'cyl' else [0, 0, 1.0]) if kind != 'ball' else unit(t * [1, 0, 1])
    if n @ (t * [1, 0, 1]) < 0:
        n = -n
    hit = tree.ray_cast(Vector(t + n * 0.3), Vector(-n), 0.6)
    size = a[0] * float(sc[2]) if kind == 'ball' else a[1] if kind == 'star' else a[2] / 2
    if hit[0] is not None:
        w = 0.3 - hit[3]  # how far the cloth is above the middle
        lo, hi = {'ball': (0.1, 0.5), 'star': (0.0, 0.4), 'cyl': (0.1, 0.9)}[kind]
        if -0.13 < w < 0.2:
            t = t + n * (np.clip(0, w + size * lo, w + size * hi))
    V, N, T = ball(a[0], D * 0.9, sc) if kind == 'ball' else star(a[0], a[1], D) if kind == 'star' else solid_turn([[0, -a[2] / 2], [max(a[1], 1e-3), -a[2] / 2], [max(a[0], 1e-3), a[2] / 2], [0, a[2] / 2]], D, max(a[:2]))
    return (V * sc) @ R.T + t, unit(N / sc) @ R.T, T


def panel(q, thin, D, tree):
    """A flat patch, a tie or a strap: it follows the body under it."""
    a = q['args']
    u, v = [k for k in range(3) if k != thin]
    su, sv, th = a[u] / 2, a[v] / 2, a[thin] / 2
    R, sc, t = q['R'], q['sc'], q['t']
    ax = np.eye(3)
    n = R @ ax[thin]
    if n @ (t * [1, 0, 1]) < 0:
        n = -n
    k = lambda s: int(np.clip(round(D * s / 0.1), 1, 8))
    nu, nv = k(su * sc[u] * 2), k(sv * sc[v] * 2)
    b = min(0.014, su * 0.35, sv * 0.35, th * 1.2)
    gu = np.linspace(-su + b, su - b, nu + 1)
    gv = np.linspace(-sv + b, sv - b, nv + 1)
    def lift(P):
        out = []
        for p in P:
            hit = tree.ray_cast(Vector(p + n * 0.3), Vector(-n), 0.6)
            out.append(0.3 - hit[3] if hit[0] is not None else np.nan)
        return A(out)
    loc = lambda x, y: ((x[..., None] * ax[u] + y[..., None] * ax[v]) * sc) @ R.T + t
    X, Y = np.meshgrid(gu, gv, indexing='ij')
    P = loc(X, Y).reshape(-1, 3)
    w = lift(P)
    good = np.isfinite(w)
    if good.sum() < max(2, len(w) * 0.6) or abs(np.nanmedian(w)) > 0.14:
        return None
    w = np.where(good, w, np.nanmedian(w))
    T_ = th * sc[thin]
    w = np.clip(w, np.median(w) - 0.13, np.median(w) + 0.13)
    front = P + n * (w + np.clip(T_ - np.mean(w), max(0.012, T_ * 0.9), T_ * 2 + 0.03))[:, None]
    m = nv + 1
    idx = lambda i, j: i * m + j
    T = []
    for i in range(nu):
        for j in range(nv):
            T += [(idx(i, j), idx(i + 1, j), idx(i, j + 1)), (idx(i + 1, j), idx(i + 1, j + 1), idx(i, j + 1))]
    rim = [idx(i, 0) for i in range(nu)] + [idx(nu, j) for j in range(nv)] + [idx(i, nv) for i in range(nu, 0, -1)] + [idx(0, j) for j in range(nv, 0, -1)]
    # bend the normals with the surface
    G = front.reshape(nu + 1, nv + 1, 3)
    du = np.gradient(G, axis=0)
    dv = np.gradient(G, axis=1)
    N = unit(np.cross(du, dv)).reshape(-1, 3)
    N *= np.sign(N @ n)[:, None]
    c = X.reshape(-1), Y.reshape(-1)
    out = unit(((np.stack([np.sign(c[0]) * (np.abs(c[0]) > su - b - 1e-6), np.sign(c[1]) * (np.abs(c[1]) > sv - b - 1e-6)], 1) @ A([ax[u], ax[v]])) * 1.0) @ R.T)
    o = out[rim]
    V = [front, front[rim] + o * b - n * b * 0.9, front[rim] + o * b - n * (2 * th * sc[thin] + 0.02)]
    NN = [N, o + n * 0.15, o]
    base, L = len(front), len(rim)
    for i in range(L):
        j = (i + 1) % L
        T += [(rim[i], rim[j], base + i), (rim[j], base + j, base + i), (base + i, base + j, base + L + i), (base + j, base + L + j, base + L + i)]
    return face(np.concatenate(V), np.concatenate(NN), A(T))


# ---------- what nobody can see ----------
DIRS = []
for _i in range(40):
    _y = 1 - 2 * (_i + 0.5) / 40
    _a, _r = _i * 2.39996, math.sqrt(1 - _y * _y)
    DIRS.append((_r * math.cos(_a), _y, _r * math.sin(_a)))
DIRS = A(DIRS)


def seen(V, T, tree, off):
    """Which triangles can see the sky, with only their own joint in the way."""
    a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    n = unit(np.cross(b - a, c - a))
    mid = (a + b + c) / 3 + n * off
    ok = np.zeros(len(T), bool)
    order = np.argsort(-(n @ DIRS.T), axis=1)[:, :18]
    for i in range(len(T)):
        s = Vector(mid[i])
        for k in order[i]:
            if tree.ray_cast(s, Vector(DIRS[k]), 6)[0] is None:
                ok[i] = True
                break
    see = np.zeros(len(V), bool)
    see[T[ok].reshape(-1)] = True
    return see[T].any(1)


def compact(V, T, *more):
    use, new = np.unique(T, return_inverse=True)
    return (V[use], new.reshape(-1, 3), *[m[use] for m in more])


def build(name, rows):
    """rows: {joint: line of the mesh file}. Gives pieces for tools/blender-models.py."""
    spec = json.load(open(FILE))[name]
    o, joints, parts = spec['o'], spec['joints'], spec['parts']
    o['name'] = name
    held = set()
    for q in parts:  # a hand that holds something is a fist
        if q['joint'] in ('foreL', 'foreR') and q['kind'] in ('cyl', 'cap', 'box', 'tor') and q['o'].get('hold', 1):
            wy = o['chest'] - 0.04 - o['al'] - o['fl']
            if q['y'] < wy + 0.02 or q['o'].get('hold'):
                held.add(q['joint'][-1])
    crowd = None
    if name not in BOSS:
        import blender_crowd as crowd
        crowd.tune(o)
        parts = [q for q in parts if not (name in crowd.DROP and crowd.DROP[name](q))]
    S, F = (crowd or sys.modules[__name__]).body(o, joints, held)
    if name in BOSS:  # bosses get their clothes, hats and tools from tools/blender_bosses.py; rigs.js only knows roughly where they are
        import blender_bosses
        if name in blender_bosses.BOSSES:
            parts = []
    if o.get('bare'):  # joints that are only what rigs.js says
        S = [s for s in S if s.joint not in o['bare']]
    extra, flat = own(parts)
    S += extra
    if name in BOSS:  # tools/blender_bosses.py may change or add shapes: shapes(name, o, joints, S) gives the new list
        S = blender_bosses.shapes(name, o, joints, S)
    elif name in crowd.MORE:
        S = crowd.MORE[name](o, joints, S)
    # patches and buttons: each lies on what was there before it
    ground = {}
    for s in S:
        if s.tag == 'big' and s.joint in {q['joint'] for q, _ in flat}:
            v, t = s.draft()
            ground.setdefault(s.joint, []).append((v, t))
    def tree_of(j):
        P, Q, n = [], [], 0
        for v, t in ground.get(j, []):
            P.append(v), Q.append(t + n)
            n += len(v)
        return BVHTree.FromPolygons(np.concatenate(P).tolist(), np.concatenate(Q).tolist()) if n else None
    trees = {}
    for q, thin in flat:
        j = q['joint']
        if j not in trees:
            trees[j] = tree_of(j)
        def f(D, q=q, thin=thin, tree=trees[j]):
            if thin < 0:
                return stud(q, D, tree)
            m = panel(q, thin, D, tree) if tree else None
            if m is None:
                V, N, T = boxy(*q['args'][:3], D, q['args'][3] if len(q['args']) > 3 else None)
                m = (V * q['sc']) @ q['R'].T + q['t'], unit(N / q['sc']) @ q['R'].T, T
            return m
        S.append(Hard(j, f, q['col']))
        if thin >= 0 or q['kind'] == 'cyl':
            v, _, t = f(1.0)
            ground.setdefault(j, []).append((v, t))
            trees.pop(j)
    # bands around an arm or a leg are as wide as the arm is
    for q in parts:
        if q['joint'][:-1] in ('fore', 'shin') and q['kind'] in ('cyl', 'tor'):
            limb = next((s for s in S if s.joint == q['joint'] and s.tag == 'limb'), None)
            ax, m = joints[q['joint']][1], abs(q['R'][1])
            if limb and abs(q['x'] - ax[0]) < 0.05 and abs(q['z'] - ax[2]) < 0.05 and m[1 if q['kind'] == 'cyl' else 2] > 0.95 and min(q['args'][:2] if q['kind'] == 'cyl' else q['args'][:1]) > 0.6 * (o['ft'] if q['joint'][:-1] == 'fore' else o['lt'] * 0.7):
                v = limb.raw[0]
                hh = q['args'][2] / 2 if q['kind'] == 'cyl' else q['args'][1]
                v = v[np.abs(v[:, 1] - q['y']) < hh + 0.02]
                if len(v):
                    c = (v.max(0) + v.min(0)) / 2
                    big = np.hypot(v[:, 0] - c[0], v[:, 2] - c[2]).max()
                    r = min(q['args'][:2]) if q['kind'] == 'cyl' else q['args'][0]
                    grow = max(1, (big * 1.13 + 0.008) / r)
                    if os.environ.get('COUNT'):
                        print('band', q['joint'], r, big, grow)
                    q['sc'] *= [grow, 1, grow] if q['kind'] == 'cyl' else [grow, grow, 1]
                    q['t'][[0, 2]] = c[[0, 2]]
    # cut away what is hidden, before anything is made simpler
    by = {}
    for s in S:
        by.setdefault(s.joint, []).append(s)
    for j, group in by.items():
        P, Q, n = [], [], 0
        for s in group:
            v, t = s.draft()
            P.append(v), Q.append(t + n)
            n += len(v)
        tree = BVHTree.FromPolygons(np.concatenate(P).tolist(), np.concatenate(Q).tolist())
        for s in group:
            s.tree = tree
            if isinstance(s, Soft):
                v, t = s.raw
                s.keep = seen(v, t, tree, 0.004)
                s.part = max(0.25, float(s.keep.mean()))
                s.near = BVHTree.FromPolygons(v.tolist(), t.tolist())
    want = o.get('tris') or (8200 if name in BOSS else 5000)
    least = (0.72, 1.0) if name in BOSS else (0.84, 1.3)  # how coarse and how fine the exact shapes may be
    def everything(D):
        out, shown = [], set()
        for s in S:
            if isinstance(s, Soft) and not len(s.raw[1]):
                continue
            V, N, T, C = s.mesh(D if isinstance(s, Soft) else np.clip(D, least[0] if name in BOSS else min(least[0], D * 1.3), least[1]))
            if len(T):
                if isinstance(s, Soft):  # as visible as the fine skin was at the same spot
                    k = np.zeros(len(T), bool)
                    a = V[T]
                    for w in ((1, 1, 1), (4, 1, 1), (1, 4, 1), (1, 1, 4)):
                        q = (a * A(w)[None, :, None]).sum(1) / sum(w)
                        k |= A([s.keep[s.near.find_nearest(Vector(x))[2]] for x in q])
                else:
                    k = seen(V, T, s.tree, 0.02)
                if not k.any():
                    if s.joint in shown:
                        continue
                    k[:] = True
                shown.add(s.joint)
                V, T, N, C = compact(V, T[k], N, C)
            if len(T):
                calm = np.zeros((len(V), 1))
                if s.calm:
                    calm = 0.9 * (1 - step(0.75, 1.1, np.linalg.norm(V - s.calm[0], axis=1) / s.calm[1]))[:, None]
                if s.tag == 'limb':
                    calm = np.maximum(calm, 0.8)
                m = (V, N, T, np.concatenate([C, calm], 1))
                out.append((s.joint, s.turn(m) if getattr(s, 'turn', None) else m))
        return out, sum(len(m[2]) for _, m in out)
    D, best = 1.0, None
    for _ in range(4):
        out, n = everything(D)
        if n <= want * 1.04 and (best is None or n > best[1]):
            best = out, n
        if want * 0.95 <= n <= want * 1.02:
            break
        D *= math.sqrt(want / n) * (0.99 if n > want else 1)
        if D > 2:
            D = 2.0
            best = everything(D)
            break
    if best is None:
        best = everything(D * 0.93)
    out, n = best
    if os.environ.get('COUNT'):
        print(name, round(D, 2), ' '.join(f'{s.joint}{"~" if isinstance(s, Soft) else ""}{len(s.mesh(D if isinstance(s, Soft) else np.clip(D, *least))[2])}' for s in S))
    # the head hangs a little to one side
    ti = F['tilt']
    if ti:
        kids = {'head'} | {j for j, (up, _) in joints.items() if up == 'head'}
        R = matrix(0, 0, 0, {'rz': ti, 'ry': F.get('look', 0)})[0]
        c = A(joints['head'][1])
        out = [(j, ((m[0] - c) @ R.T + c, m[1] @ R.T, m[2], m[3]) if j in kids else m) for j, m in out]
    if name not in BOSS:  # a smaller head, pushed forward: less of a doll
        kids, more = {'head'}, True
        while more:
            more = {j for j, (up, _) in joints.items() if up in kids} - kids
            kids |= more
        c, k_ = A(joints['head'][1]), o['headSize']
        out = [(j, ((m[0] - c) * k_ + c + [0, -0.012, 0.035], *m[1:]) if j in kids else m) for j, m in out]
        bend = crowd.warp(o, joints)
        out = [(j, (bend(j, m[0]), *m[1:])) for j, m in out]
        for j in rows:  # the joints move along. From the numbers of rigs.js, so doing it twice changes nothing
            at = bend(j, [joints[j][1]])[0] * SCALE
            rows[j] = re.sub(r'pivot = \{[^}]*\}', 'pivot = { %.3f, %.3f, %.3f }' % tuple(at), rows[j])
    pieces = []
    for j, row in rows.items():
        V, N, T, C, k = [], [], [], [], 0
        for jj, m in out:
            if jj == j:
                V.append(m[0]), N.append(m[1]), T.append(m[2] + k), C.append(m[3])
                k += len(m[0])
        assert V, name + ': nothing on ' + j
        pieces.append(dict(V=np.concatenate(V) * SCALE, N=np.concatenate(N), T=np.concatenate(T), C=np.clip(np.concatenate(C)[:, :3], 0, 255), least=np.concatenate(C)[:, 3], at=np.zeros(3), row=row))
    return pieces, D
