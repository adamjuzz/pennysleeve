# The skater: broad shoulders on a wasp waist, bent low, long arms with pads, a helmet with a fin, a board on the back.
from figs._a import *

SKIN, SHIRT, PANTS = '#ff7fae', '#27c0c9', '#5b3fb0'


def make():
    f = Fig('runner2', 5000, seed=4)
    f.bones(hip=0.7, knee=0.38, legx=0.15, chest=1.2, neck=(1.28, 0.36), armx=0.4, elbow=(0.86, 0.84), armz=0.24)
    trunk = loft([[0.58, 0, 0.15, 0.12], [0.7, 0, 0.18, 0.135], [0.84, 0.03, 0.17, 0.13], [1.04, 0.14, 0.29, 0.19], [1.2, 0.2, 0.33, 0.19], [1.34, 0.23, 0.17, 0.13]], box=2.7)
    trunk = join(0.08, trunk, ell([0, 1.18, 0.06], [0.26, 0.16, 0.15]))
    chest = ribs(trunk, 0.8, 1.1)
    shirt = folds(grow(trunk, 0.022), 0.018, 8, 2, 0.75, 1.1)
    hole = rip(-1.0, 0.98, 0.5, 0.11, 2, (0, 0.08))
    f.soft('body', pit(torn(shirt, 0.68, 0.14, 6, 4), hole, chest), paint(SHIRT, (rgb(SHIRT) * 0.7, blots(4, 9)), (rgb(SHIRT) * 0.6, low(0.72, 0.9)), (rgb(SHIRT) * 0.35, inside(hole, 0.03))), 620, under=0.75)
    f.soft('body', chest, paint('#5a1f4a', (BONE, lambda V: step(0.3, 0.75, chest.bone(V)))), 220)
    f.soft('body', loft([[0.52, 0, 0.13, 0.11], [0.62, 0, 0.18, 0.14], [0.74, 0, 0.19, 0.145]]), PANTS, 100)
    f.soft('body', cone([0, 1.24, 0.24], [0, 1.32, 0.42], 0.11, 0.1), skinned(rgb(SKIN) * 0.85), 80)
    # the board: slung across the back, with fat wheels
    c, turn = A([0.0, 1.06, -0.2]), dict(rx=0.42, rz=-0.62)
    R = spin(**turn)
    def deck(p):
        q = p - c
        bend_ = 0.75 * np.maximum(0, np.abs(q[:, 1]) - 0.3) ** 1.4
        r = np.hypot(q[:, 0], np.maximum(0, np.abs(q[:, 1]) - 0.34))
        return smax(r - 0.135, np.abs(q[:, 2] + bend_) - 0.022, 0.012) * 0.8
    f.soft('body', turned(deck, c, **turn), paint('#ff7a1f', ('#ffd52e', lambda V: (np.abs(((V - c) @ R)[:, 1]) < 0.1).astype(float))), 190, res=0.016)
    for y in (0.27, -0.27):
        for x in (0.11, -0.11):
            p = c + R @ A([x, y, -0.075])
            f.wheel('body', p - R @ A([0.035, 0, 0]), [[0.02, -0.005], [0.06, 0], [0.06, 0.07], [0.02, 0.075]], '#ffffff', D0=0.7, **dict(rz=-0.62 - math.pi / 2, rx=0.0))
    P = [behind(shirt, [0.24, 1.2, 0], 0.01), [0.2, 1.36, 0.16], surface(shirt, [0.12, 1.2, 0.6], 0.012), surface(shirt, [-0.05, 1.0, 0.6], 0.012), surface(shirt, [-0.16, 0.82, 0.6], 0.012)]
    f.rod('body', [[*p, 0.026] for p in P], '#3a2a5e', 4)
    for k, g in KIDS:
        f.leg(k, (0.125, 0.085, 0.06), 'boot', 1.15, SKIN, PANTS, to=0.24, shoe='#ffd52e', sole='#ffffff', wide=0.03, rag=0.07, toes=0.15)
        x, y, _ = f.at('shin' + k)
        f.soft('shin' + k, join(0.012, ell([x, y - 0.01, 0.085], [0.088, 0.1, 0.055]), ell([x, y - 0.0, 0.12], [0.052, 0.062, 0.045])), paint('#3a2a5e', ('#ffffff', near([x, y, 0.17], 0.06, 0.3))), 90, res=0.014)
    f.arm('L', (0.12, 0.08, 0.064), wrist=0.5, hand=0.155, skin=SKIN, sleeve=SHIRT, to=0.98, flare=1.3, claws=1.1)
    f.arm('R', (0.12, 0.08, 0.064), wrist=0.5, hand=0.155, skin=SKIN, sleeve=SHIRT, to=0.94, flare=1.3, claws=1.1, bone=True)
    for k, g in KIDS:  # elbow pads
        x, y, z = f.at('fore' + k)
        f.soft('fore' + k, join(0.012, ell([x + g * 0.01, y - 0.02, z - 0.06], [0.085, 0.095, 0.055]), ell([x + g * 0.01, y - 0.02, z - 0.1], [0.05, 0.06, 0.04])), '#3a2a5e', 70, res=0.014)
    C, h = [0, 1.4, 0.56], 0.31
    face, U = f.head(C, h, SKIN, wide=0.96, top=0.78, jaw=(0.78, 0.6), jawh=0.44, mouth=(-0.48, 0.62, 0.2), curl=0.22, nose='hole', teeth='saw', ears=0.8, earup=0.2, brow=1.3, gaunt=0.3,
                     eyes=[[-0.4, 0.08, 0.78, 0.22], [0.4, 0.08, 0.78, 0.26]], pupil='#3a2ac9')
    shell = ell(U(0, 0.32, -0.16), [h * 1.06, h * 0.82, h * 1.12])
    at = U(0, 0.36, 0)
    helmet = lambda p: smax(shell(p), at[1] + 0.4 * np.maximum(0, -(p[:, 2] - at[2])) * -1 + 0.3 * np.maximum(0, p[:, 2] - at[2]) - p[:, 1], 0.015)
    dents = cut(helmet, ell(U(0.75, 1.0, 0.1), h * 0.32), 0.02)
    f.soft('head', dents, paint('#ffd52e', ('#e89a1a', blots(3, 13))), 330, res=0.016)
    fin = lambda p: np.maximum(np.abs(p[:, 0]) - 0.03 - 0.02 * (p[:, 1] < at[1]), np.maximum(grow(shell, 0.115)(p) + 0.03 * zig(np.arctan2(p[:, 1] - at[1], p[:, 2] - at[2]) * 9), U(0, 0.75, 0)[1] - p[:, 1]))
    f.soft('head', fin, '#ff3d3d', 170, res=0.014)
    f.soft('head', turned(layer(shell, 0.02, at[1] - 0.005, at[1] + 0.05), at, -0.15), '#ffffff', 130, res=0.014)
    return f
