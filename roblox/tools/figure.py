# The kit for zombies and monsters. Every one of them is a file of its own: tools/figs/NAME.py with a function make(), which gives a Fig.
# Unlike a dressed-up doll, each Fig says for itself how long its legs are, how wide its shoulders, how many arms: that is what you
# recognise from the high camera of the game.
#   python3 tools/figure.py NAME [NAME ...]              makes them, into src/shared/Mesh (or the folder in MESH)
#   python3 tools/figure.py --look OUT.png NAME [...]    makes them in a folder of its own and draws them: front, back, and small as in the game
# Metres, y up, looking at +z, L is +x. A Fig stands on y = 0 with straight legs and arms hanging straight down; Animate.luau bends them.
# Everything here is made for this game. No looks from other games.
import importlib, math, os, re, sys, warnings
warnings.filterwarnings('ignore', category=DeprecationWarning)
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import blender_people as B
from blender_people import A, BONE, INK, MOUTH, SCALE, Hard, Soft, cone, cut, dim, disc, ell, join, matrix, mix, move, path, rgb, smax, smin, smooth, step, surface, tooth, tube, unit

NAIL = '#2f2733'
KIDS = ('L', 1), ('R', -1)


# ---------- fields: all of these give the distance to a surface, negative inside ----------
def zig(x):
    """A zigzag from -1 to 1, once every 2 pi: torn edges have points, not waves."""
    return 2 * np.abs(2 * (x / (2 * math.pi) - np.floor(x / (2 * math.pi) + 0.5))) - 1


def crease(x):
    """A fold with a sharp ridge and a wide valley, 0 to 1."""
    return 1 - np.abs(np.sin(x / 2))


def slab(c, top, low=None, k=0.03, rot=None):
    """A block with round edges that gets narrower downwards. top: half sizes at the top [x, y, z], low: [x, z] at the bottom."""
    c, t = A(c, float), A(top, float)
    l = A(low if low is not None else [t[0], t[2]], float)
    def f(p):
        q = p - c
        if rot is not None:
            q = q @ rot
        u = np.clip((q[:, 1] + t[1]) / (2 * t[1]), 0, 1)
        return smax(smax(np.abs(q[:, 0]) - (l[0] + (t[0] - l[0]) * u), np.abs(q[:, 2]) - (l[1] + (t[2] - l[1]) * u), k), np.abs(q[:, 1]) - t[1], k)
    return f


def spin(rx=0, ry=0, rz=0):
    """A turn, for rot= above and for ell()."""
    return matrix(0, 0, 0, dict(rx=rx, ry=ry, rz=rz))[0]


def loft(rows, box=2.0, k=0.04):
    """A body from slices. rows: [y, z of the middle, half width, half depth], from low to high. box: 2 is an oval slice, 4 nearly a rectangle."""
    R = A(rows, float)
    ys = R[:, 0]
    t = np.linspace(ys[0], ys[-1], 80)
    cz, rx, rz = (smooth(ys, R[:, i], t) for i in (1, 2, 3))
    def f(p):
        y = np.clip(p[:, 1], ys[0], ys[-1])
        x_, z_, c = np.interp(y, t, rx), np.interp(y, t, rz), np.interp(y, t, cz)
        a, b = np.abs(p[:, 0]) / x_, np.abs(p[:, 2] - c) / z_
        q = (a ** box + b ** box) ** (1 / box)
        return smax((q - 1) * np.minimum(x_, z_) * 0.88, np.maximum(ys[0] - p[:, 1], p[:, 1] - ys[-1]), k)
    return f


def grow(f, by):
    """Thicker (by > 0) or thinner."""
    return lambda p: f(p) - by


def plane(f, n, d, k=0.02):
    """Shaves a field flat: everything beyond n.p = d goes."""
    n = unit(A(n, float))
    return lambda p: smax(f(p), p @ n - d, k)


def above(f, y, k=0.01):
    return lambda p: smax(f(p), y - p[:, 1], k)


def below(f, y, k=0.01):
    return lambda p: smax(f(p), p[:, 1] - y, k)


def torn(f, y, deep=0.09, n=6, seed=1, at=(0, 0)):
    """Cuts cloth off below y, with a ragged edge. n: points all around."""
    def g(p):
        a = np.arctan2(p[:, 0] - at[0], p[:, 2] - at[1])
        return smax(f(p), (y + deep * (0.5 + 0.5 * zig(a * n + seed) * (0.65 + 0.35 * np.sin(a * 2 + seed))) - p[:, 1]) * 0.7, 0.006)
    return g


def folds(f, deep=0.02, n=8, seed=1, low=0.0, high=9.0, at=(0, 0)):
    """Folds that hang down: deepest at `low`, gone at `high`."""
    return lambda p: f(p) - deep * (crease(np.arctan2(p[:, 0] - at[0], p[:, 2] - at[1]) * n + 1.6 * np.sin(p[:, 1] * 6 + seed)) - 0.35) * (1 - step(low, high, p[:, 1]))


def wrinkles(f, deep=0.014, per=50, seed=1, low=-9, high=9):
    """Creases across, as in a pushed-up sleeve or an old trouser leg."""
    return lambda p: f(p) - deep * (crease((p[:, 1] + np.abs(p[:, 0]) * 0.5) * per + seed + np.sin(p[:, 2] * 9)) - 0.3) * step(low, low + 0.06, p[:, 1]) * (1 - step(high - 0.06, high, p[:, 1]))


def rip(angle, y, wide, high, seed=1, at=(0, 0)):
    """A star-shaped hole, for pit(). angle 0 is the front, wide in radians, high in metres."""
    def f(p):
        a = (np.arctan2(p[:, 0] - at[0], p[:, 2] - at[1]) - angle + math.pi) % (2 * math.pi) - math.pi
        q, v = a / wide, (p[:, 1] - y) / high
        return (np.hypot(q, v) - 1 - 0.3 * zig(np.arctan2(v, q) * 6 + seed)) * high * 0.8
    return f


def pit(outer, hole, inner, depth=0.014):
    """Cloth with a hole that is as deep as what is under it."""
    return lambda p: smax(outer(p), -np.maximum(hole(p), -(inner(p) + depth)), 0.006)


def ribs(f, low, high, gap=0.085, deep=0.026):
    """Ribs on a chest, between two heights."""
    def r(p):
        return crease((p[:, 1] - np.abs(p[:, 0]) * 0.32 + 0.1 * np.clip(p[:, 2], 0, 1)) * 2 * math.pi / gap) * step(low, low + 0.05, p[:, 1]) * (1 - step(high, high + 0.05, p[:, 1])) * step(0.03, 0.07, np.abs(p[:, 0]))
    g = lambda p: f(p) + deep * 0.5 - deep * r(p)
    g.bone = r  # how much bone there is at a spot, for colours
    return g


def lumps(f, spots):
    """Boils and warts: [[x, y, z, r], ...] melted onto a field."""
    return join(0.03, f, *[ell(s[:3], s[3]) for s in spots])


# ---------- colours: a colour may be '#rrggbb' or a function of the points ----------
def paint(base, *layers):
    """layers: (colour, how much at each point: a function, 0 to 1), one over the other."""
    def f(V):
        out = np.array(np.broadcast_to(base(V) if callable(base) else rgb(base), (len(V), 3)), float)
        for c, w in layers:
            out = out + ((c(V) if callable(c) else rgb(c)) - out) * np.clip(w(V), 0, 1)[:, None]
        return out
    return f


def low(y0, y1):
    """All of it below y0, none above y1. For paint()."""
    return lambda V: 1 - step(y0, y1, V[:, 1])


def high(y0, y1):
    return lambda V: step(y0, y1, V[:, 1])


def near(c, r, soft=0.4):
    """Around a point."""
    return lambda V: 1 - step(r * (1 - soft), r, np.linalg.norm(V - A(c, float), axis=1))


def inside(f, soft=0.02):
    """Where a field is negative."""
    return lambda V: 1 - step(0, soft, f(V))


def blots(seed=1, size=9.0, much=0.7):
    """Big soft stains."""
    return lambda V: much * step(0.2, 0.55, np.sin(V[:, 0] * size + seed) * np.sin(V[:, 1] * size * 0.9 + seed * 2.3) * np.sin(V[:, 2] * size + seed * 1.7 + 1))


def bands(y0, wide, seed=0, axis=1):
    """Stripes. axis 0, 1 or 2."""
    return lambda V: (np.floor((V[:, axis] - y0) / wide) % 2 == 0).astype(float)


def skinned(c, seed=1):
    """Living green: lighter on top, darker spots, darker where the figure is low."""
    return paint(c, (rgb(c) * 0.74, blots(seed, 11, 0.8)), (np.clip(rgb(c) * 1.14 + 8, 0, 255), blots(seed + 4, 8, 0.6)))


# ---------- the figure ----------
class Fig:
    """joint(): adds a joint. soft() and hard() add shapes to a joint. Read the examples walker, brute and mutt first."""
    def __init__(s, name, tris=5000, seed=1):
        s.name, s.tris, s.seed, s.S, s.joints = name, tris, seed, [], {}
        s.boss, s.after = tris > 6500, []

    # ----- joints -----
    def joint(s, name, up, at):
        """up: the joint it hangs on, None for body, legL and legR."""
        s.joints[name] = (up, A(at, float))

    def bones(s, hip, knee, legx, chest, neck, armx, elbow, armz=0.0, bodyz=0.0, jaw=None, elbowx=None):
        """The ten joints that Animate.luau needs. hip, knee, chest, neck, elbow: heights. chest: where the arms turn; legx, armx: how far from the middle.
        neck and jaw: [y, z]. armx may be [left, right], and so may elbow."""
        ax = armx if isinstance(armx, (list, tuple)) else (armx, armx)
        ey = elbow if isinstance(elbow, (list, tuple)) else (elbow, elbow)
        s.joint('body', None, [0, hip, bodyz])
        s.joint('head', 'body', [0, *neck])
        for i, (k, g) in enumerate(KIDS):
            s.joint('arm' + k, 'body', [g * ax[i], chest, armz])
            s.joint('fore' + k, 'arm' + k, [g * (elbowx or ax[i] + 0.02), ey[i], armz])
            s.joint('leg' + k, None, [g * legx, hip, bodyz])
            s.joint('shin' + k, 'leg' + k, [g * legx, knee, bodyz])
        if jaw:
            s.joint('jaw', 'head', [0, *jaw])

    def at(s, joint):
        return s.joints[joint][1]

    # ----- shapes -----
    def soft(s, joint, f, col, want, box=None, res=0.02, tag='', under=None, calm=None):
        """A shape from a field. want: triangles. res: the size of the smallest detail in metres. box: [low corner, high corner], found by itself if left out.
        tag 'limb': gets no deep shade. under: height below which the inside of cloth is dark. calm: ([x, y, z], r): a round joint without shade."""
        if box is None:
            box = extent(f)
        lo, hi = A(box[0], float), A(box[1], float)
        res = max(res, float(np.prod(hi - lo + res * 3) / 420000) ** (1 / 3))
        q = Soft(joint, f, lo, hi, col, want, float(np.max(hi - lo)) / res, tag)
        q.under, q.calm = under, calm
        s.S.append(q)
        return q

    def hard(s, joint, make, col):
        """An exact shape: make(detail) gives (points, normals, triangles). See tube, ball, boxy, lathe and torus in blender_people.py."""
        q = Hard(joint, make, col)
        s.S.append(q)
        return q

    def rod(s, joint, pts, col, sides=5):
        """A bent rod through [x, y, z, radius]: spikes, wires, straps, sticks, stitches."""
        return s.hard(joint, lambda D: tube(pts, min(D, 0.69), 1, sides), col)

    def ball(s, joint, at, r, col, sc=(1, 1, 1)):
        return s.hard(joint, lambda D: move(B.ball(r, D * 0.8), at, sc), col)

    def box(s, joint, at, size, col, rx=0, ry=0, rz=0):
        """A board with bevelled edges; size is the full width, height, depth."""
        R = spin(rx, ry, rz)
        def f(D):
            V, N, T = B.boxy(*size, D)[:3]
            return V @ R.T + A(at, float), N @ R.T, T
        return s.hard(joint, f, col)

    def wheel(s, joint, at, prof, col, rx=0, ry=0, rz=0, D0=1.0):
        """Turned on a lathe: prof is [[radius, height], ...] from low to high. Buckets, hats, lids, bottles."""
        R = spin(rx, ry, rz)
        def f(D):
            V, N, T = B.lathe(prof, D * D0, None)[:3]
            return V @ R.T + A(at, float), N @ R.T, T
        return s.hard(joint, f, col)

    def ring(s, joint, at, R0, r, col, rx=0, ry=0, rz=0, sc=(1, 1, 1)):
        """A ring that lies flat (around y)."""
        R = spin(rx, ry, rz)
        def f(D):
            V, N, T = B.torus(R0, r, D)[:3]
            V, N = (V @ spin(math.pi / 2).T) * A(sc), (N @ spin(math.pi / 2).T) / A(sc)
            return V @ R.T + A(at, float), N @ R.T, T
        return s.hard(joint, f, col)

    def spike(s, joint, a, b, r, col, bend=(0, 0, 0)):
        """A horn, thorn or claw from a to b."""
        a, b = A(a, float), A(b, float)
        m = (a + b) / 2 + A(bend, float)
        return s.rod(joint, [[*a, r], [*m, r * 0.62], [*b, r * 0.06]], col)

    def stitches(s, joint, f, a, b, n=3, size=0.03, col=INK, way='z'):
        """A seam on a field, seen from the front (points [x, y, z])."""
        a, b = A(a, float), A(b, float)
        d = unit(b - a)
        side = A([-d[1], d[0], 0]) * size
        for i in range(n):
            m = a + (b - a) * (i + 0.5) / n
            p = [surface(f, m + side * t, 0.006) + [size * 0.24] for t in (-1, 0, 1)]
            s.rod(joint, p, col, 4)

    # ----- parts of a body. All take numbers in metres -----
    def leg(s, k, r, foot='boot', size=1.0, skin='#7fb45a', cloth=None, to=0.16, shoe='#4a3a34', sole=None, wide=0.0, rag=0.05, muscle=1.0, hole=False, toes=0.24):
        """k: 'L' or 'R'. r: radius at hip, knee and ankle. cloth: the colour of a trouser leg that ends at `to`, or None for a bare leg.
        wide: how much the trouser leg flares out. foot: 'boot', 'claw' (three toes), 'hoof' or None. hole: the knee shows."""
        g = 1 if k == 'L' else -1
        (x, hip, z), (_, knee, _) = s.at('leg' + k), s.at('shin' + k)
        up, lo = 'leg' + k, 'shin' + k
        a, b, c = r
        ank = 0.1 * size
        bare_up = join(0.03, cone([x, hip, z], [x, knee, z], a, b), ell([x, hip - (hip - knee) * 0.4, z + a * 0.15], [a * 1.04, (hip - knee) * 0.5, a * 1.08]))
        bare_lo = join(0.03, cone([x, knee, z], [x, ank, z], b * 0.94, c), ell([x, knee - (knee - ank) * 0.36, z - b * 0.28], [b * 0.92 * muscle, (knee - ank) * 0.32, b * 0.95 * muscle]), ell([x, knee, z + b * 0.35], [b * 0.7, b * 0.75, b * 0.7]))
        dirt = skinned(skin, s.seed + g)
        if cloth:
            fold = lambda f, sd: wrinkles(f, 0.016, 62, s.seed + sd + g)
            thigh, tube_ = fold(grow(bare_up, 0.014), 0), cone([x, knee, z], [x, to - 0.04, z], b * 1.08 + 0.012, max(c, b * 0.8) + 0.025 + wide)
            shin = torn(fold(join(0.02, tube_, grow(ell([x, knee, z], b * 1.02), 0.012)), 2), to, rag, 5, s.seed * 3 + g, (x, z))
            col = paint(cloth, (rgb(cloth) * 0.72, blots(s.seed + g, 12)), (rgb(cloth) * 0.6, low(to + 0.01, to + 0.14)))
            if hole:
                h = lambda p: np.maximum((np.hypot((p[:, 0] - x) / (b * 0.72), (p[:, 1] - knee) / (b * 0.8)) - 1 - 0.28 * zig(np.arctan2(p[:, 1] - knee, p[:, 0] - x) * 6)) * b * 0.6, z - p[:, 2])
                thigh, shin = pit(thigh, h, bare_lo), pit(shin, h, bare_lo)
                col = paint(col, (rgb(cloth) * 0.5, inside(h, 0.02)))
            s.soft(up, thigh, col, 150, tag='limb', calm=([x, knee, z], b * 1.5))
            s.soft(lo, shin, col, 210, tag='limb', under=to + 0.05, calm=([x, knee, z], b * 1.5))
            s.soft(lo, bare_lo, dirt, 150, tag='limb')
        else:
            s.soft(up, bare_up, dirt, 150, tag='limb', calm=([x, knee, z], b * 1.5))
            s.soft(lo, bare_lo, dirt, 190, tag='limb', calm=([x, knee, z], b * 1.5))
        n, yaw = size, g * toes
        turn = lambda m: B.yawed(m, x, z, yaw)
        first = len(s.S)
        if foot == 'boot':
            toe = plane(slab([x, 0.09 * n, z + 0.18 * n], [0.098 * n, 0.062 * n, 0.11 * n], [0.118 * n, 0.135 * n], 0.05 * n), [0, 1, 0.55], (0.09 + z / n + 0.18 * 0.55 + 0.056) * n * 0.876, 0.02)
            heel = slab([x, 0.11 * n, z - 0.03 * n], [0.085 * n, 0.1 * n, 0.095 * n], [0.098 * n, 0.105 * n], 0.05 * n)
            shaft = cone([x, 0.21 * n, z - 0.01], [x, 0.11 * n, z + 0.08 * n], max(c * 1.12, 0.08 * n), 0.075 * n)
            boot = join(0.03 * n, toe, heel, shaft)
            seam = lambda V: 1 - step(0.004, 0.014, np.abs(V[:, 2] - z - 0.11 * n))
            s.soft(lo, above(boot, 0.03), paint(shoe, (rgb(shoe) * 0.6, seam), (rgb(shoe) * 0.65, low(0.05, 0.13)), (np.clip(rgb(shoe) * 1.3 + 12, 0, 255), near([x, 0.15 * n, z + 0.22 * n], 0.09 * n))), 210, res=0.014, tag='limb')
            q = s.hard(lo, lambda D: move(B.sole(x, n, g, min(D, 0.95)), [0, 0, z]), sole or rgb(shoe) * 0.5)
        elif foot == 'claw':
            pad = ell([x, 0.07 * n, z + 0.05 * n], [0.1 * n, 0.075 * n, 0.15 * n])
            toes_ = [path([[x + t * 0.05 * n, 0.09 * n, z + 0.1 * n, 0.05 * n], [x + t * 0.1 * n, 0.075 * n, z + 0.22 * n, 0.052 * n], [x + t * 0.12 * n, 0.04 * n, z + 0.3 * n, 0.036 * n]]) for t in (-1, 0, 1)]
            f = join(0.025 * n, pad, join(0.006, *toes_), cone([x, ank * 1.6, z], [x, 0.08 * n, z + 0.03 * n], c * 1.05, 0.07 * n))
            s.soft(lo, above(f, 0.005), dirt, 260, res=0.014, tag='limb')
            for t in (-1, 0, 1):
                s.spike(lo, [x + t * 0.12 * n, 0.05 * n, z + 0.31 * n], [x + t * 0.135 * n, 0.012, z + 0.41 * n], 0.028 * n, NAIL)
        elif foot == 'hoof':
            s.soft(lo, above(join(0.02, slab([x, 0.07 * n, z + 0.05 * n], [0.07 * n, 0.07 * n, 0.09 * n], [0.11 * n, 0.14 * n], 0.03 * n)), 0.004), shoe, 130, res=0.014, tag='limb')
        for q in s.S[first:]:
            q.turn = turn

    def arm(s, k, r, wrist, hand=0.12, skin='#7fb45a', sleeve=None, to=None, flare=1.15, rag=0.05, muscle=1.0, claws=1.0, fist=False, fingers=3, glove=None, bend=0.0, spikes=0, bone=False):
        """r: radius at shoulder, elbow and wrist. wrist: its height. hand: size. sleeve: its colour, `to`: the height where it ends; below the elbow is fine too.
        muscle: 0 is a stick, 1.6 a bodybuilder. claws: 0 for none. fist: closed around something at hold(k). glove: colour. bend: the forearm stands this much forward.
        spikes: thorns on the forearm. bone: a bit of bone shows."""
        g = 1 if k == 'L' else -1
        (x, y, z), (ex, ey, _) = s.at('arm' + k), s.at('fore' + k)
        up, lo = 'arm' + k, 'fore' + k
        a, b, c = r
        n, wy, wz = hand, wrist, z + bend
        al, fl = y - ey, ey - wy
        dirt = skinned(skin, s.seed + 2 + g)
        upper = join(0.03, cone([x, y, z], [ex, ey, z], a * 0.9, b * 0.9), ell([x + g * a * 0.18, y - al * 0.08, z], [a * (0.95 + 0.2 * muscle), a * 1.12, a * (0.95 + 0.2 * muscle)]),
                     ell([x + g * a * 0.08, y - al * 0.55, z + b * 0.45], [a * 0.7 * muscle, al * 0.28, a * 0.78 * muscle]))
        cy = to if to is not None else y - al * 0.6
        def sl(low_, f, sd):
            q = wrinkles(f, 0.014, 55, s.seed + sd + g)
            return torn(q, low_, rag, 5, s.seed + g * 2 + sd, (ex, z))
        scol = paint(sleeve, (rgb(sleeve) * 0.72, blots(s.seed + 3 + g, 11)), (rgb(sleeve) * 0.6, low(cy, cy + 0.1))) if sleeve else None
        if sleeve:
            if cy > ey + 0.03:
                body = join(0.03, grow(ell([x + g * a * 0.18, y - al * 0.05, z], [a * (0.95 + 0.2 * muscle), a * 1.12, a * (0.95 + 0.2 * muscle)]), 0.018), cone([x, y, z], [ex, cy - 0.04, z], a * 1.02 + 0.012, a * flare + 0.016))
                s.soft(up, sl(cy, body, 0), scol, 300, tag='limb', under=cy + 0.05)
                s.soft(up, below(upper, cy + 0.12), dirt, 130, tag='limb', calm=([ex, ey, z], b * 1.8))
            else:
                s.soft(up, wrinkles(grow(upper, 0.018), 0.014, 55, s.seed + g), scol, 260, tag='limb', calm=([ex, ey, z], b * 1.8))
        else:
            s.soft(up, upper, dirt, 220, tag='limb', calm=([ex, ey, z], b * 1.8))
        fore = join(0.03, cone([ex, ey, z], [ex, wy, wz], b * 0.9, c), ell([ex + g * b * 0.12, ey - fl * 0.32, z + bend * 0.3], [b * (0.75 + 0.35 * muscle), fl * 0.34, b * (0.75 + 0.38 * muscle)]))
        if sleeve and cy <= ey + 0.03:
            long_ = join(0.02, cone([ex, ey, z], [ex, cy - 0.04, z + bend * 0.7], b * 1.05 + 0.016, b * flare + 0.018), grow(ell([ex, ey, z], b * 0.95), 0.016))
            s.soft(lo, sl(cy, long_, 5), scol, 240, tag='limb', under=cy + 0.05, calm=([ex, ey, z], b * 1.8))
        palm = slab([ex, wy - n * 0.42, wz], [n * 0.36, n * 0.52, n * 0.5], [n * 0.36, n * 0.68], n * 0.22)
        F, tips = [], []
        off = [(i - (fingers - 1) / 2) * 2 / max(fingers - 1, 1) for i in range(fingers)]
        for f in off:
            zf, w = wz + f * n * 0.5, 0.21 * 3 / (fingers + 0.6) + 0.03
            if fist:
                F.append(path([[ex + g * n * 0.32, wy - n * 0.45, zf, n * w], [ex + g * n * 0.46, wy - n * 0.95, zf, n * w * 1.15], [ex - g * n * 0.05, wy - n * 1.24, zf, n * w], [ex - g * n * 0.45, wy - n * 0.92, zf, n * w * 0.85]]))
            else:
                L = 1.12 - 0.14 * abs(f)
                e1, e2, e3 = [ex + g * n * 0.24, wy - n * 1.22 * L, wz + f * n * 0.72], [ex + g * n * 0.1, wy - n * 1.72 * L, wz + f * n * 0.86 + n * 0.06], [ex - g * n * 0.12, wy - n * 2.0 * L, wz + f * n * 0.88 + n * 0.12]
                F.append(path([[ex, wy - n * 0.7, zf, n * w], [*e1, n * w * 1.12], [*e2, n * w * 0.86], [*e3, n * w * 0.7]]))
                tips.append((e3, [e3[0] - g * n * 0.26, e3[1] - n * 0.55 * claws, e3[2] + n * 0.12], n * w * 0.72))
        t1, t2 = [ex - g * n * 0.1, wy - n * 0.6, wz + n * 1.0], [ex - g * n * 0.24, wy - n * 1.05, wz + n * 1.16]
        if fist:
            thumb = path([[ex - g * n * 0.05, wy - n * 0.2, wz + n * 0.5, n * 0.2], [ex - g * n * 0.45, wy - n * 0.5, wz + n * 0.74, n * 0.22], [ex - g * n * 0.35, wy - n * 0.98, wz + n * 0.62, n * 0.17]])
        else:
            thumb = path([[ex, wy - n * 0.2, wz + n * 0.4, n * 0.2], [*t1, n * 0.21], [*t2, n * 0.15]])
            tips.append((t2, [t2[0] - g * n * 0.2, t2[1] - n * 0.42 * claws, t2[2] + n * 0.05], n * 0.14))
        paw = join(n * 0.1, join(n * 0.2, fore, palm), join(n * 0.03, *F), thumb)
        gc = glove or skin
        if glove:
            hem = wy + n * 0.9
            paw_ = join(n * 0.1, join(n * 0.2, cone([ex, hem, wz - bend * 0.2], [ex, wy, wz], c * 1.5 + 0.012, c * 1.05 + 0.012), grow(palm, 0.012)), grow(join(n * 0.03, *F), 0.012), grow(thumb, 0.012))
            s.soft(lo, torn(paw_, -9, 0) if False else below(paw_, hem), paint(glove, (rgb(glove) * 0.68, blots(s.seed, 14))), 430, res=0.013, tag='limb')
            s.soft(lo, above(fore, hem - 0.05), dirt, 130, tag='limb', calm=([ex, ey, z], b * 1.8))
        else:
            wound = ell([ex + g * b * 0.7, ey - fl * 0.55, wz + b * 0.5], [b * 0.9, fl * 0.22, b * 0.9]) if bone else None
            col = paint(dirt, (rgb(skin) * 0.7, low(wy - n * 1.6, wy + 0.04)))
            if bone:
                paw = cut(paw, wound, 0.006)
                col = paint(col, (mix(rgb(skin) * 0.4, '#2b1f3a', 0.4), inside(wound, 0.012)))
                for u in (-0.3, 0.42):
                    s.rod(lo, [[ex + g * b * (0.2 - u * 0.35), ey - fl * 0.3, wz + b * (0.1 + u * 0.8), b * 0.22], [ex + g * b * (0.25 - u * 0.35), ey - fl * 0.8, wz + b * (0.1 + u * 0.7), b * 0.2]], BONE)
            s.soft(lo, paw, col, 560, res=0.014, tag='limb', calm=([ex, ey, z], b * 1.8))
        if claws and not fist and not (glove and claws < 0.5):
            for p, q, w in tips:
                s.spike(lo, p, q, w, NAIL, bend=[g * n * 0.05, 0, 0])
        for i in range(spikes):
            yy, zz = ey - fl * (0.2 + 0.6 * i / max(1, spikes - 1)), z + bend * i / max(1, spikes)
            s.spike(lo, [ex + g * b * 0.7, yy, zz - b * 0.4], [ex + g * b * 1.9, yy + 0.06, zz - b * 1.3], b * 0.34, BONE)

    def hold(s, k, wrist, hand, bend=0.0):
        """The middle of a closed fist: put a handle here."""
        x, _, z = s.at('fore' + k)
        return A([x + (0.02 if k == 'L' else -0.02) * 0, wrist - hand * 0.95, z + bend])

    def head(s, C, h, skin='#7fb45a', wide=0.95, top=0.84, deep=0.98, jaw=(0.72, 0.5), jawy=-0.42, jawh=0.46, out=0.28, chin=1.0, brow=1.0, cheek=1.0, gaunt=0.7,
             eyes=None, eye='#ffe14a', pupil='#c3202f', gaze=(0, 0), mouth=(-0.5, 0.5, 0.2), curl=0.1, slant=0.0, teeth='wild', tooth_=1.0, nose='stub', ears=1.0, earup=0.42,
             split=False, tint=None, want=1050, more=None, tongue=True):
        """A head with its middle at C and half size h. Everything after that is measured in h, seen from the middle (x left, y up, z forward).
        wide, top, deep: the skull. jaw: half width of the jaw above and below; jawy, jawh, out: where, how high, how far forward; chin.
        eyes: [[x, y, z, r], ...] (default two, one bigger; [] for none). mouth: (height, half width, half height) or None; curl > 0 grins.
        teeth: 'wild', 'pegs' (square), 'fangs' (four long ones), 'saw' (many, sharp), 'tusks' (from below). nose: 'stub', 'hook', 'hole', 'long' or None.
        ears: size, 0 for none. split: the jaw is a joint of its own (bones(jaw=...)). more: function(face field, U) -> field, to melt horns or lumps on.
        Gives the field of the face and U, which turns head measures into metres. Use surface(face, U(...), out) to lay things on it."""
        C = A(C, float)
        U = lambda x, y, z: C + h * A([x, y, z], float)
        seed, F = s.seed, []
        if eyes is None:
            eyes = [[-0.38, 0.06, 0.78, 0.21], [0.38, 0.06, 0.78, 0.25]] if seed % 2 else [[-0.38, 0.06, 0.78, 0.25], [0.38, 0.06, 0.78, 0.21]]
        E = [(U(*e[:3]), h * e[3]) for e in eyes]
        skull = ell(U(0, 0.13, -0.06), [h * wide, h * top, h * deep])
        skull = plane(plane(skull, [1, 0.1, 0.35], h * wide * 0.95 + C @ unit(A([1, 0.1, 0.35])), h * 0.08), [-1, 0.1, 0.35], h * wide * 0.95 + C @ unit(A([-1, 0.1, 0.35])), h * 0.08)
        muzzle = slab(U(0, jawy, out), [h * jaw[0], h * jawh, h * 0.62], [h * jaw[1], h * 0.54], h * 0.16)
        chin_ = slab(U(0, jawy - jawh * 0.95, out + 0.26), [h * jaw[1] * 0.66, h * 0.13 * chin, h * 0.34], [h * jaw[1] * 0.46, h * 0.28], h * 0.08)
        bones = [path([[*U(g * 0.3, -0.13, 0.86), h * 0.1 * cheek], [*U(g * 0.72 * wide, -0.1, 0.64), h * 0.14 * cheek], [*U(g * 0.96 * wide, 0.0, 0.15), h * 0.09 * cheek]]) for g in (1, -1)]
        brows = [path([[*U(g * 0.05, 0.2, 0.96), h * 0.1 * brow], [*U(g * 0.42, 0.37, 0.86), h * 0.135 * brow], [*U(g * 0.8 * wide, 0.49, 0.42), h * 0.08 * brow]]) for g in (1, -1)]
        face = skull if split else join(h * 0.08, join(h * 0.16, skull, muzzle), chin_)
        face = join(h * 0.08, face, *(bones if cheek else []), *(brows if brow and E else []))
        if mouth:
            m_y, m_w, m_h = mouth
            front = out + 0.6
            curve = lambda x: m_y + curl * (x / m_w) ** 2 + slant * x
            def lips(p, wider, z, d):
                q = (p - C) / h
                q = np.stack([q[:, 0] / (m_w + wider), (q[:, 1] - curve(q[:, 0])) / (m_h + wider), (q[:, 2] - z) / d], 1)
                return ((np.abs(q) ** 2.6).sum(1) ** (1 / 2.6) - 1) * h * min(m_h + wider, d) * 0.8
            rim = lambda p: smax(lips(p, 0.075, front - 0.02, 0.24), -(p[:, 2] - C[2] - h * 0.3), 0.02)
            if split:
                face = join(h * 0.05, face, lambda p: np.maximum(rim(p), C[1] + h * m_y - p[:, 1]))
            else:
                face = join(h * 0.05, face, rim)
        if gaunt and not split:
            for g in (1, -1):
                face = cut(face, ell(U(g * (jaw[0] + 0.1), -0.45, 0.5), h * A([0.2, 0.24, 0.34]) * (0.6 + 0.5 * gaunt)), h * 0.1)
        if nose == 'hole':
            for g in (1, -1):
                face = cut(face, cone(U(g * 0.03, -0.04, 1.0), U(g * 0.09, -0.2, 0.98), h * 0.04, h * 0.065), h * 0.02)
        elif nose == 'hook':
            face = join(h * 0.04, face, path([[*U(0, 0.14, 0.9), h * 0.075], [*U(0.02, 0.02, 1.1), h * 0.095], [*U(0.0, -0.15, 1.16), h * 0.085], [*U(0, -0.21, 1.04), h * 0.055]]))
        elif nose == 'long':
            face = join(h * 0.05, face, path([[*U(0, 0.1, 0.9), h * 0.1], [*U(0.0, 0.0, 1.2), h * 0.12], [*U(0.0, -0.14, 1.46), h * 0.11]]))
        elif nose:
            face = join(h * 0.05, face, slab(U(0.01, -0.09, 0.98), [h * 0.07, h * 0.12, h * 0.1], [h * 0.17, h * 0.15], h * 0.05))
        if ears:
            for g in (1, -1):
                R = spin(0, g * 0.5, g * -0.45)
                e = join(h * 0.05, ell(U(g * (wide + 0.02), 0.0, -0.08), h * A([0.1, 0.28, 0.22]) * ears, R), cone(U(g * (wide + 0.05), 0.1, -0.14), U(g * (wide + 0.05 + 0.3 * ears), 0.1 + earup * ears, -0.3), h * 0.11 * ears, h * 0.012))
                e = cut(e, ell(U(g * (wide + 0.13), 0.02, 0.03), h * A([0.07, 0.18, 0.12]) * ears, R), h * 0.04)
                if g == (1 if seed % 2 else -1):  # bites out of one ear
                    e = cut(e, ell(U(g * (wide + 0.27 * ears), 0.1 + earup * 0.45 * ears, -0.14), h * A([0.14, 0.06, 0.2])), h * 0.015)
                face = join(h * 0.04, face, e)
        if more:
            face = more(face, U)
        for c, r in E:
            face = cut(cut(face, ell(c + h * A([0, -0.03, 0.14]), [r * 1.4, r * 1.15, r * 1.25]), h * 0.05), ell(c, r * 1.02), h * 0.03)
        if mouth:
            face = cut(face, lambda p: lips(p, 0.0, front + 0.04, 0.36), h * 0.03)
        dark = mix(rgb(skin) * 0.42, '#2b1f3a', 0.4)
        light = np.clip(rgb(skin) * 1.18 + 8, 0, 255)
        layers = [(rgb(skin) * 0.74, blots(seed, 5.5 / h, 0.8))]
        layers += [(dark, lambda V, c=c, r=r: 0.97 * (1 - step(r * 1.12, r * 1.6, np.linalg.norm((V - c - h * A([0, -0.05, 0])) * [1, 1.1, 0.8], axis=1)))) for c, r in E]
        for g in (1, -1):
            if gaunt:
                layers.append((dark, lambda V, g=g: 0.55 * gaunt * (1 - step(0.12, 0.36, np.linalg.norm(((V - C) / h - [g * jaw[0], -0.45, 0.6]) * [1.3, 1, 0.8], axis=1)))))
            layers.append((light, lambda V, g=g: 0.7 * (1 - step(0.06, 0.18, np.linalg.norm(((V - C) / h - [g * 0.64 * wide, -0.08, 0.72]) * [0.6, 1.4, 1], axis=1)))))
        if nose == 'hole':
            layers.append((INK, lambda V: 0.95 * (1 - step(0.1, 0.16, np.linalg.norm(((V - C) / h - [0, -0.13, 0.95]) * [1, 0.8, 0.6], axis=1)))))
        elif nose:
            layers.append((mix(skin, '#b04a5a', 0.4), lambda V: 0.7 * (1 - step(0.08, 0.2, np.linalg.norm(((V - C) / h - [0, -0.14, 1.15 if nose != 'long' else 1.5]) * [1, 1, 0.8], axis=1)))))
        if mouth:
            layers.append((mix(rgb(skin) * 0.5, MOUTH, 0.55), lambda V: 0.9 * (1 - step(0.0, 0.09, lips(V, 0.02, front, 0.4) / h)) * step(0.35, 0.6, (V[:, 2] - C[2]) / h)))
        col = paint(skin, *layers, *(tint or []))
        s.soft('head', face, col, want, res=h * 0.034)
        J = 'jaw' if split else 'head'
        if split:
            under = join(h * 0.1, slab(U(0, jawy - jawh * 0.35, out + 0.04), [h * (jaw[0] + 0.04), h * jawh * 0.66, h * 0.66], [h * jaw[1], h * 0.54], h * 0.14), chin_)
            if mouth:
                under = join(h * 0.05, under, rim)
                lid_ = lambda p: smax(under(p), p[:, 1] - (C[1] + h * (curve((p[:, 0]) / h) - m_h * 0.1)), h * 0.03)
                under_ = cut(lid_, lambda p: lips(p, 0.0, front, 0.44), h * 0.03)
            else:
                under_ = below(under, C[1] + h * (jawy + jawh * 0.3), h * 0.05)
            s.soft('jaw', under_, col, int(want * 0.32), res=h * 0.04)
        if mouth:
            s.soft('head', lambda p: smax(lips(p, 0.06, front - 0.24, 0.26), -(p[:, 2] - C[2] - h * 0.3), 0.01), paint('#1d0714', (MOUTH, lambda V: step(0.0, 0.25, m_y - ((V - C) / h)[:, 1]))), 60, res=h * 0.08)
            if tongue:
                s.ball(J, U(0.05, m_y - m_h * 0.75, front - 0.06), h * m_w * 0.36, '#b5506e', (1.0, 0.4, 0.9))
            sets = dict(wild=([(-0.8, 0.055, -1, 1.5), (-0.55, 0.08, -1, 2.6), (-0.28, 0.065, -1, 1.7), (-0.02, 0.075, -1, 2.1), (0.26, 0.055, -1, 1.5), (0.52, 0.085, -1, 2.7), (0.8, 0.055, -1, 1.6), (-0.62, 0.075, 1, 2.3), (-0.3, 0.065, 1, 1.6), (0.12, 0.07, 1, 2.0), (0.42, 0.06, 1, 1.5), (0.7, 0.07, 1, 2.2)]),
                        pegs=([(x, 0.1, -1, 1.2) for x in (-0.72, -0.4, -0.05, 0.32, 0.7)] + [(x, 0.1, 1, 1.15) for x in (-0.6, -0.2, 0.5)]),
                        fangs=([(-0.62, 0.1, -1, 3.0), (0.62, 0.1, -1, 3.0), (-0.24, 0.06, -1, 1.3), (0.0, 0.06, -1, 1.2), (0.24, 0.06, -1, 1.3), (-0.44, 0.085, 1, 2.3), (0.44, 0.085, 1, 2.3)]),
                        saw=([(x, 0.06, -1, 2.2) for x in np.linspace(-0.88, 0.88, 9)] + [(x, 0.06, 1, 2.2) for x in np.linspace(-0.78, 0.78, 8)]),
                        tusks=([(-0.66, 0.13, 1, 3.2), (0.66, 0.13, 1, 3.4), (-0.3, 0.075, 1, 1.3), (0.02, 0.08, 1, 1.4), (0.32, 0.07, 1, 1.2), (-0.46, 0.07, -1, 1.5), (0.1, 0.07, -1, 1.4), (0.5, 0.065, -1, 1.6)]))
            for n, (x, r, sg, tall) in enumerate(sets[teeth] if isinstance(teeth, str) else teeth):
                r, xx = r * tooth_, x * m_w
                y = curve(xx) - sg * m_h * max(0.1, 1 - abs(x) ** 2.6) ** (1 / 2.6)
                z, lean = front + 0.05 - 0.42 * xx * xx - (0.03 if sg > 0 else 0), 0.25 * math.sin(n * 2.4 + seed)
                a, b = U(xx, y, z), U(xx + lean * r, y + sg * r * tall, z + 0.03)
                tip = 0.75 if teeth == 'pegs' else 0.18
                pts = [[*(a - (b - a) * 0.4), h * r], [*(a + (b - a) * 0.5), h * r * 0.92], [*b, h * r * tip]]
                s.hard(J if sg > 0 else 'head', lambda D, pts=pts: tooth(pts, min(D, 0.9)), mix(BONE, '#d9b04e', 0.2 + 0.2 * math.sin(n * 1.7)))
        for c, r in E:
            look = A([gaze[0] * 0.3 - math.copysign(0.06, c[0] - C[0]), -0.04 + gaze[1] * 0.3, 1.0])
            s.hard('head', lambda D, c=c, r=r: move(B.ball(r, D * 0.8), c, [1, 1, 0.94]), eye)
            s.hard('head', lambda D, c=c, r=r, look=look: disc(c, r, look, 0.46, D, 1.0, 11), mix(eye, pupil, 0.6))
            s.hard('head', lambda D, c=c, r=r, look=look: disc(c, r, look, 0.2, D, 1.04, 8), INK)
        return face, U

    def tufts(s, joint, at, col, n=7, long=0.2, r=0.035, spread=1.0, lean=(0, 0, -0.3), seed=1):
        """Wild hair: pointed locks from around a point."""
        rnd = np.random.RandomState(seed)
        for i in range(n):
            a = i / n * 2 * math.pi + rnd.rand() * 0.6
            d = unit(A([math.sin(a) * spread * 0.7, 1.0, math.cos(a) * spread * 0.7]) + A(lean, float))
            p = A(at, float) + A([math.sin(a), 0, math.cos(a)]) * r * 1.6 * spread
            L = long * (0.7 + 0.6 * rnd.rand())
            s.rod(joint, [[*p, r], [*(p + d * L * 0.5), r * 0.8], [*(p + (d + A(lean, float) * 0.5) * L), r * 0.08]], col)

    # ----- ready -----
    def pieces(s):
        out = settle(s.S, s.name, s.tris, s.boss)
        rows = []
        order = [j for j in ('body', 'head', 'armL', 'foreL', 'legL', 'shinL', 'armR', 'foreR', 'legR', 'shinR') if j in s.joints]
        order += [j for j in s.joints if j not in order]
        for j in order:
            V, N, T, C, k = [], [], [], [], 0
            for jj, m in out:
                if jj == j:
                    V.append(m[0]), N.append(m[1]), T.append(m[2] + k), C.append(m[3])
                    k += len(m[0])
            assert V, f'{s.name}: nothing on {j}'
            up, at = s.joints[j]
            row = '\t{ roll = false, x = 0, y = 0, z = 0, half = 1, joint = "%s", up = %s, pivot = { %.3f, %.3f, %.3f }, data = "" },' % (j, '"%s"' % up if up else 'nil', *(at * SCALE))
            if len(order) == 1:  # a thing, not a creature: nothing on it moves by itself
                row = re.sub(r'joint = .* }, data', 'data', row)
            C, N = np.concatenate(C), np.concatenate(N)
            C[:, :3] *= (0.95 + 0.13 * np.clip(N[:, 1], -0.6, 1))[:, None]  # light from above, as the camera sees it
            rows.append(dict(V=np.concatenate(V) * SCALE, N=N, T=np.concatenate(T), C=np.clip(C[:, :3], 0, 255), least=C[:, 3], at=np.zeros(3), row=row))
        return rows


def extent(f):
    """The box around a field."""
    lo, hi = A([-2.2, -0.2, -2.2]), A([2.2, 3.8, 2.2])
    for n in (44, 24):
        ax = [np.linspace(lo[i], hi[i], n) for i in range(3)]
        G = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
        cell = (hi - lo) / (n - 1)
        d = f(G)
        hit = G[d < np.linalg.norm(cell) * 0.55]
        assert len(hit), 'an empty shape'
        lo, hi = hit.min(0) - cell * 0.5, hit.max(0) + cell * 0.5
    return lo, hi


def settle(S, name, want, boss):
    """Cuts away what nobody can see, then finds the detail that fits the budget. Gives (joint, (points, normals, triangles, colours))."""
    by = {}
    for s in S:
        by.setdefault(s.joint, []).append(s)
    for j, group in by.items():
        P, Q, n = [], [], 0
        for s in group:
            v, t = s.draft()
            P.append(v), Q.append(t + n)
            n += len(v)
        tree = BVHTree.FromPolygons(np.concatenate(P).tolist(), np.concatenate(Q).tolist())
        for s in group:
            s.tree = tree
            if isinstance(s, Soft) and len(s.raw[1]):
                v, t = s.raw
                s.keep = B.seen(v, t, tree, 0.004)
                s.part = max(0.25, float(s.keep.mean()))
                s.near = BVHTree.FromPolygons(v.tolist(), t.tolist())
    least = (0.72, 1.0) if boss else (0.84, 1.3)
    def everything(D):
        out, shown = [], set()
        for s in S:
            if isinstance(s, Soft) and not len(s.raw[1]):
                continue
            V, N, T, C = s.mesh(D if isinstance(s, Soft) else np.clip(D, min(least[0], D * 1.3), least[1]))
            if len(T):
                if isinstance(s, Soft):
                    k, a = np.zeros(len(T), bool), V[T]
                    for w in ((1, 1, 1), (4, 1, 1), (1, 4, 1), (1, 1, 4)):
                        q = (a * A(w)[None, :, None]).sum(1) / sum(w)
                        k |= A([s.keep[s.near.find_nearest(Vector(x))[2]] for x in q])
                else:
                    k = B.seen(V, T, s.tree, 0.02 if D >= 0.72 else 0.055)
                if not k.any():
                    if s.joint in shown:
                        continue
                    k[:] = True
                shown.add(s.joint)
                V, T, N, C = B.compact(V, T[k], N, C)
            if len(T):
                calm = np.zeros((len(V), 1))
                if s.calm:
                    calm = 0.9 * (1 - step(0.75, 1.1, np.linalg.norm(V - s.calm[0], axis=1) / s.calm[1]))[:, None]
                if s.tag == 'limb':
                    calm = np.maximum(calm, 0.72)
                m = (V, N, T, np.concatenate([C, calm], 1))
                out.append((s.joint, s.turn(m) if getattr(s, 'turn', None) else m))
        return out, sum(len(m[2]) for _, m in out)
    D, best = 1.0, None
    for i in range(7):
        out, n = everything(D)
        if n <= want * 1.03 and (best is None or n > best[1]):
            best = out, n
        if best and (n >= want * 0.93 or i >= 3 or D >= 2):
            break
        D = min(2.0, D * math.sqrt(want / n) * (0.98 if n > want else 1))
    assert best, f'{name}: {n} triangles, and only {want} fit: use fewer rods, balls and boxes'
    if os.environ.get('COUNT'):
        print(name, 'detail', round(D, 2), ' '.join(f'{j}{len(m[2])}' for j, m in best[0]))
    return best[0]


def known():
    return {f[:-3] for f in os.listdir(os.path.join(HERE, 'figs')) if f.endswith('.py') and not f.startswith('_')}


def pieces(name):
    fig = importlib.import_module('figs.' + name).make()
    assert fig.name == name
    return fig.pieces()


def look(out, names, folder):
    """Front, back and side in one row each, then all of them as small as the game shows them."""
    M = importlib.import_module('blender-models')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    mat = bpy.data.materials.new('m')
    mat.use_nodes = True
    b = mat.node_tree.nodes['Principled BSDF']
    a = mat.node_tree.nodes.new('ShaderNodeVertexColor')
    a.layer_name = 'c'
    mat.node_tree.links.new(a.outputs[0], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = 0.7
    g = bpy.data.materials.new('g')
    g.use_nodes = True
    g.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.36, 0.37, 0.42, 1)
    bpy.ops.mesh.primitive_plane_add(size=900)
    bpy.context.object.data.materials.append(g)
    W = sc.world = bpy.data.worlds.new('w')
    W.use_nodes = True
    W.node_tree.nodes['Background'].inputs[0].default_value = (0.62, 0.72, 0.9, 1)
    W.node_tree.nodes['Background'].inputs[1].default_value = 0.8
    sun = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN'))
    sun.data.energy, sun.data.angle, sun.rotation_euler = 3.2, 0.06, (0.75, 0.15, 0.6)
    sc.collection.objects.link(sun)
    things, wide, tall = [], 0, 0
    for name in names:
        V, N, T, C, n = [], [], [], [], 0
        for row in open(f'{folder}/{name}.luau').read().split('\n'):
            if 'data = "' in row:
                num = lambda k: float(re.search(r'\b%s = (-?[\d.e-]+)' % k, row).group(1))
                p, nn, c, f, pal = M.read(re.search(r'data = "([^"]*)"', row).group(1))
                V.append(p * num('half') / 32000 + [num('x'), num('y'), num('z')]), N.append(nn), T.append(f + n), C.append(pal[c] / 255)
                n += len(p)
        V, N, T, C = map(np.concatenate, (V, N, T, C))
        V, N = V[:, [0, 2, 1]] * [1, -1, 1], N[:, [0, 2, 1]] * [1, -1, 1]
        m = bpy.data.meshes.new(name)
        m.from_pydata(V.tolist(), [], T.tolist())
        q = m.color_attributes.new('c', 'FLOAT_COLOR', 'POINT')
        lin = np.where(C <= 0.04045, C / 12.92, ((C + 0.055) / 1.055) ** 2.4)
        q.data.foreach_set('color', np.concatenate([lin, np.ones((len(C), 1))], 1).ravel())
        m.polygons.foreach_set('use_smooth', [True] * len(m.polygons))
        m.normals_split_custom_set_from_vertices(unit(N).tolist())
        m.materials.append(mat)
        things.append(m)
        wide, tall = max(wide, np.hypot(V[:, 0], V[:, 1]).max() * 2), max(tall, V[:, 2].max())
        print(f'{name}: {len(T)} triangles, {V[:, 2].max():.1f} studs high, {np.ptp(V[:, 0]):.1f} wide')
    r, px = sc.render, int(os.environ.get('PX', 360))
    r.engine, sc.cycles.samples, sc.cycles.use_denoising = 'CYCLES', int(os.environ.get('FINE', 10)), False
    r.threads_mode, r.threads = 'FIXED', 2
    sc.view_settings.view_transform = 'Standard'
    n, step_ = len(things), wide * 0.94
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c'))
    cam.data.type = 'ORTHO'
    sc.collection.objects.link(cam)
    sc.camera = cam
    objs = [bpy.data.objects.new('o', m) for m in things]
    for o in objs:
        sc.collection.objects.link(o)
    sheets = []
    from tempfile import mkdtemp
    tmp = mkdtemp()
    for i, (turn, tilt, scale) in enumerate(((-0.42, 0.3, 1), (math.pi - 0.5, 0.3, 1), (-1.4, 0.3, 1), (-0.6, 0.93, 0.3))):  # the last: how small it is in the game
        for q, o in enumerate(objs):
            o.location, o.rotation_euler = ((q - (n - 1) / 2) * step_, 0, 0), (0, 0, turn if i != 1 else turn)
        w = step_ * n
        hh = tall * math.cos(tilt) + wide * math.sin(tilt) * 0.8
        cam.data.ortho_scale = max(w, hh)
        cam.location = (0, -80 * math.cos(tilt), tall * 0.47 + 80 * math.sin(tilt))
        cam.rotation_euler = (math.pi / 2 - tilt, 0, 0)
        r.resolution_x, r.resolution_y = int(px * n * scale), int(px * n * scale * hh / w)
        r.filepath = f'{tmp}/{i}.png'
        bpy.ops.render.render(write_still=True)
        sheets.append(r.filepath)
    from PIL import Image
    im = [Image.open(p).convert('RGB') for p in sheets]
    im[3] = im[3].resize((im[3].width * 2, im[3].height * 2), Image.NEAREST)
    side = n < 3  # one or two: the pictures stand next to each other
    o = Image.new('RGB', (sum(x.width for x in im) + 12, max(x.height for x in im)) if side else (max(x.width for x in im), sum(x.height for x in im) + 12), (255, 255, 255))
    at = 0
    for x in im:
        o.paste(x, (at, 0) if side else (0, at))
        at += (x.width if side else x.height) + 4
    o.save(out)


if __name__ == '__main__':
    M = importlib.import_module('blender-models')
    args = sys.argv[1:]
    out = None
    if args[:1] == ['--look']:
        from tempfile import mkdtemp
        out, args = args[1], args[2:]
        if 'MESH' not in os.environ:
            M.DIR = mkdtemp()
    for n in args:
        if n in known():
            print('made', *M.one(os.path.join(M.DIR, n + '.luau')), flush=True)
    if out:
        look(out, args, M.DIR if all(os.path.exists(f'{M.DIR}/{n}.luau') for n in args) else os.path.join(HERE, '../src/shared/Mesh'))
