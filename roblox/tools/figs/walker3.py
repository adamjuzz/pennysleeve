# The farmer: a beanpole bent double under his own height, a long beard, a crooked tall hat and a pitchfork.
from figs._a import *

SKIN, SHIRT, DENIM = '#ffa347', '#fff0cf', '#2f6fae'


def make():
    f = Fig('walker3', 5000, seed=5)
    f.bones(hip=0.85, knee=0.45, legx=0.13, chest=1.42, neck=(1.52, 0.42), armx=0.3, elbow=(1.0, 1.02), armz=0.3)
    trunk = loft([[0.74, 0, 0.14, 0.11], [0.86, 0, 0.18, 0.14], [1.04, 0.0, 0.155, 0.125], [1.22, 0.07, 0.19, 0.15], [1.4, 0.2, 0.235, 0.18], [1.54, 0.33, 0.14, 0.13]], box=2.4)
    trunk = join(0.08, trunk, ell([0, 1.38, 0.06], [0.17, 0.15, 0.15]), *[cone([g * 0.08, 1.45, 0.28], [g * 0.29, 1.41, 0.3], 0.09, 0.085) for g in (1, -1)])
    chest = ribs(trunk, 1.02, 1.36)
    shirt = folds(grow(trunk, 0.02), 0.018, 8, 2, 0.9, 1.3)
    holes = [rip(2.5, 1.24, 0.6, 0.12, 2, (0, 0.05))]
    cloth = pit(shirt, holes[0], chest)
    f.soft('body', cloth, paint(SHIRT, ('#e5b98a', blots(3, 11)), ('#7a3f2c', inside(holes[0], 0.03))), 460)
    f.soft('body', chest, paint('#5a2a3f', (BONE, lambda V: step(0.3, 0.75, chest.bone(V)))), 260)
    bib = lambda p: smax(grow(trunk, 0.045)(p), np.maximum(p[:, 1] - np.where(p[:, 2] > 0.1 + (p[:, 1] - 1.0) * 0.5, 1.27, 1.03) + 0.35 * np.maximum(0, np.abs(p[:, 0]) - 0.12), -9), 0.012)
    f.soft('body', above(folds(bib, 0.016, 7, 4, 0.7, 1.2), 0.76), paint(DENIM, (rgb(DENIM) * 0.7, blots(2, 10)), (rgb(DENIM) * 0.65, low(0.78, 0.92))), 380)
    for g in (1, -1):
        P = [surface(shirt, [g * 0.1, 1.22, 0.5], 0.014), surface(shirt, [g * 0.14, 1.4, 0.5], 0.014), [g * 0.15, 1.55, 0.3], behind(shirt, [g * 0.11, 1.46, 0], 0.03), behind(shirt, [g * 0.06, 1.36, 0], 0.016), behind(shirt, [-g * 0.02, 1.26, 0], 0.012), behind(shirt, [-g * 0.09, 1.04, 0], 0.016)]
        f.rod('body', [[*p, 0.03] for p in P], rgb(DENIM) * 0.8, 4)
        f.ball('body', surface(shirt, [g * 0.1, 1.23, 0.5], 0.03), 0.034, '#ffc933')
    patch(f, 'body', grow(trunk, 0.05), flower(-0.25, 0.98, 0.1, 4, 0.8, 0.12, (0, 0), 0.17), '#ff5a4d', 40)
    f.soft('body', cone([0, 1.46, 0.3], [0, 1.6, 0.56], 0.1, 0.085), skinned(rgb(SKIN) * 0.85), 110)
    f.ring('body', [0, 1.52, 0.42], 0.115, 0.045, '#e8453c', rx=0.95)
    f.leg('L', (0.105, 0.075, 0.05), 'boot', 1.08, SKIN, DENIM, to=0.3, shoe='#e0483a', sole='#fff0cf', wide=0.045, rag=0.09)
    f.leg('R', (0.105, 0.075, 0.05), 'claw', 0.95, SKIN, DENIM, to=0.4, wide=0.05, rag=0.09)
    f.arm('L', (0.088, 0.066, 0.052), wrist=0.55, hand=0.16, skin=SKIN, sleeve=SHIRT, to=0.84, flare=1.3, rag=0.08, bone=True, claws=1.1)
    f.arm('R', (0.088, 0.066, 0.052), wrist=0.58, hand=0.15, skin=SKIN, sleeve=SHIRT, to=1.12, flare=1.3, fist=True)
    # a pitchfork: it stands upright once he lifts his arm
    x, y, z = f.hold('R', 0.58, 0.15) - [0, 0, 0.11]
    f.rod('foreR', [[x, y, z - 0.36, 0.027], [x + 0.012, y, z + 0.1, 0.026], [x, y, z + 0.5, 0.026]], '#9a5a30', 6)
    f.rod('foreR', [[x - 0.15, y, z + 0.5, 0.026], [x, y - 0.01, z + 0.49, 0.036], [x + 0.15, y, z + 0.5, 0.026]], '#aebbd0', 5)
    for t in (-0.145, 0, 0.145):
        f.spike('foreR', [x + t, y, z + 0.49], [x + t * 1.1, y + 0.03, z + (0.86 if t < 0.1 else 0.72)], 0.027, '#c9d5e6')
    C, h = [0, 1.7, 0.68], 0.285
    face, U = f.head(C, h, SKIN, wide=0.8, top=0.9, jaw=(0.6, 0.4), jawh=0.6, mouth=(-0.5, 0.46, 0.23), curl=-0.05, slant=0.12, nose='hook', teeth='wild', ears=1.25, brow=1.3, gaunt=1.0,
                     eyes=[[-0.38, 0.06, 0.78, 0.24], [0.38, 0.06, 0.78, 0.28]])
    # the beard: long locks to the belly, and brows to match
    for i, (bx, dx, L) in enumerate(((-0.5, -0.16, 0.8), (-0.24, -0.04, 1.35), (0.06, 0.03, 1.65), (0.32, 0.1, 1.2), (0.55, 0.2, 0.75))):
        a = U(bx, -0.92 + 0.16 * abs(bx), 0.62 - abs(bx) * 0.3)
        f.rod('head', [[*(a + [0, 0.05, 0]), 0.06], [*(a + h * A([dx, -L * 0.5, 0.1])), 0.055], [*(a + h * A([dx * 1.6, -L, 0.0])), 0.006]], '#fff7e6' if i % 2 else '#dcd6ea', 5)
    for g in (1, -1):
        f.rod('head', [[*U(g * 0.12, 0.33, 0.98), 0.024], [*U(g * 0.45, 0.5, 0.9), 0.036], [*U(g * 0.86, 0.78, 0.62), 0.004]], '#fff7e6', 5)
    # a tall hat with a kink
    at = U(0, 0.62, -0.2)
    crown = join(0.03, cone(at, at + [0.0, 0.2, -0.02], 0.185, 0.14), cone(at + [0, 0.2, -0.02], at + [0.1, 0.36, -0.07], 0.13, 0.05))
    def brim_(p):
        q = p - at
        r, a = np.hypot(q[:, 0], q[:, 2] * 0.95), np.arctan2(q[:, 0], q[:, 2])
        return smax(r - 0.33 + 0.07 * np.maximum(0, np.cos(a)) - 0.028 * zig(a * 7 + 1), np.abs(q[:, 1] - 0.05 * np.cos(a * 2 + 2.6) * (r / 0.3) ** 2) - 0.02, 0.01) * 0.8
    f.soft('head', turned(join(0.012, above(crown, at[1] - 0.02), brim_), at, -0.5, 0, -0.08), paint('#9db23e', ('#6c8030', blots(2, 15))), 400, res=0.014)
    f.soft('head', turned(layer(crown, 0.014, at[1] + 0.03, at[1] + 0.095), at, -0.5, 0, -0.08), '#e8453c', 90, res=0.014)
    f.spike('head', at + [0.17, 0.02, -0.05], at + [0.3, 0.36, -0.16], 0.035, '#fff7e6', bend=(0.06, 0.02, 0))
    return f
