# The courier: legs like a heron, a bag that is bigger than he is and will not close, and one parcel that ticks.
from figure import *

SKIN, SHIRT, BAG, HELMET, NAVY = '#a77bf2', '#1fb4e8', '#ffc928', '#ff6a2b', '#2f3a78'


def make():
    f = Fig('courier', 5350, seed=5)
    f.bones(hip=0.8, knee=0.42, legx=0.13, chest=1.35, neck=(1.46, 0.2), armx=(0.3, 0.31), elbow=(1.04, 1.06), armz=0.12)
    trunk = loft([[0.84, 0, 0.14, 0.11], [0.95, 0, 0.18, 0.14], [1.1, 0.01, 0.17, 0.125], [1.28, 0.04, 0.24, 0.165], [1.42, 0.07, 0.17, 0.13], [1.5, 0.12, 0.09, 0.09]], box=2.4)
    chest = ribs(trunk, 0.95, 1.25, 0.08, 0.03)
    shirt = folds(grow(trunk, 0.02), 0.016, 8, 2, 0.9, 1.2)
    hole = rip(0.55, 1.1, 0.5, 0.12, 1)
    cloth = pit(torn(shirt, 0.93, 0.07, 6, 1), hole, chest)
    f.soft('body', cloth, paint(SHIRT, (rgb(SHIRT) * 0.7, blots(1, 10)), ('#ffffff', lambda V: step(1.22, 1.24, V[:, 1]) * (1 - step(1.3, 1.32, V[:, 1]))), (rgb(SHIRT) * 0.45, inside(hole, 0.03))), 520, under=1.0)
    f.soft('body', chest, paint('#4a2168', (BONE, lambda V: step(0.35, 0.8, chest.bone(V)))), 260)
    f.soft('body', loft([[0.76, 0, 0.15, 0.115], [0.88, 0, 0.2, 0.15], [1.0, 0, 0.185, 0.145]]), NAVY, 120)
    f.soft('body', cone([0, 1.42, 0.12], [0, 1.52, 0.24], 0.09, 0.08), skinned(rgb(SKIN) * 0.85), 70)
    for g in (1, -1):  # the straps cut in
        f.rod('body', [[g * 0.17, 1.42, -0.1, 0.03], [g * 0.18, 1.47, 0.06, 0.032], [*surface(shirt, [g * 0.17, 1.3, 0.2], 0.012), 0.032], [*surface(shirt, [g * 0.17, 1.08, 0.2], 0.006), 0.028], [g * 0.2, 1.0, -0.1, 0.026]], '#ff8a1f', 5)
    # the bag: a cube that is wider at the top, its lid thrown back by all that is in it
    R = spin(-0.1, 0, 0.05)
    P = lambda x, y, z: A([0, 1.3, -0.4]) + R @ A([x, y, z], float)
    shell = cut(slab(P(0, 0, 0), [0.4, 0.33, 0.235], [0.33, 0.2], 0.045, R), slab(P(0, 0.36, 0), [0.35, 0.16, 0.19], None, 0.03, R), 0.01)
    side = lambda V: (V - P(0, 0, 0)) @ R
    f.soft('body', shell, paint(BAG, ('#ff8a1f', lambda V: step(-0.17, -0.14, side(V)[:, 1]) * (1 - step(-0.07, -0.04, side(V)[:, 1]))), ('#d98a12', low(0.95, 1.08)), ('#7a4a1c', lambda V: step(-0.2, -0.16, -np.maximum(np.abs(side(V)[:, 0]) / 0.4, np.abs(side(V)[:, 2]) / 0.235) * 0.2) * step(0.1, 0.2, side(V)[:, 1]) * (np.abs(side(V)[:, 0]) < 0.34) * (np.abs(side(V)[:, 2]) < 0.18))), 420)
    f.soft('body', slab(P(0, 0.44, -0.34), [0.36, 0.03, 0.2], None, 0.025, spin(0.75, 0, 0.05)), paint(BAG, ('#d98a12', near(P(0, 0.4, -0.2), 0.2))), 90, res=0.02)
    for g in (1, -1):
        f.box('body', P(g * 0.21, -0.02, -0.225), [0.07, 0.6, 0.04], HELMET, rx=-0.17, rz=0.05 + g * 0.05)
        f.box('body', P(g * 0.205, -0.08, -0.245), [0.12, 0.07, 0.04], '#ffffff', rx=-0.17, rz=0.05)
    f.box('body', P(0, 0.06, -0.225), [0.26, 0.2, 0.04], '#ffffff', rx=-0.17, rz=0.05)
    f.box('body', P(0, 0.06, -0.24), [0.2, 0.05, 0.04], '#1fb4e8', rx=-0.17, rz=0.05)
    for at, size, col, tape, tz in ((P(-0.17, 0.36, 0.02), [0.3, 0.3, 0.28], '#c98a52', '#ffe9b0', 0.25), (P(0.17, 0.34, -0.04), [0.25, 0.36, 0.25], '#ff5f9e', '#ffffff', -0.2), (P(0.03, 0.55, 0.0), [0.22, 0.17, 0.2], '#46d38a', '#fff27a', 0.5)):
        f.box('body', at, size, col, rx=-0.1, ry=tz, rz=tz * 0.8)
        f.box('body', at, [size[0] * 1.03, size[1] * 1.03, size[2] * 0.22], tape, rx=-0.1, ry=tz, rz=tz * 0.8)
    f.rod('body', [[*P(0.32, 0.2, 0.08), 0.045], [*P(0.42, 0.62, 0.02), 0.045]], '#f4ead2', 7)  # a roll of paper
    # legs
    f.leg('L', (0.105, 0.08, 0.052), 'boot', 0.98, SKIN, None, shoe=BAG, sole=HELMET, muscle=1.25)
    f.leg('R', (0.105, 0.08, 0.052), 'boot', 0.98, SKIN, None, shoe=BAG, sole=HELMET, muscle=1.25)
    for k, g in KIDS:
        x = g * 0.13
        short = lambda p, x=x, g=g: smax(cone([x, 0.88, 0.005], [x + g * 0.01, 0.51, 0.02], 0.12, 0.125)(p) - 0.012 * crease(p[:, 1] * 55), (0.57 + 0.04 * zig(np.arctan2(p[:, 0] - x, p[:, 2]) * 5 + g) - p[:, 1]) * 0.7, 0.008)
        f.soft('leg' + k, short, paint(NAVY, ('#5467c8', lambda V, x=x, g=g: step(0.05, 0.08, (V[:, 0] - x) * g))), 170, tag='limb', under=0.62)
        f.ring('shin' + k, [x, 0.26, 0], 0.068, 0.026, '#ffffff')
    # arms: one runs, one holds the parcel
    f.arm('L', (0.1, 0.07, 0.052), wrist=0.72, hand=0.135, skin=SKIN, sleeve=SHIRT, to=1.12, muscle=0.8, bone=True)
    f.arm('R', (0.1, 0.07, 0.055), wrist=0.76, hand=0.135, skin=SKIN, sleeve=SHIRT, to=1.12, muscle=0.8, claws=0.0)
    x, z = -0.35, 0.16  # what is in front of the box here is on top when he carries it
    f.box('foreR', [x, 0.47, z], [0.36, 0.33, 0.32], '#e2384a', rz=0.06)
    f.box('foreR', [x, 0.47, z], [0.09, 0.345, 0.335], '#ffe27a', rz=0.06)
    f.wheel('foreR', [x, 0.47, z + 0.15], [[0.0, 0.0], [0.13, 0.0], [0.13, 0.05], [0.105, 0.055], [0.1, 0.035], [0.0, 0.035]], paint('#ffffff', ('#ffb52e', lambda V: step(0.1, 0.108, np.hypot(V[:, 0] - x, V[:, 1] - 0.47)))), rx=math.pi / 2)
    f.rod('foreR', [[x, 0.47, z + 0.2, 0.013], [x, 0.55, z + 0.2, 0.013]], INK, 4)
    f.rod('foreR', [[x, 0.47, z + 0.2, 0.013], [x + 0.055, 0.44, z + 0.2, 0.013]], '#ff2f4a', 4)
    for g in (1, -1):
        f.ball('foreR', [x + g * 0.1, 0.6, z + 0.19], 0.055, '#ffb52e')
    # the head: long chin, helmet like a fish
    C, h = [0, 1.61, 0.38], 0.27
    face, U = f.head(C, h, SKIN, wide=0.86, top=0.8, jaw=(0.62, 0.4), jawh=0.5, chin=1.5, brow=0.9, gaunt=0.9, mouth=(-0.52, 0.52, 0.27), curl=-0.12, nose='long', ears=1.15, earup=0.5, teeth='wild',
                     eyes=[[-0.38, 0.08, 0.78, 0.29], [0.38, 0.08, 0.78, 0.22]], gaze=(0.5, 0))
    H = U(0, 0.5, -0.12)
    shape = join(0.04, ell(H, [h * 0.98, h * 0.7, h * 1.22]), cone(H + [0, h * 0.12, -h * 0.6], H + [0, h * 0.3, -h * 1.65], h * 0.55, h * 0.16))
    slot = lambda p: np.min([np.abs(p[:, 0] - x_ * h) - h * 0.1 for x_ in (-0.52, 0.0, 0.52)], 0)
    vents = lambda p: smax(shape(p), -np.maximum(slot(p), np.maximum(-(shape(p) + 0.05), H[1] + h * 0.22 - p[:, 1])), 0.012)
    rim = lambda p: H[1] - h * 0.02 + np.clip(p[:, 2] - H[2], -1, 1) * 0.35 - p[:, 1]
    f.soft('head', lambda p: smax(vents(p), rim(p), 0.02), paint(HELMET, ('#7a1f4a', lambda V: step(0.01, 0.035, -shape(V))), ('#ffffff', lambda V: 1 - step(-0.05, -0.025, -rim(V) - 0.085))), 560, res=0.013)
    for g in (1, -1):
        f.rod('head', [[*U(g * 0.86, 0.45, 0.1), 0.014], [*U(g * 0.82, -0.3, 0.2), 0.014], [*U(g * 0.4, -1.05, 0.5), 0.014]], INK, 4)
    return f
