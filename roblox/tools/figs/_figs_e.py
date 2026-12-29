# Shapes for the things that came alive: gobbler, lamppost, angler, heap.
from figure import *
from mathutils.geometry import tessellate_polygon


def facets(tris):
    """Flat triangles, each with its own points: crisp edges. Gives (points, normals, triangles)."""
    V = A(tris, float).reshape(-1, 3)
    n = unit(np.cross(V[1::3] - V[::3], V[2::3] - V[::3]))
    return V, np.repeat(n, 3, 0), np.arange(len(V)).reshape(-1, 3)


def blade(f, joint, edge, col, thick=0.02, up=None, back=0.4):
    """A closed leaf shape: an outline of points in space, thicker in the middle. up: which side is the front."""
    P = A(edge, float)
    m = P.mean(0)
    n = sum(np.cross(P[i] - m, P[(i + 1) % len(P)] - m) for i in range(len(P)))
    n = unit(n)
    if up is not None and n @ A(up, float) < 0:
        P, n = P[::-1], -n
    a, b, T = m + n * thick, m - n * thick * back, []
    for i in range(len(P)):
        p, q = P[i], P[(i + 1) % len(P)]
        T += [(a, p, q), (b, q, p)]
    return f.hard(joint, lambda D: facets(T), col)


def leaf(f, joint, at, way, out, long, wide, col, thick=0.025, curl=0.0):
    """A leaf that starts at `at`, runs towards `way`, with its top side `out`. curl lifts the tip."""
    at, way, out = A(at, float), unit(A(way, float)), unit(A(out, float))
    side = unit(np.cross(way, out))
    out = np.cross(side, way)
    E = [(0, 0.12), (0.3, 0.46), (0.62, 0.42), (1, 0.0), (0.62, -0.42), (0.3, -0.46), (0, -0.12)]
    return blade(f, joint, [at + way * long * u + side * wide * v + out * curl * long * u * u for u, v in E], col, thick, out)


def plate(f, joint, pts, to, col, thick=0.02):
    """A flat cut-out: pts [[x, y], ...] anticlockwise, `to` turns (x, y, height) into a point in space. No back."""
    P = [tuple(p) for p in pts]
    F = tessellate_polygon([[Vector((x, y, 0)) for x, y in P]])
    T = []
    for t in F:
        a, b, c = (P[i] for i in t)
        if (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]) < 0:
            b, c = c, b
        T.append([to(*q, thick) for q in (a, b, c)])
    for i in range(len(P)):
        p, q = P[i], P[(i + 1) % len(P)]
        T += [[to(*p, 0), to(*q, 0), to(*q, thick)], [to(*p, 0), to(*q, thick), to(*p, thick)]]
    return f.hard(joint, lambda D: facets(T), col)


def fin(f, joint, root, tips, col, bone, r=0.018, notch=0.3, thick=0.012):
    """Skin between spines. root and tips: as many points each. The skin hangs in between the tips."""
    R, P = A(root, float), A(tips, float)
    T = []
    for i in range(len(R) - 1):
        a, b, c, d = R[i], R[i + 1], P[i + 1], P[i]
        m = (c + d) / 2 + ((a + b) / 2 - (c + d) / 2) * notch
        n = unit(np.cross(b - a, m - a)) * thick / 2
        for u, v, w in ((a, b, m), (a, m, d), (b, c, m)):
            T += [(u + n, v + n, w + n), (u - n, w - n, v - n)]
    f.hard(joint, lambda D: facets(T), col)
    for a, b in zip(R, P):
        f.rod(joint, [[*(a - (b - a) * 0.1), r], [*((a + b) / 2), r * 0.8], [*(b + (b - a) * 0.08), r * 0.15]], bone, 4)


def eyeball(f, joint, c, r, look=(0, 0, 1), white='#ffe14a', iris='#e0452a', wide=0.5, pupil=0.24, slit=False):
    c, look = A(c, float), unit(A(look, float))
    f.hard(joint, lambda D: move(B.ball(r, D * 0.85), c), white)
    if iris is not None:
        f.hard(joint, lambda D: disc(c, r, look, wide, D, 1.0, 12), iris)
    f.hard(joint, lambda D: disc(c, r, look, pupil, D, 1.05, 8), INK)


def fang(f, joint, a, b, r, col=BONE, fat=0.9):
    """A tooth from its root a to its point b."""
    a, b = A(a, float), A(b, float)
    return f.hard(joint, lambda D: tooth([[*a, r], [*(a + (b - a) * 0.5), r * fat], [*b, r * 0.14]], min(D, 0.8)), col)


class Thing(Fig):
    """A Fig with cheap thorns: what is saved on claws goes into the shape."""
    def spike(s, joint, a, b, r, col, bend=(0, 0, 0), sides=5):
        a, b = A(a, float), A(b, float)
        d = unit(b - a)
        u = unit(np.cross(d, [0.3, 0.1, 1] if abs(d[2]) < 0.8 else [1, 0.2, 0]))
        v = np.cross(d, u)
        t = [2 * math.pi * i / sides for i in range(sides)]
        way = A([u * math.cos(x) + v * math.sin(x) for x in t])
        rows = [a + way * r, (a + b) / 2 + A(bend, float) + way * r * 0.64, np.repeat(b[None], sides, 0)]
        def f(D):
            V, N, T = np.concatenate(rows), np.concatenate([way, way + d * 0.3, way + d * 0.6]), []
            for i in range(sides):
                j = (i + 1) % sides
                T += [(i, j, sides + j), (i, sides + j, sides + i), (sides + i, sides + j, 2 * sides + i)]
            return V, unit(N), A(T)
        return s.hard(joint, f, col)

    def bar(s, joint, pts, col, sides=4):
        """A straight or bent rod with no more corners than you give it: [x, y, z, radius] ..."""
        P = A(pts, float)
        d = unit(np.gradient(P[:, :3], axis=0))
        ref = A([0.13, 0.2, 1.0]) if np.abs(d[:, 2]).max() < 0.9 else A([1.0, 0.13, 0.2])
        u = unit(np.cross(d, ref))
        v = np.cross(d, u)
        t = np.arange(sides) / sides * 2 * math.pi
        N = A([[u[i] * math.cos(x) + v[i] * math.sin(x) for x in t] for i in range(len(P))])
        return s.hard(joint, lambda D: B.rings(P[:, None, :3] + N * P[:, None, 3:], N), col)


def glow(q, much=0.75):
    """Makes a hard shape look lit from within: no shade in corners, and all of it takes the light of the sky."""
    old = q.make
    def make(D):
        V, N, T = old(D)
        return V, unit(unit(N) * (1 - much) + A([0, much, 0.15])), T
    q.make, q.calm = make, ([0, 1, 0], 99)
    return q


def hood(f, joint, c, r, side, col, want=190, fat=1.26, low=0.3, back=0.6, slant=0.5):
    """A heavy, angry eyelid: a solid lump behind and above the eye. side: 1 for the eye at the left (+x)."""
    c = A(c, float)
    n = unit(A([-side * slant, 1.0, -0.55]))  # open to the front and above, for the high camera
    ball = ell(c + [0, 0.01, -0.02], [r * fat, r * fat, r * fat])
    lid = lambda p: smax(ball(p), np.minimum(r * low - (p - c) @ n, p[:, 2] - c[2] + r * back), 0.02)
    dark = mix(rgb('#20123c'), col, 0.25)
    return f.soft(joint, lid, paint(np.clip(rgb(col) * 1.12 + 8, 0, 255), (rgb(col) * 0.75, blots(9, 1.8 / r, 0.7)), (dark, lambda V: 1 - step(r * 0.98, r * 1.1, np.linalg.norm(V - c, axis=1)))), want, res=r * 0.1)
