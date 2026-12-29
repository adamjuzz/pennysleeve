# Helpers for the four big shows: dj, captain, queen, professor. Things that stand on a slope, thin sheets, hexagons.
from figure import *


def toward(n, roll=0.0):
    """The turn that points y along n. Its x stays level when it can."""
    y = unit(A(n, float))
    x = np.cross(y, [0, 0, 1.0]) if abs(y[1]) > 0.9 else np.cross([0, 1.0, 0], y)
    x = unit(x)
    z = np.cross(x, y)
    c, s = math.cos(roll), math.sin(roll)
    return np.stack([x * c + z * s, y, z * c - x * s], 1)


def put(f, joint, make, at, n, col, roll=0.0):
    """make(detail) gives a shape that stands on y = 0; it is placed at a spot with its y along n."""
    R, at = toward(n, roll), A(at, float)
    def g(D):
        V, N, T = make(D)[:3]
        return V @ R.T + at, N @ R.T, T
    return f.hard(joint, g, col)


def dial(f, joint, at, n, prof, col, D0=1.0):
    """Turned on a lathe, around n. prof: [[radius, height], ...] from low to high."""
    return put(f, joint, lambda D: B.lathe(prof, D * D0, None), at, n, col)


def hoop(f, joint, at, n, R0, r, col):
    def make(D):
        V, N, T = B.torus(R0, r, D)[:3]
        Q = spin(math.pi / 2)
        return V @ Q.T, N @ Q.T, T
    return put(f, joint, make, at, n, col)


def flat(f, joint, outline, thick, at, n, col, roll=0.0, dome=0.0):
    """A plate with the outline [[x, z], ...] and bevelled edges: hexagons, stars, lightning. The outline must be star-shaped around 0, 0."""
    o = A(outline, float)
    o = np.stack([o[:, 0], 0 * o[:, 0], o[:, 1]], 1)
    def make(D):
        up, side = A([0, 1.0, 0]), unit(o)
        P = [o * 0, o, o + up * thick * 0.7, o * 0.86 + up * thick, up * (thick + dome) + 0 * o]
        V = np.concatenate(P)
        N = np.concatenate([-up + 0 * o, side, side, unit(side * 0.4 + up), up + 0 * o])
        k, T = len(o), []
        for i in range(4):
            for j in range(k):
                a, b, c, d = i * k + j, i * k + (j + 1) % k, (i + 1) * k + j, (i + 1) * k + (j + 1) % k
                T += [(a, b, c)] * (i > 0) + [(b, d, c)] * (i < 3)
        return B.face(V, N, A(T))
    return put(f, joint, make, at, n, col, roll)


def star5(r, deep=0.5, a0=math.pi / 2):
    return [[math.cos(a0 + i * math.pi / 5) * r * (deep if i % 2 else 1), -math.sin(a0 + i * math.pi / 5) * r * (deep if i % 2 else 1)] for i in range(10)]


def hexagon(r):
    return [[math.cos(i * math.pi / 3) * r, math.sin(i * math.pi / 3) * r] for i in range(6)]


def cell(f, joint, at, n, r, deep, rim, fill, roll=0.0):
    """One cell of a honeycomb, half full."""
    def make(D):
        P, N = [], []
        for q, y, nn in ((1.0, -0.4 * deep, 1), (1.0, deep, 1), (0.68, deep, -1), (0.62, deep * 0.25, -1)):
            o = A([[math.cos(i * math.pi / 3), 0, math.sin(i * math.pi / 3)] for i in range(6)])
            P.append(o * r * q + [0, y, 0]), N.append(unit(o * nn + [0, 0.5 if y == deep else 0, 0]))
        V, N, T = np.concatenate(P), np.concatenate(N), []
        for i in range(3):
            for j in range(6):
                a, b, c, d = i * 6 + j, i * 6 + (j + 1) % 6, i * 6 + 6 + j, i * 6 + 6 + (j + 1) % 6
                T += [(a, b, c), (b, d, c)]
        T += [(18, 18 + i, 19 + i) for i in range(1, 5)]
        return B.face(V, N, A(T))
    R, at = toward(n, roll), A(at, float)
    def col(V):
        q = (V - at) @ R
        return np.where((np.hypot(q[:, 0], q[:, 2]) < r * 0.72)[:, None] & (q[:, 1] < deep * 0.8)[:, None], rgb(fill), rgb(rim))
    return put(f, joint, make, at, n, col, roll)


def sheet(f, joint, fn, nu, nv, thick, col):
    """A thin plate with two sides: fn(u, v) gives a point, u and v from 0 to 1. Wings, collars."""
    def make(D):
        a, b = max(4, round(nu * min(1.1, D))), max(2, round(nv * min(1.1, D)))
        u, v = np.meshgrid(np.linspace(0, 1, a + 1), np.linspace(0, 1, b + 1), indexing='ij')
        P = A([fn(x, y) for x, y in zip(u.ravel(), v.ravel())], float)
        Q = P.reshape(a + 1, b + 1, 3)
        n = unit(np.cross(np.gradient(Q, axis=0), np.gradient(Q, axis=1))).reshape(-1, 3)
        w = (np.minimum(1, 8 * u * (1 - u)) * np.minimum(1, 6 * v * (1 - v))).ravel()[:, None] * thick / 2
        T, i = [], lambda x, y: x * (b + 1) + y
        for x in range(a):
            for y in range(b):
                T += [(i(x, y), i(x + 1, y), i(x, y + 1)), (i(x + 1, y), i(x + 1, y + 1), i(x, y + 1))]
        T = A(T)
        return B.face(np.concatenate([P + n * w, P - n * w]), np.concatenate([n, -n]), np.concatenate([T, T + len(P)]))
    return f.hard(joint, make, col)


def barnacle(f, joint, at, n, r, col='#f2e6cf'):
    dial(f, joint, at, n, [[r, -r * 0.2], [r * 0.62, r * 0.85], [r * 0.4, r * 0.85], [r * 0.28, r * 0.4], [0, r * 0.35]], paint(col, ('#6a4a78', lambda V: (np.linalg.norm(V - A(at) - unit(A(n, float)) * r * 0.45, axis=1) < r * 0.32).astype(float))), 0.8)
