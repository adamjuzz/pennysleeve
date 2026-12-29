# Helpers for bomber, lid, mole, coach, trench and nurse.
from figure import *

ZERO = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


def aim(d, front=(0, 0, 1)):
    """A turn that puts +y on d, with +z as near to `front` as it goes."""
    d = unit(A(d, float))
    x = unit(np.cross(d, A(front, float)))
    return np.stack([x, d, np.cross(x, d)], 1)


def placed(f, at, R):
    """A field made around 0, turned and put somewhere."""
    at, R = A(at, float), A(R, float)
    return lambda p: f((p - at) @ R)


def turned(fig, joint, at, R, prof, col, D0=1.0, sides_=None):
    """Turned on a lathe around +y, then turned by R."""
    R = A(R, float)
    def f(D):
        V, N, T = B.lathe(prof, (min(D, 1.0) if sides_ else D) * D0, None)[:3]
        return V @ R.T + A(at, float), N @ R.T, T
    return fig.hard(joint, f, col)


def plate(fig, joint, outline, thick, at, R, col, round_=0.8, back=True):
    """A flat thing with bevelled edges, cut out of a board: outline is [[x, y], ...] around 0, it looks at +z."""
    O, R = A(outline, float), A(R, float)
    def f(D):
        n = len(O)
        side = unit(np.roll(O, -1, 0) - np.roll(O, 1, 0)) @ A([[0, -1], [1, 0]])
        if (side * O).sum() < 0:
            side = -side
        flat = lambda k, z: np.concatenate([O * k, np.full((n, 1), z)], 1)
        s3 = np.concatenate([side, np.zeros((n, 1))], 1)
        up = A([0, 0, 1.0])
        h = thick / 2
        P = [flat(0.0, h), flat(round_, h), flat(1, h * 0.35), flat(1, -h)]
        N = [np.tile(up, (n, 1)), unit(s3 * 0.4 + up), unit(s3 + up * 0.15), unit(s3 - up * 0.2)]
        if back:
            P.append(flat(0.0, -h)), N.append(np.tile(-up, (n, 1)))
        V, N, T = B.rings(A(P), A(N))
        return V @ R.T + A(at, float), N @ R.T, T
    return fig.hard(joint, f, col)


def heart(size, n=14):
    a = np.linspace(0, 2 * math.pi, n, endpoint=False)
    x, y = 16 * np.sin(a) ** 3, 13 * np.cos(a) - 5 * np.cos(2 * a) - 2 * np.cos(3 * a) - np.cos(4 * a)
    return np.stack([x, y + 1], 1) / 17 * size


def star(r, points=5, inner=0.5, turn=0.0):
    a = np.arange(points * 2) * math.pi / points + turn
    k = np.where(np.arange(points * 2) % 2, r * inner, r)
    return np.stack([np.sin(a) * k, np.cos(a) * k], 1)


def pill(w, h, n=5):
    """A plaster: a bar with round ends, half width w, half height h."""
    a = np.linspace(0, math.pi, n)
    top = np.stack([np.cos(a) * w, np.sin(a) * w + h - w], 1)
    return np.concatenate([top, -top])


def sash(f, n, d, wide, out=0.035):
    """A band around a field, along the plane n.p = d: belts, straps, stripes."""
    n = unit(A(n, float))
    return lambda p: smax(smax(f(p) - out, np.abs(p @ n - d) - wide, 0.012), -f(p) - 0.03, 0.01)


def spark(fig, joint, at, r, R=None):
    """A burning end of a fuse: three stars through each other."""
    R = A(ZERO if R is None else R, float)
    for k, (ry, c, q) in enumerate(((0.0, '#ffd21f', 1.0), (math.pi / 2, '#ff9a1f', 0.9))):
        plate(fig, joint, star(r * q, 6, 0.42, 0.2 * k), r * 0.22, at, R @ spin(0, ry, 0), paint(c, ('#fff7c4', near(at, r * 0.75, 0.9))), 0.45)


def rocket(fig, joint, base, d, long, r, cols, tip, fins=None, front=(0, 0, 1), stripes=3, stick=0.0, tall=2.2):
    """A firework: a striped tube, a pointed cap, fins. base is the middle of its tail, d where it points."""
    base, R = A(base, float), aim(d, front)
    at = lambda y: base + R[:, 1] * y
    for i in range(stripes):
        a, b = long * i / stripes, long * (i + 1) / stripes
        turned(fig, joint, base, R, [[r, a], [r, b]], cols[i % len(cols)], 0.8)
    turned(fig, joint, at(long), R, [[r * 1.28, -r * 0.1], [r * 1.24, r * 0.12], [r * 0.7, r * tall * 0.55], [0.0, r * tall]], tip, 0.8)
    if fins:
        for k in range(3):
            a = k * 2 * math.pi / 3 + math.pi
            Q = R @ spin(0, a, 0)
            fin = A([[0.6, 0.9], [1.0, 1.5], [2.1, 0.2], [2.3, -0.9], [0.9, -0.3]]) * r
            c = fin.mean(0)
            plate(fig, joint, fin - c, r * 0.28, base + Q @ A([c[0], c[1], 0]), Q, fins, 0.85)
    if stick:
        fig.rod(joint, [[*at(0.02), r * 0.24], [*at(-stick), r * 0.2]], '#e8c98a', 4)


def bandage(f, y, wide=0.05, tilt=0.25, out=0.014, z=0.0):
    """A turn of cloth around an arm or a leg."""
    n = unit(A([tilt, 1, tilt * 0.6]))
    return lambda p: smax(smax(f(p) - out, np.abs(p @ n - A([0, y, z]) @ n) - wide, 0.008), -f(p) - 0.01, 0.006)


def tin(fig, joint, rows, n, col, move_=None, cap=True):
    """Pressed tin: rows of [radius, height, flute, tone], from the middle or low to the end; 2 n points around, flutes go in and out.
    col: a list of colours, tone says which. move_: points -> points, for dents, ovals and turns."""
    rows = [list(r) for r in rows]
    a = np.arange(2 * n) * math.pi / n
    put = move_ or (lambda V: V)
    def f(D):
        P = []
        for r, y, fl, _ in rows:
            q = np.maximum(r - fl * (np.arange(2 * n) % 2), 0)
            P.append(np.stack([np.sin(a) * q, np.full(2 * n, float(y)), np.cos(a) * q], 1))
        P = A(P)
        N = np.zeros_like(P)
        for i in range(len(P)):  # normals from the outline; doubled rows give a crisp edge of colour
            j, k = i, i
            while j > 0 and np.hypot(rows[j][0] - rows[i][0], rows[j][1] - rows[i][1]) < 1e-3:
                j -= 1
            while k < len(P) - 1 and np.hypot(rows[k][0] - rows[i][0], rows[k][1] - rows[i][1]) < 1e-3:
                k += 1
            d = unit(A([rows[k][0] - rows[j][0], rows[k][1] - rows[j][1]]))
            N[i] = np.stack([np.sin(a) * d[1], np.full(2 * n, -d[0]), np.cos(a) * d[1]], 1)
        V, N, T = B.rings(P, N)
        W = put(V)
        E = 1e-4  # the turn of a normal under move_, from two steps along the surface
        u = unit(np.cross(N, A([0.31, 0.83, 0.47])))
        v = np.cross(N, u)
        M = unit(np.cross(put(V + u * E) - W, put(V + v * E) - W))
        M = M * np.sign((np.cross(u, v) * N).sum(1))[:, None]
        return W, M, T
    tones = np.repeat([r[3] for r in rows], 2 * n)
    pal = A([rgb(c) for c in col], float)
    return fig.hard(joint, f, lambda V: pal[tones])
