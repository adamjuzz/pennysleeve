# The granny: folded over double under a crocheted shawl, bunny slippers, a rolling pin as long as herself. She is slow until you make her angry.
from figure import *

SKIN, DRESS, SHAWL, HAIR = '#c6dc48', '#7a3fc4', '#ff5f9e', '#f3ecff'


def make():
    f = Fig('gran', 5200, seed=1)
    f.bones(hip=0.56, knee=0.3, legx=0.14, chest=1.04, neck=(1.12, 0.36), armx=(0.33, 0.37), elbow=0.76, armz=0.17)
    # the skirt: a bell with deep folds, and an apron pocket
    skirt = folds(loft([[0.12, -0.03, 0.4, 0.37], [0.3, -0.03, 0.35, 0.32], [0.55, -0.03, 0.305, 0.25], [0.72, -0.05, 0.22, 0.19]]), 0.055, 9, 2, 0.2, 0.75)
    skirt = torn(skirt, 0.17, 0.1, 9, 2)
    f.soft('body', skirt, paint(DRESS, (rgb(DRESS) * 0.62, blots(3, 7)), ('#b07cf5', lambda V: step(0.35, 0.8, crease(np.arctan2(V[:, 0], V[:, 2]) * 9 + 1.6 * np.sin(V[:, 1] * 6 + 2)))), (rgb(DRESS) * 0.55, low(0.18, 0.27))), 620, under=0.3)
    # the back is higher than the head
    trunk = join(0.1, loft([[0.58, -0.04, 0.22, 0.18], [0.75, -0.06, 0.24, 0.2], [0.95, -0.03, 0.28, 0.24]]), ell([0, 1.1, -0.06], [0.31, 0.27, 0.26]), cone([0, 1.12, 0.1], [0, 1.16, 0.36], 0.18, 0.1))
    f.soft('body', trunk, paint('#a35bf0', (rgb(DRESS) * 0.8, blots(1, 12))), 260)
    # the shawl: three points, stripes, holes in the wool
    edge = lambda p: 0.93 - 0.2 * np.clip(-p[:, 2] * 2.4, 0, 1) * (1 - np.clip(np.abs(p[:, 0]) * 3.2, 0, 1)) + 0.12 * np.clip(p[:, 2] * 4, 0, 1) + 0.045 * zig(np.arctan2(p[:, 0], p[:, 2]) * 7)
    shawl = grow(join(0.06, trunk, *[ell([g * 0.3, 1.06, 0.1], [0.14, 0.13, 0.15]) for g in (1, -1)]), 0.035)
    lay = lambda V: V[:, 1] - edge(V)
    wrap = lambda p: smax(smax(shawl(p), (edge(p) - p[:, 1]) * 0.7, 0.008), p[:, 2] - 0.4, 0.01)
    hole = rip(2.6, 1.02, 0.34, 0.09, 2)
    f.soft('body', pit(wrap, hole, trunk), paint(SHAWL, (rgb(SHAWL) * 0.6, blots(6, 10, 0.5)), ('#3fd0c0', near([0.12, 1.33, -0.14], 0.15)), ('#ffd34d', near([-0.19, 1.24, -0.14], 0.13)), ('#ffd34d', lambda V: 1 - step(0.1, 0.14, lay(V))), (rgb(DRESS) * 0.5, inside(hole, 0.03))), 1100, under=0.95, res=0.02)
    f.ring('body', [0, 1.19, 0.13], 0.235, 0.034, '#3fd0c0', rx=0.9)
    # thin legs in fallen stockings, and slippers with ears
    for k, g in KIDS:
        f.leg(k, (0.085, 0.07, 0.055), None, 1.0, SKIN, '#6a34b8', to=0.12, wide=0.03, rag=0.02)
        x = f.at('leg' + k)[0]
        fur = join(0.03, ell([x, 0.085, 0.1], [0.115, 0.085, 0.17]), ell([x, 0.1, -0.02], [0.095, 0.1, 0.1]))
        f.soft('shin' + k, above(lambda p, u=fur: u(p) - 0.008 * zig(p[:, 0] * 90) * step(0.03, 0.09, p[:, 1]), 0.004), paint('#ff86b8', ('#ffffff', near([x, 0.09, 0.25], 0.09)), ('#b8447a', low(0.015, 0.05))), 190, tag='limb', res=0.014)
        for e in (1, -1):
            f.rod('shin' + k, [[x + e * 0.045, 0.14, 0.12, 0.03], [x + e * 0.075, 0.22, 0.07, 0.036], [x + e * (0.1 if e == g else 0.15), 0.29 if e == g else 0.2, 0.0, 0.01]], '#ffb3d3')
            f.ball('shin' + k, [x + e * 0.045, 0.125, 0.235], 0.021, INK)
    # arms
    f.arm('L', (0.1, 0.066, 0.05), wrist=0.5, hand=0.11, skin=SKIN, sleeve='#a35bf0', to=0.78, fist=True, muscle=0.6)
    f.arm('R', (0.115, 0.08, 0.06), wrist=0.5, hand=0.13, skin=SKIN, sleeve='#a35bf0', to=0.72, fist=True, muscle=0.9)
    # the rolling pin: points up when she lifts it
    h, d = f.hold('R', 0.5, 0.13), A([0, -0.42, 0.907])
    pin = '#e8a04a'
    s = lambda t: h + d * t
    f.wheel('foreR', s(0), [[0.0, -0.15], [0.045, -0.13], [0.032, -0.09], [0.032, 0.09], [0.045, 0.12]], '#e23b4e', rx=2.004)
    f.wheel('foreR', s(0.36), [[0.0, -0.25], [0.085, -0.25], [0.112, -0.2], [0.112, 0.2], [0.085, 0.25], [0.0, 0.25]], paint(pin, ('#b86c2a', bands(0.0, 0.05, 0, 0)), ('#fff3df', near(s(0.42), 0.17))), rx=2.004)
    f.wheel('foreR', s(0.7), [[0.032, -0.1], [0.034, 0.02], [0.052, 0.07], [0.04, 0.11], [0.0, 0.125]], '#e23b4e', rx=2.004)
    # the handbag bites too
    b = f.hold('L', 0.5, 0.11)
    f.rod('foreL', [[b[0], 0.25, b[2] - 0.13, 0.016], [b[0], 0.35, b[2] - 0.1, 0.016], [b[0], b[1], b[2], 0.018], [b[0], 0.35, b[2] + 0.1, 0.016], [b[0], 0.25, b[2] + 0.13, 0.016]], '#ffc93c', 5)
    f.soft('foreL', slab([b[0], 0.155, b[2]], [0.055, 0.115, 0.14], [0.085, 0.19], 0.035), paint('#e2314a', ('#9c1a3c', low(0.05, 0.14)), ('#ff8294', near([b[0] + 0.08, 0.2, b[2]], 0.1))), 170, tag='limb')
    f.box('foreL', [b[0], 0.265, b[2]], [0.13, 0.035, 0.3], '#ffc93c')
    f.ball('foreL', [b[0], 0.3, b[2]], 0.034, '#ffe27a')
    # the head hangs low in front
    C, h = [0, 1.2, 0.58], 0.3
    face, U = f.head(C, h, SKIN, wide=0.9, jaw=(0.6, 0.4), jawh=0.44, chin=1.7, brow=0.9, cheek=1.3, gaunt=1.0, mouth=(-0.5, 0.48, 0.22), curl=0.12, nose='hook', ears=1.1, earup=0.2,
                     eyes=[[-0.39, 0.1, 0.8, 0.27], [0.39, 0.1, 0.8, 0.22]], teeth=[(-0.6, 0.1, -1, 2.0), (-0.1, 0.1, -1, 1.5), (0.55, 0.1, -1, 2.3), (-0.35, 0.1, 1, 2.0), (0.3, 0.1, 1, 1.7)])
    for g, r in ((-1, 0.3), (1, 0.26)):
        f.ring('head', U(g * 0.4, 0.1, 1.0), h * (r + 0.03), h * 0.06, '#ffc93c', rx=math.pi / 2)
        f.rod('head', [[*U(g * 0.72, 0.12, 0.96), 0.012], [*U(g * 1.0, 0.14, 0.2), 0.012]], '#ffc93c', 4)
    f.rod('head', [[*U(-0.1, 0.13, 1.04), 0.014], [*U(0.13, 0.13, 1.04), 0.014]], '#ffc93c', 4)
    hair = lambda p: smax(grow(ell(U(0, 0.2, -0.12), [h * 0.99, h * 0.9, h * 1.02]), 0.03)(p) - 0.03 * crease((p[:, 0] - 0.25 * (p[:, 2] - C[2])) * 42), U(0, 0.62, 0)[1] + 0.03 * zig(p[:, 0] * 48) + (p[:, 2] - U(0, 0, 0.35)[2]) * 0.75 - p[:, 1], 0.012)
    f.soft('head', hair, paint(HAIR, ('#b9a3ea', blots(2, 13, 0.8)), ('#a48fe0', low(U(0, 0.2, 0)[1], U(0, 0.6, 0)[1]))), 330)
    bun = lambda p: ell(U(0.05, 1.12, -0.42), [h * 0.5, h * 0.42, h * 0.5])(p) - 0.016 * crease((p[:, 1] + p[:, 0] * 0.6) * 75)
    f.soft('head', bun, paint(HAIR, ('#b9a3ea', blots(7, 20, 0.7))), 170)
    for g, c in ((1, '#3fd0c0'), (-1, '#ff8a2e')):  # knitting needles
        a, b = U(-g * 0.55, 0.95, -0.35), U(g * 1.0, 1.62, -0.5)
        f.rod('head', [[*a, 0.006], [*b, 0.015]], c, 5)
        f.ball('head', b, 0.03, c)
    f.tufts('head', U(0.62, 0.5, 0.2), HAIR, 2, 0.15, 0.045, 1, (1.2, -0.9, 0.2), 2)
    f.tufts('head', U(-0.62, 0.5, 0.2), HAIR, 2, 0.17, 0.045, 1, (-1.2, -0.9, 0.2), 5)
    return f
