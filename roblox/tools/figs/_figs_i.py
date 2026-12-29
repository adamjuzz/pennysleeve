# Small things that the late bosses share: mushrooms, shelf fungus, stars, rounded plates.
from figure import *
slope = B.slope


def along(d):
    """The turn (rx, rz) that points something upright along d."""
    d = unit(A(d, float))
    return dict(rx=math.atan2(d[2], d[1]), rz=-math.asin(np.clip(d[0], -1, 1)))


def rows_(R, y0, y1):
    """A colour ramp along the height of a hat, belly ...: [(y, colour), ...]."""
    ys, cs = zip(*R)
    cs = A([rgb(c) for c in cs])
    return lambda V: np.stack([np.interp(V[:, 1], ys, cs[:, i]) for i in range(3)], 1)


def turned(f, joint, at, prof, col, n=9, d=(0, 1, 0), sharp=False, R=None):
    """A lathe shape with exactly n sides, standing along d: far fewer triangles than wheel(). sharp: hard corners. R: a turn of your own."""
    t = along(d)
    R = spin(t['rx'], 0, t['rz']) if R is None else R
    P = [A(p, float) for p in prof]
    if sharp:
        rows = []
        for a, b in zip(P, P[1:]):
            s = unit(b - a)
            rows += [(*a, s[1], -s[0]), (*b, s[1], -s[0])]
    else:
        rows = B.soften(P, 0.0001)
        rows = [(*p, *unit(unit(P[min(i + 1, len(P) - 1)] - p) + unit(p - P[max(i - 1, 0)]))[[1, 0]] * [1, -1]) for i, p in enumerate(P)]
    V, N, T = B.turn_profile(rows, n)
    return f.hard(joint, lambda D: (V @ R.T + A(at, float), N @ R.T, T), col)


def dot(f, joint, at, d, r, high, col, n=6):
    """A flat lump on something: spots, nails, links, buttons. 18 triangles."""
    return turned(f, joint, at, [[r, 0], [r * 0.72, high], [0.0001, high * 1.2]], col, n, d)


def shroom(f, joint, foot, neck, r, col, stem='#f6e6c0', spots=4, d=None, seed=1, flat=0.72, thick=0.3, soft=0):
    """A toadstool from foot to neck with a cap of radius r. soft: triangles, for a big wavy cap."""
    foot, neck = A(foot, float), A(neck, float)
    d = unit(A(d if d is not None else neck - foot, float))
    f.rod(joint, [[*foot, r * thick * 1.15], [*((foot + neck) / 2 + d * r * 0.05), r * thick * 0.85], [*(neck + d * r * 0.1), r * thick]], stem, 6)
    t = along(d)
    R = spin(t['rx'], 0, t['rz'])
    at = lambda a, h, k: neck + R @ A([math.sin(a) * r * k, r * h, math.cos(a) * r * k])
    c = rgb(col)
    gills = lambda V: 1 - step(0.02 * r, 0.1 * r, (V - neck) @ d)
    tone = paint(c, (np.clip(c * 1.12 + 26, 0, 255), lambda V: step(0.35 * r, 0.8 * r, (V - neck) @ d)), ('#ffe9b8', gills))
    if soft:
        def cap(p):
            q = (p - neck) @ R
            w = np.arctan2(q[:, 0], q[:, 2])
            k = r * (1 + 0.05 * np.sin(w * 5 + seed))
            dome = ell([0, 0, 0], [1, flat, 1])(q / k[:, None]) * r * 0.8
            return smax(dome, -(q[:, 1] - r * 0.25 * np.clip(1 - np.hypot(q[:, 0], q[:, 2]) / r, 0, 1) + 0.02 * r), 0.02)
        f.soft(joint, cap, tone, soft)
    else:
        turned(f, joint, neck, [[r * 0.25, r * 0.1], [r * 0.95, -r * 0.04], [r, r * 0.08], [r * 0.82, r * flat * 0.62], [r * 0.45, r * flat * 0.93], [0.0001, r * flat]], tone, 9, R=R)
    for i in range(spots):
        a, k = i / max(1, spots) * 2 * math.pi + seed, 0.6 if i % 2 else 0.72
        if i == 0 and spots > 3:
            k = 0.12
        h = flat * math.sqrt(1 - k * k)
        n = unit(R @ A([math.sin(a) * k, h / flat ** 2, math.cos(a) * k]))
        dot(f, joint, at(a, h, k) - n * r * 0.04, n, r * 0.21, r * 0.09, '#fff3cf')


def shelf(f, joint, at, out, r, col, want=60):
    """Bracket fungus: half a plate that sticks out of a wall, with a pale edge."""
    at, out = A(at, float), unit(A(out, float) * [1, 0, 1])
    side = A([out[2], 0, -out[0]])
    def g(p):
        q = p - at
        a, b, y = q @ side / r, q @ out / (r * 0.85), q[:, 1] / r
        k = np.hypot(a, b)
        return (smax(k - 1 - 0.06 * np.sin(np.arctan2(a, b) * 6), np.abs(y - 0.12 * k) - 0.2 * np.clip(1.15 - 0.75 * k, 0.12, 1), 0.08)) * r * 0.8
    c = rgb(col)
    tone = paint(c, ('#fff0c4', lambda V: step(0.8, 0.97, np.linalg.norm((V - at) * [1, 0, 1], axis=1) / (r * 0.93))), (c * 0.7, lambda V: ((V - at)[:, 1] < -0.02 * r) * 0.8))
    f.soft(joint, g, tone, want, res=r * 0.12)


def star(c, r, d, n=5, inner=0.45, rot=None):
    """A star as a plate, facing +z."""
    c = A(c, float)
    def f(p):
        q = p - c
        if rot is not None:
            q = q @ rot
        a, R = np.arctan2(q[:, 0], q[:, 1]), np.hypot(q[:, 0], q[:, 1])
        u = np.abs(a * n / (2 * math.pi) - np.round(a * n / (2 * math.pi))) * 2 * math.pi / n
        h = math.pi / n
        # the straight edge between a point and a dent
        x1, y1, x2, y2 = r, 0, r * inner * math.cos(h), r * inner * math.sin(h)
        nx, ny = y2 - y1, x1 - x2
        L = math.hypot(nx, ny)
        return smax(((R * np.cos(u) - x1) * nx + (R * np.sin(u) - y1) * ny) / L, np.abs(q[:, 2]) - d, 0.006)
    return f


def thorn(f, joint, a, b, r, col, n=5):
    """A straight spike, tooth or claw of 15 triangles."""
    a, b = A(a, float), A(b, float)
    L = float(np.linalg.norm(b - a))
    return turned(f, joint, a, [[r, 0], [r * 0.66, L * 0.5], [0.0001, L]], col, n, b - a)


def bar(f, joint, a, b, r0, r1, col, n=6):
    """A straight stick without ends: 2 n triangles."""
    a, b = A(a, float), A(b, float)
    return turned(f, joint, a, [[r0, 0], [r1, float(np.linalg.norm(b - a))]], col, n, b - a)


def banded(f, joint, at, prof, cols, n=9, d=(0, 1, 0)):
    """turned(), but every step of the outline has a colour of its own, with a crisp edge: stockings, knitted sleeves."""
    P, rows, C = [A(p, float) for p in prof], [], []
    for i, (a, b) in enumerate(zip(P, P[1:])):
        s = unit(b - a)
        rows += [(*a, s[1], -s[0]), (*b, s[1], -s[0])]
        C += [rgb(cols[i % len(cols)])] * (2 * n)
    q = turned(f, joint, at, prof, C, n, d, sharp=True)
    q.col, q.tag = (lambda V, C=A(C, float): C.copy()), 'limb'
    return q


def ribbon(f, joint, pts, wide, thick, cols, n=(0, 0, -1)):
    """A flat strip through [x, y, z, ...] in crisp blocks of colour. n: about the way its flat side looks."""
    P = A([p[:3] for p in pts], float)
    t = unit(np.gradient(P, axis=0))
    s = unit(np.cross(t, A(n, float)))
    o = unit(np.cross(s, t))
    V, N, T, C = [], [], [], []
    for i in range(len(P) - 1):
        c = [[P[j] + s[j] * wide / 2 * a + o[j] * thick / 2 * b for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))] for j in (i, i + 1)]
        for e, m in enumerate((lambda j: o[j], lambda j: s[j], lambda j: -o[j], lambda j: -s[j])):
            k = len(V)
            V += [c[0][e], c[0][(e + 1) % 4], c[1][(e + 1) % 4], c[1][e]]
            N += [m(i), m(i), m(i + 1), m(i + 1)]
            T += [[k, k + 1, k + 2], [k, k + 2, k + 3]]
            C += [rgb(cols[i % len(cols)])] * 4
    V, N, T, C = A(V), A(N), A(T).astype(int), A(C, float)
    x, y, z = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    flip = (np.cross(y - x, z - x) * N[T[:, 0]]).sum(1) < 0
    T[flip] = T[flip][:, ::-1]
    return f.hard(joint, lambda D: (V, N, T), lambda _: C.copy())
