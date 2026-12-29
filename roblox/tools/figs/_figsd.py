# Helpers for paster, washer, ladder, hush and mutt.
from figure import *


def placed(f, at, rot=None):
    """A field made around the middle, put somewhere else and turned."""
    at = A(at, float)
    return lambda p: f((p - at) if rot is None else (p - at) @ rot)


def peg(f, joint, at, col, size=0.1, rx=0, ry=0, rz=0):
    """A clothes peg: two legs that stand open below, and a wire."""
    R = spin(rx, ry, rz)
    for g in (1, -1):
        r2 = R @ spin(0, 0, g * 0.16)
        def make(D, g=g, r2=r2):
            V, N, T = B.boxy(size * 0.24, size * 1.5, size * 0.42, D)
            return (V + A([g * size * 0.15, 0, 0])) @ r2.T + A(at, float), N @ r2.T, T
        f.hard(joint, make, rgb(col) * (1 if g > 0 else 0.82))


def drip(x, y, z, long, r):
    """Something thick that runs down: thin above, a drop below."""
    return join(0.01, cone([x, y, z], [x, y - long, z], r * 0.8, r * 0.62), ell([x, y - long, z], [r * 1.05, r * 1.5, r * 1.05]))


def patch(c, r, seed=0, n=5, sharp=0.35):
    """A blot with points around c, seen from the front: for paint()."""
    def w(V):
        d = (V - A(c, float)) / r
        a = np.arctan2(d[:, 0], d[:, 1])
        return (np.hypot(np.hypot(d[:, 0], d[:, 1]), d[:, 2] * 0.5) < 1 + sharp * zig(a * n + seed)).astype(float)
    return w


def scrap(f, x, y, r, turn=0.0, thick=0.016, front=1):
    """A torn bit of paper, four corners, glued to a field."""
    def g(p):
        d = p[:, :2] - A([x, y])
        a, b = d[:, 0] * math.cos(turn) - d[:, 1] * math.sin(turn), d[:, 0] * math.sin(turn) + d[:, 1] * math.cos(turn)
        edge = np.maximum(np.abs(a) * 1.25, np.abs(b)) - r * (0.92 + 0.12 * zig((a + b) * 11 / r))
        return np.maximum(smax(edge * 0.8, f(p) - thick, 0.006), np.maximum(-f(p) - 0.01, -p[:, 2] * front))
    return g


def roll(f, joint, at, long, r, a, b, rx=0, rz=0, end='#6b4a5e'):
    """A roll of wallpaper: colour a, with a band of b."""
    up, at = spin(rx, 0, rz) @ A([0, 1.0, 0]), A(at, float)
    y0, y1, y2, y3 = long * 0.52, long * 0.66, long * 0.76, long * 0.88
    e = 0.004
    def col(V):
        t = (V - at) @ up
        c = np.where((((t > y0) & (t < y1)) | ((t > y2) & (t < y3)))[:, None], rgb(b), rgb(a))
        inner = np.linalg.norm(V - at - t[:, None] * up, axis=1) < r * 0.8
        return np.where((inner & (t > 0.1))[:, None], rgb(end), c)
    rows = [[r, 0.0]]
    for y in (y0, y1, y2, y3):
        rows += [[r, y - e], [r, y + e]]
    f.wheel(joint, at, rows + [[r, long], [r * 0.74, long + 0.002], [r * 0.7, long - 0.04], [0.0, long - 0.04]], col, rx=rx, rz=rz, D0=0.85)


def beam(a, b, w, d, D):
    """A plank from a to b, w wide (x) and d deep (z)."""
    a, b = A(a, float), A(b, float)
    V, N, T = B.boxy(w, 1.0, d, D)
    t = V[:, 1:2] + 0.5
    L = b[1] - a[1]
    V = np.stack([V[:, 0], np.zeros(len(V)), V[:, 2]], 1) + a + (b - a) * np.where(t > 0.5, 1 - (1 - t) / L, t / L)
    return V, N, T


def board(at, M_, size, n=1):
    """For Fig.hard: a sharp board, turned by the matrix M_. n: the wide sides (up and down) are cut in n x n, so that a covered one is not lost as a whole."""
    def make(D):
        s = A(size, float) / 2
        P, Q, F = [], [], []
        for a in range(3):  # every side has its own corners, so the edges stay crisp
            m = n if a == 1 else 1
            t = {1: A([-1, 1]), 3: A([-1, -0.72, 0.72, 1])}[m]
            for g in (-1, 1):
                k = len(P)
                for u in t:
                    for v in t:
                        q = np.zeros(3)
                        q[a], q[(a + 1) % 3], q[(a + 2) % 3] = g, u, v
                        P.append(q * s), Q.append(g * (np.arange(3) == a))
                for i in range(m):
                    for j in range(m):
                        w = k + i * (m + 1) + j
                        F += [(w, w + 1, w + m + 1), (w + 1, w + m + 2, w + m + 1)]
        V, N, T = B.face(A(P), A(Q, float), A(F))
        return V @ M_.T + A(at, float), N @ M_.T, T
    return make
