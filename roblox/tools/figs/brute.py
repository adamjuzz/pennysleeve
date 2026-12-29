# The heavy one: a mountain of shoulders on short legs, fists down to the street, a tiny angry head between them.
from figure import *

SKIN, VEST, PANTS = '#5cbf8a', '#e8842c', '#54607e'


def make():
    f = Fig('brute', 5400, seed=4)
    f.bones(hip=0.62, knee=0.34, legx=0.23, chest=1.38, neck=(1.4, 0.36), armx=(0.68, 0.64), elbow=(0.92, 0.94), armz=0.14, jaw=(1.42, 0.52))
    trunk = loft([[0.5, 0, 0.22, 0.19], [0.66, 0.02, 0.36, 0.29], [0.9, 0.04, 0.4, 0.34], [1.18, 0.05, 0.52, 0.34], [1.42, 0.04, 0.5, 0.3], [1.62, 0.0, 0.24, 0.17]], box=2.5)
    trunk = join(0.12, trunk, ell([0, 1.42, -0.16], [0.44, 0.3, 0.27]), *[ell([g * 0.25, 1.2, 0.3], [0.25, 0.17, 0.13]) for g in (1, -1)], ell([0, 0.86, 0.22], [0.3, 0.24, 0.2]))
    skin = paint(skinned(SKIN, 4), (np.clip(rgb(SKIN) * 1.25 + 18, 0, 255), near([0, 0.86, 0.45], 0.42, 0.9)))
    f.soft('body', trunk, skin, 760)
    vest = folds(grow(trunk, 0.03), 0.018, 9, 3, 0.7, 1.2)
    open_ = lambda p: np.abs(p[:, 0]) - 0.16 - 0.1 * np.clip((1.2 - p[:, 1]) * 1.6, 0, 1) - 0.02 * zig(p[:, 1] * 40)  # it does not close over the belly
    vest = torn(vest, 0.66, 0.16, 7, 2)
    vest_ = lambda p: np.maximum(smax(vest(p), -np.maximum(open_(p), -p[:, 2] + 0.05), 0.012), -trunk(p) - 0.01)
    stripe = lambda V: ((V[:, 1] > 1.0) & (V[:, 1] < 1.09)).astype(float)
    f.soft('body', below(vest_, 1.6), paint(VEST, (rgb(VEST) * 0.7, blots(4, 7)), ('#f7ee6a', stripe), (rgb(VEST) * 0.55, low(0.7, 0.9))), 700, under=0.75)
    f.soft('body', loft([[0.42, 0, 0.18, 0.16], [0.54, 0.01, 0.33, 0.26], [0.7, 0.02, 0.375, 0.305]]), PANTS, 170)
    f.ring('body', [0, 0.7, 0.02], 0.355, 0.045, '#7a4a2c', sc=(1.05, 1, 0.88))
    f.box('body', [0, 0.7, 0.35], [0.17, 0.14, 0.05], '#ffc93c')
    for x, y, z, r in ((-0.3, 1.6, -0.22, 0.08), (0.1, 1.7, -0.25, 0.09), (0.36, 1.55, -0.24, 0.07)):  # bone comes out of the hump
        f.spike('body', [x, y - 0.06, z], [x * 1.25, y + 0.2, z - 0.2], r, BONE)
    for k, g in KIDS:
        f.leg(k, (0.19, 0.14, 0.11), 'boot', 1.3, SKIN, PANTS, to=0.2, shoe='#8a5a34', wide=0.03, hole=k == 'R')
    f.arm('L', (0.25, 0.19, 0.13), wrist=0.6, hand=0.23, skin=SKIN, muscle=1.35, claws=0.8)
    f.arm('R', (0.23, 0.17, 0.12), wrist=0.6, hand=0.21, skin=SKIN, muscle=1.3, claws=0.8, glove=None)
    x = f.at('foreL')[0]  # a chain around the big wrist
    f.ring('foreL', [x, 0.67, 0.14], 0.175, 0.045, '#8f9bb3')
    f.ring('foreL', [x + 0.17, 0.57, 0.2], 0.06, 0.024, '#8f9bb3', rx=0.4, rz=1.3)
    f.ring('foreL', [x + 0.19, 0.47, 0.21], 0.06, 0.024, '#8f9bb3', rx=1.5, rz=0.3)
    # the head: more jaw than brain
    C, h = [0, 1.5, 0.52], 0.29
    face, U = f.head(C, h, SKIN, wide=0.84, top=0.72, jaw=(0.9, 0.78), jawy=-0.45, jawh=0.5, out=0.4, chin=1.4, brow=1.6, gaunt=0.0, mouth=(-0.5, 0.68, 0.22), curl=-0.16, teeth='tusks', tooth_=1.25, nose='stub', ears=0.7,
                     eyes=[[-0.32, 0.08, 0.84, 0.19], [0.32, 0.08, 0.84, 0.19]], split=True)
    # a dented helmet, far too small
    dent = lambda p: smax(cut(ell(U(0.08, 0.5, -0.1), [h * 0.95, h * 0.72, h * 1.05]), ell(U(-0.55, 1.15, 0.3), h * 0.42), 0.02)(p), U(0, 0.52, 0)[1] - p[:, 1], 0.01)
    rim = lambda p: smax(ell(U(0.08, 0.5, 0.0), [h * 1.12, h * 0.8, h * 1.3])(p), np.abs(p[:, 1] - U(0, 0.55, 0)[1]) - 0.018, 0.008)
    f.soft('head', join(0.015, dent, rim), paint('#ffd23c', (rgb('#c98a1e'), blots(3, 14))), 330, res=0.015)
    return f
