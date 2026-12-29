# The librarian: a ruler of a woman. A long neck in a tall white collar, hair piled up like a tower, one very long finger, and a stack of books that must not fall.
from figs._figsd import *

SKIN, COAT, SKIRT, HAIR, PINK, WHITE = '#9fdcff', '#7a3fd0', '#46309c', '#ff5a3c', '#ff2f92', '#fffaf0'


def make():
    f = Fig('hush', 5250, seed=8)
    f.bones(hip=0.92, knee=0.48, legx=0.1, chest=1.6, neck=(1.78, 0.12), armx=0.24, elbow=1.1, armz=0.08)
    trunk = loft([[0.8, 0, 0.17, 0.14], [0.95, 0, 0.185, 0.15], [1.18, 0.0, 0.105, 0.09], [1.42, 0.01, 0.17, 0.125], [1.6, 0.02, 0.2, 0.12], [1.71, 0.03, 0.1, 0.085]], box=2.4)
    coat = folds(grow(trunk, 0.02), 0.012, 6, 2, 0.9, 1.5)
    hole = rip(2.6, 1.42, 0.6, 0.12, 3)
    chest = ribs(trunk, 1.2, 1.6, 0.08, 0.026)
    f.soft('body', pit(lambda p: smax(coat(p), 1.12 - p[:, 1], 0.01), hole, chest), paint(COAT, (rgb(COAT) * 0.72, blots(2, 9)), (rgb(COAT) * 0.4, inside(hole, 0.025))), 520)
    f.soft('body', lambda p: np.maximum(chest(p), hole(p) - 0.03), paint('#2f2a66', (BONE, lambda V: step(0.3, 0.75, chest.bone(V)))), 130)
    f.soft('body', path([[0, 1.62, 0.04, 0.08], [0, 1.78, 0.09, 0.065], [0, 1.9, 0.12, 0.075]]), skinned(rgb(SKIN) * 0.9), 100)
    # shoulders with points, like horns on a gate
    f.soft('body', join(0.03, *[path([[g * 0.1, 1.62, 0.04, 0.09], [g * 0.24, 1.66, 0.06, 0.095], [g * 0.33, 1.78, 0.04, 0.022]]) for g in (1, -1)]), paint(COAT, (np.clip(rgb(COAT) * 1.25 + 14, 0, 255), high(1.68, 1.76))), 200)
    # a long narrow skirt that opens like a bell at the hem
    s0 = loft([[0.24, 0, 0.32, 0.31], [0.32, 0, 0.28, 0.27], [0.5, 0, 0.235, 0.22], [0.92, 0, 0.225, 0.19], [1.16, 0, 0.125, 0.11]])
    skirt = torn(folds(s0, 0.03, 9, 1, 0.3, 0.85), 0.27, 0.13, 7, 2)
    f.soft('body', skirt, paint(SKIRT, (rgb(SKIRT) * 0.72, blots(3, 9)), (PINK, lambda V: ((V[:, 1] < 0.47) & (V[:, 1] > 0.4)) * 1.0), (rgb(SKIRT) * 0.7, low(0.3, 0.4))), 560, under=0.42)
    f.ring('body', [0, 1.16, 0], 0.125, 0.036, PINK, sc=(1, 1, 0.88))
    f.box('body', [0, 1.16, 0.125], [0.1, 0.1, 0.03], '#ffd23c', rz=0.78)
    # a jabot down the front and the tall collar that frames her head
    f.soft('body', lambda p: smax(np.abs(p[:, 2] - 0.155 + 0.03 * crease(p[:, 1] * 62)) - 0.03, np.maximum(np.abs(p[:, 0]) - 0.035 - 0.09 * np.clip((1.62 - p[:, 1]) / 0.32, 0, 1) * (0.7 + 0.3 * crease(p[:, 1] * 62)), np.maximum(p[:, 1] - 1.64, 1.32 - p[:, 1])), 0.012), WHITE, 170, box=([-0.17, 1.29, 0.05], [0.17, 1.67, 0.24]), res=0.015)
    ang = lambda p: np.arctan2(p[:, 0], -(p[:, 2] - 0.06))  # 0 is behind her
    def collar(p):
        a, y = ang(p), p[:, 1]
        r = 0.12 + 0.26 * np.clip((y - 1.64) / 0.4, 0, 1.2)
        top = 1.97 - 0.09 * np.abs(a) + 0.045 * zig(a * 6 + math.pi)
        return smax((np.abs(np.hypot(p[:, 0], p[:, 2] - 0.06) - r) - 0.018) * 0.8, np.maximum(np.maximum(1.63 - y, y - top), (np.abs(a) - 2.0) * 0.2), 0.01)
    f.soft('body', collar, paint(WHITE, ('#c9b8ff', lambda V: 0.8 * (np.abs(np.sin(ang(V) * 3)) < 0.35) * (V[:, 1] < 1.86))), 330, box=([-0.5, 1.58, -0.45], [0.5, 2.08, 0.4]), res=0.018)
    for k, g in KIDS:
        f.leg(k, (0.075, 0.056, 0.042), 'boot', 0.95, '#6248c8', None, shoe='#3a2a78', sole=PINK, muscle=0.8)
        next(q for q in f.S if q.joint == 'leg' + k).col = rgb(SKIRT) * 0.85  # a knee may push through the skirt
    f.arm('L', (0.07, 0.056, 0.042), wrist=0.68, hand=0.13, skin=SKIN, sleeve=COAT, to=0.84, flare=1.5, rag=0.07, muscle=0.5, claws=0.6)
    f.arm('R', (0.07, 0.056, 0.042), wrist=0.64, hand=0.125, skin=SKIN, sleeve=COAT, to=0.84, flare=1.5, rag=0.07, muscle=0.5, fist=True)
    # the finger
    q = f.hold('R', 0.64, 0.125)
    f.rod('foreR', [[q[0] - 0.01, q[1] + 0.03, q[2] + 0.02, 0.03], [q[0] - 0.02, q[1] - 0.09, q[2] + 0.03, 0.034], [q[0] - 0.005, q[1] - 0.2, q[2] + 0.03, 0.027]], skinned(SKIN), 6)
    f.spike('foreR', [q[0] - 0.005, q[1] - 0.19, q[2] + 0.03], [q[0], q[1] - 0.3, q[2] + 0.035], 0.026, PINK)
    # the books lie on the raised forearm: in the file they stand out to the front, in the game they stand up
    x = f.at('foreL')[0]
    up, out = A([0, 0.34, 0.94]), A([0, -0.94, 0.34])  # up and forward once the arm is lifted
    base = A([x + 0.02, 0.62, 0.08]) + up * 0.09
    y = 0.0
    for i, (w, d, t, c, yaw, off) in enumerate(((0.36, 0.44, 0.12, '#19c2b4', 0.05, 0.0), (0.33, 0.4, 0.085, '#ffc62e', -0.2, 0.01), (0.35, 0.42, 0.11, '#ff4438', 0.14, -0.01), (0.29, 0.36, 0.08, '#4bd04a', -0.1, 0.02), (0.31, 0.37, 0.11, '#2f8ff5', 0.28, 0.0))):
        M_ = np.stack([[1, 0, 0], up, out], 1) @ spin(0, yaw, 0)
        for dy, th, sc, off_, col in ((0.0, 0.022, 1, 0, c), (t / 2, t - 0.012, 0.9, 0.03, '#fff3d2'), (t, 0.022, 1, 0, c)):
            f.hard('foreL', board(base + up * (y + dy) + A([off, 0, 0]), M_, [w * sc + off_, th, d * sc], 3 if col == c else 1), col)
        f.hard('foreL', board(base + up * (y + t / 2) + A([off, 0, 0]) - M_ @ A([w / 2 - 0.012, 0, 0]), M_, [0.03, t + 0.022, d]), rgb(c) * 0.8)
        y += t + 0.022
    # the head: a narrow face with a sharp chin, held high
    C, h = [0, 2.06, 0.2], 0.275
    face, U = f.head(C, h, SKIN, wide=0.82, top=0.84, jaw=(0.56, 0.32), jawy=-0.44, jawh=0.52, out=0.26, chin=1.4, cheek=1.3, gaunt=0.9, brow=1.3, mouth=(-0.6, 0.32, 0.13), curl=-0.3, nose='long', teeth='saw', tooth_=1.1, ears=0.7, eyes=[[-0.38, 0.08, 0.8, 0.29], [0.38, 0.08, 0.8, 0.29]], gaze=(0, -0.3), tongue=False)
    for g in (1, -1):  # glasses with wings
        e = U(g * 0.4, 0.09, 1.1)
        f.ring('head', e, h * 0.33, h * 0.075, PINK, rx=math.pi / 2, ry=g * 0.28, rz=0, sc=(1, 1, 0.86) if False else (1.08, 1, 0.86))
        f.spike('head', U(g * 0.62, 0.28, 1.06), U(g * 1.2, 0.72, 0.72), h * 0.13, PINK)
        f.rod('head', [[*U(g * 0.72, 0.18, 1.0), h * 0.05], [*U(g * 0.9, 0.15, 0.2), h * 0.05]], PINK, 4)
        f.rod('head', [[*U(g * 0.88, 0.12, 0.2), 0.012], [*U(g * 1.05, -0.75, 0.0), 0.012], [*U(g * 0.6, -1.15, -0.2), 0.012]], '#ffd23c', 4)
    f.rod('head', [[*U(-0.1, 0.12, 1.16), h * 0.06], [*U(0.1, 0.12, 1.16), h * 0.06]], PINK, 4)
    # the tower of hair, wound tight, with pencils and a white streak
    axis = lambda y: 0.1 - 0.25 * np.clip(y - 2.1, 0, 1)
    def hair(p):
        y = p[:, 1]
        r = np.interp(y, [1.95, 2.1, 2.22, 2.3, 2.38, 2.48, 2.56, 2.61], [0.2, 0.255, 0.235, 0.17, 0.19, 0.165, 0.09, 0.02])
        z = p[:, 2] - axis(y)
        a = np.arctan2(p[:, 0], z)
        d = np.hypot(p[:, 0], z * 0.95) - r - 0.02 * (crease(a * 4 + y * 14) - 0.5)
        line = U(0, 0.62, 0)[1] - np.clip(U(0, 0, 0.35)[2] - p[:, 2], 0, 0.3) * 1.1 + 0.35 * np.abs(p[:, 0]) * 0
        return smax(d * 0.75, np.maximum(line - y, y - 2.605), 0.012)
    streak = lambda V: (np.abs(np.arctan2(V[:, 0] - 0.02, V[:, 2] - axis(V[:, 1])) + 0.5 - (V[:, 1] - 2.2) * 1.6) < 0.32) * 1.0
    f.soft('head', hair, paint(HAIR, (rgb(HAIR) * 0.66, lambda V: 1 - step(0, 0.4, crease(np.arctan2(V[:, 0], V[:, 2] - axis(V[:, 1])) * 4 + V[:, 1] * 14))), (WHITE, streak)), 520, box=([-0.36, 1.85, -0.35], [0.36, 2.74, 0.5]), res=0.017)
    f.ring('head', [0, 2.31, axis(2.31)], 0.165, 0.03, PINK)
    for g, c in ((1, '#ffd23c'), (-1, '#19c2b4')):
        a, b = A([g * -0.2, 2.3, 0.12]), A([g * 0.27, 2.54, 0.02])
        f.rod('head', [[*a, 0.02], [*b, 0.02]], c, 5)
        f.rod('head', [[*b, 0.022], [*(b + (b - a) * 0.09), 0.022]], PINK, 5)
    return f
