# The spitter: a throat like a toad's, full to the chin with glowing slime, in a raincoat that no longer closes.
from figs._a import *

SKIN, COAT, SLIME = '#b667ea', '#167f9c', '#c6ff2e'


def make():
    f = Fig('spitter', 5250, seed=3)
    f.bones(hip=0.56, knee=0.31, legx=0.2, chest=1.12, neck=(1.26, 0.18), armx=0.4, elbow=(0.8, 0.78), armz=0.02, jaw=(1.4, 0.36))
    trunk = loft([[0.46, -0.02, 0.2, 0.17], [0.6, -0.03, 0.32, 0.26], [0.86, -0.05, 0.36, 0.29], [1.08, -0.06, 0.33, 0.25], [1.24, 0.0, 0.2, 0.17]], box=2.3)
    trunk = join(0.08, trunk, ell([0, 1.14, -0.16], [0.27, 0.22, 0.2]))
    sack = join(0.1, ell([0, 0.9, 0.24], [0.33, 0.33, 0.3]), ell([0.0, 1.2, 0.34], [0.27, 0.22, 0.24]))  # belly and throat are one bag
    sack_ = lumps(sack, [[0.2, 1.02, 0.47, 0.07], [-0.17, 0.82, 0.5, 0.085], [-0.2, 1.15, 0.44, 0.055], [0.12, 0.72, 0.46, 0.06]])
    glow = paint(SLIME, ('#f6ffb0', near([0.02, 1.02, 0.6], 0.3, 1.0)), ('#6fd61e', low(0.6, 0.85)), ('#4faa1c', blots(2, 13, 0.55)), (SKIN, lambda V: 1 - step(0.0, 0.12, V[:, 2] - 0.06)), *[('#eaff8a', near(s[:3], s[3] * 1.5, 0.5)) for s in ([0.2, 1.02, 0.5, 0.07], [-0.17, 0.82, 0.54, 0.085], [-0.2, 1.15, 0.47, 0.055])])
    f.soft('body', sack_, glow, 620)
    for g in (1, -1):  # veins hold it
        for y0, y1, x in ((1.02, 0.96, 0.1), (0.78, 0.84, 0.13)):
            P = [[g * 0.3, y0, 0.3], [g * 0.22, (y0 + y1) / 2 + 0.03, 0.5], [g * x, y1, 0.5]]
            f.rod('body', [[*surface(sack, p, -0.004), r] for p, r in zip(P, (0.03, 0.02, 0.006))], rgb(SKIN) * 0.75, 4)
    coat = folds(grow(join(0.06, trunk, cone([0, 0.75, -0.03], [0, 0.3, -0.03], 0.32, 0.4)), 0.035), 0.035, 8, 2, 0.35, 0.95)
    coat = torn(coat, 0.3, 0.17, 7, 1)
    open_ = lambda p: np.minimum(0.05 + 0.24 - np.abs(p[:, 0]) + 0.015 * zig(p[:, 1] * 45), p[:, 2] - 0.0)
    inner = lambda p: np.maximum(smax(coat(p), open_(p), 0.012), -sack(p) - 0.03)
    f.soft('body', below(inner, 1.3), paint(COAT, (rgb(COAT) * 0.66, blots(2, 8)), (SLIME, lambda V: 0.8 * low(0.4, 0.6)(V) * blots(5, 14, 1)(V)), (rgb(COAT) * 0.6, low(0.34, 0.5))), 760, under=0.4)
    f.soft('body', loft([[0.4, 0, 0.18, 0.15], [0.5, -0.02, 0.28, 0.22], [0.62, -0.03, 0.31, 0.25]]), '#4b2f78', 90)
    hood = lambda p: np.hypot(np.hypot(p[:, 0] / 1.15, p[:, 2] - 0.02) - 0.21, (p[:, 1] - 1.24 - 0.35 * np.maximum(-0.1, -p[:, 2])) * 0.8) - 0.075 - 0.012 * crease(np.arctan2(p[:, 0], p[:, 2]) * 10)
    f.soft('body', lambda p: smax(hood(p), np.maximum(p[:, 2] - 0.2 + 0.0 * p[:, 0], -9), 0.02), rgb(COAT) * 1.25, 240)
    for x, y, z, r in ((0.16, 1.08, -0.36, 0.13), (-0.17, 0.92, -0.36, 0.15), (0.08, 0.7, -0.4, 0.1)):  # boils burst through the back
        f.soft('body', ell([x, y, z], [r, r, r * 0.8]), paint(SLIME, ('#f6ffb0', near([x, y + r * 0.3, z - r], r, 0.9)), ('#4faa1c', lambda V, z=z, r=r: step(z - r * 0.3, z + r * 0.4, V[:, 2]))), 80)
        f.ring('body', [x, y, z + 0.02], r * 0.98, 0.026, rgb(COAT) * 0.6, rx=math.pi / 2)
    for k, g in KIDS:
        f.leg(k, (0.15, 0.105, 0.08), 'boot', 1.15, SKIN, '#4b2f78', to=0.2, shoe='#ffc22e', wide=0.02)
    f.arm('L', (0.14, 0.105, 0.075), wrist=0.5, hand=0.155, skin=SKIN, sleeve=COAT, to=0.64, flare=1.35, rag=0.08)
    f.arm('R', (0.14, 0.105, 0.075), wrist=0.48, hand=0.16, skin=SKIN, sleeve=COAT, to=0.88, flare=1.35, rag=0.08, bone=True)
    C, h = [0, 1.5, 0.36], 0.34
    face, U = f.head(C, h, SKIN, wide=1.05, top=0.72, jaw=(0.86, 0.66), jawy=-0.36, jawh=0.4, out=0.36, mouth=(-0.4, 0.68, 0.24), curl=0.08, teeth='fangs', tooth_=1.0, nose='hole', ears=0.0, gaunt=0, brow=1.4, chin=0.8, split=True, tongue=False,
                     eyes=[[-0.44, 0.2, 0.76, 0.28], [0.44, 0.2, 0.76, 0.24]], eye='#f4ff5a', pupil='#e0403a')
    # slime fills the mouth and runs over the chin
    pool = join(0.03, ell(U(0, -0.56, 0.72), [h * 0.54, h * 0.16, h * 0.34]), *[path([[*U(x, -0.55, 1.0 - 0.2 * x * x), h * 0.12], [*U(x, -0.7, 1.12 - 0.3 * x * x), h * 0.13], [*U(x * 1.05, -0.7 - L, 1.12 - 0.3 * x * x), h * 0.075], [*U(x * 1.05, -0.78 - L, 1.12 - 0.3 * x * x), h * 0.11]]) for x, L in ((-0.44, 0.5), (0.06, 0.95), (0.46, 0.22))])
    f.soft('jaw', pool, paint(SLIME, ('#f6ffb0', high(U(0, -0.6, 0)[1], U(0, -0.45, 0)[1]))), 300, res=0.014)
    for x, y, z, r in ((0.32, 0.82, 0.05, 0.3), (-0.36, 0.78, -0.2, 0.36), (0.1, 0.8, -0.5, 0.26), (-0.05, 0.84, 0.32, 0.2)):  # boils on the skull
        p = U(x, y, z)
        f.soft('head', cut(cone(p - [0, h * r * 0.7, 0], p + [x * 0.05, h * r * 0.8, 0], h * r, h * r * 0.6), ell(p + [x * 0.06, h * r * 1.5, 0], h * r * 0.62), 0.015), paint(SLIME, (rgb(SKIN) * 0.75, low(p[1] - h * r * 0.3, p[1] + h * r * 0.6))), 75, res=0.014)
    return f
