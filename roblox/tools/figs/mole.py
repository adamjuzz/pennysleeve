# The mole: a pear of fur with shovels for hands, a star for a nose, a lamp on its helmet. The heap (joint mound) is all you see when it digs.
from figs._figs_b import *

FUR, PINK, BIB = '#5565d8', '#ff7fa6', '#e07a2c'


def shovel(f, k, g):
    """An arm like a digger: short, thick, with a paw as wide as a spade."""
    (x, y, z), (ex, ey, _) = f.at('arm' + k), f.at('fore' + k)
    f.soft('arm' + k, join(0.04, ell([x + g * 0.03, y - 0.03, z], [0.18, 0.2, 0.19]), cone([x, y, z], [ex, ey, z], 0.15, 0.12)), skinned(FUR, 6 + g), 170, tag='limb', calm=([ex, ey, z], 0.24))
    fur = join(0.03, cone([ex, ey, z], [ex + g * 0.03, 0.6, z], 0.12, 0.13), ell([ex + g * 0.02, 0.68, z], [0.155, 0.13, 0.155]))
    f.soft('fore' + k, torn(fur, 0.52, 0.09, 6, 2 + g, (ex, z)), paint(skinned(FUR, 7 + g), (rgb(FUR) * 0.65, low(0.55, 0.68))), 190, tag='limb', calm=([ex, ey, z], 0.24))
    px = ex + g * 0.05
    palm = slab([px, 0.46, z + 0.01], [0.17, 0.14, 0.075], [0.21, 0.09], 0.06)
    toes = [path([[px + t * 0.17, 0.4, z + 0.01, 0.055], [px + t * 0.225, 0.29, z + 0.03 - 0.03 * abs(t), 0.06], [px + t * 0.24, 0.24, z + 0.05 - 0.03 * abs(t), 0.05]]) for t in (-1, -0.34, 0.34, 1)]
    thumb = path([[px - g * 0.15, 0.5, z + 0.03, 0.05], [px - g * 0.27, 0.46, z + 0.08, 0.05], [px - g * 0.29, 0.4, z + 0.1, 0.04]])
    f.soft('fore' + k, join(0.02, palm, join(0.012, *toes), thumb), paint(PINK, ('#ffb3c8', near([px, 0.46, z + 0.1], 0.16, 0.9)), (rgb(PINK) * 0.75, blots(3, 12))), 330, res=0.016, tag='limb')
    for t in (-1, -0.34, 0.34, 1):
        a = [px + t * 0.24, 0.24, z + 0.05 - 0.03 * abs(t)]
        f.spike('fore' + k, a, [a[0] + t * 0.03, 0.045, a[2] + 0.05], 0.052, '#fff1c9', bend=[0, 0, 0.02])


def make():
    f = Fig('mole', 5240, seed=5)
    f.bones(hip=0.48, knee=0.27, legx=0.2, chest=1.02, neck=(1.12, 0.26), armx=0.47, elbow=(0.8, 0.8), armz=0.14)
    trunk = loft([[0.32, 0.0, 0.24, 0.2], [0.42, 0.0, 0.37, 0.32], [0.62, 0.02, 0.43, 0.38], [0.86, 0.03, 0.39, 0.33], [1.06, 0.07, 0.31, 0.26], [1.2, 0.12, 0.18, 0.17]], box=2.2)
    trunk = join(0.1, trunk, ell([0, 1.0, -0.12], [0.3, 0.24, 0.2]))
    shag = lambda p: trunk(p) - 0.022 * crease(np.arctan2(p[:, 0], p[:, 2]) * 11 + 1.5 * np.sin(p[:, 1] * 14)) * step(0.4, 0.5, p[:, 1])
    f.soft('body', shag, paint(FUR, (rgb(FUR) * 0.7, blots(2, 8)), ('#8f9cff', high(1.0, 1.25)), (rgb(FUR) * 0.6, low(0.4, 0.55))), 620)
    # dungarees that do not fit
    bib = grow(trunk, 0.032)
    front = lambda p: smax(np.abs(p[:, 0]) - 0.2 + 0.06 * (p[:, 1] - 0.8), np.maximum(p[:, 1] - 0.98, 0.02 - p[:, 2]), 0.02)
    h = rip(0.55, 0.62, 0.32, 0.13, 3)
    f.soft('body', lambda p: np.maximum(pit(lambda q: np.maximum(bib(q), np.minimum(front(q), q[:, 1] - 0.66 - 0.02 * zig(np.arctan2(q[:, 0], q[:, 2]) * 7))), h, trunk)(p), -trunk(p) - 0.012), paint(BIB, (rgb(BIB) * 0.72, blots(4, 8)), (rgb(BIB) * 0.45, inside(h, 0.03)), (rgb(BIB) * 0.6, low(0.34, 0.5))), 480, res=0.022)
    f.soft('body', lambda p: smax(grow(trunk, 0.055)(p), np.maximum(np.abs(p[:, 0]) - 0.11, np.maximum(np.abs(p[:, 1] - 0.8) - 0.08, -p[:, 2])), 0.012), '#ffd34a', 60)
    for g in (1, -1):
        f.soft('body', lambda p, g=g: smax(sash(trunk, [1, 0, 0], g * 0.19, 0.045, 0.042)(p), 0.9 - p[:, 1], 0.01), rgb(BIB) * 0.75, 90)
        f.ball('body', surface(bib, [g * 0.18, 0.92, 0.2], 0.008), 0.045, '#ffe27a')
    f.rod('body', [[0, 0.5, -0.32, 0.05], [0.06, 0.46, -0.5, 0.045], [0.18, 0.56, -0.62, 0.035], [0.22, 0.72, -0.62, 0.012]], PINK)
    for k, g in KIDS:
        f.leg(k, (0.16, 0.12, 0.09), 'claw', 1.05, PINK, BIB, to=0.17, wide=0.05, toes=0.35)
        shovel(f, k, g)
    C, hh = [0, 1.32, 0.4], 0.32
    def snout(q, U):
        s = join(0.05, cone(U(0, -0.16, 0.6), U(0, -0.1, 1.35), hh * 0.56, hh * 0.27), ell(U(0, -0.3, 0.8), hh * A([0.6, 0.3, 0.5])))
        return join(0.05, q, s)
    face, U = f.head(C, hh, FUR, wide=0.95, top=0.82, jaw=(0.7, 0.5), jawy=-0.5, jawh=0.4, out=0.42, mouth=(-0.62, 0.48, 0.17), curl=0.2, nose=None, ears=0.7, earup=0.1, gaunt=0, brow=0.8, more=snout,
                     teeth=[(-0.22, 0.13, -1, 2.4), (0.2, 0.13, -1, 2.7), (-0.75, 0.07, -1, 1.6), (0.75, 0.07, -1, 1.6), (-0.5, 0.08, 1, 1.5), (0.5, 0.08, 1, 1.7)],
                     eyes=[[-0.47, 0.22, 0.74, 0.27], [0.47, 0.22, 0.74, 0.31]], eye='#fff48a', pupil='#ff3d6e', gaze=(0, 0.1), tint=[('#8f9cff', near(A(C) + hh * A([0, 0.1, 1.2]), hh * 0.5, 0.9))])
    n = A([0, 0.25, 1.0])
    plate(f, 'head', star(hh * 0.5, 9, 0.52), hh * 0.2, U(0, -0.07, 1.6), aim([0, 1, -0.25], n), PINK, 0.6)
    f.ball('head', U(0, -0.05, 1.7), hh * 0.17, '#e0457a')
    # helmet and lamp
    R, at = spin(-0.3, 0, 0.1), U(0, 0.5, -0.12)
    turned(f, 'head', at, R, [[hh * 1.2, -0.01], [hh * 1.22, 0.02], [hh * 1.0, 0.04], [hh * 0.9, 0.15], [hh * 0.6, 0.25], [0, 0.29]], paint('#12b79c', ('#7af0d6', near(at + R @ A([0.15, 0.2, 0.2]), 0.18, 0.9)), ('#0b7f73', blots(3, 12))))
    lamp, L = at + R @ A([0, 0.15, hh * 0.8]), R @ spin(math.pi / 2 - 0.25, 0, 0)
    turned(f, 'head', lamp, L, [[0.07, 0], [0.12, 0.07], [0.12, 0.11]], '#4a4f66')
    turned(f, 'head', lamp + L @ A([0, 0.075, 0]), L, [[0.115, 0], [0.09, 0.045], [0, 0.065]], '#fff6b0')
    # the heap: earth, bits of road, a worm that did not expect this
    def heap(p):
        a, r = np.arctan2(p[:, 0], p[:, 2]), np.hypot(p[:, 0], p[:, 2])
        R0 = 0.68 + 0.05 * np.sin(a * 3 + 1) + 0.03 * np.sin(a * 7)
        top = 0.78 * np.clip(1 - (r / R0) ** 1.5, -1, 1) + 0.035 * np.sin(a * 5 + r * 14) + 0.03 * np.sin(p[:, 0] * 17) * np.sin(p[:, 2] * 15)
        return np.maximum((p[:, 1] - top) * 0.55, 0.002 - p[:, 1])
    f.joint('mound', None, [0, 0, 0])
    f.soft('mound', heap, paint('#8a5230', ('#5f3520', blots(2, 9, 0.9)), ('#c07a45', high(0.45, 0.75)), ('#55301f', low(0.0, 0.16))), 420, box=([-0.85, -0.02, -0.85], [0.85, 0.9, 0.85]), res=0.03)
    for i, a in enumerate((0.5, 1.7, 2.8, 4.0, 5.3)):  # the road stands up around it
        d = A([math.sin(a), 0, math.cos(a)])
        s, y = 0.2 + 0.04 * math.sin(i * 2.1), 0.24 + 0.04 * math.sin(i * 3)
        O = star(s, 3, 0.8, i * 1.3) * [1, 1.15]
        Q = aim(d * 0.75 + [0, 1, 0], d)
        plate(f, 'mound', O, 0.1, d * 0.56 + [0, y, 0], Q, '#59607f' if i % 2 else '#7a83a6', 0.86)
        if i in (0, 3):  # with the yellow line still on it
            plate(f, 'mound', [[-0.035, -s * 0.8], [0.035, -s * 0.8], [0.035, s * 0.8], [-0.035, s * 0.8]], 0.03, d * 0.56 + [0, y, 0] + Q[:, 2] * 0.05, Q, '#ffd52e', back=False)
    f.rod('mound', [[0.16, 0.56, 0.3, 0.036], [0.2, 0.76, 0.36, 0.038], [0.27, 0.8, 0.5, 0.038], [0.3, 0.68, 0.58, 0.03]], PINK)
    return f
