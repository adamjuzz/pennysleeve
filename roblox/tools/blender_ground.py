# The ground of the nine places, laid by hand in Blender: road, pavement and yard of each, and the four landmarks that stand on it.
# tools/blender-models.py hands over the names in `ours` / `mark`. The plan (widths, which arm is a walking street, the round squares)
# is the one of tools/export-models.js, so everything still fits; rocks and tufts of grass stay where the old model had them.
# Walking surfaces are flat. Low things lie in thin layers, so nothing flickers and warning circles (0.20 up) stay on top:
LAY, SOFT, PATCH, SEAM, TYRE, CRACK, EMBLEM, LINE, CHIP, IRON, TOP = .06, .073, .085, .096, .107, .118, .14, .162, .172, .182, .193
import math, re, random
import numpy as np
import bpy, bmesh
from mathutils import Vector, noise
import sculpt

ROAD, WALK, END, FAR = 20, 31, 176, 140
LOOK = [dict(zip(('road', 'line', 'walk', 'lawn', 'tuft', 'bits'), q)) for q in (
    ('#6d5a72', '#ffe2a8', '#e0a584', '#c9864f', ['#e0a05c', '#b8703f', '#dc9650'], ['#ff9a3d', '#e8663d', '#ffc64a', '#a8503c']),
    ('#4e93a0', '#fff3cf', '#f1dcae', '#e9b96c', ['#7cc47a', '#5fae6e', '#a5d684'], ['#fff6e6', '#ff9f7a', '#f6dca0', '#fff6e6']),
    ('#7d83ad', '#ffffff', '#e3e4f4', '#e2e6f8', ['#b9c4ea', '#cdd6f4', '#a9b6e2'], ['#ffffff', '#f6f8ff', '#cfd8f4', '#ffffff']),
    ('#4a4078', '#ff9fd0', '#957bc0', '#5b55a0', ['#7a72c8', '#6a62b4', '#8f7fe0'], ['#ff8fc0', '#7fdcf5', '#ffd766', '#c9a8ff']),
    ('#4a4c92', '#4bf0e0', '#7a78c0', '#3f8088', ['#3f8f8f', '#357a86', '#52ab9f'], ['#ff5fb0', '#ffe27a', '#4bf0e0', '#ff8fd0']),
    ('#5a7d8c', '#fff3cf', '#c9a878', '#4a9ab0', ['#6cc0c4', '#3f8a9c', '#8fd8d0'], ['#ffffff', '#d8f2f4', '#f6dca0', '#9adbe0']),
    ('#9a8a80', '#fff6e6', '#ecccc0', '#7fb85a', ['#9bd06e', '#66a048', '#b4dd82'], ['#ff9fc8', '#ffd0e2', '#ffffff', '#ff7fb0']),
    ('#5c5f6e', '#ffe23e', '#8f93a3', '#75695e', ['#8a8a5a', '#6f7a58', '#9a946a'], ['#ffe23e', '#8fd0ff', '#c9ced8', '#4a4d5a']),
    ('#80606a', '#ffd76a', '#f0e2c8', '#5a9a62', ['#78b87a', '#4a8552', '#93cc8a'], ['#e8432f', '#ffd76a', '#ffffff', '#ff8a6a']))]
CUT = [{}, dict(e='planks', w='planks'), dict(plaza=44), dict(e='checks', w='checks'), dict(w='dance'), dict(e='planks'), dict(e='garden', w='garden'), {}, dict(e='marble', w='marble', plaza=44)]
BUDGET = 5000

ours = lambda name: re.fullmatch(r'(road|pave|yard)[1-9]', name)
mark = lambda name: name in MARKS


# ---------- Colours: mixed in linear light, like the exporter does ----------
def rgb(c):
    if isinstance(c, str):
        c = [int(c[i:i + 2], 16) for i in (1, 3, 5)]
    return np.array(c, float)


def lin(c):
    c = rgb(c) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def mix(a, b, t):
    c = lin(a) * (1 - t) + lin(b) * t
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055) * 255


def tone(c, t):
    """Lighter (t > 0) or deeper (t < 0). The shade leans to plum, never to plain black."""
    return mix(c, '#fffaf0', t) if t > 0 else mix(c, '#1a1028', -t)


def cloud(x, z, size, seed=0.0):
    """Soft spots, about -1 to 1."""
    return noise.noise(Vector((x / size, z / size, seed))) * 1.5 + noise.noise(Vector((x / size * 2.7, z / size * 2.7, seed + 9))) * 0.5


def turned(pts, x, z, a=0.0, s=1.0):
    c, q = math.cos(a) * s, math.sin(a) * s
    return [(x + px * c + pz * q, z - px * q + pz * c) for px, pz in pts]


def rounded(w, d, r, k=2):
    out = []
    for sx, sz, a0 in ((1, 1, 0), (-1, 1, 1), (-1, -1, 2), (1, -1, 3)):
        out += [(sx * (w / 2 - r) + math.cos((a0 + i / k) * math.pi / 2) * r, sz * (d / 2 - r) + math.sin((a0 + i / k) * math.pi / 2) * r) for i in range(k + 1)]
    return out


def star(x, z, r, n=5, k=.45, a=0.0):
    return [(x + math.sin(a + i / n * math.pi) * r * (k if i % 2 else 1), z - math.cos(a + i / n * math.pi) * r * (k if i % 2 else 1)) for i in range(n * 2)]


def split(a, b, step, r=None, wob=0.0):
    """Cuts a length into pieces of about this step."""
    n = max(1, round((b - a) / step))
    e = [a + (b - a) * i / n + (r.uniform(-wob, wob) if r and 0 < i < n else 0) for i in range(n + 1)]
    return list(zip(e, e[1:]))


class Floor:
    def __init__(self, seed):
        self.V, self.N, self.T, self.C, self.r = [], [], [], [], random.Random(seed)

    def __len__(self):
        return len(self.T)

    def at(self, x, y, z, c, n=(0, 1, 0)):
        self.V.append((x, y, z)), self.N.append(n), self.C.append(rgb(c))
        return len(self.V) - 1

    def poly(self, pts, y, c, mid=None):
        """A flat shape. c: one colour, or one for each corner. mid: a colour for the middle, which makes it a soft spot."""
        cs = c if isinstance(c, list) else [c] * len(pts)
        q = [self.at(x, y, z, k) for (x, z), k in zip(pts, cs)]
        if mid is None:
            self.T += [(q[0], q[i], q[i + 1]) for i in range(1, len(q) - 1)]
        else:
            m = self.at(sum(p[0] for p in pts) / len(pts), y, sum(p[1] for p in pts) / len(pts), mid)
            self.T += [(m, q[i], q[(i + 1) % len(q)]) for i in range(len(q))]

    def rect(self, x, z, w, d, y, c, a=0.0, mid=None):
        self.poly(turned([(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)], x, z, a), y, c, mid)

    def disc(self, x, z, r, y, c, n=14, wob=0.0, sq=1.0, a=0.0, mid=None, r0=0.0, hollow=False):
        """r0 > 0: the colour mid fills it up to there, and fades to c at the rim. hollow: something lies on the middle anyway."""
        rr = [r * (1 + wob * self.r.uniform(-1, 1)) for _ in range(n)]
        ring = lambda k: turned([(math.cos(i / n * math.tau) * rr[i] * k, math.sin(i / n * math.tau) * rr[i] * k * sq) for i in range(n)], x, z, a)
        if not r0:
            return self.poly(ring(1), y, c, mid)
        q = [self.at(px, y, pz, c) for px, pz in ring(1)] + [self.at(px, y, pz, mid) for px, pz in ring(r0)]
        for i in range(n):
            j = (i + 1) % n
            self.T += [(q[i], q[j], q[n + i]), (q[j], q[n + j], q[n + i])]
        if not hollow:
            self.T += [(q[n], q[n + i], q[n + i + 1]) for i in range(1, n - 1)]

    def hoop(self, x, z, r, w, y, c, n=48):
        A = [i / n * math.tau for i in range(n + 1)]
        P = np.array([(math.sin(a), math.cos(a)) for a in A])
        rows = [[self.at(x + p[0] * (r + k * w / 2), y, z + p[1] * (r + k * w / 2), c) for k in (-1, 1)] for p in P]
        for a, b in zip(rows, rows[1:]):
            self.T += [(a[0], a[1], b[0]), (a[1], b[1], b[0])]

    def ribbon(self, pts, w, y, c, edge=None):
        """A band along points. w and c may differ from point to point; edge: other colours for its sides, so it fades out."""
        P = np.array(pts, float)
        if len(P) < 2:
            return
        d = np.gradient(P, axis=0)
        d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
        s = np.stack([-d[:, 1], d[:, 0]], 1)
        W = np.broadcast_to(np.array(w, float), len(P))
        cs = c if isinstance(c, list) else [c] * len(P)
        rows = []
        for i, p in enumerate(P):
            row = []
            for k in (-1, 1) if edge is None else (-1, 0, 1):
                q = p + s[i] * W[i] * k / 2
                row.append(self.at(q[0], y, q[1], cs[i] if k == 0 or edge is None else edge[i]))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for k in range(len(a) - 1):
                self.T += [(a[k], a[k + 1], b[k]), (a[k + 1], b[k + 1], b[k])]

    def net(self, xs, zs, y, col, drop=None):
        """A sheet whose colour changes softly. col(x, z); drop(x, z) leaves a square away."""
        ids = {}

        def at(i, j):
            if (i, j) not in ids:
                ids[i, j] = self.at(xs[i], y, zs[j], col(xs[i], zs[j]))
            return ids[i, j]
        for i in range(len(xs) - 1):
            for j in range(len(zs) - 1):
                if drop and drop((xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2):
                    continue
                a, b, c, d = at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)
                self.T += [(a, b, c), (a, c, d)] if (i + j) % 2 else [(a, b, d), (b, c, d)]

    def slab(self, pts, y, c, inset=0.14, drop=0.05, rim=-0.16, lean=0.35, sides=None):
        """A stone with a soft edge: flat on top, a small slope all around. sides: only these edges get the slope."""
        P = np.array(pts, float)
        n, m = len(P), P.mean(0)
        inner = []
        for i in range(n):  # move both edges inwards and take where they meet
            a, b, d = P[i - 1], P[i], P[(i + 1) % n]
            u, v = (b - a) / max(1e-9, np.linalg.norm(b - a)), (d - b) / max(1e-9, np.linalg.norm(d - b))
            nu, nv = np.array([-u[1], u[0]]), np.array([-v[1], v[0]])
            nu, nv = nu if np.dot(m - b, nu) > 0 else -nu, nv if np.dot(m - b, nv) > 0 else -nv
            iu, iv = [inset if sides is None or k % n in sides else 0 for k in (i - 1, i)]
            if abs(nu[0] * nv[1] - nu[1] * nv[0]) > .05:
                inner.append(np.linalg.solve(np.array([nu, nv]), [np.dot(b, nu) + iu, np.dot(b, nv) + iv]))
            else:
                inner.append(b + (nu * iu + nv * iv) / 2)
        top = [self.at(p[0], y, p[1], tone(c, self.r.uniform(-0.025, 0.035))) for p in inner]
        self.T += [(top[0], top[i], top[i + 1]) for i in range(1, n - 1)]
        low = tone(c, rim)
        for i in range(n):
            if sides is not None and i not in sides:
                continue
            a, b = P[i], P[(i + 1) % n]
            e = np.array([-(b - a)[1], (b - a)[0]]) / max(1e-9, np.linalg.norm(b - a))
            e = -e if np.dot(m - a, e) > 0 else e
            o = (e[0] * lean, 1, e[1] * lean)
            q = [self.at(a[0], y - drop, a[1], low, o), self.at(b[0], y - drop, b[1], low, o)]
            self.T += [(q[0], q[1], top[i]), (q[1], top[(i + 1) % n], top[i])]

    def cobble(self, x, z, w, d, y, c, a=0.0, n=8, rim=-0.15, wob=0.05):
        """A round-headed stone: light in the middle, deep at the rim, and its light turns with it."""
        pts = []
        for i in range(n):
            t = (i + 0.5) / n * math.tau
            k = (abs(math.cos(t)) ** 5 + abs(math.sin(t)) ** 5) ** (-1 / 5) * (1 + self.r.uniform(-wob, wob))
            pts.append((math.cos(t) * k * w / 2, math.sin(t) * k * d / 2))
        m = self.at(x, y, z, tone(c, 0.05))
        q = []
        for (px, pz), (u, v) in zip(turned(pts, x, z, a), turned(pts, 0, 0, a)):
            l = math.hypot(u, v)
            q.append(self.at(px, y - 0.03, pz, tone(c, rim), (u / l * 0.28, 1, v / l * 0.28)))
        self.T += [(m, q[i], q[(i + 1) % n]) for i in range(n)]

    # ---------- Things that lie about ----------
    def bit(self, kind, x, z, y, c, s=1.0):
        a = self.r.uniform(0, math.tau)
        if kind == 'leaf':  # half in the light, half in the shade of its fold
            L = turned([(0, -.62), (.3, -.2), (.24, .28), (0, .66), (-.24, .28), (-.3, -.2)], x, z, a, s)
            self.poly([L[0], L[1], L[2], L[3]], y, tone(c, 0.1)), self.poly([L[0], L[3], L[4], L[5]], y, tone(c, -0.12))
        elif kind == 'petal':
            self.poly(turned([(0, -.3), (.24, 0), (.13, .27), (-.13, .27), (-.24, 0)], x, z, a, s), y, [tone(c, -0.1), c, tone(c, .2), tone(c, .2), c])
        elif kind == 'paper':
            self.rect(x, z, .52 * s, .34 * s, y, c, a) if self.r.random() < 0.7 else self.disc(x, z, .24 * s, y, c, 6)
        elif kind == 'shell':
            self.poly(turned([(0, -.34), (.34, .02), (.22, .3), (0, .38), (-.22, .3), (-.34, .02)], x, z, a, s), y, [tone(c, -.25), c, tone(c, .2), c, tone(c, .2), c])
        elif kind == 'snow':
            self.disc(x, z, self.r.uniform(.5, 1.1) * s, y, c, 8, .1, .7, a, tone(c, .5))
        elif kind == 'foam':
            self.hoop(x, z, .26 * s, .13, y, c, 7)
        elif kind == 'grit':
            self.disc(x, z, .24 * s, y, tone(c, -.12), 5, .2, 1, a, tone(c, .08))
        elif kind == 'flower':
            for k in range(5):
                self.poly(turned([(0, 0), (.17, .2), (.13, .45), (-.13, .45), (-.17, .2)], x, z, a + k * math.tau / 5, s), y, c)
            self.disc(x, z, .14 * s, y + .012, '#ffd766', 5)

    def crack(self, x, z, a, col, long=7, w=.2):
        P, W = [(x, z)], [.05]
        for k in range(long):
            a += self.r.uniform(-.75, .75)
            l = self.r.uniform(.8, 1.9)
            x, z = x + math.sin(a) * l, z + math.cos(a) * l
            P.append((x, z)), W.append(w * (1 - (k + 1) / (long + 1)) + .03)
            if k == long // 2 and long > 4:
                self.crack(x, z, a + self.r.choice((-1, 1)) * 1.1, col, 3, w * .6)
        self.ribbon(P, W, CRACK, col)

    def tuft(self, x, z, h, cols, n=5):
        for k in range(n):
            a, t = self.r.uniform(0, math.tau), h * self.r.uniform(.65, 1.05)
            bx, bz, c = x + self.r.uniform(-.55, .55), z + self.r.uniform(-.55, .55), cols[k % len(cols)]
            s, u, w = math.sin(a), math.cos(a), self.r.uniform(.17, .25)
            o = (s * .35, 1, u * .35)
            q = [self.at(bx - u * w, .05, bz + s * w, tone(c, -.13)), self.at(bx + u * w, .05, bz - s * w, tone(c, -.13)),
                 self.at(bx + s * t * .24 - u * w * .7, t * .6, bz + u * t * .24 + s * w * .7, c, o), self.at(bx + s * t * .24 + u * w * .7, t * .6, bz + u * t * .24 - s * w * .7, c, o),
                 self.at(bx + s * t * .72, t, bz + u * t * .72, tone(c, .16), o)]
            self.T += [(q[0], q[1], q[3]), (q[0], q[3], q[2]), (q[2], q[3], q[4])]

    def rock(self, x, z, r, h, c, cap=None, ground=None):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)
        k = self.r.uniform(0, 99)
        for v in bm.verts:
            v.co *= 1 + .22 * noise.noise(v.co * 1.3 + Vector((k, 0, 0))) + .07 * noise.noise(v.co * 3.1 + Vector((0, k, 0)))
        bm.verts.index_update()
        V = np.array([(v.co.x * r, max(v.co.z, -.05) * h, v.co.y * r) for v in bm.verts])
        T = np.array([[v.index for v in f.verts] for f in bm.faces if max(v.co.z for v in f.verts) > .02])
        bm.free()
        V, T = sculpt.slim(V, T, 84)
        V, N, T = sculpt.facets(V, T, 1.1)
        if ground is not None:  # it stands in its own shade
            g = ground(x, z)
            self.disc(x + r * .1, z + r * .1, r * 1.45, PATCH + .01, g, 12, 0, 1, 0, tone(g, -.4), .62)
        N = N * (1 if (N * V).sum() > 0 else -1)
        q = []
        for v, n in zip(V, N):
            k = tone(c, -.3 + .36 * min(1, max(0, v[1] / h)))
            if cap is not None:
                k = mix(k, cap, min(1, max(0, (n[1] - .55) * 4)))
            q.append(self.at(x + v[0], v[1], z + v[2], k, tuple(n)))
        self.T += [(q[a], q[b], q[d]) for a, b, d in T]

    def done(self):
        V, N, T = np.array(self.V, float), np.array(self.N, float), np.array(self.T, int)
        N /= np.linalg.norm(N, axis=1, keepdims=True)
        g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        flip = (g * N[T].sum(1)).sum(1) < 0  # everything looks up
        T[flip] = T[flip][:, ::-1]
        T = T[np.linalg.norm(g, axis=1) > 1e-6]
        return [(V, N, T, np.clip(np.array(self.C), 0, 255))]


# ---------- Kerbs ----------
PROFILE = [(0, .0), (.03, .12), (.17, .22), (.42, .25), (.96, .245), (1.1, .11)]


def kerb(F, stones, c, both=False):
    """stones: each a list of (outer x, outer z, inward x, inward z); two for a straight one, more for a bend."""
    prof = [(0, .0), (.03, .12), (.17, .22), (.55, .25), (.93, .22), (1.07, .12), (1.1, 0)] if both else PROFILE
    for st in stones:
        k, chip = tone(c, F.r.uniform(-.1, .05)), F.r.choice((0, len(st) - 1)) if F.r.random() < .24 else None
        rows = []
        for i, (x, z, ix, iz) in enumerate(st):
            row = []
            for j, (a, y) in enumerate(prof):
                col = tone(k, -.3 if y < .05 else -.14 if y < .13 else 0 if j != 3 else .07)
                if i == chip and j in (1, 2, 3):  # a knock from a wheel long ago
                    a, y, col = a + .22, y - .08, tone(k, .16)
                o = (0, 1, 0) if .3 < a < .95 else (-ix * .8, 1, -iz * .8) if a <= .3 else (ix * .6, 1, iz * .6)
                row.append(F.at(x + ix * a, y, z + iz * a, col, o))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for j in range(len(a) - 1):
                F.T += [(a[j], a[j + 1], b[j]), (a[j + 1], b[j + 1], b[j])]


def straight(x0, z0, x1, z1, ix, iz, step=6.2, gap=.07):
    L = math.hypot(x1 - x0, z1 - z0)
    ux, uz = (x1 - x0) / L, (z1 - z0) / L
    return [[(x0 + ux * t, z0 + uz * t, ix, iz) for t in (a + gap, b - gap)] for a, b in split(0, L, step)]


# ---------- Road ----------
def road(i):
    c, cut = LOOK[i], CUT[i]
    F, r = Floor(100 + i), random.Random(500 + i)
    plaza, base, line = cut.get('plaza'), c['road'], c['line']
    shut = lambda x: x > ROAD and cut.get('e') or x < -ROAD and cut.get('w')

    def free(x, z, m=0.0):
        """Is there tarmac here?"""
        h = math.hypot(x, z)
        if not (abs(x) < ROAD - m or abs(z) < ROAD - m) or plaza and 14 - m < h < plaza + 2 + m:
            return False
        return not any(cut.get(k) and s * x > ROAD - m and abs(z) < ROAD + 1 for k, s in (('e', 1), ('w', -1)))
    rough = (.05, .045, .06, .035, .03, .055, .05, .065, .04)[i]

    def tar(x, z):
        """The tarmac itself: soft spots, wheel tracks, a dark gutter, and the bare colour at the far end."""
        a, b = (abs(x), abs(z)) if abs(z) > abs(x) else (abs(z), abs(x))
        far, t = max(0, 1 - max(0, b - 128) / 40), cloud(x, z, 23, i * 7.1) * rough
        if b > ROAD:
            t += min(1, (b - ROAD) / 12) * (-.035 if 5.5 < a < 7.5 or 12.5 < a < 14.5 else .03 if a < 1 or 9 < a < 11 else 0)
            t -= .13 * max(0, a - 18.2) / 1.8
        return tone(base, max(-.3, min(.3, t * far)))

    def col(x, z):
        if i != 2:
            return tar(x, z)
        a, b = (abs(x), abs(z)) if abs(z) > abs(x) else (abs(z), abs(x))  # snow swept to the sides, wheel tracks kept clear
        s = max(0, (a - 15.5) / 4.5) * .5 + (.07 if a < 2 or 9 < a < 11 else 0) if b > ROAD else 0
        return mix(tar(x, z), '#eef1ff', min(1, s) * max(0, 1 - max(0, b - 128) / 40))
    across = [-20, -18.4, -13.5, -10, -6.5, 0, 6.5, 10, 13.5, 18.4, 20]
    along = [20, 28, 38, 48, 58, 68, 78, 88, 98, 110, 128, END]
    hidden = lambda x, z: bool(plaza) and 19 < math.hypot(x, z) < plaza - 8
    F.net(across, across, LAY, col, hidden)
    for s in (-1, 1):
        F.net(across, [s * q for q in along], LAY, col, hidden)
        if not shut(s * 30):
            F.net([s * q for q in along], across, LAY, col, hidden)

    used = []

    def spot(m=3, big=4.5, reach=112):
        """A free place. Two flat things in one layer would flicker, so everything keeps its distance."""
        for _ in range(400):
            v, a, b = r.random() < .5, r.uniform(-ROAD + m, ROAD - m), r.uniform(-reach, reach)
            x, z = (a, b) if v else (b, a)
            if free(x, z, m) and math.hypot(x, z) > 21 and all(math.hypot(x - a, z - b) > big + c for a, b, c in used):
                used.append((x, z, big))
                return x, z, v
        return 0, 130 + 14 * len(used), True
    if i == 4:  # the signs shine on the street
        for x, z, h in ((14, 52, 0), (-13, 86, 1), (13, -64, 2), (-14, -44, 0), (44, 13, 1), (92, -13, 0), (72, 13, 2)):
            used.append((x, z, 6.5))
            F.disc(x, z, 7, SOFT, col(x, z), 16, 0, .75, math.pi / 2 if abs(z) > abs(x) else 0, mix(col(x, z), ('#ff5fb0', '#4bf0e0', '#8a5af0')[h], .15), .3)
    # Repairs: a filled square with a soft tar seam around it
    for n in range({2: 4, 1: 7, 8: 5, 4: 7, 5: 7, 6: 5}.get(i, 10)):
        x, z, v = spot(5)
        w, d, a, t = r.uniform(3.5, 7), r.uniform(4, 9), r.uniform(-.05, .05), r.choice((-.09, -.06, .05))
        pts = turned(rounded(w, d, .7), x, z, a)
        F.poly(pts, PATCH, [tone(col(px, pz), t) for px, pz in pts])
        F.ribbon(pts + pts[:1], .22, SEAM, tone(base, -.22))
    for n in range(7):  # wide worn places, soft at the rim
        x, z, v = spot(6)
        F.disc(x, z, r.uniform(3, 6), SOFT, col(x, z), 11, .1, r.uniform(.5, .9), r.uniform(0, 3), tone(col(x, z), r.choice((-.09, .07))), .45)
    for n in range({2: 3, 6: 2, 8: 2, 7: 8}.get(i, 6)):  # tyre marks that come and go
        x, z, v = spot(5)
        bend, L, a0 = r.uniform(-.045, .045), r.uniform(9, 17), (0 if v else math.pi / 2) + r.uniform(-.12, .12)
        for off in (-1.5, 1.5):
            P, a, px, pz = [], a0, x + math.cos(a0) * off, z - math.sin(a0) * off
            for k in range(7):
                P.append((px, pz))
                px, pz, a = px + math.sin(a) * L / 6, pz + math.cos(a) * L / 6, a + bend * L / 6
            if all(free(*p, 1.2) for p in P):
                F.ribbon(P, [.5, .62, .66, .66, .66, .6, .45], TYRE, [tone(col(*p), -.2 * f) for p, f in zip(P, (0, .5, .9, 1, .8, .45, 0))])
    for n in range({2: 5, 4: 5, 8: 5, 6: 5, 7: 15}.get(i, 10)):
        x, z, v = spot(9, 3)
        F.crack(x, z, r.uniform(0, 6.28), tone(base, -.3), r.choice((4, 5, 6)))
    # The painted emblem in the middle
    em, show = mix(base, line, .3), lambda g, k, low=1: F.poly(g, EMBLEM + (.011 if low == 0 else 0), k)
    F.hoop(0, 0, 13, .9, EMBLEM, em, 48), F.hoop(0, 0, 11.6, .35, EMBLEM, em, 48)
    ring = lambda n, d: [(math.sin(k / n * math.tau) * d, math.cos(k / n * math.tau) * d, k / n * math.tau) for k in range(n)]
    if i == 0:  # a sun
        F.hoop(0, 0, 3.6, 1.1, EMBLEM, em, 32)
        for k, (_, _, a) in enumerate(ring(12, 1)):
            l = 3 if k % 2 else 4.4
            show(turned([(-.55, 5.4), (.55, 5.4), (.16, 5.4 + l), (-.16, 5.4 + l)], 0, 0, a), em)
    elif i == 1:  # a compass
        for k in range(8):
            a, R = k * math.pi / 4, 10.4 if k % 2 == 0 else 6
            for s in (-1, 1):
                show(turned([(0, 0), (s * R * .13, R * .24), (0, R)], 0, 0, a), mix(base, line, .42 if s > 0 else .22), k % 2)
    elif i == 2:  # a snow star
        F.disc(0, 0, 1.1, EMBLEM + .011, em, 6)
        for _, _, a in ring(6, 1):
            show(turned([(-.35, .75), (.35, .75), (.3, 9.8), (0, 10.4), (-.3, 9.8)], 0, 0, a), em)
            for d, l in ((4.4, 2), (7, 2.8)):
                for s in (-1, 1):
                    show(turned([(0, d), (0, d + .75), (s * l * .72, d + l * .72 + .5), (s * l * .72, d + l * .72)], 0, 0, a), em, 0)
    elif i == 3:
        F.poly(star(0, 0, 10.6), EMBLEM, em, tone(em, .06)), F.poly(star(0, 0, 6.2), EMBLEM + .011, mix(base, line, .42), mix(base, line, .36))
    elif i == 4:  # a dance floor
        for a in range(-4, 4):
            for b in range(-4, 4):
                if math.hypot(a + .5, b + .5) < 4.3:
                    k = mix(base, ['#ff5fb0', '#4bf0e0', '#ffe27a', '#8a5af0'][(a + b * 3 + 40) % 4], .5)
                    F.rect(a * 2.6 + 1.3, b * 2.6 + 1.3, 2.3, 2.3, EMBLEM, tone(k, -.1), 0, tone(k, .1))
    elif i == 5:  # an anchor
        F.hoop(0, -6.6, 2.2, .9, EMBLEM, em, 24), F.rect(0, 1.3, 1.2, 11.8, EMBLEM + .011, em), F.rect(0, -2.4, 7, 1.1, EMBLEM, em)
        A = [k * .13 - 1.3 for k in range(21)]
        F.ribbon([(math.sin(a) * 7.6, math.cos(a) * 7.6) for a in A], [.5 + 1.1 * math.cos(a) for a in A], EMBLEM, em)
        for s in (-1, 1):
            show([(s * 5.4, 1.1), (s * 9.2, .4), (s * 7.6, 4)], em, 0)
    elif i == 6:  # seven blossoms
        for x, z in [(0, 0)] + [q[:2] for q in ring(6, 6.6)]:
            for k in range(5):
                show(turned([(0, .5), (.95, 1.5), (.75, 2.9), (0, 2.6), (-.75, 2.9), (-.95, 1.5)], x, z, k * math.tau / 5), [mix(base, '#ff9fc8', .62)] + [mix(base, '#ff9fc8', .45)] * 5)
            F.disc(x, z, .8, EMBLEM + .011, mix(base, '#ffe27a', .6), 10)
    elif i == 7:
        show([(2.5, -10), (-5.5, 1.5), (-.8, 1.5), (1.2, -2.4)], mix(base, line, .5)), show([(-3, 10), (5.8, -2.4), (1.2, -2.4), (-.8, 1.5)], mix(base, line, .5))
    elif i == 8:
        F.poly(star(0, 0, 9.8), EMBLEM, mix(base, line, .5), mix(base, line, .4)), F.poly(star(0, 0, 6), EMBLEM + .011, mix(base, '#e8432f', .45), mix(base, '#e8432f', .38))
    for n in range(26):  # feet and wheels have worn the paint
        a, d = r.uniform(0, math.tau), r.choice((13, 13, 11.6, r.uniform(2, 10)))
        x, z = math.sin(a) * d, math.cos(a) * d
        F.disc(x, z, r.uniform(.2, .55), EMBLEM + .022, col(x, z), 6, .35, .6, r.uniform(0, 3))

    def paint(x, z, w, d, k, wear=.3):
        if not free(x, z) or plaza and math.hypot(x, z) < plaza + 3:
            return
        F.rect(x, z, w, d, LINE, k)
        if r.random() < wear:
            for _ in range(r.choice((1, 2))):
                px, pz = x + r.uniform(-.5, .5) * w, z + r.uniform(-.5, .5) * d
                F.disc(px, pz, r.uniform(.18, .5), CHIP, col(px, pz), 5, .4, .6, r.uniform(0, 3))
    soft = mix(line, base, .08)
    for q in range(-END + 6, END, 10):
        if abs(q) > WALK + 5:
            for s in ((-.55, .55) if i == 8 else (0,)):
                paint(s, q, .7 if i != 8 else .42, 5, soft), paint(q, s, 5, .7 if i != 8 else .42, soft)
    pale = mix(base, line, .5)
    for s in (-1, 1):
        for k in range(9):
            q = -17.6 + k * 4.4
            paint(q, s * 25.5, 2.5, 7.4, soft, .7), paint(s * 25.5, q, 7.4, 2.5, soft, .7)
        for e in (-1, 1):
            a = max(33, plaza + 3 if plaza else 0)
            for x, z, w, d in ((s * (ROAD - 1.6), e * (a + END) / 2, .32, END - a), (e * (a + END) / 2, s * (ROAD - 1.6), END - a, .32)):
                if free(x, z):
                    F.rect(x, z, w, d, LINE, pale)
        paint(-s * 9.6, s * 31.6, 16.4, .7, mix(base, line, .75), 1), paint(s * 31.6, s * 9.6, .7, 16.4, mix(base, line, .75), 1)
    # Covers, and drains along the kerb
    for x, z in ((12, -45), (-9, 62), (58, 8), (-70, -11), (-46, 10), (9, 92)):
        if free(x, z, 2):
            iron = mix(base, '#3a3444', .5)
            F.disc(x, z, 2.75, SEAM, col(x, z), 18, 0, 1, 0, tone(col(x, z), -.16), .8, True)
            F.disc(x, z, 2.3, IRON, iron, 20), F.hoop(x, z, 2.08, .26, TOP, tone(iron, .22), 20)
            if i % 2:
                for k in range(-1, 2):
                    for j in range(-1, 2):
                        F.rect(x + k * .95, z + j * .95, .6, .6, TOP, tone(iron, .16 if (k + j) % 2 else -.18), .785)
            else:
                for px, pz, a in ring(6, 1.15):
                    F.poly(turned([(-.36, -.5), (.36, -.5), (.2, .5), (-.2, .5)], x + px, z + pz, a + math.pi), TOP, tone(iron, .16))
                F.disc(x, z, .42, TOP, tone(iron, -.2), 8)
    for s in (-1, 1):
        for q in (-98, -66, -38, 39, 67, 97):
            for x, z, a in ((s * 18.9, q, 0), (q + 4, s * 18.9, math.pi / 2)):
                if free(x, z, .5) and not (plaza and math.hypot(x, z) < plaza + 5):
                    iron = mix(base, '#3a3444', .55)
                    F.rect(x, z, 1.5, 2.7, IRON, tone(iron, .14), a)
                    for k in range(5):
                        F.poly(turned([(-.55, -1.15 + k * .5), (.55, -1.15 + k * .5), (.55, -.87 + k * .5), (-.55, -.87 + k * .5)], x, z, a), TOP, tone(iron, -.45))
    special(F, r, i, c, col, free, spot)
    # What the wind has swept into the gutter
    kind = ('leaf', 'shell', 'snow', 'paper', 'paper', 'foam', 'petal', 'grit', 'leaf')[i]
    for n in range((26, 8, 8, 24, 12, 8, 14, 16, 9)[i]):
        s, q, v = r.choice((-1, 1)), r.uniform(33, 112) * r.choice((-1, 1)), r.random() < .5
        for _ in range(r.randint(1, 5)):
            u, w = s * 18.8 + r.uniform(-.9, .9), q + r.uniform(-2, 2)
            if free(*((u, w) if v else (w, u)), .1):
                F.bit(kind, *((u, w) if v else (w, u)), IRON + r.random() * .03, mix(r.choice(c['bits']), base, .12), r.uniform(.8, 1.15))
    arms(F, r, i, c, cut)
    if plaza:
        stones(F, r, i, c, plaza)
    return F


def puddle(F, x, z, r, base, sky, a=0.0, sq=.6):
    F.disc(x, z, r * 1.18, SOFT, base, 12, .06, sq, a, tone(base, -.16), .8, True)
    F.disc(x, z, r, PATCH, tone(mix(base, sky, .16), -.06), 12, .06, sq, a, mix(base, sky, .3), .6)
    F.ribbon([turned([(math.cos(t) * r * .62, math.sin(t) * r * .62 * sq)], x, z, a)[0] for t in (3.5, 3.8, 4.1, 4.4, 4.7)], [.04, .2, .26, .2, .04], SEAM, mix(base, '#ffffff', .3))


def drift(F, r, line, y, inner, outer, wide, side, wob=.5, step=3.4):
    """Sand or snow blown against an edge. line: (x0, z0, x1, z1); side: which way it reaches. Its front is a wavy, slightly deeper rim."""
    x0, z0, x1, z1 = line
    L = math.hypot(x1 - x0, z1 - z0)
    n, k = max(3, round(L / step)), r.uniform(0, 99)
    ux, uz = (x1 - x0) / L, (z1 - z0) / L
    rows = []
    for j in range(n + 1):
        t = L * j / n
        w = max(.12, wide * (.62 + wob * cloud(t, k, 9)) * min(1, .25 + min(j, n - j) * .5))
        rows.append([F.at(x0 + ux * t + side[0] * w * f, y - .012 * up, z0 + uz * t + side[1] * w * f, col, (side[0] * .5 * up, 1, side[1] * .5 * up)) for f, col, up in ((0, inner, 0), (.72, inner, 0), (1, outer, 1))])
    for a, b in zip(rows, rows[1:]):
        for j in range(2):
            F.T += [(a[j], a[j + 1], b[j]), (a[j + 1], b[j + 1], b[j])]


def special(F, r, i, c, col, free, spot):
    """What only this road has."""
    base = c['road']
    sides = [(s, e, v) for s in (-1, 1) for e in (-1, 1) for v in (0, 1) if (free(s * 18, e * 60) if v else free(e * 60, s * 18))]
    if i in (1, 2):
        for s, e, v in sides:
            for m in (48, 80):
                a = m + r.uniform(0, 5)
                b, k = a + r.uniform(14, 25), c['walk'] if i == 1 else '#eef1ff'
                drift(F, r, (s * 20, e * a, s * 20, e * b) if v else (e * a, s * 20, e * b, s * 20), PATCH, mix(k, base, .1), mix(k, base, .3), 2.6, (-s, 0) if v else (0, -s))
    for _ in range({0: 4, 2: 4, 4: 3, 5: 7, 7: 5}.get(i, 0)):
        x, z, v = spot(5)
        puddle(F, x, z, r.uniform(1.8, 3.6), col(x, z), {0: '#ffd9b8', 2: '#e8f2ff', 4: '#b7a8ff', 5: '#bfe6ee', 7: '#c4d0e6'}[i], r.uniform(0, 3), r.uniform(.45, .7))
    if i == 7:
        for x, z, a in ((-8, 74, .06), (10, -70, -.05), (66, -9, 1.6), (-72, 9, 1.52)):  # steel plates over a trench
            iron = mix(base, '#aab0c0', .3)
            F.slab(turned(rounded(8, 5.5, .5, 1), x, z, a), IRON, iron, .16, .07)
            for p in ((-3.4, -2.1), (3.4, -2.1), (3.4, 2.1), (-3.4, 2.1)):
                F.disc(*turned([p], x, z, a)[0], .26, TOP, tone(iron, -.3), 6)
            for k in range(-2, 3):
                for j in (-1, 1):
                    F.rect(*turned([(k * 1.25, j * .8)], x, z, a)[0], .75, .14, TOP, tone(iron, .2), a + .785 * (1 if (k + j) % 2 else -1))
        for _ in range(7):  # oil
            x, z, v = spot(4, 3)
            F.disc(x, z, r.uniform(1, 2.2), SEAM, col(x, z), 12, .15, .8, 0, tone(base, -.26), .5)
        for s in (-1, 1):  # keep clear, in front of the gates
            for q in (44, 84):
                for k in range(6):
                    z = s * q + k * 1.7
                    F.poly([(s * 17.8, z), (s * 17.8, z + .8), (s * 14.6, z + 2.2), (s * 14.6, z + 1.4)], LINE, mix(base, c['line'], .55))
    if i == 6:  # a row of setts along both kerbs
        for s, e, v in sides:
            for k in range(21):
                q = e * (33.7 + k * 3.8)
                F.cobble(*((s * 19.1, q) if v else (q, s * 19.1)), *((1.5, 3.55) if v else (3.55, 1.5)), CRACK + .02, tone(mix(base, c['walk'], .25), r.uniform(-.06, .06)), n=6)
    if i == 3:  # small painted stars show the way to the fair
        for s in (-1, 1):
            for k in range(6):
                for q in (-10, 10):
                    F.poly(star(q, s * (42 + k * 12), .95, a=k), LINE, mix(base, c['bits'][k % 4], .4), mix(base, c['bits'][k % 4], .4))
    if i == 8:  # brass studs beside the lines
        for s in (-1, 1):
            for k in range(8):
                for q in (-10, 10):
                    F.disc(q, s * (52 + k * 7.5), .42, LINE, mix(base, c['line'], .3), 8, mid=mix(base, c['line'], .7))


def arms(F, r, i, c, cut):
    """The arms of the crossing that are walking streets, each with a floor of its own."""
    line, walk = c['line'], c['walk']
    x0 = cut.get('plaza') or ROAD
    for s, kind in ((1, cut.get('e')), (-1, cut.get('w'))):
        if not kind:
            continue
        base = {'garden': c['lawn'], 'planks': mix(mix('#8a5a3a', walk, .25), '#1a1028', .3), 'dance': tone(c['road'], -.25)}.get(kind, mix(walk, '#5a3a4a', .4))
        if kind != 'garden':
            F.rect(s * (x0 + END) / 2, 0, END - x0, ROAD * 2, .08, base)
        if cut.get('plaza'):
            F.rect(s * (x0 - 2.5), 0, 5, ROAD * 2, .08, mix(walk, '#ffffff', .2))
        if kind == 'planks':
            n, x = 0, x0 + 1.4
            while x < END:
                for h in (-1, 1):
                    z, L = h * 10 + (2 if n % 2 else -2), 15.8 if (h > 0) == (n % 2 > 0) else 23.8
                    k = mix(mix('#d9a066', walk, .3), '#fff6e6' if n % 3 else '#8a5a3a', r.uniform(.02, .16))
                    X, w = s * x, 1.2 + r.uniform(-.03, .03)
                    F.slab([(X - w, z - L / 2), (X + w, z - L / 2), (X + w, z + L / 2), (X - w, z + L / 2)], .14, k, .13, .05, -.24, sides=(1, 3) if x < 116 else ())
                    if x < 108:
                        g, q = X + r.uniform(-.6, .6), z + r.uniform(-.3, .2) * L
                        F.ribbon([(g, q), (g + r.uniform(-.15, .15), q + 1.6), (g + r.uniform(-.2, .2), q + r.uniform(3, 5))], [.02, .13, .02], .151, tone(k, -.16))
                        for e in (-1, 1):
                            for u in ((-.62, .62) if n % 2 else (e * .5,)):
                                F.poly(turned([(0, -.15), (.13, .08), (-.13, .08)], X + u, z + e * (L / 2 - .55)), .151, tone(k, -.42))
                        if r.random() < .12:
                            F.disc(X + r.uniform(-.4, .4), z + r.uniform(-.35, .35) * L, .3, .151, tone(k, -.12), 7, 0, 1.6, 0, tone(k, -.32))
                x += 2.7
                n += 1
        if kind in ('checks', 'dance', 'marble'):
            size, rows, zz = {'checks': (8, 5, -16), 'dance': (6.6, 6, -16.5), 'marble': (10, 4, -15)}[kind]
            for a in range(int((END - x0) / size)):
                X = s * (x0 + size / 2 + a * size)
                for b in range(rows):
                    z, odd = zz + b * size, (a + b) % 2
                    if kind == 'checks':
                        k = mix(walk, '#ff8fc0', .34) if odd else mix(walk, '#fff6e6', .42)
                    elif kind == 'dance':
                        k = mix(c['road'], ['#ff5fb0', '#4bf0e0', '#ffe27a', '#8a5af0'][(a * 3 + b * 5 + (a * b) % 3) % 4], .32)
                    else:
                        k = mix(walk, '#ffffff', .35 + odd * .25)
                    k, e = tone(k, r.uniform(-.04, .03)), size / 2 - .13
                    if abs(X) > 116:
                        F.rect(X, z, e * 2, e * 2, .14, k)
                        continue
                    F.slab([(X - e, z - e), (X + e, z - e), (X + e, z + e), (X - e, z + e)], .14, k, .22, .05, -.15, sides=(1, 2) if kind == 'dance' else None)
                    gem = lambda q: turned([(0, -q), (q, 0), (0, q), (-q, 0)], X, z)
                    if kind == 'dance':
                        F.rect(X, z, 4.8, 4.8, .151, k, 0, tone(k, .1))
                    elif kind == 'checks' and odd:
                        F.poly(gem(1.5), .151, tone(k, .1))
                    elif kind == 'marble' and odd:
                        F.poly(gem(2.9), .151, mix(walk, line, .45)), F.poly(gem(2.4), .162, mix(walk, '#e8432f', .4), mix(walk, '#e8432f', .32))
                    elif kind == 'marble':  # veins
                        for _ in range(2):
                            px, pz, t = X + r.uniform(-4, -1.2), z + r.uniform(-3, 3), r.uniform(-.3, .3)
                            F.ribbon([(px + q * 1.3, max(z - 4.6, min(z + 4.6, pz + math.sin(q * 1.4 + t) * .5 + q * t))) for q in range(5)], [.03, .16, .1, .15, .03], .151, tone(k, -.09))
        if kind == 'garden':
            lawn = lambda x, z: tone(base, (cloud(x, z, 17, 3) * .07 - .1 * max(0, abs(z) - 17.5) / 2.5) * max(0, 1 - max(0, abs(x) - 128) / 40))
            F.net([s * q for q in (20, 28, 37, 46, 55, 64, 73, 82, 91, 100, 112, 128, END)], [-20, -17, -11, -4, 4, 11, 17, 20], .08, lawn)
            way = lambda x: math.sin(x * .07) * 7
            P = [x0 + .8 + k * 6 for k in range(20)] + [END - 12]
            F.ribbon([(s * x, way(x)) for x in P], 6.6, .1, mix(walk, base, .25), [mix(walk, base, .75)] * len(P))
            x = x0 + 2.2
            while x < 106:
                n = 2
                for h in range(n):
                    F.cobble(s * (x + r.uniform(-.2, .2)), way(x) + (h - (n - 1) / 2) * 5 / n, r.uniform(2.6, 2.95), 4.7 / n, .16, tone(walk, r.uniform(-.06, .12)), r.uniform(-.12, .12), 7, -.18, .1)
                x += 3.2
            for k in range(24):
                x, z = r.uniform(x0 + 3, 112), r.uniform(12.5, 19) * (1 if k % 2 else -1)
                F.tuft(s * x, z, r.uniform(.8, 1.8), c['tuft'], 3)
                if k % 4 == 1 and abs(z - way(x)) > 5:
                    F.bit('flower', s * x + .8, z + .6, .24, c['bits'][k % 4], 1.25)
        if not cut.get('plaza'):
            F.rect(s * (ROAD + .55), 0, 1.04, ROAD * 2, .1, mix(walk, '#3a2a4a', .5))
            kerb(F, straight(s * ROAD, -ROAD, s * ROAD, ROAD, s, 0), mix(walk, '#ffffff', .32), True)


def stones(F, r, i, c, plaza):
    """The round square: rings of cut stone."""
    walk = c['walk']
    F.hoop(0, 0, (14 + plaza) / 2, plaza - 14, .155, mix(walk, '#5a3a4a', .34), 60)
    at = lambda t, u: (math.sin(t) * u, math.cos(t) * u)
    for R in range(14, plaza - 1, 5):
        n = round(R * math.tau / 6)
        for q in range(n):
            a = (q + (R % 2) * .5) / n * math.tau
            b, R1 = a + math.tau / n - .22 / R, R + 4.78
            k = mix(mix(walk, c['line'] if R in (24, 39) else '#ffffff', .45 if R in (24, 39) else r.uniform(.05, .26)), '#6a5a7a', r.uniform(0, .09))
            F.slab([at(a, R), at(a, R1), at((a + b) / 2, R1 * 1.003), at(b, R1), at(b, R)], .188, k, .15, .03, -.13, sides=(0, 3))
    F.hoop(0, 0, 14.05, .5, .199, mix(walk, c['road'], .35), 48)
    if i == 2:  # snow that nobody swept away
        for _ in range(6):
            a, d = r.uniform(0, math.tau), r.uniform(20, 41)
            F.disc(math.sin(a) * d, math.cos(a) * d, r.uniform(1.2, 2.8), .199, mix(walk, '#ffffff', .25), 11, .14, .6, a, '#fbfcff', .7)


# ---------- Pavement ----------
def pave(i):
    c, cut = LOOK[i], CUT[i]
    F, r = Floor(200 + i), random.Random(700 + i)
    walk, plaza = c['walk'], cut.get('plaza')
    start = math.sqrt(plaza ** 2 - ROAD ** 2) if plaza else ROAD
    lip, gap = mix(walk, '#ffffff', .32), mix(walk, '#6f8a4a', .5) if i == 6 else mix(walk, '#5a3a4a', .36)
    I, W = ROAD + 1.1, WALK - ROAD - 1.1
    # Kerb: stones with joints, some knocked, round at the corner
    dark, low = mix(walk, '#3a2a4a', .5), start if plaza else 22
    F.rect(ROAD + .56, (low + END) / 2, 1.0, END - low, .1, dark), F.rect((low + END) / 2, ROAD + .56, END - low, 1.0, .1, dark)
    kerb(F, straight(ROAD, low, ROAD, END, 1, 0) + straight(low, ROAD, END, ROAD, 0, 1), lip)
    if not plaza:
        F.poly([(20, 20), (22, 20), (22, 22), (20, 22)], .05, tone(c['road'], -.06))
        arc = [math.pi + k / 6 * math.pi / 2 for k in range(7)]
        kerb(F, [[(22 + math.cos(a) * 2, 22 + math.sin(a) * 2, -math.cos(a), -math.sin(a)) for a in q] for q in (arc[:4], arc[3:])], lip)
    F.rect(I + W / 2, (I + END) / 2, W, END - I, .08, gap), F.rect((WALK + END) / 2, I + W / 2, END - WALK, W, .08, gap)  # the bed under the stones

    def there(arm, pts):
        """From (along the street, across it from the kerb) to the ground."""
        q = [(I + v, u) if arm == 0 else (u, I + v) for u, v in pts]
        return None if plaza and all(math.hypot(*p) < plaza - 1 for p in q) else q

    def lay(arm, pts, k, y=.14, **o):
        q = there(arm, pts)
        if q:
            F.slab(q, y, k, **{**dict(inset=.13, drop=.05, rim=-.15), **o})

    def put(arm, u, v, w, d, k, **o):
        w, d = w - .16, d - .16
        lay(arm, [(u - w / 2, v - d / 2), (u + w / 2, v - d / 2), (u + w / 2, v + d / 2), (u - w / 2, v + d / 2)], k, **o)

    def flat(arm, pts, y, k):
        q = there(arm, pts)
        if q:
            F.poly(q, y, k)
    hue = lambda u, v, arm: cloud(u, v + arm * 50, 14, i) * .06 + r.uniform(-.05, .05)
    for arm in (0, 1):
        A = I if arm == 0 else WALK
        near = lambda step, wob=0.0: split(A, FAR, step, r, wob)
        if i == 0:  # a brick border, then broken bond
            for a, b in near(2.3):
                put(arm, (a + b) / 2, .75, b - a, 1.5, tone(mix(walk, '#a8503c', .28), r.uniform(-.09, .06)), sides=(1, 2), rim=-.2)
            for n in range(3):
                for a, b in split(A - (2.4 if n % 2 else 0), FAR, 4.8):
                    a = max(a, A)
                    if b - a > .8:
                        put(arm, (a + b) / 2, 1.5 + 2.8 * (n + .5), b - a, 2.8, tone(walk, .03 + hue(a, n * 3, arm)))
        elif i == 1:  # sandstone of all lengths
            v = 0
            for d in (3.9, 2.2, 3.8):
                for a, b in near(5.6 if d > 3 else 3.8, 1.1):
                    put(arm, (a + b) / 2, v + d / 2, b - a, d, tone(mix(walk, '#e9b96c', r.choice((0, 0, .18))), hue(a, v, arm)), inset=.2)
                v += d
        elif i == 2:
            for a, b in near(4.95):
                for n in range(2):
                    put(arm, (a + b) / 2, 4.95 * (n + .5), b - a, 4.95, tone(mix(walk, '#a9b4dd', .22), hue(a, n * 5, arm)), inset=.2)
        elif i == 3:  # eight-sided stones with a bright one in between
            for j, (a, b) in enumerate(near(4.95)):
                for n in range(2):
                    m, v, h, e = (a + b) / 2, 4.95 * (n + .5), (b - a) / 2 - .08, 1.05
                    lay(arm, [(m - h + e, v - h), (m + h - e, v - h), (m + h, v - h + e), (m + h, v + h - e), (m + h - e, v + h), (m - h + e, v + h), (m - h, v + h - e), (m - h, v - h + e)], tone(walk, hue(a, v, arm)), inset=.16)
                if j:
                    flat(arm, turned([(0, -.95), (.95, 0), (0, .95), (-.95, 0)], a, 4.95), .14, mix(walk, c['bits'][j % 4], .42))
        elif i == 4:  # long smooth tiles and one thin line of light
            for n in range(5):
                for a, b in split(A - n % 3 * 2.6, FAR, 7.8):
                    a = max(a, A)
                    if b - a > .8:
                        put(arm, (a + b) / 2, n * 1.98 + .99, b - a, 1.98, tone(walk, hue(a, n * 2, arm) - (.05 if n % 2 else 0)), inset=.1)
            flat(arm, [(A, 7.83), (FAR, 7.83), (FAR, 8.01), (A, 8.01)], .151, mix(walk, c['line'], .6))
        elif i == 5:  # cobbles
            for a, b in near(2.75):
                k = r.uniform(-.1, .1)
                for n in range(4):
                    u, v = (a + b) / 2 + (.4 if n % 2 else -.4) + k, 1.24 + n * 2.475
                    x, z = (I + v, u) if arm == 0 else (u, I + v)
                    F.cobble(x, z, *((2.3, b - a - .2) if arm == 0 else (b - a - .2, 2.3)), .145, tone(mix(walk, '#8fa0a8', r.choice((0, .12, .25))), hue(u, v, arm) * 1.2), r.uniform(-.06, .06))
        elif i == 6:  # crazy paving with moss in the joints
            us = [A] + [b for _, b in near(3.6)]
            G = [[(u + (r.uniform(-.85, .85) if 0 < x < len(us) - 1 else 0), n * W / 3 + (r.uniform(-.7, .7) if 0 < n < 3 else 0)) for n in range(4)] for x, u in enumerate(us)]
            for x in range(len(us) - 1):
                for n in range(3):
                    q = np.array([G[x][n], G[x + 1][n], G[x + 1][n + 1], G[x][n + 1]])
                    q = q + (q.mean(0) - q) * .055
                    lay(arm, [tuple(p) for p in q], tone(mix(walk, '#c9b0a0', r.choice((0, .3, .15))), hue(us[x], n * 3, arm)), inset=.2)
        elif i == 7:  # poured concrete, a yellow edge, plates with a grip
            for n, (a, b) in enumerate(near(7.4)):
                if n % 5 == 3:
                    k = mix(walk, '#5a6072', .3)
                    put(arm, (a + b) / 2, 5.6, b - a, 8.4, k, inset=.16)
                    for x in range(5):
                        for y in range(6):
                            flat(arm, turned([(-.42, -.09), (.42, -.09), (.42, .09), (-.42, .09)], a + 1 + x * 1.36, 2.2 + y * 1.35, .785 if (x + y) % 2 else -.785), .151, tone(k, .14))
                    continue
                k = tone(walk, hue(a, 4, arm))
                put(arm, (a + b) / 2, 3.5, b - a, 4.2, k, inset=.18), put(arm, (a + b) / 2, 7.75, b - a, 4.3, tone(k, r.uniform(-.05, .05)), inset=.18)
                if r.random() < .5:
                    u, v = (a + b) / 2 + r.uniform(-1, 1), r.uniform(3, 7)
                    F.disc(*((I + v, u) if arm == 0 else (u, I + v)), r.uniform(1, 1.8), .151, k, 12, .15, .8, 0, tone(k, -.14), .5)
                if r.random() < .5:
                    P = [(I + 6, a + 1) if arm == 0 else (a + 1, I + 6)]
                    for _ in range(4):
                        P.append((P[-1][0] + r.uniform(-.2, .8), P[-1][1] + r.uniform(-.2, .8)))
                    F.ribbon(P, [.02, .13, .11, .09, .02], .16, tone(walk, -.3))
            for a, b in near(2.1):
                flat(arm, [(a, .25), (a + 1.05, .25), (min(b + .1, a + 1.95), 1.15), (a + .9, 1.15)], .13, mix(walk, c['line'], .62))
        elif i == 8:  # pale slabs, some with a red stone, between two rows of brick
            for a, b in near(2.45):
                for v in (.6, 9.3):
                    put(arm, (a + b) / 2, v, b - a, 1.2, tone(mix(walk, '#c9776a', .4), r.uniform(-.07, .07)), sides=(2,), rim=-.2)
            for x, (a, b) in enumerate(near(3.75)):
                for n in range(2):
                    v = 1.2 + 3.75 * (n + .5)
                    put(arm, (a + b) / 2, v, b - a, 3.75, tone(walk, hue(a, n * 4, arm)), inset=.16)
                    if (x + n) % 4 == 0:
                        flat(arm, turned([(0, -.85), (.85, 0), (0, .85), (-.85, 0)], (a + b) / 2, v), .151, mix(walk, '#e8432f', .42))
        for a, b in split(FAR, END, 9):  # far away: plain
            put(arm, (a + b) / 2, W / 2, b - a, W, tone(walk, r.uniform(-.03, .03)))
    # Where the yard begins: it creeps over the stones
    e, over = c['lawn'], (.75, 1.6, 2.3, .6, .4, .9, .85, .7, .45)[i]
    if i in (4, 8):  # a neat edge of its own
        for a, b in split(WALK, FAR, 5):
            for x, z, w, d in ((WALK + .1, (a + b) / 2, .8, b - a - .12), ((a + b) / 2, WALK + .1, b - a - .12, .8)):
                F.slab([(x - w / 2, z - d / 2), (x + w / 2, z - d / 2), (x + w / 2, z + d / 2), (x - w / 2, z + d / 2)], .16, tone(mix(walk, '#ffffff', .2), r.uniform(-.06, .04)), .15, .07, -.2, sides=(1, 3) if d > w else (0, 2))
    else:
        rim = mix(e, '#ffffff', .6) if i == 5 else tone(e, -.05 if i == 2 else -.13)
        e = tone(e, -.06) if i in (0, 3, 6, 7) else e
        for line, side in (((WALK, WALK, WALK, END), (-1, 0)), ((WALK, WALK, END, WALK), (0, -1))):
            drift(F, r, line, .165, e, rim, over, side, .6, 3.4 if i == 2 else 2.6)
    if i in (1, 2):  # and the wind lays some against the kerb
        for m in range(3):
            a = max(start, WALK) + 3 + m * 25 + r.uniform(0, 6)
            b = a + r.uniform(8, 18)
            for line, side in (((I, a, I, b), (1, 0)), ((a, I, b, I), (0, 1))):
                drift(F, r, line, .165, tone(e, .03), tone(e, -.08 if i == 1 else -.04), 2, side, .6, 2.6)
    kind = ('leaf', 'shell', 'snow', 'paper', 'paper', 'shell', 'petal', 'grit', 'leaf')[i]
    for _ in range((46, 14, 0, 40, 14, 12, 60, 40, 14)[i]):
        u, v = r.uniform(max(start, WALK), 116), max(.4, min(W, W - abs(r.gauss(0, 3)) if r.random() < .6 else r.uniform(1, 9)))
        F.bit(kind, *((I + v, u) if r.random() < .5 else (u, I + v)), .18 + r.random() * .02, mix(r.choice(c['bits']), walk, .15), r.uniform(.8, 1.1))
    if i == 2:  # somebody walked here
        steps(F, r, [(26 + math.sin(k * .2) * 1.5, 48 + k * 1.5) for k in range(34)], .155, mix(walk, '#7f8cc0', .5))
    return F


def steps(F, r, P, y, c):
    for k in range(len(P) - 1):
        (x, z), (x1, z1) = P[k], P[k + 1]
        a, o = math.atan2(x1 - x, z1 - z), .55 if k % 2 else -.55
        F.disc(x + math.cos(a) * o, z - math.sin(a) * o, .62, y, c, 7, 0, .5, a + math.pi / 2, tone(c, -.08))


# ---------- Yard ----------
def yard(i, old):
    c = LOOK[i]
    F, r = Floor(300 + i), random.Random(900 + i)
    base, walk = c['lawn'], c['walk']
    B, V, T, at = old
    rocks, blades = [], []
    for tris in B.shells(V, T):
        p = V[np.unique(T[tris])] + at
        if np.ptp(p[:, 1]) > .3 and (len(tris) == 1 or np.ptp(p[:, 0]) > .8):
            (blades if len(tris) == 1 else rocks).append(p)
    tufts = []  # four blades stood together
    for p in blades:
        m = p[:, [0, 2]].mean(0)
        for t in tufts:
            if np.hypot(*(t[0] - m)) < 1.7 and t[2] < 4:
                t[1], t[2] = max(t[1], p[:, 1].max()), t[2] + 1
                break
        else:
            tufts.append([m, p[:, 1].max(), 1])
    amp = (.075, .05, .05, .07, .05, .07, .06, .08, .04)[i]
    fade = lambda x, z: max(0, min(1, (128 - max(x, z)) / 14))

    def col(x, z):
        t = cloud(x, z, 26, i * 3.3) * amp + cloud(x, z, 8, i * 5.7) * amp * .45
        if i in (0, 3, 6, 7, 8):
            t -= .07 * max(0, 1 - (min(x, z) - WALK) / 5)  # longer grass beside the stones
        return tone(base, t * fade(x, z))
    if i in (6, 8):  # mown in lanes
        E = [31, 35] + [35 + k * 6.6 for k in range(1, 14)] + [131]
        Z = [31, 46, 62, 78, 94, 110, 131] if i == 6 else E
        for a, (x, x1) in enumerate(zip(E, E[1:])):
            for b, (z, z1) in enumerate(zip(Z, Z[1:])):
                t = .045 if (a if i == 6 else a // 2 + b // 2) % 2 else -.035
                q = [(x, z), (x1, z), (x1, z1), (x, z1)]
                F.poly(q, LAY, [tone(col(*p), t * fade(*p)) for p in q])
    else:
        E = [31, 34.5] + [34.5 + k * 6.4 for k in range(1, 15)] + [131]
        F.net(E, E, LAY, col)
    stand = [(p[:, 0].mean(), p[:, 2].mean(), max(np.ptp(p[:, 0]), np.ptp(p[:, 2])) / 2, p[:, 1].max()) for p in rocks]
    clear = lambda x, z, m=1.0: all(math.hypot(x - a, z - b) > q + m for a, b, q, _ in stand)
    some = lambda lo=35, hi=108: (r.uniform(lo, hi), r.uniform(lo, hi))
    used = []

    def apart(big, lo=38, hi=104):
        for _ in range(500):
            x, z = some(lo, hi)
            if all(math.hypot(x - a, z - b) > big + q for a, b, q in used):
                break
        used.append((x, z, big))
        return x, z
    way = lambda t: (WALK + 3 + t * 4, WALK + 26 + math.sin(t * .7) * 3)
    # The path
    if i in (0, 3, 5, 6, 7):
        for n in range(24):
            F.cobble(*way(n), r.uniform(2.9, 3.6), r.uniform(2.4, 3), .16, tone(mix(walk, base, .12), r.uniform(-.05, .1)), r.uniform(-.4, .4), 9, -.22, .1)
    elif i == 8:
        P = [p for p in (way(n / 1.5) for n in range(-1, 37)) if p[0] >= WALK]
        F.ribbon(P, 4.6, PATCH, mix(walk, '#d9b890', .3), [mix(walk, base, .3)] * len(P))
        for n in range(60):
            x, z = way(r.uniform(0, 23))
            F.bit('grit', x, z + r.uniform(-1.9, 1.9), SEAM + r.random() * .03, tone(walk, r.uniform(-.25, .05)))
    elif i == 4:
        for n in range(22):
            F.slab(turned(rounded(3.4, 3.4, .5, 1), WALK + 3 + n * 4, WALK + 26), .15, tone(mix(walk, base, .15), r.uniform(-.05, .05)), .2, .06)
    elif i == 1:  # a boardwalk through the sand
        for n in range(40):
            F.slab(turned([(-1.02, -2.6), (1.02, -2.6), (1.02, 2.6), (-1.02, 2.6)], WALK + 1.6 + n * 2.35, WALK + 26 + math.sin(n * .41) * 3, r.uniform(-.05, .05)), .16, tone(mix('#d9a066', walk, .35), r.uniform(-.1, .08)), .13, .07, -.25, sides=(1, 3))
    if i in (1, 2):  # ripples: a lit side and a shaded side
        for n in range(17 if i == 1 else 10):
            x, z = apart(6.5 if i == 1 else 9)
            for k in range(r.choice((2, 3, 4)) if i == 1 else 1):
                L, a, w = r.uniform(5, 11) * (1 if i == 1 else 1.7), .35 + r.uniform(-.1, .1), .75 if i == 1 else 2.8
                P = [turned([(q / 6 * L - L / 2, math.sin(q * 1.1 + n) * .45 + k * 1.5)], x, z, a)[0] for q in range(7)]
                W, m = np.array([.05, .6, 1, 1, .9, .55, .05]) * w, [col(*p) for p in P]
                off = lambda d: [(p[0] + math.sin(a) * d, p[1] + math.cos(a) * d) for p in P]
                F.ribbon(off(w * .32), W, PATCH, [tone(q, -.1 if i == 1 else -.085) for q in m], m)
                F.ribbon(off(-w * .3), W, SEAM, [tone(q, .22 if i == 1 else .6) for q in m], m)
        steps(F, r, [(44 + k * 1.15, 92 - k * .9 + math.sin(k * .3) * 2) for k in range(40)], TYRE, tone(base, -.13))
    if i == 1:
        for n in range(7):
            F.poly(star(*some(), .95, 5, .42, r.uniform(0, 2)), .13, '#ff9f7a', '#ffc09a')
    if i == 5:  # shallow water: wavelets, and foam around the stones
        for n in range(64):
            x, z = some(35, 112)
            L, a = r.uniform(3, 7.5), r.uniform(-.18, .18)
            F.ribbon([turned([(q / 5 * L - L / 2, math.sin(q / 5 * math.pi) * L * .14)], x, z, a)[0] for q in range(6)], [.03, .26, .38, .38, .26, .03], PATCH + (n % 4) * .009, mix(base, '#ffffff', r.uniform(.12, .32)))
        for x, z, q, h in stand:
            F.hoop(x, z, q * 1.45, .35, CRACK, mix(base, '#ffffff', .55), 16)
        for v in (0, 1):
            P = [(WALK + 2.2 + cloud(q, v * 40, 7) * min(1.1, q * .15), WALK + 2.2 + q) for q in np.arange(0, 84, 2.8)]
            F.ribbon([p[::-1] for p in P] if v else P, [r.uniform(.18, .5) for _ in P], SEAM, mix(base, '#ffffff', .5))
    if i == 7:  # caterpillar tracks through the dirt, stains, gravel
        for z0, bend in ((44, .06), (78, -.05), (100, .03)):
            for n in range(46):
                x, z, a = 35 + n * 1.65, z0 + math.sin(n * bend * 2) * 6, math.cos(n * bend * 2) * bend * 6
                for o in (-2.2, 2.2):
                    F.rect(x, z + o, .62, 1.7, PATCH, tone(col(x, z), -.12), -a)
        for n in range(6):
            x, z = apart(4)
            F.disc(x, z, r.uniform(2, 3.6), SEAM, col(x, z), 14, .14, .7, r.uniform(0, 3), tone(mix(base, '#c4d0e6', .16), -.12), .7)
    if i == 3:  # pools of lamplight on the trodden grass
        for n in range(9):
            x, z = apart(7, 42, 102)
            F.disc(x, z, 7, SOFT, col(x, z), 16, 0, .8, 0, mix(col(x, z), c['bits'][n % 4], .12), .3)
    if i == 4:  # thin lines of light in the turf
        for n in range(5):
            q = 44 + n * 14
            F.ribbon([(33, q), (q - 4, q), (q, q - 4), (q, 33)], .2, SEAM, mix(base, c['line'], .32))
    # Rocks and tufts where they always were; a low fringe beside the stones
    left = lambda: BUDGET - 60 - len(F)
    for x, z, q, h in stand:
        F.rock(x, z, q, h, mix(walk, '#6a5a70', .35), {2: '#ffffff', 6: '#8fb070', 0: '#c9864f', 1: '#f1dcae'}.get(i), col)
    cols = c['tuft']
    for m, h, _ in tufts[:int(len(tufts) * {1: .5, 2: .45, 4: .6, 5: .35, 7: .75}.get(i, 1))]:
        if clear(m[0], m[1], .2):
            F.tuft(m[0], m[1], min(1.75, h), cols, 5 if left() > 2200 else 3)
    if i in (0, 3, 6, 7, 8):
        for n in range(52):
            q, o = r.uniform(33, 112), WALK + r.uniform(.9, 1.9)
            F.tuft(*((o, q) if n % 2 else (q, o)), r.uniform(.4, .75), cols, 2)
    # Leaves and the like, in heaps that thin out
    kind = ('leaf', 'shell', 'snow', 'paper', 'paper', 'foam', 'flower', 'grit', 'flower')[i]
    cost = dict(leaf=4, shell=4, snow=8, paper=4, foam=14, flower=20, grit=5)[kind]
    heaps = [(*some(36, 108), r.uniform(1.8, 4.6)) for _ in range(22)]
    for n in range(max(0, min((230, 60, 40, 170, 70, 40, 60, 170, 30)[i], left() // cost))):
        x, z, q = heaps[n % len(heaps)]
        a, d = r.uniform(0, math.tau), abs(r.gauss(0, .55)) * q
        x, z = x + math.cos(a) * d, z + math.sin(a) * d
        if WALK + 1 < min(x, z) and max(x, z) < 124 and clear(x, z, .2):
            F.bit(kind, x, z, .17 + n % 8 * .008, c['bits'][n % 4] if i != 7 else tone(mix(base, c['bits'][2], .4), r.uniform(-.2, .1)), r.uniform(.85, 1.25))
    if i in (6, 8):
        for n in range(max(0, min(120, left() // 3))):
            F.bit('petal', *some(33, 112), .2, c['bits'][n % 4], .8)
    return F


# ---------- Landmarks, in metres (3.8 studs) ----------
def lathe(prof, n, col, at=(0, 0, 0), limit=.7, **o):
    return sculpt.spin(prof, n, col, at, limit=limit, **o)


def recolour(q, f):
    return (*q[:3], np.array([rgb(f(v, n, c)) for v, n, c in zip(q[0], q[1], q[3])]))


def moved(q, m, d):
    return (q[0] @ m.T + d, q[1] @ m.T, *q[2:])


def ballo(x, y, z, r, col, n=12, sy=1.0, wob=None):
    k = max(4, n // 2)
    return lathe([(math.sin(a / k * math.pi) * r, -math.cos(a / k * math.pi) * r * sy) for a in range(k + 1)], n, col, (x, y, z), 2, wave=wob)


def brickish(x, y, z, w, h, d, col, r=.04, ry=0.0, rx=0.0, rz=0.0):
    """A block with soft edges (Blender's bevel)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * w, v.co.y * h, v.co.z * d))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(r, min(w, h, d) * .4), segments=1, affect='EDGES', profile=.5)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.verts.index_update()
    V, T = np.array([v.co[:] for v in bm.verts]), np.array([[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    V, N, T = sculpt.facets(V @ sculpt.turn(rx, ry, rz).T + [x, y, z], T, .9)
    return V, N, T, np.tile(rgb(col), (len(V), 1))


def torus(R, r, n, m, col, at, sy=1.0):
    V, T = [], []
    for i in range(n):
        for j in range(m):
            a, b = i / n * math.tau, j / m * math.tau
            V.append(((R + r * math.cos(b)) * math.cos(a), r * math.sin(b) * sy, (R + r * math.cos(b)) * math.sin(a)))
            p, q, s, t = i * m + j, i * m + (j + 1) % m, (i + 1) % n * m + j, (i + 1) % n * m + (j + 1) % m
            T += [(p, q, s), (q, t, s)]
    V, N, T = sculpt.facets(np.array(V) + at, T, 2)
    return V, N, T, np.tile(rgb(col), (len(V), 1))


def plate(pts, z, d, col):
    """A flat shape that stands up and faces the camera, with a thickness."""
    n = len(pts)
    V = [(x, y, z) for x, y in pts] + [(x, y, z - d) for x, y in pts]
    T = [(0, i, i + 1) for i in range(1, n - 1)] + [t for i in range(n) for t in ((i, n + i, (i + 1) % n), ((i + 1) % n, n + i, n + (i + 1) % n))]
    V, N, T = sculpt.facets(V, T, .6)
    return V, N, T, np.tile(rgb(col), (len(V), 1))


def fountain():
    out, water, stone = [], '#55b9d6', '#e9c9ad'
    out.append(recolour(lathe([(2.72, 0), (2.7, .1), (2.58, .16), (2.55, .38), (2.66, .44), (2.66, .54), (2.58, .6), (2.36, .6), (2.28, .55), (2.24, .42)], 36, stone), lambda v, n, c: tone(c, -.1 if .15 < v[1] < .4 else .05 if n[1] > .7 else 0)))
    out.append(recolour(lathe([(2.26, .47), (1.9, .47), (1.55, .47), (1.2, .47), (.85, .47), (0, .47)], 32, water), lambda v, n, c: tone(c, (-.12, .1, -.02, .16, -.04, .1)[min(5, int((2.3 - math.hypot(v[0], v[2])) / .36))])))
    out.append(lathe([(.62, .4), (.6, .58), (.42, .68), (.3, .85), (.26, 1.1), (.34, 1.3), (.3, 1.4), (.44, 1.52), (.5, 1.6)], 18, stone))
    flute = lambda k, a: (.05 * math.cos(a * 12), 0) if k in (1, 2, 3) else (0, 0)
    out.append(recolour(lathe([(.42, 1.58), (.85, 1.68), (1.18, 1.86), (1.27, 1.99), (1.2, 2.02), (1.1, 1.95)], 48, '#d9a98a', wave=flute), lambda v, n, c: tone(c, .1 if v[1] > 1.95 else -.06)))
    out.append(recolour(lathe([(1.13, 1.96), (.8, 1.96), (.45, 1.96), (0, 1.96)], 24, '#7fd3e6'), lambda v, n, c: tone(c, .22 if .7 < math.hypot(v[0], v[2]) < .9 else 0)))
    out.append(lathe([(.3, 1.92), (.26, 2.06), (.14, 2.16), (.13, 2.36), (.24, 2.5), (.26, 2.56)], 14, stone))
    out.append(ballo(0, 2.85, 0, .34, '#ffc31f', 18))
    for k in range(6):  # water that falls from bowl to basin
        a = k / 6 * math.tau + .3
        out.append(sculpt.tube([(math.sin(a) * d, y, math.cos(a) * d) for d, y in ((1.2, 2.0), (1.36, 1.96), (1.49, 1.6), (1.57, 1.1), (1.62, .5))], [.05, .075, .07, .075, .1], '#c4eef8', 6))
        out.append(lathe([(.3, .48), (.18, .53), (0, .5)], 8, '#e6fafe', (math.sin(a) * 1.62, 0, math.cos(a) * 1.62)))
    for k in range(4):  # a pot with a bush on each side
        x, z = math.sin(k * math.pi / 2) * 2.75, math.cos(k * math.pi / 2) * 2.3
        out.append(lathe([(.24, 0), (.3, .06), (.36, .38), (.42, .4), (.42, .5), (.34, .5), (.3, .44), (0, .44)], 14, '#c9776a', (x, 0, z)))
        lump = lambda j, b, s=k: (.035 * math.sin(b * 5 + j * 1.9 + s), .02 * math.cos(b * 3 + j)) if 0 < j < 7 else (0, 0)
        out.append(recolour(ballo(x, .72, z, .42, '#ff9a3d', 14, .9, lump), lambda v, n, c: tone(c, .16 * n[1] if n[1] > 0 else .22 * n[1])))
        for b in range(4):
            t = b * 1.7 + k
            out.append(ballo(x + math.cos(t) * .3, .9 + .06 * (b % 2), z + math.sin(t) * .3, .07, '#ffe27a', 6))
    return out


def lighthouse():
    out, navy, white, red = [], '#33506b', '#fff6e6', '#e8432f'
    lump = lambda k, a: (.16 * math.sin(a * 5 + k) + .1 * math.sin(a * 9 + k * 2), .05 * math.sin(a * 4 + k) if 0 < k < 4 else 0) if k < 5 else (0, 0)
    out.append(recolour(lathe([(2.5, 0), (2.45, .16), (2.24, .34), (2.06, .45), (1.8, .48), (0, .5)], 26, '#c9b08a', wave=lump), lambda v, n, c: tone(c, -.2 if n[1] < .5 else .06)))
    R = lambda y: 1.3 - .118 * (y - .5) + .12 * max(0, 1 - (y - .5) / .5) ** 2
    band = [(.48, '#a89a8a'), (.72, red), (1.53, white), (2.58, red), (3.63, white), (4.68, red), (5.6, None)]
    for (a, k), (b, _) in zip(band, band[1:]):
        o = .05 if k == '#a89a8a' else 0
        out.append(lathe([(R(a) + o, a), (R((a + b) / 2) + o, (a + b) / 2), (R(b) + o, b)] + ([(R(b), b)] if o else []), 28, k))
    out.append(lathe([(.7, 5.5), (.78, 5.62), (1.08, 5.74), (1.1, 5.84), (1.02, 5.88), (.5, 5.88)], 28, navy))
    pole = lambda a, d, y0, y1, w, k: sculpt.tube([(math.sin(a) * d, y0, math.cos(a) * d), (math.sin(a) * d, y1, math.cos(a) * d)], w, k, 4)
    for k in range(12):  # railing
        out.append(pole(k / 12 * math.tau, 1.02, 5.86, 6.22, .025, white))
    for y in (6.05, 6.22):
        out.append(torus(1.02, .03, 28, 5, white, (0, y, 0)))
    out.append(recolour(lathe([(.5, 5.88), (.5, 6.5)], 16, '#ffe58a'), lambda v, n, c: tone(c, .3 if v[1] < 6.2 else 0)))
    for k in range(8):
        out.append(pole(k / 8 * math.tau, .51, 5.88, 6.5, .032, navy))
    out.append(recolour(lathe([(.5, 6.5), (.78, 6.46), (.8, 6.54), (.56, 6.8), (.26, 7.04), (.1, 7.16), (.08, 7.22)], 24, red), lambda v, n, c: tone(c, .12 if v[1] > 6.7 else 0)))
    out.append(ballo(0, 7.28, 0, .11, '#ffc31f', 10))
    arch = [(-.3, 0), (.3, 0), (.3, .72), (.21, .93), (0, 1.02), (-.21, .93), (-.3, .72)]
    for s, z, k in ((1.28, 1.37, white), (1, 1.42, navy)):  # the door in its frame
        out.append(plate([(x * s, y * (1 + (s - 1) * .5) + .5) for x, y in arch], z, .5, k))
    out.append(ballo(.18, 1.0, 1.44, .045, '#ffc31f', 6)), out.append(brickish(0, .57, 1.55, .95, .14, .5, '#d8c6a6', .04)), out.append(brickish(0, .5, 1.85, 1.15, .1, .4, '#d8c6a6', .03))
    for y, a in ((2.9, 0), (4.0, .5), (3.4, 2.6), (2.2, -1.9)):
        for s, d, k in ((.75, -.03, '#f0a92e'), (.55, 0, navy)):
            out.append(moved(plate([(x * s, (q - .5) * s) for x, q in arch], R(y) + .04 + d, .16, k), sculpt.turn(0, a, 0), [0, y, 0]))
    buoy = recolour(torus(.4, .13, 24, 9, '#ff8a5c', (0, 0, 0)), lambda v, n, c: white if (math.atan2(v[2], v[0]) / math.tau * 4) % 1 < .3 else c)
    out.append(moved(buoy, sculpt.turn(1.271, 0, 0), [1.5, .95, 1.2]))
    out.append(lathe([(.24, .42), (.31, .62), (.33, .8), (.31, .98), (.24, 1.15), (.21, 1.13), (0, 1.12)], 14, '#b07a4a', (-1.6, 0, .9)))
    for y, q in ((.6, .295), (1.02, .3)):
        out.append(lathe([(q, y - .04), (q + .025, y - .03), (q + .025, y + .03), (q, y + .04)], 14, '#5a6072', (-1.6, 0, .9)))
    for k in range(3):  # a coil of rope
        out.append(torus(.34 - k * .06, .06, 14, 5, '#e6c98a', (-1.15, .52 + k * .09, 1.55)))
    return out


def snowman():
    out, snow, red, white, bark = [], '#fbfcff', '#e8432f', '#fff6e6', '#7a4b3a'
    cool = lambda v, n, c: mix(c, '#b4c0ec', max(0, min(.75, .2 - n[1] * .5)))
    out.append(recolour(lathe([(2.58, 0), (2.55, .22), (2.44, .36), (2.3, .4), (0, .4)], 30, '#a9b4dd'), lambda v, n, c: tone(c, .12 if n[1] > .8 else 0)))
    out.append(recolour(lathe([(2.2, .4), (2.08, .52), (1.8, .62), (1.2, .72)], 28, snow, wave=lambda k, a: (.1 * math.sin(a * 5 + k) if k < 2 else 0, 0)), cool))
    for y, R, n, s in ((1.8, 1.72, 24, 1), (3.75, 1.25, 20, 2), (5.25, .92, 18, 3)):
        soft = lambda k, a: (.028 * math.sin(a * 3 + k * 1.3 + s) + .015 * math.sin(a * 7 + k + s), 0) if 0 < k < n // 2 else (0, 0)
        out.append(recolour(ballo(0, y, 0, R, snow, n, .92, soft), cool))
    out.append(torus(.9, .23, 24, 8, red, (0, 4.66, 0), .85))
    for x, l, a in ((.42, 1.25, .1), (.76, .95, -.12)):  # two ends of the scarf
        for k in range(4):
            y = 4.5 - (k + .5) * l / 4
            out.append(brickish(x + math.sin(a) * k * .25, y, 1.13 + (4.5 - y) * .16, .36, l / 4 + .02, .13, white if k % 2 else red, .03, 0, -.12, a))
    out.append(lathe([(.19, 0), (.17, .12), (.145, .3), (.15, .34), (.1, .6), (.105, .64), (.04, .95), (0, 1.0)], 12, '#ff8a1f', (0, 5.2, .82), axis='z'))
    for s in (-1, 1):
        out.append(ballo(s * .34, 5.5, .8, .13, '#2c1a33', 10)), out.append(ballo(s * .34 + .04, 5.55, .91, .04, '#ffffff', 6)), out.append(ballo(s * .56, 5.12, .68, .13, '#ffb3c4', 8, .7))
        out.append(sculpt.tube([(s * 1.05, 3.75, .1), (s * 1.6, 4.15, .12), (s * 2.1, 4.42, .1), (s * 2.5, 4.82, .14)], [.11, .09, .075, .04], bark, 7))
        for q in ((s * 2.62, 4.45, .25), (s * 2.12, 4.85, .05)):
            out.append(sculpt.tube([(s * 2.1, 4.42, .1), q], [.055, .025], bark, 5))
    for k in range(7):  # a smile of coal
        a = -.75 + k * .25
        out.append(ballo(math.sin(a) * .52, 5.12 - math.cos(a) * .22, .87 - abs(a) * .14, .055, '#2c1a33', 6))
    for y, z in ((3.2, 1.13), (3.68, 1.25), (4.12, 1.2)):
        out.append(ballo(0, y, z, .125, '#2c1a33', 10))
    hat = '#3a2a55'
    out.append(lathe([(.6, 6.0), (1.12, 5.98), (1.2, 6.04), (1.17, 6.1), (.8, 6.11), (.69, 6.16)], 28, hat, wave=lambda k, a: (0, .06 * math.cos(a * 2)) if k in (1, 2, 3) else (0, 0)))
    out.append(lathe([(.66, 6.1), (.64, 6.5), (.7, 6.9), (.69, 6.97), (.6, 7.0), (.52, 6.95), (0, 6.94)], 24, hat))
    out.append(lathe([(.67, 6.14), (.7, 6.16), (.69, 6.36), (.65, 6.38)], 24, '#4bd5f0')), out.append(ballo(.42, 6.3, .56, .13, '#ff5f8c', 8))
    for k in range(10):  # lights on a string
        a = k / 10 * math.tau
        out.append(ballo(math.cos(a) * 2.47, .47, math.sin(a) * 2.47, .15, ('#ffc31f', '#ff5f8c', '#4bd5f0')[k % 3], 9))
    out.append(sculpt.tube([(math.cos(k / 40 * math.tau) * 2.47, .43 - .05 * abs(math.sin(k / 4 * math.pi)), math.sin(k / 40 * math.tau) * 2.47) for k in range(41)], .025, '#3a5a4a', 3))
    return out


def swingboat():
    out, white, pink, gold = [], '#fff6e6', '#ff5f8c', '#ffc31f'
    out.append(brickish(0, .17, 0, 5.6, .34, 3.4, '#6b4fa8', .06)), out.append(brickish(0, .37, 0, 5.7, .1, 3.5, gold, .04))
    for k in range(14):  # boards
        out.append(brickish(-2.6 + k * .4, .435, 0, .38, .05, 3.2, tone('#e8b04a', .1 if k % 2 else -.05), .015))
    for z in (-1, 1):
        for s in (-1, 1):
            out.append(brickish(s * .87, 2.15, z * .8, .22, 3.42, .2, white, .05, 0, 0, s * .42)), out.append(brickish(s * 1.68, .5, z * .8, .5, .12, .42, pink, .04))
            for q in (.25, .5, .75):  # stripes on the poles
                out.append(brickish(s * (1.685 - 1.67 * q), .33 + 3.74 * q, z * .8, .245, .32, .225, pink, .04, 0, 0, s * .42))
        out.append(brickish(0, 1.7, z * .8, 2.1, .13, .13, white, .03)), out.append(ballo(0, 4, z * 1.02, .2, gold, 10))
        out.append(lathe([(0, -.05), (.42, -.05), (.46, 0), (.42, .05), (0, .05)], 16, gold, (0, 4, z * .98), axis='z'))
    out.append(lathe([(.3, -.9), (.3, 0), (.3, .9)], 16, pink, (0, 4, 0), axis='z'))
    V, T, C, n, m = [], [], [], 13, 9  # a small boat hangs in the frame: an outside and an inside
    for inside in (0, 1):
        for i in range(n):
            u = i / (n - 1) * 2 - 1
            w, keel, top = .46 * (1 - abs(u) ** 2.6) + .03 - .02 * inside, .95 + .62 * abs(u) ** 2.4 + .07 * inside, 1.55 + .5 * abs(u) ** 2.2
            for j in range(m):
                a = (j / (m - 1) - .5) * math.pi
                deep = max(0, math.cos(a)) ** .8
                V.append((u * (1.42 - .06 * inside), top - (top - keel) * deep, math.sin(a) * w))
                C.append(tone('#4bd5f0', -.12) if inside else rgb(white) if .3 < deep < .75 else rgb('#4bb0e8'))
        for i in range(n - 1):
            for j in range(m - 1):
                a = inside * n * m + i * m + j
                q = [(a, a + 1, a + m), (a + 1, a + m + 1, a + m)]
                T += [t[::-1] for t in q] if inside else q
    V, T, C = np.array(V), np.array(T), np.array(C)
    g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    if g[:len(T) // 2][:, 1].sum() > 0:  # the outside looks down
        T = T[:, ::-1]
    v, nn, t = sculpt.facets(V, T, 1.2)
    out.append((v, nn, t, C[[int(np.argmin(((V - p) ** 2).sum(1))) for p in v]]))
    for s in (-1, 1):
        out.append(sculpt.tube([(u * 1.43, 1.56 + .5 * abs(u) ** 2.2, s * (.46 * (1 - abs(u) ** 2.6) + .03)) for u in np.linspace(-1, 1, 15)], .05, gold, 5)), out.append(ballo(s * 1.45, 2.14, 0, .12, gold, 8))
        out.append(brickish(s * .55, 1.45, 0, .28, .07, .8, '#ffe58a', .02))
        for z in (-1, 1):
            out.append(sculpt.tube([(s * .75, 1.66, z * .38), (s * .1, 3.95, z * .4)], .035, '#cfcbd8', 5))
    out.append(brickish(2.2, .95, 1.1, 1.1, 1.2, .9, pink, .06))  # the ticket booth
    for x in (1.76, 1.98, 2.2, 2.42, 2.64):
        out.append(brickish(x, .62, 1.56, .11, .5, .04, white, .01))
    out.append(brickish(2.2, 1.18, 1.55, .8, .62, .06, white, .02)), out.append(brickish(2.2, 1.18, 1.57, .66, .48, .06, '#33283c', .02)), out.append(brickish(2.2, .86, 1.64, .95, .09, .3, white, .03))
    frill = lambda k, a: (.05 * math.cos(a * 8), -.02 * math.cos(a * 8)) if k < 2 else (0, 0)
    out.append(recolour(lathe([(.9, 1.55), (.9, 1.63), (.62, 1.86), (.32, 2.1), (.12, 2.32), (0, 2.38)], 32, gold, (2.2, 0, 1.1), wave=frill), lambda v, n, c: white if int((math.atan2(v[0] - 2.2, v[2] - 1.1) / math.tau + 1.031) * 16) % 2 else c))
    out.append(ballo(2.2, 2.42, 1.1, .1, pink, 10))
    for k in range(9):
        for z in (1.72, -1.72):
            out.append(ballo(-2.6 + k * .65, .47, z, .09, '#ffe9a3' if k % 2 else '#ff9ac0', 7))
    return out


MARKS = dict(mark0=fountain, mark1=lighthouse, mark2=snowman, mark4=swingboat)


def finish(B, name, P, F, at):
    """One model -> [(V, N, T, colours)] around `at`"""
    if mark(name):
        out = [(v * 3.8 - at, n, t, c) for v, n, t, c in MARKS[name]()]
    else:
        i = int(name[4]) - 1
        q = {'road': road, 'pave': pave}[name[:4]](i) if name[0] != 'y' else yard(i, (B, P, F, at))
        out = [(v - at, n, t, c) for v, n, t, c in q.done()]
    size = sum(len(q[2]) for q in out)
    assert size <= BUDGET, f'{name} has {size} triangles'
    return out
