# The office zombie: a slouch, a big head pushed forward, one arm longer than the other, a loose red tie.
from figs._a import *

SKIN, SHIRT, PANTS = '#8fd04a', '#3f7fd6', '#4a4668'


def make():
    f = Fig('walker', 5000, seed=1)
    f.bones(hip=0.72, knee=0.39, legx=0.15, chest=1.33, neck=(1.4, 0.2), armx=0.42, elbow=(0.98, 0.94), armz=0.1)
    # the body: a hollow belly, a round back, shoulders pushed forward
    trunk = loft([[0.62, 0, 0.17, 0.13], [0.74, 0, 0.215, 0.16], [0.92, 0.0, 0.2, 0.145], [1.14, 0.02, 0.285, 0.2], [1.3, 0.05, 0.3, 0.2], [1.42, 0.09, 0.17, 0.14]], box=2.4)
    trunk = join(0.08, trunk, ell([0, 1.24, -0.1], [0.24, 0.2, 0.17]), *[cone([g * 0.12, 1.35, 0.08], [g * 0.4, 1.33, 0.1], 0.1, 0.1) for g in (1, -1)])
    chest = ribs(trunk, 0.86, 1.2)
    shirt = folds(grow(trunk, 0.022), 0.022, 8, 2, 0.7, 1.15)
    holes = [rip(-0.75, 1.02, 0.5, 0.13, 1), rip(2.7, 1.12, 0.45, 0.13, 3)]
    cloth = torn(shirt, 0.62, 0.13, 6, 1)
    for h in holes:
        cloth = pit(cloth, h, chest)
    f.soft('body', cloth, paint(SHIRT, (rgb(SHIRT) * 0.72, blots(1, 9)), (rgb(SHIRT) * 0.62, low(0.64, 0.86)), *[(rgb(SHIRT) * 0.4, inside(h, 0.035)) for h in holes]), 800, under=0.7)
    f.soft('body', chest, paint(mix('#5a2f55', '#2b1f3a', 0.3), (mix(BONE, SKIN, 0.2), lambda V: step(0.3, 0.75, chest.bone(V)))), 420)
    f.soft('body', loft([[0.55, 0, 0.13, 0.11], [0.64, 0, 0.2, 0.155], [0.76, 0, 0.225, 0.17]]), PANTS, 130)
    f.soft('body', cone([0, 1.36, 0.1], [0, 1.46, 0.22], 0.115, 0.1), skinned(rgb(SKIN) * 0.85), 90)
    for g in (1, -1):  # the collar stands open
        f.soft('body', slab([g * 0.1, 1.43, 0.21], [0.085, 0.05, 0.028], [0.03, 0.02], 0.012, spin(-0.5, g * 0.5, g * 0.5)), np.clip(rgb(SHIRT) * 1.35, 0, 255), 50, res=0.012)
    front = lambda x, y: surface(shirt, [x, y, 0.2], 0.018)
    f.soft('body', path([[*front(0, 1.36), 0.036], [*front(0.015, 1.2), 0.045], [*front(0.05, 1.03), 0.06], [*(A(front(0.1, 0.88)) + [0, 0, 0.05]), 0.02]]), paint('#e23b3b', ('#ffb52e', bands(0.0, 0.055))), 150, res=0.014)
    f.hard('body', lambda D: move(B.ball(0.05, D * 0.8), front(0, 1.39)), '#e23b3b')
    # legs: one trouser leg is gone at the knee
    f.leg('L', (0.125, 0.092, 0.065), 'boot', 1.05, SKIN, PANTS, to=0.17, shoe='#6b4a35', hole=True, wide=0.03)
    f.leg('R', (0.125, 0.088, 0.055), 'claw', 0.92, SKIN, PANTS, to=0.33, wide=0.045, rag=0.08)
    # arms: a short sleeve and a long one
    f.arm('L', (0.112, 0.08, 0.06), wrist=0.62, hand=0.15, skin=SKIN, sleeve=SHIRT, to=1.06, bone=True)
    f.arm('R', (0.112, 0.082, 0.06), wrist=0.58, hand=0.16, skin=SKIN, sleeve=SHIRT, to=0.76, rag=0.07)
    C, h = [0, 1.62, 0.34], 0.335
    face, U = f.head(C, h, SKIN, wide=0.92, jaw=(0.66, 0.48), mouth=(-0.5, 0.5, 0.24), nose='stub', teeth='wild')
    hair = lambda p: smax(grow(ell(U(0, 0.17, -0.1), [h * 0.98, h * 0.86, h * 1.02]), 0.02)(p) - 0.03 * crease(np.arctan2(p[:, 0], p[:, 2] - 0.3) * 9), np.maximum(U(0, 0.52, 0)[1] + 0.05 * zig(p[:, 0] * 45) + (p[:, 2] - U(0, 0, 0.2)[2]) * 0.55 - p[:, 1], -9), 0.012)
    f.soft('head', hair, paint('#4a3a78', ('#6a55a8', high(U(0, 0.8, 0)[1], U(0, 1.05, 0)[1]))), 300)
    f.tufts('head', U(0.05, 0.88, 0.25), '#5b4791', 6, 0.17, 0.05, 1.2, (0.2, 0, 0.35), 4)
    f.stitches('head', face, U(0.42, 0.72, 0.9), U(0.72, 0.4, 0.9), 3, 0.035)
    return f
