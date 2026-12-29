# The cook: nearly all belly, a hat that has gone sour and leans over, a moustache like two hooks. He throws pies.
from figure import *

SKIN, WHITE, RED = '#2fc4ae', '#fbf6ec', '#f0344a'


def make():
    f = Fig('cook', 5200, seed=2)
    f.bones(hip=0.58, knee=0.32, legx=0.2, chest=1.16, neck=(1.3, 0.2), armx=0.47, elbow=0.86, armz=0.1)
    trunk = loft([[0.42, 0.02, 0.24, 0.21], [0.55, 0.05, 0.4, 0.35], [0.76, 0.1, 0.52, 0.47], [0.94, 0.09, 0.51, 0.44], [1.14, 0.04, 0.42, 0.31], [1.3, 0.02, 0.27, 0.2], [1.38, 0.04, 0.14, 0.12]], box=2.2)
    f.soft('body', trunk, paint(skinned(SKIN, 3), ('#a6f0d8', near([0, 0.8, 0.55], 0.36, 0.9))), 380)
    f.ball('body', surface(trunk, [0.0, 0.72, 0.4], -0.012), 0.035, '#0f6b66', (1, 1.3, 0.5))
    # the jacket has burst over the belly: a gap with two buttons still holding on
    jacket = folds(grow(trunk, 0.026), 0.02, 10, 2, 0.5, 1.2)
    gap = lambda p: np.maximum(np.abs(p[:, 0] + 0.02) - 0.2 * np.sin(np.clip((1.1 - p[:, 1]) / 0.62, 0, 1) * math.pi) ** 0.7 - 0.016 * zig(p[:, 1] * 55) * step(0, 0.1, 1.1 - p[:, 1]), 0.1 - p[:, 2])
    coat = below(torn(pit(jacket, gap, trunk), 0.5, 0.09, 8, 3), 1.33)
    f.soft('body', coat, paint(WHITE, ('#c9d3ee', blots(2, 7)), ('#ffb84a', near([0.36, 1.0, 0.3], 0.13)), ('#ff9a3c', near([-0.3, 0.66, 0.42], 0.11)), ('#9fb0dc', low(0.52, 0.62)), ('#7f8fc4', inside(gap, 0.03))), 900, under=0.6)
    for y, g in ((1.08, 1), (0.92, 1), (1.08, -1), (0.92, -1)):
        f.ball('body', surface(jacket, [g * (0.12 if y > 1 else 0.245) - 0.02, y, 0.3], 0.006), 0.036, RED, (1, 1, 0.6))
    # the scarf
    scarf = lambda p: ell([0, 1.31, 0.05], [0.29, 0.1, 0.25])(p) - 0.02 * crease(np.arctan2(p[:, 0], p[:, 2]) * 11 + p[:, 1] * 30)
    f.soft('body', scarf, paint(RED, ('#a31238', blots(3, 14))), 200)
    for g, L in ((1, 0.24), (-1, 0.17)):
        f.soft('body', slab([g * 0.075, 1.19 - L * 0.3, 0.375], [0.035, L * 0.5, 0.018], [0.075, 0.022], 0.012, spin(-0.25, g * 0.2, g * 0.35)), paint(RED, ('#ffffff', bands(0.02, 0.05))), 50, res=0.014)
    f.ball('body', [0, 1.27, 0.32], 0.058, RED)
    # apron strings, and a dish towel that hangs behind
    f.ring('body', [0, 0.72, 0.09], 0.53, 0.034, RED, sc=(1.0, 1, 0.9))
    for g in (1, -1):  # a bow
        f.soft('body', slab([g * 0.1, 0.76, -0.4], [0.085, 0.075, 0.03], [0.085, 0.03], 0.025, spin(0, 0, g * 0.5)), paint(RED, ('#a31238', near([0, 0.72, -0.4], 0.08))), 60, res=0.014)
    f.soft('body', slab([0.03, 0.55, -0.37], [0.06, 0.17, 0.02], [0.12, 0.02], 0.012, spin(-0.15, 0, 0.12)), paint('#fff1d8', (RED, bands(0.02, 0.05))), 70, res=0.014)
    for k, g in KIDS:
        f.leg(k, (0.17, 0.12, 0.08), 'boot', 1.15, SKIN, '#3b3f63', to=0.14, shoe='#ffb52e', wide=0.045, hole=k == 'L', sole='#7a3b20')
    f.arm('L', (0.15, 0.11, 0.075), wrist=0.6, hand=0.15, skin=SKIN, sleeve=WHITE, to=0.78, fist=True, muscle=1.15)
    f.arm('R', (0.15, 0.11, 0.075), wrist=0.6, hand=0.16, skin=SKIN, sleeve=WHITE, to=1.0, muscle=1.15, claws=0.6)
    # a ladle like a club
    q = f.hold('L', 0.6, 0.15)
    f.rod('foreL', [[*(q + [0, 0.08, -0.17]), 0.024], [*q, 0.024], [*(q + [0, -0.16, 0.36]), 0.02], [*(q + [0, -0.2, 0.48]), 0.024]], '#9aa6c9', 6)
    f.wheel('foreL', q + [0, -0.25, 0.58], [[0.0, -0.1], [0.08, -0.085], [0.13, -0.03], [0.14, 0.045], [0.11, 0.05], [0.09, -0.01], [0.0, -0.05]], paint('#c6d0ea', ('#7fdc3a', near(q + [0, -0.27, 0.58], 0.095, 0.3))), rx=1.1)
    # the pie: flat when he carries it on his lifted hand (the hand is turned over then)
    w, T = f.at('foreR')[0], 2.5
    n = A([0, math.cos(T), math.sin(T)])
    o = A([w - 0.1, 0.36, 0.16])
    f.wheel('foreR', o, [[0.0, 0.0], [0.13, 0.0], [0.2, 0.075], [0.225, 0.08], [0.21, 0.105], [0.0, 0.11]], paint('#f0a040', ('#a85a1e', near(o, 0.13))), rx=T)
    f.wheel('foreR', o + n * 0.09, [[0.19, 0.0], [0.175, 0.055], [0.12, 0.09], [0.1, 0.15], [0.05, 0.175], [0.0, 0.22]], paint('#fff6ff', ('#ff9ccb', lambda V: 0.8 * bands(0, 0.055, 0, 0)(V))), rx=T)
    f.ball('foreR', o + n * 0.32, 0.055, RED)
    # the head
    C, h = [0, 1.42, 0.38], 0.31
    face, U = f.head(C, h, SKIN, wide=0.95, jaw=(0.84, 0.66), jawh=0.48, chin=1.2, brow=1.5, cheek=1.2, gaunt=0.0, mouth=(-0.66, 0.6, 0.27), curl=0.16, nose=None, teeth='pegs', tooth_=1.2, ears=0.9, earup=0.3,
                     eyes=[[-0.36, 0.12, 0.8, 0.22], [0.36, 0.12, 0.8, 0.27]], more=lambda q, U: join(h_ * 0.05, q, ell(U(0, -0.12, 1.08), [h_ * 0.24, h_ * 0.2, h_ * 0.22])), tint=[('#ff7a8a', near(A([0, 1.42, 0.38]) + A([0, -0.12, 1.24]) * 0.31, 0.09))])
    for g in (1, -1):
        f.rod('head', [[*U(g * 0.02, -0.24, 1.08), 0.03], [*U(g * 0.42, -0.26, 1.02), 0.045], [*U(g * 0.85, -0.2, 0.86), 0.036], [*U(g * 1.2, 0.1, 0.76), 0.022], [*U(g * 1.08, 0.34, 0.78), 0.005]], '#3a2350', 6)
        f.rod('head', [[*U(g * 0.14, 0.36, 1.0), 0.02], [*U(g * 0.42, 0.52, 0.9), 0.036], [*U(g * 0.75, 0.68, 0.6), 0.008]], '#3a2350', 5)
    # the hat: a tight band, then a tower of dough that falls over
    R = spin(-0.12, 0, 0)
    f.wheel('head', U(0, 0.72, -0.08), [[h * 0.86, -h * 0.2], [h * 0.9, h * 0.1], [h * 0.86, h * 0.3]], RED, rx=-0.12)
    stem = path([[*U(0, 0.95, -0.1), h * 0.8], [*U(-0.1, 1.25, -0.16), h * 0.74], [*U(-0.4, 1.55, -0.22), h * 0.72]])
    puff = [ell(U(*c), h * r) for c, r in (((-1.15, 1.6, 0.1), 0.62), ((-0.75, 1.75, -0.65), 0.64), ((0.05, 1.85, -0.3), 0.62), ((-0.5, 1.9, 0.25), 0.66))]
    pleat = lambda p: crease(np.arctan2(p[:, 0] - C[0] + 0.03, p[:, 2] - C[2] + 0.04) * 9)
    hat = join(0.03, lambda p: stem(p) - 0.03 * pleat(p), join(0.012, *puff))
    f.soft('head', above(hat, U(0, 0.86, 0)[1]), paint(WHITE, ('#c5cff0', blots(4, 8)), ('#9fb0dc', low(U(0, 0.9, 0)[1], U(0, 1.25, 0)[1])), ('#ffb84a', near(U(0.0, 1.8, 0.4), 0.15)), ('#8fdc4a', near(U(-1.3, 1.6, 0.6), 0.12))), 560)
    return f


h_ = 0.31
