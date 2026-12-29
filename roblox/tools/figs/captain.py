# Captain Soggy: a rotten barrel of a man, back from the bottom of the sea. A reef has eaten one shoulder, his right arm IS the anchor, and a fish lives in his belly.
from figs._h import *

SKIN, COAT, GOLD, CORAL, WEED, IRON = '#35c9bd', '#2f56c8', '#ffc93c', '#ff6b4a', '#6fbf3a', '#a5bbdc'


def make():
    f = Fig('captain', 8200, seed=6)
    f.bones(hip=0.72, knee=0.38, legx=0.23, chest=1.34, neck=(1.46, 0.26), armx=[0.62, 0.66], elbow=[0.92, 0.94], armz=0.08, jaw=(1.58, 0.44))
    # a barrel, soaked through
    trunk = loft([[0.5, 0, 0.3, 0.26], [0.66, 0.03, 0.44, 0.38], [0.88, 0.06, 0.51, 0.45], [1.12, 0.03, 0.5, 0.41], [1.34, -0.02, 0.48, 0.33], [1.56, -0.02, 0.28, 0.22]], box=2.4)
    trunk = join(0.1, trunk, ell([-0.34, 1.42, -0.04], [0.26, 0.2, 0.24]))
    shirt = paint('#fff1dc', ('#e2483d', bands(0.56, 0.085)))
    f.soft('body', trunk, shirt, 420)
    coat = folds(grow(trunk, 0.035), 0.03, 7, 4, 0.55, 1.1)
    tails = folds(loft([[0.3, -0.06, 0.53, 0.42], [0.6, -0.02, 0.47, 0.4], [0.8, 0.02, 0.5, 0.42]], box=2.4), 0.05, 7, 4, 0.3, 0.8)
    coat = join(0.05, coat, tails)
    front = lambda p: np.maximum(np.abs(p[:, 0] + 0.02) - 0.2 - 0.32 * np.clip(1.05 - p[:, 1], 0, 0.42) - 0.015 * zig(p[:, 1] * 30), 0.02 - p[:, 2])
    hem = lambda V: 1 - step(0.03, 0.055, front(V))
    f.soft('body', cut(torn(coat, 0.3, 0.2, 7, 3), front, 0.012), paint(COAT, (rgb(COAT) * 0.68, blots(3, 8)), (rgb(COAT) * 0.55, low(0.35, 0.7)), ('#8fb4ff', hem), ('#1f3a94', lambda V: 0.9 * (np.abs(V[:, 0] + 0.03) < 0.035 + 0.12 * np.clip(0.75 - V[:, 1], 0, 1)) * (V[:, 2] < 0)), (WEED, lambda V: 0.8 * blots(8, 6, 1.0)(V) * (1 - step(0.4, 0.9, V[:, 1])))), 860, under=0.7)
    f.ring('body', [0, 0.72, 0.03], 0.475, 0.05, '#8a4a2a', sc=(1.0, 1, 0.9))
    f.rod('body', [[*(A([x, 0.98 + 0.02 * abs(x), -A(surface(lambda p: coat(p * [1, 1, -1]), [x, 0.98, 0.3], 0.0))[2]])), 0.045] for x in (-0.4, -0.2, 0.0, 0.2, 0.4)], GOLD)  # the belt of his coat
    for x in (-0.26, 0.26):
        f.ball('body', [x, 0.98, -surface(lambda p: coat(p * [1, 1, -1]), [x, 0.98, 0.3], 0.03)[2]], 0.055, '#fff3b0', (1, 1, 0.6))
    for g, y in ((-1, 1.24), (-1, 1.06), (-1, 0.88), (1, 1.02), (1, 0.84)):
        x = g * (0.29 + 0.32 * max(0, 1.05 - y))
        f.ball('body', surface(coat, [x, y, 0.2], 0.012), 0.045, GOLD, (1, 1, 0.6))
    # a porthole in his belly, with somebody at home
    c = A(surface(trunk, [0.0, 0.93, 0.3], 0.0))
    n = [0, 0.1, 1]
    dial(f, 'body', c - A([0, 0, 0.03]), n, [[0.23, 0.0], [0.23, 0.05], [0.12, 0.085], [0, 0.1]], paint('#7ff4ff', ('#1f8fd8', lambda V: 1 - step(0.82, 1.0, V[:, 1]))))
    hoop(f, 'body', c + A([0, 0, 0.02]), n, 0.235, 0.05, GOLD)
    for i in range(6):
        a = i * math.pi / 3 + 0.5
        f.ball('body', c + A([math.sin(a) * 0.235, math.cos(a) * 0.235, 0.05]), 0.034, '#c98a1e')
    f.ball('body', c + A([-0.02, 0.0, 0.07]), 0.085, '#ff8a1f', (1.15, 0.8, 0.55))
    f.spike('body', c + A([0.03, 0.0, 0.08]), c + A([0.17, 0.07, 0.06]), 0.05, '#ff8a1f')
    f.spike('body', c + A([0.03, 0.0, 0.08]), c + A([0.17, -0.07, 0.06]), 0.05, '#ff8a1f')
    f.ball('body', c + A([-0.06, 0.02, 0.11]), 0.026, INK)
    # the reef on his left shoulder
    reef = join(0.06, ell([0.52, 1.52, -0.06], [0.33, 0.27, 0.31]), ell([0.7, 1.4, 0.08], [0.2, 0.2, 0.2]), ell([0.4, 1.72, -0.16], [0.2, 0.17, 0.2]), ell([0.42, 1.2, -0.3], [0.22, 0.3, 0.16]))
    reef_ = lambda p: reef(p) - 0.03 * np.sin(p[:, 0] * 26) * np.sin(p[:, 1] * 24 + 1) * np.sin(p[:, 2] * 25 + 2)
    f.soft('body', reef_, paint('#b8579e', ('#7a3b8c', blots(3, 12, 0.9)), ('#ff9ac0', high(1.6, 1.85))), 460)
    for pts in ([[0.55, 1.68, -0.15, 0.085], [0.62, 1.95, -0.2, 0.075], [0.56, 2.2, -0.26, 0.06], [0.64, 2.42, -0.28, 0.03]], [[0.62, 1.93, -0.2, 0.065], [0.78, 2.08, -0.2, 0.055], [0.82, 2.28, -0.18, 0.028]], [[0.57, 2.12, -0.25, 0.05], [0.44, 2.26, -0.28, 0.045], [0.42, 2.4, -0.26, 0.025]],
                [[0.76, 1.54, -0.05, 0.075], [0.92, 1.72, -0.05, 0.065], [0.98, 1.92, -0.08, 0.03]], [[0.92, 1.7, -0.05, 0.05], [1.05, 1.76, 0.0, 0.03]]):
        f.rod('body', pts, paint(CORAL, ('#ffd9a0', high(pts[-1][1] - 0.1, pts[-1][1] + 0.03))))
    for x, y, z, r in ((0.5, 1.74, 0.16, 0.1), (0.72, 1.56, 0.2, 0.085), (0.34, 1.6, 0.2, 0.07), (0.6, 1.42, 0.27, 0.06)):
        d = A([x - 0.5, y - 1.45, z + 0.06])
        barnacle(f, 'body', [x, y, z], d, r)
    flat(f, 'body', star5(0.15, 0.42), 0.05, [0.32, 1.24, 0.385], [0.35, 0.2, 1], '#ffd84a', 0.3)
    # an epaulette on the other one
    f.soft('body', join(0.03, ell([-0.62, 1.52, 0.06], [0.24, 0.08, 0.22], spin(0, 0, 0.3)), *[cone([-0.66 + math.sin(a) * 0.18, 1.5 + math.cos(a) * 0, 0.06 + math.cos(a) * 0.2], [-0.72 + math.sin(a) * 0.23, 1.32, 0.06 + math.cos(a) * 0.26], 0.05, 0.03) for a in (-2.6, -2.0, -1.4, -0.8, -0.2, 0.4)]), paint(GOLD, ('#c98a1e', low(1.32, 1.45))), 260)
    # one leg, one table leg
    f.leg('L', (0.18, 0.15, 0.12), 'boot', 1.35, SKIN, '#e9e2f2', to=0.3, shoe='#5a3c6e', wide=0.03)
    x = -0.23
    f.soft('legR', wrinkles(cone([x, 0.74, 0], [x, 0.38, 0], 0.18, 0.15), 0.016, 55), paint('#e9e2f2', (rgb('#e9e2f2') * 0.72, blots(3, 12))), 150, tag='limb', calm=([x, 0.38, 0], 0.24))
    f.soft('shinR', torn(join(0.02, ell([x, 0.38, 0], 0.165), cone([x, 0.36, 0], [x, 0.24, 0], 0.16, 0.19)), 0.27, 0.07, 6, 2, (x, 0)), paint('#e9e2f2', (rgb('#e9e2f2') * 0.65, low(0.28, 0.36))), 150, tag='limb', under=0.31, calm=([x, 0.38, 0], 0.24))
    f.wheel('shinR', [x, 0, 0], [[0.08, 0.0], [0.1, 0.03], [0.075, 0.09], [0.095, 0.13], [0.065, 0.17], [0.13, 0.27], [0.12, 0.34]], paint('#c07a3e', ('#7a4a2c', bands(0.0, 0.045))))
    f.ring('shinR', [x, 0.05, 0], 0.095, 0.022, GOLD)
    # the left arm: still a man
    f.arm('L', (0.17, 0.13, 0.1), wrist=0.58, hand=0.2, skin=SKIN, sleeve=COAT, to=0.76, rag=0.06, muscle=1.0, claws=0.9)
    # the right arm: an anchor
    ax, _, az = f.at('foreR')
    f.soft('armR', wrinkles(join(0.04, ell([-0.68, 1.34, az], [0.23, 0.22, 0.22]), cone([-0.68, 1.3, az], [ax, 0.96, az], 0.2, 0.17)), 0.018, 50), paint(COAT, (rgb(COAT) * 0.7, blots(4, 11))), 260, tag='limb', calm=([ax, 0.94, az], 0.3))
    Q = spin(0, 0.62)
    P = lambda x_, y: A([ax, 0, az + 0.02]) + Q @ A([x_, y, 0])
    f.soft('foreR', join(0.05, ell([ax, 0.94, az], 0.175), cone([ax, 0.92, az], [ax, 0.66, az + 0.01], 0.17, 0.14), *[cone([ax, 0.76, az], [ax + math.sin(a) * 0.12, 0.5, az + math.cos(a) * 0.12], 0.07, 0.025) for a in (0.3, 1.9, 3.4, 5.0)]), skinned(SKIN, 9), 330, tag='limb', calm=([ax, 0.94, az], 0.3))
    arc = path([[*P(math.sin(t) * 0.4, 0.545 - math.cos(t) * 0.4), 0.1 - 0.022 * abs(t)] for t in np.linspace(-1.35, 1.35, 9)])
    flukes = [cone(P(g * 0.44, 0.47), P(g * 0.25, 0.58), 0.12, 0.02) for g in (1, -1)] + [cone(P(g * 0.38, 0.42), P(g * 0.5, 0.7), 0.11, 0.015) for g in (1, -1)]
    f.soft('foreR', join(0.04, path([[*P(0, 0.8), 0.085], [*P(0, 0.16), 0.1]]), arc, *flukes), paint(IRON, (rgb(IRON) * 0.68, blots(5, 10)), ('#c8693a', blots(9, 9, 0.75)), ('#d5e2f2', lambda V: 0.7 * low(0.1, 0.2)(V))), 640, res=0.02)
    f.rod('foreR', [[*P(-0.27, 0.72), 0.045], [*P(0.27, 0.72), 0.045]], IRON)
    for g in (1, -1):
        f.ball('foreR', P(g * 0.28, 0.72), 0.07, IRON)
    f.rod('foreR', [[ax + math.sin(t) * 0.12, 0.6 - t * 0.017, az + 0.02 + math.cos(t) * 0.12, 0.03] for t in np.linspace(0, 11, 16)], '#f0c070')
    barnacle(f, 'foreR', P(0.0, 0.34) + A([-0.06, 0, 0.04]), [-0.8, 0.2, 0.6], 0.065)
    barnacle(f, 'armR', [-0.86, 1.4, 0.16], [-0.8, 0.4, 0.7], 0.075)
    # the head
    C, h = [0, 1.76, 0.46], 0.36
    face, U = f.head(C, h, SKIN, wide=0.95, top=0.74, jaw=(0.86, 0.72), jawy=-0.42, jawh=0.46, out=0.32, chin=1.2, brow=1.2, gaunt=0, mouth=(-0.5, 0.62, 0.21), curl=-0.12, teeth='pegs', tooth_=1.1, nose='hook', ears=0.8, split=True,
                     eyes=[[-0.4, 0.1, 0.8, 0.2], [0.38, 0.1, 0.78, 0.31]], eye='#fff27a')
    # weed for a beard: thick locks that swing with the jaw
    L = lambda x, y, z, l, b, r: path([[*U(x, y, z), r * h], [*U(x * 1.1 + b * 0.5, y - l * 0.4, z + 0.1), r * h], [*U(x * 1.15 - b * 0.4, y - l * 0.75, z + 0.04), r * h * 0.75], [*U(x * 1.2 + b, y - l, z + 0.14), r * h * 0.12]])
    beard = join(0.02, *[L(*q) for q in ((0, -0.95, 0.86, 1.0, 0.1, 0.23), (-0.38, -0.88, 0.76, 1.1, -0.12, 0.22), (0.4, -0.88, 0.76, 1.2, 0.14, 0.22), (-0.76, -0.55, 0.42, 1.25, -0.12, 0.2), (0.78, -0.55, 0.42, 1.3, 0.1, 0.2))])
    f.soft('jaw', beard, paint(WEED, ('#2f8a4a', blots(4, 16, 0.9)), ('#d8ea5a', lambda V: 0.8 * (1 - step(1.1, 1.3, V[:, 1])))), 420, res=0.016)
    # the cap: tilted back, with his badge
    R = spin(-0.52, 0, -0.12)
    H = U(0.02, 0.5, -0.24)
    W = lambda x, y, z: H + R @ A([x, y, z])
    dial(f, 'head', H, R @ A([0, 1.0, 0]), [[0.325, -0.05], [0.33, 0.09]], '#25357a')
    dial(f, 'head', W(0, 0.09, 0), R @ A([0, 1.0, 0]), [[0.335, 0.0], [0.42, 0.08], [0.39, 0.14], [0.2, 0.17], [0, 0.17]], paint('#fff8ea', (WEED, blots(2, 7, 0.8))))
    hoop(f, 'head', W(0, 0.075, 0), R @ A([0, 1.0, 0]), 0.335, 0.032, GOLD)
    f.soft('head', slab(W(0, -0.02, 0.33), [0.2, 0.022, 0.11], [0.22, 0.13], 0.02, R @ spin(0.35)), '#25357a', 90, res=0.015)
    flat(f, 'head', star5(0.12, 0.45), 0.045, W(0, 0.07, 0.335), R @ A([0, 0.35, 1.0]), GOLD)
    # the gull that lives there
    G = W(-0.05, 0.22, -0.1)
    f.soft('head', join(0.04, ell(G + [0, 0.13, -0.02], [0.135, 0.12, 0.19], spin(-0.25)), cone(G + [0, 0.2, 0.09], G + [0.02, 0.33, 0.14], 0.075, 0.07), ell(G + [0.02, 0.35, 0.15], 0.095), cone(G + [0, 0.14, -0.14], G + [0, 0.17, -0.34], 0.08, 0.03)), paint('#ffffff', ('#9fb0c4', lambda V: step(-0.1, -0.02, G[2] - V[:, 2]) * 0.0)), 260, res=0.016)
    for g in (1, -1):
        f.ball('head', G + A([g * 0.115, 0.15, -0.07]), 0.16, '#8ea2bd', (0.25, 0.5, 1.0))
        f.ball('head', G + A([0.02 + g * 0.07, 0.38, 0.215]), 0.026, INK)
        f.rod('head', [[*(G + A([g * 0.05, 0.05, 0])), 0.016], [*(G + A([g * 0.06, -0.04, 0.02])), 0.02]], '#ff8a1f')
    f.spike('head', G + A([0.02, 0.35, 0.21]), G + A([0.02, 0.31, 0.38]), 0.045, '#ff9a2f')
    return f
