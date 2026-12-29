# The winter fan: as wide as he is high, no neck, a frozen blue head under a huge knitted hat with a bobble, a scarf, mittens.
from figs._a import *

SKIN, WOOL, PANTS = '#7ed8f7', '#c92a4e', '#4b3f8f'


def make():
    f = Fig('walker4', 5000, seed=3)
    f.bones(hip=0.5, knee=0.29, legx=0.2, chest=1.04, neck=(1.14, 0.16), armx=0.455, elbow=(0.78, 0.76), armz=0.06)
    trunk = loft([[0.4, 0, 0.24, 0.17], [0.52, 0, 0.345, 0.26], [0.74, 0.02, 0.4, 0.3], [0.98, 0.03, 0.43, 0.29], [1.12, 0.03, 0.375, 0.26], [1.24, 0.05, 0.2, 0.17]], box=3.0)
    chest = ribs(trunk, 0.6, 0.98)
    knit = folds(grow(trunk, 0.03), 0.02, 9, 2, 0.55, 1.0)
    holes = [rip(-0.62, 0.74, 0.36, 0.12, 1), rip(2.9, 0.86, 0.36, 0.13, 3)]
    cloth = torn(knit, 0.48, 0.1, 8, 2)
    for q in holes:
        cloth = pit(cloth, q, chest)
    f.soft('body', cloth, paint(WOOL, (rgb(WOOL) * 0.72, blots(1, 8, 0.6)), *[(rgb(WOOL) * 0.45, inside(q, 0.03)) for q in holes]), 760, under=0.52)
    for y0, y1, c in ((0.9, 0.975, '#fff3dc'), (0.6, 0.665, '#ffc22e')):
        f.soft('body', lambda p, y0=y0, y1=y1: np.maximum(np.maximum(layer(grow(trunk, 0.03), 0.034, y0, y1)(p), -holes[0](p)), -holes[1](p)), c, 200, res=0.016)
    f.soft('body', chest, paint('#33295e', (BONE, lambda V: step(0.3, 0.75, chest.bone(V)))), 360)
    f.soft('body', loft([[0.34, 0, 0.2, 0.15], [0.44, 0, 0.33, 0.23], [0.56, 0, 0.345, 0.25]], box=2.6), PANTS, 120)
    # the scarf: a fat roll, and one long end that hangs askew
    roll = lambda p: grow(lambda q: np.hypot(np.hypot((q[:, 0]) / 1.25, q[:, 2] - 0.1) - 0.25, q[:, 1] - 1.17 - 0.05 * np.cos(np.arctan2(q[:, 0], q[:, 2])) * -1) - 0.085, 0)(p) - 0.018 * crease(np.arctan2(p[:, 0], p[:, 2] - 0.1) * 14 + p[:, 1] * 30)
    f.soft('body', roll, paint('#ffb82b', ('#d97a1c', lambda V: (np.floor((np.arctan2(V[:, 0], V[:, 2] - 0.1) + 4) / 0.52) % 2 == 0) * 0.9)), 330)
    a, b = A(surface(knit, [0.2, 1.08, 0.5], 0.05)), A(surface(knit, [0.27, 0.6, 0.5], 0.05))
    end = slab((a + b) / 2, [0.09, np.linalg.norm(a - b) / 2, 0.035], [0.115, 0.03], 0.02, spin(0, 0.1, 0.12))
    f.soft('body', end, paint('#ffb82b', ('#d97a1c', bands(0.0, 0.1))), 120, res=0.014)
    for t in (-0.075, 0, 0.075):
        f.spike('body', b + [t + 0.02, 0.04, 0], b + [t * 1.3 + 0.03, -0.1, 0.01], 0.03, '#ffb82b')
    for k, g in KIDS:
        f.leg(k, (0.17, 0.12, 0.1), 'boot', 1.28, SKIN, PANTS, to=0.19, shoe='#f4efe6', sole='#c92a4e', wide=0.03, hole=g < 0)
    f.arm('L', (0.155, 0.12, 0.09), wrist=0.46, hand=0.17, skin=SKIN, sleeve=WOOL, to=0.6, flare=1.1, glove='#ffc22e', claws=0)
    f.arm('R', (0.155, 0.12, 0.085), wrist=0.46, hand=0.165, skin=SKIN, sleeve=WOOL, to=0.88, flare=1.15, rag=0.07, bone=True)
    C, h = [0, 1.4, 0.3], 0.37
    face, U = f.head(C, h, SKIN, wide=1.1, top=0.74, jaw=(0.86, 0.72), jawy=-0.38, jawh=0.42, mouth=(-0.44, 0.66, 0.25), curl=-0.14, nose='stub', teeth='fangs', tooth_=1.05, gaunt=0.1, chin=1.4, ears=0.8, earup=0.1, brow=1.3,
                     eyes=[[-0.42, 0.06, 0.8, 0.26], [0.42, 0.06, 0.8, 0.22]], pupil='#2a48c9')
    for x, L in ((-0.02, 0.5),):  # his nose runs, and froze
        f.spike('head', U(x, -0.18, 1.12), U(x, -0.18 - L, 1.16), h * 0.085, '#ecfbff')
    at = U(0, 0.36, -0.1)
    R = spin(-0.3, 0, 0.12)
    ang = lambda p: np.arctan2(p[:, 0] - at[0], p[:, 2] - at[2])
    cap = lambda p: loft([[at[1] - 0.02, at[2], 0.42, 0.42], [at[1] + 0.16, at[2], 0.39, 0.39], [at[1] + 0.32, at[2], 0.24, 0.24], [at[1] + 0.4, at[2], 0.1, 0.1]])(p)
    f.soft('head', turned(cap, at, -0.3, 0, 0.12), '#2b62d6', 260)
    for y0, y1 in ((0.15, 0.22), (0.295, 0.36)):
        f.soft('head', turned(layer(cap, 0.026, at[1] + y0, at[1] + y1), at, -0.3, 0, 0.12), '#f7f4ff', 190, res=0.016)
    hem = lambda p: np.hypot(np.hypot(p[:, 0] - at[0], p[:, 2] - at[2]) - 0.395, (p[:, 1] - at[1] - 0.01) * 0.8) - 0.055 - 0.018 * crease(ang(p) * 20)
    f.soft('head', turned(hem, at, -0.3, 0, 0.12), '#f7f4ff', 330)
    top = at + R @ A([0, 0.47, 0])
    f.soft('head', lambda p: ell(top, 0.125)(p) + 0.025 * np.sin(p[:, 0] * 55) * np.sin(p[:, 1] * 55) * np.sin(p[:, 2] * 55), paint('#ffc22e', ('#ffe27a', high(top[1], top[1] + 0.1))), 150)
    return f
