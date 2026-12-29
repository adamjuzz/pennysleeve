# Helpers for floaty, oak and slobber.
from figure import *


def bark(f, deep=0.03, n=7, seed=1, at=(0, 0), wave=1.0):
    """Furrows that run up a trunk. .groove tells where they are, for colours."""
    def g(p):
        a = np.arctan2(p[:, 0] - at[0], p[:, 2] - at[1])
        return crease(a * n + wave * 1.5 * np.sin(p[:, 1] * 5 + seed) + 0.7 * np.sin(p[:, 1] * 13 + a * 3 + seed))
    h = lambda p: f(p) + deep * (g(p) ** 1.5 - 0.25)
    h.groove = g
    return h


def leaf(f, joint, at, way, size, col, roll=0.0):
    """A pointed leaf, folded along the middle, with a front and a back."""
    d = unit(A(way, float))
    u = unit(np.cross(d, [math.sin(roll), math.cos(roll), 0.13]))
    n = np.cross(u, d)
    P = [[0, 0, 0], [0.3, 0.3, 0.1], [0.2, 0.72, 0.1], [0, 1.1, 0], [-0.2, 0.72, 0.1], [-0.3, 0.3, 0.1]]
    V = A([A(at, float) + size * (x * u * 1.25 + y * d + z * n) for x, y, z in P])
    T = A([[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 5]])
    m = np.cross(V[T[0][1]] - V[0], V[T[0][2]] - V[0])
    T = T if m @ n > 0 else T[:, ::-1]
    V2, N2, T2 = np.concatenate([V, V - n * size * 0.05]), np.concatenate([np.tile(n, (6, 1)), np.tile(-n, (6, 1))]), np.concatenate([T, T[:, ::-1] + 6])
    return f.hard(joint, lambda D: (V2, N2, T2), col)


def egg(R, D, tall=1.18, drop=0.2):
    """A balloon: narrow at the knot, which is at y = 0."""
    n, m = max(8, round(13 * min(D, 1.0))), max(5, round(8 * min(D, 1.0)))
    t = np.linspace(0, math.pi, m + 1)
    y, r = R * tall * (1 - np.cos(t)), R * np.sin(t) * (1 - drop * np.cos(t))
    dy, dr = np.gradient(y, t), np.gradient(r, t)
    q = np.hypot(dy, dr)
    N = np.stack([dy / q, -dr / q], 1)
    N[0], N[-1], r[0], r[-1] = [0, -1], [0, 1], 0, 0
    return B.turn_profile([(r[i], y[i], *N[i]) for i in range(m + 1)], n)


def pipe(pts, k=5, flat=None):
    """A bent rod through [x, y, z, r] with as few triangles as can be: k sides, open at the start, closed at the end."""
    p = A(pts, float)
    q, r = p[:, :3], p[:, 3]
    d = unit(np.gradient(q, axis=0))
    ref = A([0, 0, 1.0]) if abs(d[0][2]) < 0.8 else A([1.0, 0, 0])
    a = (np.arange(k) + 0.5) / k * 2 * math.pi
    V, N, T = [], [], []
    for c, w, t in zip(q, r, d):
        u = unit(np.cross(t, ref))
        ref = np.cross(u, t)
        o = np.cos(a)[:, None] * u + np.sin(a)[:, None] * ref
        V.append(c + o * w), N.append(o)
    n = len(p)
    V.append(q[-1:] + d[-1] * r[-1] * 0.5), N.append(d[-1:])
    for i in range(n - 1):
        for j in range(k):
            x, y = i * k + j, i * k + (j + 1) % k
            T += [[x, x + k, y], [y, x + k, y + k]]
    T += [[(n - 1) * k + j, n * k, (n - 1) * k + (j + 1) % k] for j in range(k)]
    V, N, T = np.concatenate(V), np.concatenate(N), A(T)
    if flat is not None:
        V, N = V * A(flat), N / A(flat)
    if np.cross(V[T[0][1]] - V[T[0][0]], V[T[0][2]] - V[T[0][0]]) @ N[T[0][0]] < 0:
        T = T[:, ::-1]
    return V, unit(N), T


def cheap(f, k=5):
    """From now on rods and spikes of this Fig cost a third: no round ends."""
    f.rod = lambda joint, pts, col, sides=5: f.hard(joint, lambda D: pipe(pts, min(sides, k)), col)
    f.spike = lambda joint, a, b, r, col, bend=(0, 0, 0): f.hard(joint, lambda D: pipe([[*a, r], [*((A(a, float) + A(b, float)) / 2 + A(bend, float)), r * 0.66], [*b, r * 0.08]], min(k, 4) if r < 0.03 else k), col)
    return f


def patch(f, joint, pts, n, col):
    """A flat strip: pts is [[one edge], [other edge], ...] pairs. n: which way it looks."""
    V, n = A(pts, float), unit(A(n, float))
    T = A([t for i in range(0, len(V) - 2, 2) for t in ([i, i + 1, i + 2], [i + 1, i + 3, i + 2])])
    if np.cross(V[T[0][1]] - V[0], V[T[0][2]] - V[0]) @ n < 0:
        T = T[:, ::-1]
    return f.hard(joint, lambda D: (V, np.tile(n, (len(V), 1)), T), col)


def heart(f, joint, field, at, size, col, out):
    """A heart that lies on a field, seen from the front."""
    t = np.arange(14) / 14 * 2 * math.pi
    x, y = np.sin(t) ** 3, (13 * np.cos(t) - 5 * np.cos(2 * t) - 2 * np.cos(3 * t) - np.cos(4 * t)) / 16
    P = [surface(field, [at[0], at[1], at[2]], out)] + [surface(field, [at[0] + size * a, at[1] + size * b, at[2]], out) for a, b in zip(x, y)]
    V = A(P)
    T = A([(0, (i + 1) % 14 + 1, i + 1) for i in range(14)])
    if np.cross(V[T[0][1]] - V[0], V[T[0][2]] - V[0])[2] < 0:
        T = T[:, ::-1]
    return f.hard(joint, lambda D: (V, np.tile(A([0, 0.1, 1.0]), (15, 1)), T), col)
