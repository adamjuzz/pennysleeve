# The delivery boy: a noodle bent under a box that is bigger than he is, its lid flapping, a cap pushed back, knobbly knees.
from figs._a import *

SKIN, SHIRT, PANTS, BOX = '#8b93ff', '#ff8a24', '#38305e', '#13bfae'


def make():
    f = Fig('runner3', 5000, seed=6)
    f.bones(hip=0.79, knee=0.42, legx=0.13, chest=1.28, neck=(1.36, 0.34), armx=0.27, elbow=(0.94, 0.94), armz=0.2)
    trunk = loft([[0.66, 0, 0.14, 0.12], [0.8, 0.02, 0.175, 0.15], [0.94, 0.07, 0.18, 0.165], [1.12, 0.12, 0.185, 0.14], [1.28, 0.19, 0.215, 0.14], [1.4, 0.26, 0.11, 0.1]], box=2.4)
    shirt = folds(grow(trunk, 0.02), 0.02, 8, 5, 0.8, 1.2)
    f.soft('body', trunk, skinned(SKIN, 2), 200)
    f.soft('body', torn(shirt, 0.76, 0.12, 6, 3), paint(SHIRT, (rgb(SHIRT) * 0.72, blots(2, 9)), (rgb(SHIRT) * 0.6, low(0.8, 0.96))), 480, under=0.84)
    f.soft('body', loft([[0.6, 0, 0.12, 0.1], [0.7, 0, 0.17, 0.14], [0.82, 0.01, 0.18, 0.15]]), PANTS, 90)
    f.soft('body', path([[0, 1.32, 0.22, 0.085], [0, 1.4, 0.36, 0.072], [0, 1.46, 0.46, 0.08]]), skinned(rgb(SKIN) * 0.86), 100)
    # the box, open, with dinner in it
    c, T = A([0, 1.27, -0.235]), dict(rx=0.26, rz=0.08)
    R = spin(**T)
    to = lambda *q: c + R @ A(q, float)
    f.box('body', c, [0.62, 0.6, 0.44], BOX, **T)
    f.box('body', to(0, 0.29, 0), [0.67, 0.07, 0.49], '#ffffff', **T)
    f.box('body', to(0, 0.325, 0.0), [0.56, 0.02, 0.38], '#2b4a5e', **T)
    f.box('body', to(0.0, 0.52, -0.3), [0.67, 0.5, 0.045], '#ffffff', rx=-0.35, rz=0.08)
    f.box('body', to(0.0, -0.02, -0.225), [0.34, 0.3, 0.03], '#ffffff', **T)
    slice_ = turned(lambda p: slab(to(0, -0.03, -0.24), [0.12, 0.11, 0.02], [0.012, 0.02], 0.008)(p), to(0, -0.03, -0.24), **T)
    f.soft('body', slice_, paint('#ffd02e', ('#e8702a', high(to(0, 0.02, 0)[1], to(0, 0.05, 0)[1]))), 50, res=0.012)  # a slice of dinner on the lid
    for q in ((-0.03, 0.0), (0.04, 0.02), (0.0, -0.06)):
        f.ball('body', to(*q, -0.262), 0.022, '#ff4a3d', (1, 1, 0.5))
    f.box('body', to(0.05, 0.37, 0.03), [0.36, 0.1, 0.3], '#ffd68a', rx=0.2, ry=0.3, rz=0.0)
    f.ball('body', to(-0.2, 0.37, 0.08), 0.09, '#ff4a3d')
    for g in (1, -1):  # straps
        P = [[g * 0.17, 1.36, 0.02], [g * 0.15, 1.43, 0.18], surface(shirt, [g * 0.13, 1.28, 0.6], 0.012), surface(shirt, [g * 0.14, 1.1, 0.6], 0.012), [g * 0.21, 1.0, 0.02]]
        f.rod('body', [[*p, 0.032] for p in P], rgb(BOX) * 0.7, 4)
        f.box('body', to(g * 0.31, -0.02, 0), [0.02, 0.09, 0.45], '#ffd02e', **T)
    f.leg('L', (0.1, 0.082, 0.05), 'boot', 1.22, SKIN, PANTS, to=0.27, shoe='#ffffff', sole=BOX, wide=0.02, rag=0.08, toes=0.12)
    f.leg('R', (0.1, 0.082, 0.05), 'boot', 1.22, SKIN, PANTS, to=0.27, shoe='#ffffff', sole=BOX, wide=0.02, rag=0.08, hole=True, toes=0.12)
    f.arm('L', (0.088, 0.06, 0.05), wrist=0.57, hand=0.145, skin=SKIN, sleeve=SHIRT, to=1.08, flare=1.45, muscle=0.6, bone=True)
    f.arm('R', (0.088, 0.06, 0.05), wrist=0.57, hand=0.145, skin=SKIN, sleeve=SHIRT, to=1.04, flare=1.45, muscle=0.6)
    C, h = [0, 1.52, 0.55], 0.3
    face, U = f.head(C, h, SKIN, wide=0.86, top=0.82, jaw=(0.62, 0.5), jawh=0.5, mouth=(-0.52, 0.52, 0.25), curl=-0.12, nose='long', teeth='pegs', ears=1.25, earup=0.3, brow=0.5, gaunt=0.6,
                     eyes=[[-0.38, 0.1, 0.78, 0.3], [0.38, 0.12, 0.78, 0.27]], pupil='#c3202f')
    at = U(0, 0.42, -0.1)
    dome = lambda p: smax(ell(at, [h * 0.95, h * 0.78, h * 1.06])(p) - 0.008 * crease(np.arctan2(p[:, 0] - at[0], p[:, 2] - at[2]) * 8), at[1] - p[:, 1], 0.012)
    peak = lambda p: np.maximum(np.hypot(p[:, 0] / 1.1, (p[:, 2] - at[2] - h * 0.85)) - h * 0.72, np.abs(p[:, 1] - at[1] - 0.02 + 0.9 * p[:, 0] ** 2 - 0.5 * np.maximum(0, p[:, 2] - at[2] - h)) - 0.018)
    f.soft('head', turned(dome, at, -0.3, 0.12, 0.05), paint('#ff4a3d', (rgb('#c42a3a'), blots(2, 14))), 260, res=0.015)
    f.soft('head', turned(peak, at, -0.42, 0.12, 0.05), '#ffffff', 120, res=0.014)
    f.tufts('head', U(0, 0.45, 0.72), '#38305e', 4, 0.13, 0.04, 0.8, (0, 0, 0.6), 3)
    return f
