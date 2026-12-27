# Sculpting for tools/blender_things.py: shapes are described as distances ("how far is this point from the skin"), which lets
# parts flow into each other like clay. Everything is in metres; models face +Z. A skin is (distance function, colour).
import math
import numpy as np
import bpy, bmesh

V3 = lambda *a: np.array(a, float)


def turn(rx=0, ry=0, rz=0):
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    return (np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]))


class F:
    """A distance function that knows its bounding box."""
    def __init__(self, f, lo, hi):
        self.f, self.lo, self.hi = f, np.array(lo, float), np.array(hi, float)
    def __call__(self, p):
        return self.f(p)


def egg(c, r, rx=0, ry=0, rz=0):
    c, r = np.array(c, float), np.broadcast_to(np.array(r, float), 3)
    m = turn(rx, ry, rz)
    big = np.abs(m) @ r
    def f(p):
        q = (p - c) @ m
        a = np.linalg.norm(q / r, axis=-1)
        b = np.linalg.norm(q / (r * r), axis=-1)
        return a * (a - 1) / np.maximum(b, 1e-6)
    out = F(f, c - big, c + big)
    out.egg = c, r, m
    return out


def globe(f, n):
    """An egg needs no clay: an even net of n columns looks rounder with fewer triangles."""
    c, r, m = f.egg
    rows, V, T = max(4, round(n * 0.6)), [(0, 0, 1.0)], []
    for i in range(1, rows):
        a = i / rows * math.pi
        V += [(math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a)) for b in np.arange(n) * math.tau / n]
    V.append((0, 0, -1.0))
    last = len(V) - 1
    for j in range(n):
        k = (j + 1) % n
        T += [(0, 1 + j, 1 + k), (last, last - n + k, last - n + j)]
        for i in range(rows - 2):
            a, b = 1 + i * n, 1 + (i + 1) * n
            T += [(a + j, b + j, b + k), (a + j, b + k, a + k)]
    return (np.array(V) * r) @ m.T + c, np.array(T)


def limb(a, b, ra, rb):
    """A tapering limb with round ends."""
    a, b = np.array(a, float), np.array(b, float)
    d, l2 = b - a, float(np.dot(b - a, b - a))
    def f(p):
        t = np.clip(((p - a) @ d) / l2, 0, 1)
        return np.linalg.norm(p - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)
    r = max(ra, rb)
    return F(f, np.minimum(a, b) - r, np.maximum(a, b) + r)


def brick(c, half, r=0.02, rx=0, ry=0, rz=0):
    c, h = np.array(c, float), np.array(half, float) - r
    m = turn(rx, ry, rz)
    big = np.abs(m) @ (h + r)
    def f(p):
        q = np.abs((p - c) @ m) - h
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
    return F(f, c - big, c + big)


def ring(c, R, r, rx=0, ry=0, rz=0, sy=1):
    c, m = np.array(c, float), turn(rx, ry, rz)
    big = np.abs(m) @ V3(R + r, R * sy + r, r)
    def f(p):
        q = (p - c) @ m
        return np.hypot(np.hypot(q[..., 0], q[..., 1] / sy) - R, q[..., 2]) - r
    return F(f, c - big, c + big)


def join(k, *fs):
    """Parts that flow into each other over a distance k."""
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            e = g(p)
            h = np.maximum(k - np.abs(d - e), 0) / max(k, 1e-9)
            d = np.minimum(d, e) - h * h * k * 0.25
        return d
    return F(f, np.min([g.lo for g in fs], 0) - k * 0.3, np.max([g.hi for g in fs], 0) + k * 0.3)


def cut(k, a, b):
    """a without b, with a soft rim."""
    def f(p):
        d, e = a(p), -b(p)
        h = np.maximum(k - np.abs(d - e), 0) / max(k, 1e-9)
        return np.maximum(d, e) + h * h * k * 0.25
    return F(f, a.lo, a.hi)


def both(k, a, b):
    def f(p):
        d, e = a(p), b(p)
        h = np.maximum(k - np.abs(d - e), 0) / max(k, 1e-9)
        return np.maximum(d, e) + h * h * k * 0.25
    return F(f, np.maximum(a.lo, b.lo) - 0.01, np.minimum(a.hi, b.hi) + 0.01)


def grow(a, r):
    return F(lambda p: a(p) - r, a.lo - r, a.hi + r)


def patch(base, area, lift=0.008, soft=0.012):
    """A coloured patch that lies on a skin, with a clean round edge. Give it to `mesh` together with under=base."""
    g = both(soft, grow(base, lift), area)
    g.under = base
    return g


def band(base, c, n, wide, lift=0.02):
    """A collar or a stripe: everything of the skin between two planes."""
    c, n = np.array(c, float), np.array(n, float) / np.linalg.norm(n)
    return patch(base, F(lambda p: np.abs((p - c) @ n) - wide, base.lo - lift, base.hi + lift), lift, min(0.02, lift * 1.2))


def chain(points, radii, k=0.03):
    return join(k, *[limb(points[i], points[i + 1], radii[i], radii[i + 1]) for i in range(len(points) - 1)])


def bow(points, radii, n=8):
    """A tail or a handle: a smooth curve through the points."""
    P, R, out, rr = np.array(points, float), np.array(radii, float), [], []
    pad = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    for i in range(len(P) - 1):
        for t in np.linspace(0, 1, n, endpoint=i == len(P) - 2):
            a, b, c, d = pad[i:i + 4]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
            rr.append(R[i] + (R[i + 1] - R[i]) * t)
    return chain(out, rr, 0.002)


def front(f, x, y, z0=1.4, back=False):
    """The spot on the skin straight in front of (x, y)."""
    z = np.linspace(z0, -z0, 1400) * (-1 if back else 1)
    d = f(np.stack([np.full_like(z, x), np.full_like(z, y), z], -1))
    i = int(np.argmax(d < 0))
    return V3(x, y, z[i])


def out_of(f, p, e=0.004):
    p = np.asarray(p, float)
    g = np.stack([f(p + np.eye(3)[a] * e) - f(p - np.eye(3)[a] * e) for a in range(3)], -1)
    return g / np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-9)


def raw(f, h):
    """Surface nets: one corner per cell that the skin passes through."""
    lo, hi = f.lo - h * 2.5, f.hi + h * 2.5
    n = np.ceil((hi - lo) / h).astype(int) + 1
    ax = [lo[a] + np.arange(n[a]) * h for a in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing='ij'), -1)
    d = f(G)
    s = d < 0
    cells = s[:-1, :-1, :-1].astype(int)
    for a, b, c in np.ndindex(2, 2, 2):
        if a or b or c:
            cells = cells + s[a:n[0] - 1 + a, b:n[1] - 1 + b, c:n[2] - 1 + c]
    use = (cells > 0) & (cells < 8)
    idx = -np.ones(use.shape, int)
    idx[use] = np.arange(use.sum())
    I = np.argwhere(use)
    tot, cnt = np.zeros((len(I), 3)), np.zeros(len(I))
    for a in range(3):
        for u, v in np.ndindex(2, 2):
            p = I.copy()
            p[:, (a + 1) % 3] += u
            p[:, (a + 2) % 3] += v
            q = p.copy()
            q[:, a] += 1
            d0, d1 = d[tuple(p.T)], d[tuple(q.T)]
            x = (d0 < 0) != (d1 < 0)
            t = np.where(x, d0 / np.where(x, d0 - d1, 1), 0)
            at = lo + p * h
            at[:, a] += t * h
            tot[x] += at[x]
            cnt[x] += 1
    V, T = tot / np.maximum(cnt, 1)[:, None], []
    for a in range(3):
        u, v = (a + 1) % 3, (a + 2) % 3
        A = np.moveaxis(s, a, 0)
        E = np.argwhere(np.moveaxis(A[:-1] != A[1:], 0, a))
        E = E[(E[:, u] > 0) & (E[:, v] > 0)]
        q = []
        for du, dv in ((1, 1), (0, 1), (0, 0), (1, 0)):
            c = E.copy()
            c[:, u] -= du
            c[:, v] -= dv
            q.append(idx[tuple(c.T)])
        q = np.stack(q, 1)
        flip = ~s[tuple(E.T)]
        q[flip] = q[flip][:, ::-1]
        T += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    return V, np.concatenate(T)


def settle(f, V, steps=3):
    for _ in range(steps):
        V = V - np.clip(f(V), -0.02, 0.02)[:, None] * out_of(f, V) * 0.9
    return V


def slim(V, T, want):
    if len(T) <= want:
        return V, T
    m = bpy.data.meshes.new('m')
    m.from_pydata(V.tolist(), [], T.tolist())
    o = bpy.data.objects.new('o', m)
    bpy.context.scene.collection.objects.link(o)
    d = o.modifiers.new('d', 'DECIMATE')
    d.ratio = want / len(T)
    dg = bpy.context.evaluated_depsgraph_get()
    e = o.evaluated_get(dg).to_mesh()
    e.calc_loop_triangles()
    V = np.array([v.co[:] for v in e.vertices]).reshape(-1, 3)
    T = np.array([t.vertices[:] for t in e.loop_triangles], int).reshape(-1, 3)
    o.evaluated_get(dg).to_mesh_clear()
    bpy.data.objects.remove(o, do_unlink=True)
    return V, T


def build(skins, budget, floor=70):
    """skins: [(function, '#colour', weight)] of one joint -> V, N, T, C. What is hidden inside a neighbour is left away."""
    made, out, n = [], [[], [], [], []], 0
    def seen(f, V, T, deep):
        hide = np.zeros(len(T), bool)
        for g, *_ in skins:
            if g is not f:
                hide |= (g(V[T]) < -deep).all(1)
        return T[~hide]
    for f, col, *w in skins:
        size, w = float((f.hi - f.lo).max()), w[0] if w else 1
        V, T = globe(f, 12) if hasattr(f, 'egg') else raw(f, max(min(size / 56, float((f.hi - f.lo).min()) / 10), size / 100, 0.002))
        if not hasattr(f, 'egg'):
            V = settle(f, V)
        T = seen(f, V, T, 0.012 + size * 0.01)
        a = 0.5 * np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1).sum()
        made.append([f, col, V, T, max(a, 1e-6) ** 0.5 * w])
    all_ = sum(m[4] for m in made)
    for f, col, V, T, a in made:
        want = budget * a / all_
        if hasattr(f, 'egg'):
            V, T = globe(f, int(np.clip(math.sqrt(want * 1.7), 9, 24)))
        else:
            use, T = np.unique(T, return_inverse=True)
            V, T = slim(V[use], T.reshape(-1, 3), max(floor, int(want)))
            V = settle(f, V, 2)
        T = seen(f, V, T, 0.004)
        if not len(T):
            continue
        use, T = np.unique(T, return_inverse=True)
        V, T = V[use], T.reshape(-1, 3)
        out[0].append(V), out[1].append(out_of(f, V)), out[2].append(T + n), out[3].append(np.tile(hue(col), (len(V), 1)))
        n += len(V)
    return [np.concatenate(o) for o in out]


hue = lambda col: np.array([int(col[i:i + 2], 16) for i in (1, 3, 5)], float)


# ---------- Turned and drawn shapes: finished pieces (V, N, T, C) that go straight into the model ----------
def facets(V, T, limit=0.9):
    """Normals that are smooth on round parts and sharp at real edges."""
    V, T = np.asarray(V, float), np.asarray(T, int)
    n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    keep = np.linalg.norm(n, axis=1) > 1e-9
    T, n = T[keep], n[keep]
    u = n / np.linalg.norm(n, axis=1, keepdims=True)
    at = {}
    for k, t in enumerate(T):
        for i in t:
            at.setdefault(int(i), []).append(k)
    NV, NN, NT, seen = [], [], np.zeros_like(T), {}
    for k, t in enumerate(T):
        for c, i in enumerate(t):
            q = sum(n[j] for j in at[int(i)] if np.dot(u[j], u[k]) > math.cos(limit))
            q = q / max(1e-9, np.linalg.norm(q))
            key = (int(i), *np.round(q, 1))
            if key not in seen:
                seen[key] = len(NV)
                NV.append(V[i]), NN.append(q)
            NT[k, c] = seen[key]
    return np.array(NV), np.array(NN), NT


def spin(prof, n, col, at=(0, 0, 0), axis='y', wave=None, limit=0.6, flip=False, rx=0, ry=0, rz=0):
    """Turned on a lathe: prof is a list of (radius, height). `wave(k, angle)` may change the radius and height of line k."""
    V, T = [], []
    for k, (r, h) in enumerate(prof):
        for j in range(n):
            a = j / n * math.tau
            dr, dh = wave(k, a) if wave else (0, 0)
            V.append(((r + dr) * math.sin(a), h + dh, (r + dr) * math.cos(a)))
        if k:
            for j in range(n):
                a, b, c, d = (k - 1) * n + j, (k - 1) * n + (j + 1) % n, k * n + j, k * n + (j + 1) % n
                if prof[k - 1][0] > 1e-6:
                    T.append((a, b, c))
                if r > 1e-6:
                    T.append((b, d, c))
    V = np.array(V, float)
    for k, (r, h) in enumerate(prof):  # one point where it closes
        if r <= 1e-6:
            V[k * n:(k + 1) * n] = V[k * n]
    key, inv = np.unique(np.round(V, 6), axis=0, return_inverse=True)
    V, N, T = facets(key, inv.reshape(-1)[np.array(T)][:, ::-1 if flip else 1], limit)
    m = turn(rx, ry, rz)
    if axis == 'x':
        m = m @ np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1]], float)
    if axis == 'z':
        m = m @ np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)
    return V @ m.T + np.array(at, float), N @ m.T, T, np.tile(hue(col), (len(V), 1))


def blade(points, half, col, thick=0.02, sag=0.25, dark=0.72, teeth=0.0):
    """A leaf: a midrib through the points, sides that hang down a little, a lighter middle. half: width at each point."""
    P, W = np.array(points, float), np.array(half, float)
    V, T, C, c = [], [], [], hue(col)
    for i, p in enumerate(P):
        d = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        side = np.cross(V3(0, 1, 0), d)
        side /= max(1e-9, np.linalg.norm(side))
        up = np.cross(d, side)
        up /= max(1e-9, np.linalg.norm(up))
        w = W[i] * (1 - teeth * (i % 2))
        for s in (-1, 0, 1):
            V.append(p + side * s * w - up * abs(s) * w * sag), C.append(np.minimum(255, c * (1.06 if s == 0 else 0.92)))
        for s in (-1, 0, 1):
            V.append(p + side * s * w * 0.96 - up * (abs(s) * w * sag + thick)), C.append(c * dark)
        if i:
            a, b = (i - 1) * 6, i * 6
            T += [(a, b, a + 1), (b, b + 1, a + 1), (a + 1, b + 1, a + 2), (b + 1, b + 2, a + 2)]
            T += [(a + 3, a + 4, b + 3), (b + 3, a + 4, b + 4), (a + 4, a + 5, b + 4), (b + 4, a + 5, b + 5)]
            T += [(a, a + 3, b), (b, a + 3, b + 3), (a + 2, b + 2, a + 5), (b + 2, b + 5, a + 5)]
    V, T, C = np.array(V), np.array(T), np.array(C)
    n = np.cross(V[T[0][1]] - V[T[0][0]], V[T[0][2]] - V[T[0][0]])
    if n[1] < 0:
        T = T[:, ::-1]
    NV, NN, NT = facets(V, T, 0.8)
    near = [int(np.argmin(((V - v) ** 2).sum(1))) for v in NV]
    return NV, NN, NT, C[near]


def tube(points, radii, col, n=8):
    """A rod through points, with closed ends."""
    P, V, T = np.array(points, float), [], []
    R = np.broadcast_to(np.array(radii, float), len(P))
    ref = V3(0.31, 0.2, 0.93)
    for i, p in enumerate(P):
        d = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        d = d / np.linalg.norm(d)
        a = np.cross(d, ref)
        a /= np.linalg.norm(a)
        b = np.cross(d, a)
        V += [p + (a * math.cos(q) + b * math.sin(q)) * R[i] for q in np.arange(n) * math.tau / n]
        if i:
            for j in range(n):
                k = (j + 1) % n
                T += [((i - 1) * n + j, (i - 1) * n + k, i * n + j), ((i - 1) * n + k, i * n + k, i * n + j)]
    V += [P[0], P[-1]]
    L = len(P) - 1
    for j in range(n):
        k = (j + 1) % n
        T += [(len(V) - 2, k, j), (len(V) - 1, L * n + j, L * n + k)]
    V, N, T = facets(V, T, 0.9)
    return V, N, T, np.tile(hue(col), (len(V), 1))


def puck(c, R, half, r=0.02, axis=0):
    """A disc with round rims: axis 0 = x, 1 = y, 2 = z."""
    c = np.array(c, float)
    big = np.full(3, float(R))
    big[axis] = half
    o = [a for a in range(3) if a != axis]
    def f(p):
        q = p - c
        u, v = np.hypot(q[..., o[0]], q[..., o[1]]) - R + r, np.abs(q[..., axis]) - half + r
        return np.hypot(np.maximum(u, 0), np.maximum(v, 0)) + np.minimum(np.maximum(u, v), 0) - r
    return F(f, c - big, c + big)
