# Hard shapes with exact edges for the bosses foreman, tyreking, frost and ringmaster: beams, plates, stars, tyres, chains, ice.
from figure import *
from mathutils.geometry import tessellate_polygon


def put(f, joint, make, at=(0, 0, 0), R=None, col='#ffffff'):
    """make(detail) -> points, normals, triangles, turned by R and moved to `at`. A colour function gets the points as they were before."""
    R = np.eye(3) if R is None else R
    at = A(at, float)
    c = (lambda V: col((V - at) @ R)) if callable(col) else col
    def g(D):
        V, N, T = make(D)
        return V @ R.T + at, N @ R.T, T
    return f.hard(joint, g, c)


def prism(line, deep, bevel=0.0):
    """An outline of [x, y] points (any shape, no holes), as thick as `deep` along z, with flat faces. bevel: how far the edge is cut off."""
    P = A(line, float)
    if np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1]) < 0:
        P = P[::-1]
    n = len(P)
    e = unit(np.roll(P, -1, 0) - P)
    out = np.stack([e[:, 1], -e[:, 0]], 1)
    m = np.roll(out, 1, 0) + out
    Q = P - m / np.maximum((m * m).sum(1, keepdims=True) / 2, 0.5) * bevel
    tri = [t for t in tessellate_polygon([[Vector((*p, 0)) for p in Q]])]
    h = deep / 2
    V, N, T = [], [], []
    def add(v, nn, t):
        T.extend([[a + len(V) for a in q] for q in t])
        V.extend(v), N.extend([nn] * len(v))
    for s in (1, -1):
        add([[*q, s * h] for q in Q], [0, 0, s], tri)
    for i in range(n):
        j, o = (i + 1) % n, out[i]
        add([[*P[i], h - bevel], [*P[j], h - bevel], [*P[j], bevel - h], [*P[i], bevel - h]], [*o, 0], [(0, 1, 2), (0, 2, 3)])
        if bevel:
            for s in (1, -1):
                add([[*P[i], s * (h - bevel)], [*P[j], s * (h - bevel)], [*Q[j], s * h], [*Q[i], s * h]], [*(o * 0.7), s * 0.7], [(0, 1, 2), (0, 2, 3)])
    V, N, T = A(V, float), A(N, float), A(T)
    return B.face(V, N, T)


def plate(f, joint, line, deep, col, at=(0, 0, 0), R=None, bevel=0.0):
    return put(f, joint, lambda D: prism(line, deep, bevel), at, R, col)


def beam(f, joint, a, b, w, h, col, roll=0.0, t=0.3):
    """A steel I-beam from a to b. w, h: width and height of the I; t: how thick, as part of them."""
    a, b = A(a, float), A(b, float)
    d = b - a
    L = np.linalg.norm(d)
    z = d / L
    x = unit(np.cross([0, 1.0, 0.001], z))
    x, y = x * math.cos(roll) + np.cross(z, x) * math.sin(roll), np.cross(z, x) * math.cos(roll) - x * math.sin(roll)
    u, v, k = w / 2, h / 2, w * t / 2
    q = h * t * 0.62
    line = [[-u, -v], [u, -v], [u, q - v], [k, q - v], [k, v - q], [u, v - q], [u, v], [-u, v], [-u, v - q], [-k, v - q], [-k, q - v], [-u, q - v]]
    return put(f, joint, lambda D: prism(line, L), (a + b) / 2, np.stack([x, y, z], 1), col)


def star(r, dent=0.5, points=5, turn=0.0):
    a = np.arange(points * 2) * math.pi / points + turn
    k = np.where(np.arange(points * 2) % 2, r * dent, r)
    return np.stack([np.sin(a) * k, np.cos(a) * k], 1)


def gem(r, deep, dent=0.5, points=5):
    """A star that is thick in the middle and sharp at the edge."""
    S = star(r, dent, points)
    n = len(S)
    V, N, T = [], [], []
    for s in (1, -1):
        for i in range(n):
            t = [[*S[i], 0], [*S[(i + 1) % n], 0], [0, 0, s * deep]]
            c = np.cross(A(t[1]) - A(t[0]), A(t[2]) - A(t[0]))
            c = unit(c * (1 if c[2] * s > 0 else -1))
            T.append([len(V) + q for q in range(3)])
            V += t
            N += [c] * 3
    return B.face(A(V, float), A(N, float), A(T))


def shard(f, joint, a, b, r, col, sides=5, neck=0.62, seed=0, flat=1.0):
    """A crystal of ice from a to b: straight faces, thickest at `neck` part of its length from the tip."""
    a, b = A(a, float), A(b, float)
    d = unit(b - a)
    x = unit(np.cross(d, [0.3, 0.2, 1.0]))
    y = np.cross(d, x)
    rnd = np.random.RandomState(seed)
    ang = np.arange(sides) / sides * 2 * math.pi + seed + rnd.rand(sides) * 0.35
    ring = lambda c, q: A([c + (x * math.cos(t) + y * math.sin(t) * flat) * q for t in ang])
    mid = a + (b - a) * (1 - neck)
    R0, R1 = ring(a, r * 0.8), ring(mid, r)
    V, N, T = [], [], []
    for i in range(sides):
        j = (i + 1) % sides
        for t in ([R0[i], R0[j], R1[j]], [R0[i], R1[j], R1[i]], [R1[i], R1[j], b]):
            c = np.cross(t[1] - t[0], t[2] - t[0])
            c = unit(c * (1 if c @ (t[0] + t[1] + t[2] - 3 * (a + b) / 2) > 0 or c @ (t[0] - a - d * ((t[0] - a) @ d)) > 0 else -1))
            T.append([len(V) + q for q in range(3)])
            V += list(t)
            N += [c] * 3
    V, N, T = A(V), A(N), A(T)
    m = B.face(V, N, T)
    def shade(p):  # deep blue at the root, nearly white at the tip
        u = np.clip((p - a) @ d / np.linalg.norm(b - a), 0, 1)[:, None]
        return rgb(col) * (0.72 + 0.28 * u) + (255 - rgb(col)) * 0.75 * u ** 2.2
    return f.hard(joint, lambda D: m, shade)


def listed(shades, n):
    """One colour for every row of n points: only for shapes from grid(), which keep their points in order."""
    C = np.repeat(A([rgb(c) for c in shades]), n, 0)
    return lambda V: C


def grid(P, out, closed=True):
    """Rows of points become a skin. Rows that lie on each other make a sharp change of colour. out(points): roughly which way is outside."""
    P = A(P, float)
    k, n = P.shape[:2]
    if closed:
        du = np.roll(P, -1, 1) - np.roll(P, 1, 1)
    else:
        du = np.gradient(P, axis=1)
    N = np.zeros_like(P)
    for i in range(k):
        for step_ in (1, -1):  # the slope of the band on both sides of a row
            j = i + step_
            while 0 <= j < k and np.abs(P[j] - P[i]).max() < 1e-7:
                j += step_
            if 0 <= j < k:
                q = np.cross(du[i] + du[j], (P[j] - P[i]) * step_)
                N[i] += unit(q)
    V = P.reshape(-1, 3)
    N = unit(N.reshape(-1, 3))
    if (N * out(V)).sum() < 0:
        N = -N
    m = B.rings(P, N.reshape(P.shape), closed)
    return lambda D: m


def tower(f, joint, rows, shades, n=16, at=(0, 0, 0), R=None, turn=0.0, close=True, start=0.0):
    """A bent pipe in bands of one colour each, from low to high. rows: [x, y, z, radius, how much the ring leans to x, to z]. shades: one for each band.
    close: a lid on top. Good for hats, stockings and poles."""
    a = np.arange(n) / n * 2 * math.pi + turn
    ring = lambda q: np.stack([q[0] + np.sin(a) * q[3], q[1] + np.sin(a) * q[3] * (q[4] if len(q) > 4 else 0) + np.cos(a) * q[3] * (q[5] if len(q) > 5 else 0), q[2] + np.cos(a) * q[3]], 1)
    P, C = [], []
    for i, c in enumerate(shades):
        P += [ring(rows[i]), ring(rows[i + 1])]
        C += [c, c]
    if close:
        q = list(rows[-1])
        P += [ring(q), ring(q[:3] + [0.001] + q[4:])]
        C += [close if isinstance(close, str) else shades[-1]] * 2
    c = A([np.mean(p, 0) for p in P])
    if close:
        c[-2:] -= [0, 0.1, 0]
    return put(f, joint, grid(P, lambda V: V - np.repeat(c, n, 0)), at, R, listed(C, n))


def pleats(f, joint, x, z, rows, colours, n=8):
    """A trouser leg with stripes from top to bottom. rows: [height, radius, forward]. n: stripes in pairs."""
    m = n * 2
    a = np.arange(m + 1) / m * 2 * math.pi
    P, C = [], []
    for i in range(m):
        for t in (0, 1):
            P.append([[x + math.sin(a[i + t]) * r, y, z + dz + math.cos(a[i + t]) * r] for y, r, dz in rows])
            C.append(colours[i % 2])
    c = A([[x, y, z + dz] for y, r, dz in rows])
    P = A(P)
    N = unit((P - c[None]) * [1, 0.0, 1])
    T = []
    k = len(rows)
    for i in range(m):
        for j in range(k - 1):
            q = i * 2 * k + j
            T += [(q, q + 1, q + k), (q + k, q + 1, q + k + 1)]
    V, NN, T = B.face(P.reshape(-1, 3), N.reshape(-1, 3), A(T))
    S = np.repeat(A([rgb(c) for c in C]), k, 0)
    return f.hard(joint, lambda D: (V, NN, T), lambda V: S)


def tyre(f, joint, at, r, t, w, col='#2c2a3d', wall='#f3ead2', R=None, lugs=12, worn=(), tread=None):
    """r: from the middle to the tread. t: how thick the rubber is, w: half the width of the tyre (along its axle, y). wall: the colour of the stripe on its side."""
    prof = [(1.0, 0.5), (0.95, 0.6), (0.95, 0.6), (0.74, 0.93), (0.74, 0.93), (0.4, 1.0), (0.0, 0.62)]  # (how far out, how far up): the upper half, from the tread to the hole
    rows = prof + [(u, -v) for u, v in prof[::-1]]
    rows = [(1.0, -0.5)] + rows
    n = lugs * 2
    a = np.arange(n) / n * 2 * math.pi
    P = []
    for u, v in rows:
        rr = np.full(n, r - t + u * t)
        if u >= 0.9:
            rr = rr - np.where(np.arange(n) % 2, 0.22 if u > 0.97 else 0.1, 0) * t
        b = a + (math.pi / lugs * 0.45 * np.sign(v) if u > 0.97 else 0)
        P.append(np.stack([np.sin(b) * rr, np.full(n, v * w), np.cos(b) * rr], 1))
    P = A(P)
    mid = np.stack([np.sin(a) * (r - t * 0.45), 0 * a, np.cos(a) * (r - t * 0.45)], 1)
    shades = [rgb(tread) if tread else np.clip(rgb(col) * 1.6 + 16, 0, 255)] * 2 + [rgb(wall)] * 2 + [rgb(col)] * 2 + [rgb(col) * 0.55]
    shades = [shades[0]] + shades + shades[::-1]
    return put(f, joint, grid(P, lambda V: V - np.tile(mid, (len(rows), 1))), at, R, listed(shades, n))


def chain(f, joint, pts, size, col, every=1.5):
    """Links along a line of points. size: how long one link is."""
    p = A(pts, float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    n = max(2, int(round(s[-1] / (size * every / 2))))
    at = lambda q: A([np.interp(q, s, p[:, i]) for i in range(3)])
    for i in range(n):
        q = (i + 0.5) / n * s[-1]
        d = unit(at(min(q + 0.03, s[-1])) - at(max(q - 0.03, 0)))
        x = unit(np.cross(d, [0.1, 0.2, 1.0]))
        z = np.cross(x, d)
        if i % 2:
            x, z = z, -x
        R = np.stack([x, d, z], 1)
        def link(D):
            m = 10 if D > 0.8 else 8
            a = np.arange(m) / m * 2 * math.pi
            c = np.stack([np.cos(a) * size * 0.27, np.sin(a) * size * 0.45, 0 * a], 1)
            o = unit(np.stack([np.cos(a), np.sin(a) * 0.8, 0 * a], 1))
            b = np.arange(4) / 4 * 2 * math.pi + math.pi / 4
            N = o[:, None] * np.cos(b)[None, :, None] + A([0, 0, 1.0]) * np.sin(b)[None, :, None]
            V = c[:, None] + N * size * 0.13
            return B.rings(np.concatenate([V, V[:1]]), np.concatenate([N, N[:1]]))
        put(f, joint, link, at(q), R, col)


def bolt(f, joint, at, r, col, R=None):
    """A six-sided bolt head; it points along z before R."""
    return plate(f, joint, star(r, 1.0, 3), r * 0.9, col, at, R, r * 0.18)
