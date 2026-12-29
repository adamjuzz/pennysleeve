# Helpers for the ordinary walkers, the runners and the spitter.
import figure
from figure import *


class Fig(figure.Fig):
    """The same figure, with claws and thorns that cost a third: what is saved goes to the shapes you see from afar."""
    def spike(s, joint, a, b, r, col, bend=(0, 0, 0), sides=5):
        a, b = A(a, float), A(b, float)
        m = (a + b) / 2 + A(bend, float)
        d = unit(b - a)
        u = unit(np.cross(d, [0.3, 0.2, 1.0] if abs(d[2]) < 0.8 else [1.0, 0, 0.1]))
        v = np.cross(d, u)
        def f(D):
            t = np.arange(sides) / sides * 2 * math.pi
            o = np.cos(t)[:, None] * u + np.sin(t)[:, None] * v
            P = A([a - d * r * 0.3 + o * r, m + o * r * 0.6, np.tile(b, (sides, 1))])
            return B.rings(P, unit(A([o, o + d * 0.15, o * 0.6 + d])))
        return s.hard(joint, f, col)


def turned(f, at, rx=0, ry=0, rz=0):
    """A field turned around a point: hats that sit askew, straps, boards."""
    R, c = spin(rx, ry, rz), A(at, float)
    return lambda p: f((p - c) @ R + c)


def flower(angle, y, r, petals=5, seed=0, deep=0.3, at=(0, 0), span=0.3):
    """A flower (deep 0.3) or a star (deep 0.5) on a body, for patch(). span: how thick the body is there, to turn radians into metres."""
    def f(p):
        a = (np.arctan2(p[:, 0] - at[0], p[:, 2] - at[1]) - angle + math.pi) % (2 * math.pi) - math.pi
        u, v = a * span, p[:, 1] - y
        w = np.arctan2(v, u) * petals + seed
        return np.hypot(u, v) - r * (1 - deep * (0.5 - 0.5 * (zig(w) if deep > 0.4 else np.cos(w))))
    return f


def patch(s, joint, f, hole, col, want=50, out=0.014, res=0.014, tag=''):
    """Something sewn on: a thin piece of the shape `hole` on a field."""
    return s.soft(joint, lambda p: np.maximum(smax(f(p) - out, hole(p), 0.004), -f(p) - 0.02), col, want, res=res, tag=tag)


def shorts(s, k, r, to, col, wide=0.03, trim=None, rag=0.05, want=150):
    """One leg of short trousers: r is the radius of the hip, `to` where it ends, above the knee."""
    g = 1 if k == 'L' else -1
    x, hip, z = s.at('leg' + k)
    q = join(0.03, ell([x, hip, z], r * 1.12), cone([x, hip, z], [x, to - 0.04, z], r * 1.06, r * 0.95 + wide))
    q = torn(wrinkles(q, 0.014, 60, s.seed + g), to, rag, 5, s.seed + g, (x, z))
    layers = [(rgb(col) * 0.68, low(to, to + 0.12))] + ([(trim, lambda V: 1 - step(0.02, 0.04, np.abs((V[:, 0] - x) * g - r * 1.1) + np.abs(V[:, 2] - z) * 0.5))] if trim else [])
    s.soft('leg' + k, q, paint(col, *layers), want, tag='limb', under=to + 0.04)


def cuff(s, joint, y, r, high_, col, stripe=None, at=None):
    """A sweatband or the top of a sock around an arm or leg."""
    x, _, z = s.at(joint) if at is None else at
    f = join(0.012, *[ell([x, y + d * high_ * 0.5, z], [r, high_ * 0.42, r]) for d in (-1, 1)], cone([x, y - high_ * 0.4, z], [x, y + high_ * 0.4, z], r * 0.95, r * 0.95))
    s.soft(joint, f, paint(col, (stripe, lambda V: (np.abs(V[:, 1] - y) < high_ * 0.17).astype(float))) if stripe else col, 90, tag='limb')


def strap(s, joint, f, pts, w, col, want=70, out=0.02, thick=0.012):
    """A flat belt over a field: pts [x, y, z] near it, laid on its surface."""
    P = [A(surface(f, p, out), float) for p in pts]
    s.soft(joint, path([[*p, w] for p in P]) if thick is None else lambda p: np.maximum(path([[*q, w] for q in P])(p), np.abs(f(p) - out * 0.5) - thick), col, want, res=0.014)


def layer(f, out, y0, y1, wave=lambda p: 0):
    """A crisp band around a field: stripes on a jumper, a ribbon round a hat."""
    return lambda p: np.maximum(np.maximum(smax(f(p) - out, np.maximum(y0 + wave(p) - p[:, 1], p[:, 1] - y1 - wave(p)), 0.005), -f(p) - 0.045), -9)


def behind(f, p, out):
    """surface(), seen from the back."""
    q = surface(lambda v: f(v * [1, 1, -1]), [p[0], p[1], -p[2]], out)
    return [q[0], q[1], -q[2]]
