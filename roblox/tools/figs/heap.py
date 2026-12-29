# The compost heap: leaves, peel, mud and roots that slumped together and got hungry. The top (joint head) lifts off the lower lip.
from figs._figs_e import *

MUD, MOSS, ROOT, GLOW = '#a2558a', '#7ed03a', '#e0954a', '#f4ff4a'
LEAVES = ['#ff8a1f', '#ffc42a', '#8fdc3c', '#e8482f', '#4fbf4a']


def make():
    f = Thing('heap', 5240, seed=6)
    f.bones(hip=0.56, knee=0.28, legx=0.34, chest=0.98, neck=(0.86, -0.22), armx=0.6, elbow=0.64, armz=0.05, elbowx=0.78)
    whole = loft([[0.16, 0.0, 0.5, 0.5], [0.26, 0.0, 0.66, 0.62], [0.44, 0.0, 0.68, 0.63], [0.75, -0.02, 0.62, 0.55], [1.05, -0.05, 0.52, 0.45], [1.32, -0.08, 0.38, 0.32], [1.52, -0.08, 0.2, 0.18], [1.62, -0.06, 0.08, 0.08]], box=2.1, k=0.06)
    whole = join(0.12, whole, ell([0.36, 0.38, 0.16], [0.36, 0.2, 0.42]), ell([-0.38, 0.34, 0.22], [0.32, 0.18, 0.38]), ell([-0.3, 1.02, -0.1], [0.32, 0.26, 0.3]), ell([0.14, 1.36, -0.02], [0.24, 0.22, 0.22]))
    drip = lambda p: 0.03 * crease(np.arctan2(p[:, 0], p[:, 2]) * 11 + 2.2 * np.sin(p[:, 1] * 5)) * (1 - step(0.9, 1.4, p[:, 1]))
    mass = lambda p: whole(p) + drip(p) - 0.012
    # the mouth: as wide as the heap
    M = A([0, 0.72, 0.5])
    maw = lambda p: (np.sqrt(((p[:, 0]) / 0.5) ** 2 + ((p[:, 1] - M[1] - 0.22 * p[:, 0] ** 2) / 0.2) ** 2 + ((p[:, 2] - M[2]) / 0.42) ** 2) - 1) * 0.2
    seam = lambda p: 0.74 + 0.22 * p[:, 0] ** 2 + 0.05 * np.clip(p[:, 2], -0.5, 0)
    low_ = cut(lambda p: smax(mass(p), p[:, 1] - seam(p) - 0.1 * (1 - step(0.0, 0.2, p[:, 2])), 0.02), maw, 0.03)
    top_ = cut(lambda p: smax(mass(p), seam(p) - p[:, 1], 0.02), maw, 0.03)
    m0 = rgb(MUD)
    gums = lambda V: inside(grow(maw, 0.0), 0.03)(V)
    dirt = paint(MUD, (m0 * 0.62, blots(2, 9, 0.8)), ('#b0603a', blots(5, 8, 0.8)), ('#4a2350', low(0.16, 0.36)), ('#5a1030', gums))
    f.soft('body', low_, dirt, 900)
    f.soft('head', top_, paint(MUD, (m0 * 0.7, blots(3, 9, 0.8)), ('#b0603a', blots(5, 8, 0.8)), (MOSS, lambda V: step(1.12, 1.3, V[:, 1] + 0.08 * np.sin(V[:, 0] * 14) + 0.05 * np.sin(V[:, 2] * 17))), ('#5a1030', gums)), 900)
    f.soft('body', ell([0, 0.62, 0.12], [0.44, 0.24, 0.3]), '#3a0a2c', 70)
    f.soft('body', join(0.02, ell([0.02, 0.6, 0.4], [0.24, 0.07, 0.24]), ell([0.06, 0.62, 0.62], [0.17, 0.05, 0.12])), paint('#c8f03a', ('#7fae1c', lambda V: 1 - step(0.0, 0.05, np.abs(V[:, 0] - 0.04)))), 130)
    # teeth: old bones, splinters and egg shell
    for i, x in enumerate((-0.4, -0.27, -0.12, 0.05, 0.2, 0.34, 0.44)):
        z = 0.02 + math.sqrt(max(0, 1 - (x / 0.64) ** 2)) * 0.56
        p = A(near_(mass, [x, 0.54 + 0.22 * x * x, z]))
        fang(f, 'body', p, p + [-x * 0.08, (0.2, 0.14, 0.24, 0.13, 0.21, 0.15, 0.22)[i], 0.03], 0.055)
    for i, x in enumerate((-0.42, -0.31, -0.18, -0.02, 0.13, 0.27, 0.4)):
        p = A(near_(mass, [x, 0.95 + 0.2 * x * x, 0.4]))
        fang(f, 'head', p, p + [0.02, -(0.18, 0.25, 0.15, 0.23, 0.14, 0.26, 0.17)[i], 0.03], 0.055)
    # eyes at all heights
    for i, (x, y, r) in enumerate(((0.24, 1.14, 0.145), (-0.2, 1.24, 0.11), (0.08, 1.46, 0.085), (-0.42, 1.03, 0.075), (0.47, 0.98, 0.06))):
        p = near_(mass, [x, y, 0.3])
        c = A([x, y, p[2] - r * 0.15])
        n = unit(A([x * 0.5, 0.5, 1]))
        hood(f, 'head', c, r, 1 if x > 0 else -1, '#c46a34' if i % 2 else '#4fae35', 120 if r > 0.1 else 60, 1.32, 0.36, 0.5, 0.6)
        eyeball(f, 'head', c, r, n, GLOW, '#ff8a1a' if i < 2 else None, 0.52, 0.27)
    # leaves, laid like tiles from below to above
    rnd = np.random.RandomState(11)
    for row, (y, n, size) in enumerate(((0.36, 13, 0.36), (0.62, 11, 0.36), (0.98, 9, 0.34), (1.22, 7, 0.3), (1.42, 5, 0.25))):
        for i in range(n):
            a = (i + 0.5 * (row % 2) + 0.35 * rnd.rand()) / n * 2 * math.pi
            d = A([math.sin(a), 0, math.cos(a)])
            if d[2] > (0.95 if y < 0.5 else 0.2 if y < 1.3 else 0.5):
                continue
            yy = y + 0.07 * rnd.rand()
            p, nn = out_(mass, yy, d)
            down = A([0.35 * (rnd.rand() - 0.5), -1, 0]) + d * 0.25
            down = down - nn * (down @ nn)
            leaf(f, 'body' if y < 0.8 else 'head', p - nn * 0.01 - down * 0.1, down + nn * 0.32, nn, size * (0.85 + 0.35 * rnd.rand()), size * 0.8, LEAVES[(i * 2 + row * 3 + int(rnd.rand() * 2)) % 5], 0.03, 0.25)
    # a tuft on top: a carrot, its green, and a leaf like a flag
    f.spike('head', [0.12, 1.5, -0.04], [0.3, 1.74, 0.02], 0.07, '#ff7a1f', sides=6)
    # mushrooms
    for j, x, y, d, s_ in (('head', -0.4, 1.2, -0.1, 1.25), ('head', -0.56, 1.03, -0.12, 0.8), ('head', 0.5, 1.02, -0.16, 1.1), ('head', 0.36, 1.4, -0.12, 0.8)):
        b = A([x, y, d])
        tip = b + A([math.copysign(0.07, x), 0.15, 0.02]) * s_
        rz = -math.copysign(0.4, x)
        f.bar(j, [[*(b - [math.copysign(0.05, x), 0.08, 0]), 0.045 * s_], [*tip, 0.036 * s_]], '#fff0d8', 5)
        f.wheel(j, tip, [[0.03 * s_, -0.02], [0.15 * s_, -0.025 * s_], [0.135 * s_, 0.045 * s_], [0.08 * s_, 0.09 * s_], [0.01, 0.105 * s_]], '#ff3f5e', rz=rz)
        up = spin(0, 0, rz)
        for t in (0.6, 2.7, 4.6):
            f.ball(j, tip + up @ A([0.09 * s_ * math.sin(t), 0.075 * s_, 0.09 * s_ * math.cos(t)]), 0.026 * s_, '#ffffff', (1, 0.7, 1))
    # below the lip: half an egg, and the peel of a banana
    p, nn = out_(mass, 0.42, unit(A([-0.2, 0, 1.0])))
    f.wheel('body', p + nn * 0.0, [[0.02, -0.04], [0.09, -0.01], [0.115, 0.06], [0.1, 0.12], [0.075, 0.1], [0.02, 0.02]], paint('#fff4dc', ('#ffc42a', near(p + nn * 0.03, 0.06, 0.2))), rx=1.35, D0=0.8)
    p, nn = out_(mass, 0.5, unit(A([0.22, 0, 1.0])))
    for a, L in ((-0.75, 0.24), (0.05, 0.3), (0.85, 0.24)):
        leaf(f, 'body', p + nn * 0.01, A([math.sin(a), -math.cos(a), 0.15]), nn, L, 0.13, '#ffe03a', 0.03, 0.2)
    # stubby feet of root
    for k, g in KIDS:
        f.leg(k, (0.18, 0.16, 0.13), 'claw', 1.05, '#b06a3c', None, toes=0.3)
    # arms: roots that found each other
    for k, g in KIDS:
        x, y, z = f.at('arm' + k)
        ex, ey, _ = f.at('fore' + k)
        s = 1.0 if g > 0 else 1.15
        knob = lambda q: q
        up = join(0.03, path([[x - g * 0.1, y + 0.04, z, 0.15 * s], [x + g * 0.16, y - 0.05, z + 0.02, 0.12 * s], [ex + g * 0.02, (y + ey) / 2, z - 0.02, 0.09 * s], [ex, ey, z, 0.09 * s]]), path([[x, y + 0.02, z - 0.08, 0.06], [ex + g * 0.09, (y + ey) / 2 + 0.03, z + 0.06, 0.045], [ex - g * 0.02, ey, z + 0.05, 0.05]]))
        bark = paint(ROOT, (rgb(ROOT) * 0.62, blots(3 + g, 14, 0.9)), (MOSS, high(y - 0.02, y + 0.12)))
        f.soft('arm' + k, up, bark, 230, tag='limb')
        w = 0.33
        lo = join(0.03, path([[ex, ey, z, 0.092 * s], [ex + g * 0.04, ey - 0.13, z + 0.03, 0.085 * s], [ex, w, z, 0.09 * s]]), path([[ex - g * 0.03, ey, z + 0.05, 0.05], [ex + g * 0.08, ey - 0.16, z - 0.05, 0.045], [ex + g * 0.01, w, z + 0.06, 0.05]]), ell([ex, w - 0.03, z + 0.01], [0.09 * s, 0.09, 0.115 * s]))
        f.soft('fore' + k, lo, bark, 250, tag='limb')
        for i, (dz, dx) in enumerate(((-0.13, 0.05), (-0.03, 0.11), (0.08, 0.08), (0.15, -0.08))):  # fingers of root
            a = A([ex + g * dx * 0.5, w - 0.05, z + dz * 0.6])
            b = A([ex + g * dx * 1.3, w - 0.17, z + dz * 1.3])
            c = A([ex + g * dx * 0.5, 0.05 + 0.02 * i, z + dz * 1.35 + 0.02])
            f.bar('fore' + k, [[*a, 0.05 * s], [*b, 0.044 * s], [*((b + c) / 2 + [g * 0.01, 0, 0]), 0.032], [*c, 0.006]], bark, 5)
        f.spike('fore' + k, [ex + g * 0.06, ey - 0.08, z - 0.04], [ex + g * 0.2, ey + 0.08, z - 0.12], 0.035, ROOT)
    return f


def near_(f, p):
    """Where the front of a field is, at this x and y."""
    return surface(f, [p[0], p[1], 0.35], 0.0)


def out_(f, y, d):
    """Going out from the middle at this height: the spot on the surface, and which way it faces."""
    t = np.linspace(1.4, 0, 300)
    q = A([0, y, -0.04]) + t[:, None] * d
    v = f(q)
    p = q[np.nonzero(v < 0)[0][0]]
    return p, unit(B.slope(f, p[None], 0.02)[0])
