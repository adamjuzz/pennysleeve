# The nurse: thin arms, a bell of a dress, a tower of hair, a roll of bandage on the back and a plaster the size of a door.
from figs._figs_b import *

SKIN, DRESS, HAIR, PINK = '#79cdf7', '#fbfdff', '#8a3fd6', '#ff4f8f'


def make():
    f = Fig('nurse', 5240, seed=8)
    f.bones(hip=0.74, knee=0.4, legx=0.14, chest=1.24, neck=(1.34, 0.15), armx=0.31, elbow=(0.92, 0.92), armz=0.07)
    trunk = loft([[0.5, 0, 0.42, 0.38], [0.62, 0, 0.39, 0.35], [0.8, 0, 0.27, 0.24], [0.93, 0.02, 0.185, 0.16], [1.1, 0.04, 0.23, 0.18], [1.24, 0.05, 0.24, 0.16], [1.36, 0.07, 0.11, 0.1]], box=2.1)
    dress = torn(folds(trunk, 0.045, 8, 1, 0.55, 0.9), 0.5, 0.09, 8, 2)
    f.soft('body', lambda p: smax(dress(p), 0.62 - p[:, 1] - 3 * np.maximum(-(trunk(p) + 0.035), -0.2) - 0.2, 0.01), paint(DRESS, ('#b9d6ea', blots(4, 7, 0.8)), ('#8fb6d6', low(0.5, 0.68))), 560, under=0.62)
    apron = lambda p: np.maximum(smax(grow(dress, 0.02)(p), np.maximum(np.abs(p[:, 0]) - 0.1 - 0.35 * np.clip(0.98 - p[:, 1], 0, 0.36), np.maximum(p[:, 1] - 1.2, 0.02 - p[:, 2])), 0.012), 0.63 - p[:, 1])
    f.soft('body', apron, paint(PINK, (rgb(PINK) * 0.75, blots(2, 9)), ('#ff9cc0', low(0.62, 0.68))), 260, res=0.018)
    f.soft('body', sash(trunk, [0, 1, 0], 0.93, 0.035, 0.04), HAIR, 80, res=0.018)
    p = A(surface(apron, [0.0, 0.79, 0.2], 0.02))
    plate(f, 'body', heart(0.125), 0.05, p, spin(-0.45, 0, 0.08), WHITE_, 0.75, back=False)
    # the big roll on the back, with an end that flies behind
    c = A([0, 1.08, -0.34])
    turned(f, 'body', c - [0.19, 0, 0], aim([1, 0, 0]), [[0.06, 0.04], [0.09, 0.0], [0.23, 0.0], [0.25, 0.02], [0.25, 0.36], [0.23, 0.38], [0.09, 0.38], [0.06, 0.34]], paint('#fff4dc', (PINK, lambda V: 1.0 * (np.hypot(V[:, 1] - c[1], V[:, 2] - c[2]) < 0.1))))
    tail = lambda q: smax(smax(np.abs(q[:, 2] + 0.565 + 0.05 * np.sin(q[:, 1] * 9) + 0.25 * (1.1 - q[:, 1])) - 0.016, np.abs(q[:, 0] - 0.02) - 0.13, 0.01), np.maximum(q[:, 1] - 1.12, 0.5 + 0.04 * zig(q[:, 0] * 50) - q[:, 1]), 0.01)
    f.soft('body', tail, paint('#fff4dc', ('#d8c39a', low(0.5, 0.7))), 90, res=0.02, box=([-0.2, 0.42, -0.9], [0.2, 1.16, -0.4]))
    for k, g in KIDS:
        f.leg(k, (0.085, 0.062, 0.048), 'boot', 1.08, SKIN, None, shoe=PINK, sole='#ffffff')
        x = f.at('leg' + k)[0]
        shin = cone([x, 0.4, 0], [x, 0.16, 0], 0.07, 0.055)
        for y, tl in ((0.27, 0.3), (0.21, -0.25)) if g > 0 else ((0.33, 0.2),):
            f.soft('shin' + k, bandage(shin, y, 0.032, tl, 0.02), '#fff4dc', 40, tag='limb', res=0.014)
        f.arm(k, (0.08, 0.062, 0.046), wrist=0.62, hand=0.145, skin=SKIN, sleeve=DRESS, to=1.1, flare=1.5, muscle=0.5, fist=True, rag=0.03)
        ex = f.at('fore' + k)[0]
        fore = cone([ex, 0.92, 0.07], [ex, 0.62, 0.07], 0.066, 0.05)
        for y, tl in ((0.82, 0.3), (0.72, -0.3)) if g < 0 else ((0.77, 0.3),):
            f.soft('fore' + k, bandage(fore, y, 0.034, tl, 0.022, 0.07), '#fff4dc', 40, tag='limb', res=0.014)
    # the plaster: carried like a shield. It lies flat here and stands up when the arm does
    hx, hy, hz = f.hold('L', 0.62, 0.145)
    R = aim([-0.12, 0.05, 1], [0, -1, 0])
    m = A([hx + 0.0, hy - 0.1, hz + 0.08])
    plate(f, 'foreL', pill(0.2, 0.6, 6), 0.07, m, R, '#ffb27a', 0.86)
    plate(f, 'foreL', [[-0.19, -0.19], [0.19, -0.19], [0.19, 0.19], [-0.19, 0.19]], 0.05, m + R[:, 2] * 0.035, R, '#fff4dc', 0.85, back=False)
    plate(f, 'foreL', heart(0.13), 0.04, m + R[:, 2] * 0.065, R, PINK, 0.75, back=False)
    for y in (-0.42, -0.3, 0.3, 0.42):
        for x in (-0.08, 0.08):
            plate(f, 'foreL', star(0.026, 3, 0.8), 0.03, m + R @ A([x, y, 0.035]), R, '#d9783f', 0.5, back=False)
    # the first aid box hangs from the other hand once that arm is up
    hx, hy, hz = f.hold('R', 0.62, 0.145)
    d = A([0, -0.36, -0.93])
    Q = aim(-d, [0, 1, 0])
    b = A([hx, hy, hz]) + d * 0.23
    f.rod('foreR', [[*(b + Q @ A([0, 0.12, 0.13])), 0.02], [hx, hy, hz + 0.09, 0.022], [hx, hy, hz - 0.09, 0.022], [*(b + Q @ A([0, 0.12, -0.13])), 0.02]], '#ffffff', 5)
    f.hard('foreR', lambda D: (lambda m: (m[0] @ Q.T + b, m[1] @ Q.T, m[2]))(B.boxy(0.2, 0.28, 0.4, 1.0)[:3]), PINK)
    for g in (1, -1):
        plate(f, 'foreR', heart(0.11, 10), 0.03, b + Q @ A([g * 0.105, 0, 0]), Q @ spin(0, g * math.pi / 2, 0), '#ffffff', 0.75, back=False)
    C, h = [0, 1.56, 0.28], 0.31
    face, U = f.head(C, h, SKIN, wide=0.92, top=0.8, jaw=(0.62, 0.42), mouth=(-0.52, 0.56, 0.2), curl=0.32, nose='stub', teeth='saw', tooth_=1.0, ears=0, gaunt=0.5, eye='#fff36a', pupil='#ff2f7f', brow=0.8,
                     eyes=[[-0.38, 0.06, 0.8, 0.3], [0.38, 0.06, 0.8, 0.24]])
    # hair: a tower with a cap on it
    tower = join(0.05, ell(U(0, 0.35, -0.22), [h * 1.06, h * 0.8, h * 0.95]), cone(U(0, 0.8, -0.2), U(0.08, 1.35, -0.45), h * 0.72, h * 0.5), *[cone(U(g * 0.95, 0.2, -0.1), U(g * 1.12, -0.7, 0.05), h * 0.26, h * 0.12) for g in (1, -1)])
    swirl = lambda p: tower(p) - 0.02 * crease((p[:, 1] - 0.4 * p[:, 0]) * 38)
    f.soft('head', cut(swirl, ell(U(0, -0.12, 0.85), [h * 0.86, h * 0.62, h * 0.7]), 0.02), paint(HAIR, ('#b679ff', lambda V: step(0.5, 0.9, crease((V[:, 1] - 0.4 * V[:, 0]) * 38))), (rgb(HAIR) * 0.7, blots(4, 10))), 520, res=0.016)
    Q = spin(-0.45, 0, 0.12)
    m = U(0.0, 0.92, 0.55)
    plate(f, 'head', A([[-0.24, -0.1], [0.24, -0.1], [0.3, 0.1], [0.12, 0.13], [0, 0.17], [-0.12, 0.13], [-0.3, 0.1]]) * 1.0, 0.07, m, Q, WHITE_, 0.88)
    plate(f, 'head', heart(0.085, 12), 0.05, m + Q @ A([0, 0.01, 0.045]), Q, PINK, 0.75, back=False)
    # a plaster of her own
    q = surface(face, U(0.62, -0.32, 0.8), 0.006)
    plate(f, 'head', pill(0.035, 0.1, 4), 0.03, q, spin(-0.1, 0.75, 1.0), '#ffb27a', 0.8, back=False)
    return f


WHITE_ = '#ffffff'
