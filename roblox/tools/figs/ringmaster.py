# The Ringmaster: as tall as a lamp post and as straight as a question mark. He walks on stilts and hides behind his moustache.
from figs._figs_g import *

SKIN, COAT, GOLD, PLUM, CREAM = '#3fd9b4', '#e0264f', '#ffc930', '#7b2fd6', '#fff3dc'


def make():
    f = Fig('ringmaster', 8200, seed=9)
    f.bones(hip=1.04, knee=0.56, legx=0.17, chest=1.74, neck=(1.86, 0.2), armx=(0.38, 0.38), elbow=(1.2, 1.2), armz=0.04, jaw=(2.0, 0.42))
    # crooked: everything above the hips swings to one side and back again
    sway = lambda y: 0.09 * np.sin((np.clip(y, 0.9, 2.0) - 1.0) * 3.6)
    crook = lambda q: lambda p: q(p - np.stack([sway(p[:, 1]), 0 * p[:, 1], 0 * p[:, 1]], 1))
    trunk = loft([[0.94, -0.03, 0.15, 0.13], [1.08, 0.0, 0.2, 0.17], [1.24, 0.05, 0.19, 0.19], [1.4, 0.02, 0.17, 0.15], [1.6, -0.03, 0.27, 0.19], [1.78, -0.02, 0.29, 0.19], [1.92, 0.04, 0.12, 0.12]], box=2.5)
    trunk = join(0.08, trunk, ell([0, 1.7, -0.14], [0.22, 0.2, 0.14]))
    shirt = crook(trunk)
    f.soft('body', shirt, paint('#ffdc5e', ('#ff9a2c', low(0.95, 1.12))), 420)
    for y in (1.14, 1.27, 1.4):
        f.ball('body', surface(shirt, [sway(y), y, 0.3], 0.01), 0.032, COAT, (1, 1, 0.7))
    # the coat: open in front, two tails behind
    open_ = lambda p: np.where(p[:, 2] > 0, 0.05 + 0.2 * np.abs(p[:, 1] - 1.42) + 0.0 * p[:, 0] - np.abs(p[:, 0]), -1.0)
    cloth = lambda p: smax(smax(folds(grow(trunk, 0.034), 0.014, 7, 2, 1.0, 1.6)(p), open_(p), 0.012), 1.17 - p[:, 1] + 0.7 * np.clip(0.02 - p[:, 2], 0, 0.1), 0.012)
    f.soft('body', crook(lambda p: np.maximum(cloth(p), -trunk(p) - 0.008)), paint(COAT, (rgb(COAT) * 0.66, blots(3, 9))), 640, under=1.2)
    coat = crook(grow(trunk, 0.036))
    for g in (1, -1):  # braid along the opening
        f.rod('body', [[*surface(coat, [float(sway(A([y]))[0]) + g * (0.055 + 0.2 * abs(y - 1.42)), y, 0.3], 0.0), 0.024] for y in (1.19, 1.3, 1.42, 1.56, 1.7)], CREAM, 5)
    for g in (1, -1):
        def cloth_(out, n=9, m=7):
            P = []
            for i in range(m):
                u = i / (m - 1)
                w = 0.13 + 0.1 * math.sin(u * 2.5)
                row = []
                for t in np.linspace(-1, 1, n):
                    low_ = 0.28 + g * 0.05 + 0.26 * abs(t - g * 0.35)  # a swallow's tail
                    y = 1.38 + (low_ - 1.38) * u
                    v = (1.38 - y) / 1.1
                    fold = 0.028 * math.cos(t * 7.5) * (0.3 + v)
                    row.append([g * (0.115 + 0.2 * v) + t * w, y, -0.15 - 0.4 * v ** 1.3 + 0.13 * v ** 5 + fold - 0.05 * (1 - t * t) - out])
                P.append(row)
            return A(P)
        a, b = cloth_(0.022), cloth_(-0.004)
        put(f, 'body', grid(a, lambda V: np.tile([0, 0.1, -1.0], (len(V), 1)), False), col=listed([COAT] * 5 + [rgb(COAT) * 0.9, GOLD], 9))
        put(f, 'body', grid(b, lambda V: np.tile([0, -0.1, 1.0], (len(V), 1)), False), col=PLUM)
        f.ball('body', [g * 0.1 + sway(1.3), 1.31, -0.22], 0.045, GOLD)
    # neck, a stiff collar and a bow tie that is far too big
    sx = float(sway(A([1.86]))[0])
    f.soft('body', path([[sx, 1.8, 0.0, 0.085], [sx * 0.6, 1.98, 0.12, 0.075], [0, 2.08, 0.26, 0.08]]), paint(skinned(SKIN, 2), (rgb(SKIN) * 0.6, lambda V: 0.8 * crease(V[:, 1] * 90) ** 3)), 120)
    f.wheel('body', [sx, 1.83, 0.03], [[0.17, 0.0], [0.13, 0.07], [0.19, 0.2]], CREAM, rx=0.35)
    for g in (1, -1):
        bow = [[0, -0.045], [g * 0.1, -0.11], [g * 0.25, -0.13], [g * 0.22, 0.0], [g * 0.25, 0.14], [g * 0.1, 0.1], [0, 0.045]]
        plate(f, 'body', bow, 0.09, PLUM, [sx, 1.79, 0.25], spin(-0.2, g * 0.35, 0.12), 0.02)
    f.ball('body', [sx, 1.79, 0.28], 0.058, GOLD)
    # legs: striped trousers, slippers with a curl, and stilts under them
    for k, g in KIDS:
        (x, hip, _), knee = f.at('leg' + k), 0.56
        pleats(f, 'leg' + k, x, 0.0, [[hip + 0.05, 0.09, -0.01], [hip - 0.03, 0.125, 0.0], [0.86, 0.118, 0.015], [0.74, 0.125, 0.0], [knee + 0.1, 0.165, 0.0], [knee + 0.06, 0.15, 0.0]], (CREAM, PLUM), 6)
        shoe = join(0.02, ell([x, 0.56, 0.03], [0.085, 0.075, 0.12]), path([[x, 0.55, 0.05, 0.075], [x, 0.54, 0.2, 0.06], [x, 0.57, 0.31, 0.04], [x, 0.65, 0.34, 0.022], [x, 0.68, 0.29, 0.012]]), cone([x, 0.54, 0], [x, 0.7, 0], 0.065, 0.06))
        f.soft('shin' + k, above(shoe, 0.5), paint(PLUM, ('#a65cff', high(0.55, 0.62))), 200, res=0.014, tag='limb')
        f.ball('shin' + k, [x, 0.695, 0.28], 0.036, GOLD)
        f.box('shin' + k, [x, 0.485, 0.07], [0.19, 0.05, 0.34], GOLD)
        f.wheel('shin' + k, [x, 0.0, 0.0], [[0.0, 0.0], [0.1, 0.0], [0.105, 0.05], [0.06, 0.1], [0.0, 0.11]], '#4a2f6e')
        pole = [[0.052, 0.07 + i * 0.1] for i in range(5)]
        for i in range(4):
            f.wheel('shin' + k, [x, 0.0, 0.0], [[0.054, pole[i][1]], [0.054, pole[i + 1][1]]], (COAT, CREAM)[i % 2])
        f.rod('shin' + k, [[x, 0.24, 0.02, 0.026], [x, 0.36, 0.08, 0.026], [x, 0.47, 0.19, 0.026]], GOLD)
    # arms like a spider
    for k, g in KIDS:
        f.arm(k, (0.095, 0.075, 0.055), wrist=0.68, hand=0.155, skin=SKIN, sleeve=COAT, to=0.86, flare=1.5, rag=0.03, muscle=0.5, glove=CREAM, fist=k == 'R', claws=0.9)
        x, y, z = f.at('arm' + k)
        puff = lambda p, x=x, y=y, z=z, g=g: ell([x + g * 0.05, y + 0.02, z], [0.19, 0.17, 0.18])(p) - 0.022 * crease(np.arctan2(p[:, 2] - z, p[:, 0] - x - g * 0.05) * 9)
        f.soft('arm' + k, puff, paint(COAT, (rgb(COAT) * 0.6, lambda V, x=x, z=z, g=g: 1 - crease(np.arctan2(V[:, 2] - z, V[:, 0] - x - g * 0.05) * 9))), 230, tag='limb')
        f.wheel('arm' + k, [x + g * 0.05, y + 0.12, z], [[0.225, -0.06], [0.24, 0.0], [0.17, 0.1], [0.0, 0.13]], GOLD, rz=-g * 0.25)
        for i in range(5):
            t = (i - 2) * 0.62
            a = A([x + g * (0.05 + 0.185 * math.cos(t)), y + 0.07 - 0.05 * math.cos(t), z + 0.19 * math.sin(t)])
            f.rod('arm' + k, [[*a, 0.028], [*(a + A([g * 0.035 * math.cos(t), -0.12, 0.03 * math.sin(t)])), 0.034]], '#ff9f1c', 5)
        ex = f.at('fore' + k)[0]
        f.ring('fore' + k, [ex, 0.875, z], 0.107, 0.024, GOLD)
    # the baton
    H = f.hold('R', 0.68, 0.155)
    for i, (a, b) in enumerate(((-0.3, -0.12), (-0.12, 0.12), (0.12, 0.3), (0.3, 0.48), (0.48, 0.66))):
        f.rod('foreR', [[H[0], H[1], H[2] + a, 0.036], [H[0], H[1], H[2] + b, 0.036]], (CREAM, PLUM)[i % 2], 7)
    f.ball('foreR', H + [0, 0, -0.32], 0.06, GOLD)
    put(f, 'foreR', lambda D: gem(0.29, 0.1), H + [0, 0, 0.88], spin(math.pi / 2, 0, 0) @ spin(0, 0, math.pi), GOLD)
    put(f, 'foreR', lambda D: gem(0.14, 0.12), H + [0, 0, 0.88], spin(math.pi / 2, 0, 0) @ spin(0, 0, math.pi), CREAM)
    # the head: long and narrow, a chin like a shoehorn
    C, h = [0, 2.17, 0.42], 0.315
    face, U = f.head(C, h, SKIN, wide=0.82, top=0.8, jaw=(0.66, 0.42), jawy=-0.56, jawh=0.66, out=0.26, chin=2.0, brow=1.3, cheek=1.6, gaunt=0, mouth=(-0.62, 0.52, 0.24), curl=0.3, teeth='pegs', tooth_=1.05, nose='long', ears=0.9, earup=0.7, split=True,
                     eye='#fff04a', pupil='#7b2fd6', eyes=[[-0.36, 0.12, 0.84, 0.34], [0.36, 0.12, 0.84, 0.26]])
    for g in (1, -1):  # two curls that nobody dares to touch
        pts = [[0.04, -0.3, 1.12, 0.13], [0.42, -0.46, 1.1, 0.19], [0.9, -0.42, 1.0, 0.16], [1.28, -0.12, 0.92, 0.13], [1.28, 0.24, 0.9, 0.105], [0.98, 0.34, 0.92, 0.08], [0.86, 0.12, 0.94, 0.05]]
        f.rod('head', [[*U(g * x, y, z), r * h] for x, y, z, r in pts], '#3b1d63', 7)
        f.ball('head', U(g * 0.88, 0.1, 0.92), h * 0.1, GOLD)
    # the hat: three storeys, and each one leans another way
    R0 = spin(-0.34, 0, -0.12)
    top = U(-0.02, 0.6, -0.12)
    rows = [[0.0, 0.0, 0.0, 0.215], [0.0, 0.13, 0.0, 0.222], [0.03, 0.3, -0.01, 0.235, 0.1, 0.05], [0.08, 0.47, -0.01, 0.255, 0.0, 0.0], [0.09, 0.62, 0.02, 0.285, -0.15, 0.1], [0.05, 0.76, 0.04, 0.32, -0.3, 0.15], [-0.01, 0.89, 0.06, 0.36, -0.36, 0.2]]
    tower(f, 'head', rows, [GOLD, PLUM, CREAM, PLUM, CREAM, PLUM], 16, top, R0, close='#a04cff')
    rim = lambda p: (lambda q: smax(np.hypot(q[:, 0], q[:, 2]) - 0.36, np.abs(q[:, 1] - 0.0 - 1.5 * q[:, 0] ** 2 * step(0.08, 0.34, np.abs(q[:, 0]))) - 0.022, 0.01))((p - top) @ R0)
    f.soft('head', rim, '#5a24b0', 260, res=0.016)
    put(f, 'head', lambda D: gem(0.12, 0.045), top + R0 @ A([0.05, 0.09, 0.25]), R0, COAT)
    f.rod('head', [[*(top + R0 @ A([-0.22, 0.1, 0.05])), 0.02], [*(top + R0 @ A([-0.36, 0.4, 0.0])), 0.05], [*(top + R0 @ A([-0.5, 0.62, -0.08])), 0.045], [*(top + R0 @ A([-0.62, 0.66, -0.12])), 0.008]], '#2fd4ff', 6)
    return f
