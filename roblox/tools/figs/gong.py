# Grandpa Gong: a crooked grandfather clock that woke up. A hood with a dial for shoulders, a thin waist with the pendulum behind a row of teeth, long thin arms of turned wood.
from figs._figs_i import *

SKIN, WOOD, DARK, GOLD, CAP = '#cbaaff', '#f57a35', '#a8402e', '#ffc93c', '#2f8df0'


def make():
    f = Fig('gong', 8200, seed=5)
    f.bones(hip=0.62, knee=0.33, legx=0.2, chest=1.55, neck=(1.72, 0.22), armx=0.68, elbow=1.1, armz=0.04, jaw=(1.88, 0.42))
    f.joint('pend', 'body', [0, 1.15, 0.33])
    f.joint('bigHand', 'body', [0, 1.4, 0.43])
    grain = lambda V: 0.7 * (np.sin(V[:, 0] * 46 + np.sin(V[:, 1] * 9) * 2.4 + V[:, 2] * 30) > 0.45)
    wood = paint(WOOD, (DARK, grain), (rgb(DARK), blots(2, 6, 0.5)), ('#ff9a4a', near([0, 1.4, 0.4], 0.6, 0.8)))
    # the case: hood, waist, foot
    hood = slab([0, 1.42, 0.02], [0.52, 0.34, 0.31], [0.46, 0.28], 0.03)
    waist = slab([0, 0.9, 0.0], [0.32, 0.28, 0.23], None, 0.02)
    foot = slab([0, 0.6, 0.0], [0.36, 0.07, 0.26], [0.48, 0.34], 0.02)
    door = slab([0, 0.88, 0.26], [0.22, 0.2, 0.16], None, 0.012)
    face_ = lambda p: np.maximum(np.hypot(p[:, 0], p[:, 1] - 1.4) - 0.3, np.abs(p[:, 2] - 0.42) - 0.1)
    bite = [ell([0.56, 1.13, 0.2], [0.13, 0.09, 0.2]), ell([-0.5, 0.6, 0.32], [0.13, 0.1, 0.15]), ell([-0.54, 1.62, -0.25], [0.12, 0.13, 0.13])]
    f.soft('body', cut(cut(join(0.012, hood, waist, foot), door, 0.008), face_, 0.008), paint(wood, ('#2a1030', inside(grow(door, 0.012), 0.01))), 520, res=0.02)
    for y, w, z, h in ((1.79, 1.2, 0.76, 0.08), (1.12, 0.98, 0.64, 0.075), (0.53, 1.06, 0.78, 0.085)):  # mouldings
        f.box('body', [0, y, 0.01], [w, h, z], '#c94a30', rz=0.03 if y > 1 else -0.02)
    for x in (-0.46, 0.46):  # pillars, one of them cracked
        turned(f, 'body', [x, 1.17, 0.33], [[0.075, 0], [0.05, 0.05], [0.066, 0.16], [0.045, 0.3], [0.066, 0.44], [0.05, 0.53], [0.08, 0.58]], GOLD, 7)
    # the dial
    q = turned(f, 'body', [0, 1.4, 0.325], [[0.27, 0.0], [0.2, 0.02], [0.0001, 0.03]], paint('#fff4d8', ('#e2c48a', lambda V: step(0.12, 0.29, np.hypot(V[:, 0], V[:, 1] - 1.4)) * 0.5)), 16, [0, 0, 1])
    q.calm = [0, 1.4, 0.33], 0.45
    f.ring('body', [0, 1.4, 0.36], 0.29, 0.04, GOLD, rx=math.pi / 2)
    for i in range(12):
        a = i * math.pi / 6
        c, s = math.cos(a), math.sin(a)
        f.box('body', [s * 0.21, 1.4 + c * 0.21, 0.356], [0.026 if i % 3 else 0.04, 0.05 if i % 3 else 0.085, 0.02], '#4a2350', rz=-a)
    for a, b in (((-0.02, 0.06), (-0.12, 0.12)), ((-0.12, 0.12), (-0.13, 0.2)), ((-0.12, 0.12), (-0.21, 0.1))):  # a crack in the glass
        f.rod('body', [[a[0], 1.4 + a[1], 0.355, 0.009], [b[0], 1.4 + b[1], 0.35, 0.006]], '#8a6a7a', 3)
    f.rod('body', [[0, 1.4, 0.37, 0.022], [-0.08, 1.44, 0.372, 0.026], [-0.15, 1.475, 0.372, 0.004]], '#e23b5a', 4)  # the small hand stands still, as he does not know the hour
    f.rod('bigHand', [[0, 1.33, 0.4, 0.018], [0, 1.4, 0.4, 0.02], [0, 1.53, 0.4, 0.034], [0, 1.64, 0.4, 0.004]], '#4a2350', 4)
    dot(f, 'bigHand', [0, 1.4, 0.39], [0, 0, 1], 0.05, 0.05, '#e23b5a', 7)
    # the door of the pendulum is a mouth
    f.box('body', [0, 0.88, 0.14], [0.46, 0.42, 0.03], '#3a1244')
    for i, x in enumerate((-0.16, -0.055, 0.055, 0.16)):
        thorn(f, 'body', [x, 1.1, 0.24], [x + 0.01, 1.1 - (0.19 if i in (0, 3) else 0.12), 0.27], 0.055, BONE)
        thorn(f, 'body', [x + 0.02, 0.66, 0.24], [x + 0.02, 0.66 + (0.15 if i in (1, 2) else 0.11), 0.27], 0.05, BONE)
    for g in (1, -1):
        f.rod('body', [[g * 0.25, 0.68, 0.23, 0.03], [g * 0.25, 1.09, 0.23, 0.03]], GOLD, 4)
    f.rod('pend', [[0, 1.17, 0.2, 0.016], [0, 0.88, 0.21, 0.016]], GOLD, 4)
    turned(f, 'pend', [0, 0.87, 0.185], [[0.09, 0], [0.105, 0.03], [0.07, 0.055], [0.0001, 0.065]], GOLD, 11, [0, 0, 1])
    # the back: a key as big as a shovel, and springs that have jumped out
    f.rod('body', [[0, 1.42, -0.25, 0.045], [0, 1.42, -0.55, 0.045]], GOLD, 6)
    for g in (1, -1):
        f.ring('body', [g * 0.15, 1.42, -0.56], 0.13, 0.045, GOLD, rx=math.pi / 2)
    f.rod('body', [[-0.34 - i * 0.012 + 0.05 * math.sin(i * 1.9), 1.78 + i * 0.045, -0.14 + 0.05 * math.cos(i * 1.9), 0.017] for i in range(10)], '#8fa6d8', 3)
    q = A([-0.47, 2.3, -0.12])  # the cuckoo has had enough
    f.soft('body', join(0.03, ell(q, [0.1, 0.11, 0.13]), ell(q + [0, 0.12, 0.08], 0.09), cone(q + [0, 0.02, -0.08], q + [0, 0.12, -0.25], 0.06, 0.03)), paint('#ffe14a', ('#ff9a2e', low(q[1] - 0.1, q[1] + 0.02))), 110, res=0.015)
    thorn(f, 'body', q + [0, 0.12, 0.14], q + [0, 0.09, 0.28], 0.045, '#ff5a36')
    for g in (1, -1):
        dot(f, 'body', q + [g * 0.055, 0.15, 0.13], [g * 0.7, 0.2, 1], 0.03, 0.02, INK, 5)
        thorn(f, 'body', q + [g * 0.08, 0.03, 0.02], q + [g * 0.27, 0.12, -0.08], 0.05, '#ff9a2e')
    # a bell on either shoulder: he strikes them himself
    for k, g in KIDS:
        x = f.at('arm' + k)[0]
        turned(f, 'arm' + k, [x + g * 0.03, 1.56, 0.04], [[0.25, 0], [0.225, 0.06], [0.18, 0.18], [0.12, 0.26], [0.0001, 0.29]], paint(GOLD, ('#d98a1e', low(1.56, 1.66)), ('#fff2a8', near([x + g * 0.1, 1.76, 0.16], 0.12))), 12, [g * 0.12, 1, 0])
        thorn(f, 'arm' + k, [x + g * 0.06, 1.82, 0.04], [x + g * 0.09, 2.02, 0.04], 0.05, '#7d8fb8')
    # arms like the legs of a chair, with old hands
    for k, g in KIDS:
        (x, y, z), (ex, ey, _) = f.at('arm' + k), f.at('fore' + k)
        turned(f, 'arm' + k, [ex, ey - 0.02, z], [[0.05, 0], [0.085, 0.06], [0.055, 0.13], [0.105, 0.26], [0.07, 0.36], [0.1, 0.44], [0.08, 0.52]], wood, 9)
        f.ball('fore' + k, [ex, ey, z], 0.09, GOLD)
    f.arm('L', (0.1, 0.085, 0.07), wrist=0.69, hand=0.23, skin=SKIN, claws=1.0, muscle=0.7, glove=None)
    f.arm('R', (0.1, 0.085, 0.07), wrist=0.66, hand=0.2, skin=SKIN, fist=True, muscle=0.7)
    f.S = [q for q in f.S if not (q.joint in ('armL', 'armR') and isinstance(q, Soft))]
    for k, g in KIDS:  # sleeves of a nightshirt that is only rags
        ex, ey, z = f.at('fore' + k)
        f.soft('fore' + k, torn(folds(cone([ex, ey - 0.06, z], [ex, ey - 0.4, z], 0.11, 0.17), 0.03, 7, 1, 0.7, 1.1, (ex, z)), 0.78, 0.09, 6, 2, (ex, z)), paint(CAP, (rgb('#dff0ff'), bands(0, 0.075)), (rgb(CAP) * 0.6, low(0.78, 0.86))), 150, tag='limb', under=0.86)
    # the beater: a round head in red felt, held low
    x, _, z = f.at('foreR')
    f.rod('foreR', [[x, 0.55, z - 0.3, 0.035], [x, 0.5, z + 0.1, 0.035], [x, 0.42, z + 0.62, 0.035]], '#a8542a', 5)
    d = unit(A([0, -0.17, 1.0]))
    p = A([x, 0.44, z + 0.5])
    turned(f, 'foreR', p, [[0.0001, -0.02], [0.13, 0.0], [0.24, 0.1], [0.24, 0.3], [0.13, 0.4], [0.0001, 0.42]], paint('#f0384a', ('#a81f44', blots(1, 9))), 12, d)
    for s_ in (0.08, 0.32):
        turned(f, 'foreR', p + d * (s_ - 0.03), [[0.225, 0.0], [0.262, 0.0], [0.262, 0.06], [0.225, 0.06]], GOLD, 12, d, sharp=True)
    # legs: turned wood too, in striped nightclothes and big slippers
    for k, g in KIDS:
        f.leg(k, (0.098, 0.095, 0.075), 'boot', 1.35, SKIN, CAP, to=0.24, shoe='#e23b5a', sole='#fff1d6', wide=0.05, rag=0.07, toes=0.4)
        x = f.at('shin' + k)[0]
        f.ball('shin' + k, [x + g * 0.07, 0.25, 0.27], 0.075, '#fff1d6')
    # the head comes out of the broken roof
    f.soft('body', path([[0, 1.7, 0.0, 0.15], [0, 1.84, 0.16, 0.13], [0, 2.0, 0.26, 0.14]]), skinned(rgb(SKIN) * 0.85), 90)
    for g in (1, -1):
        f.soft('body', plane(slab([g * 0.36, 1.92, 0.24], [0.26, 0.15, 0.06], None, 0.015), [g * 0.55, 1, 0], 0.55 * 0.36 + 1.94, 0.01), wood, 70)
        turned(f, 'body', [g * 0.54, 1.82, 0.24], [[0.05, 0], [0.085, 0.07], [0.05, 0.15], [0.0001, 0.27]], GOLD, 7)
    C, h = [0, 2.2, 0.44], 0.38
    face, U = f.head(C, h, SKIN, wide=0.82, top=0.9, jaw=(0.62, 0.5), jawy=-0.5, jawh=0.56, out=0.3, chin=1.9, brow=1.3, cheek=1.3, gaunt=0.0, mouth=(-0.62, 0.48, 0.24), curl=-0.08, teeth='wild', tooth_=1.15, nose='hook', ears=1.2,
                     eyes=[[-0.34, 0.1, 0.82, 0.29], [0.34, 0.1, 0.82, 0.23]], split=True, want=900)
    hairy = paint('#f4f7ff', ('#a9b8e8', blots(3, 14)))
    for g in (1, -1):
        f.soft('head', path([[*U(g * 0.02, -0.25, 1.16), h * 0.11], [*U(g * 0.36, -0.3, 1.1), h * 0.15], [*U(g * 0.75, -0.55, 0.92), h * 0.12], [*U(g * 0.98, -1.0, 0.86), h * 0.02]]), hairy, 110, res=0.014)
        f.spike('head', U(g * 0.12, 0.34, 1.04), U(g * 1.0, 0.72, 0.8), h * 0.13, '#f4f7ff', bend=[0, h * 0.1, 0.02])
        f.tufts('head', U(g * 0.84, 0.1, -0.1), '#f4f7ff', 4, 0.2, 0.05, 1.2, (g * 1.6, -0.1, -0.5), 3 + g)
    # the nightcap hangs over, with a bell at the end
    cap = path([[*U(0, 0.75, -0.12), h * 0.8], [*U(-0.12, 1.2, -0.25), h * 0.6], [*U(-0.42, 1.65, -0.4), h * 0.38], [*U(-0.95, 1.72, -0.35), h * 0.26], [*U(-1.42, 1.35, -0.1), h * 0.16]])
    cap = join(h * 0.15, cap, ell(U(0, 0.62, -0.1), [h * 0.86, h * 0.6, h * 0.98]))
    cap_ = lambda p: smax(cap(p) - 0.02 * crease(p[:, 1] * 30 + p[:, 0] * 14), U(0, 0.52, 0)[1] - (p[:, 2] - C[2]) * -0.35 - p[:, 1], 0.01)
    f.soft('head', cap_, paint(CAP, (rgb(CAP) * 0.62, blots(3, 9))), 420)
    for x, y, z in ((0.3, 1.05, 0.5), (-0.35, 0.95, 0.6), (0.05, 1.5, 0.2), (0.45, 1.05, -0.5), (-0.5, 1.95, -0.1), (-0.2, 1.3, -0.8)):  # moons and stars
        v = A(U(x, y, z))
        n = unit(slope(cap_, v[None])[0])
        dot(f, 'head', v - n * (cap_(v[None])[0] + 0.012), n, 0.055, 0.03, '#ffe14a', 5)
    f.ring('head', U(0, 0.6, -0.04), h * 0.88, h * 0.16, '#f4f7ff', rx=-0.32, sc=(0.98, 1, 1.12))
    turned(f, 'head', U(-1.52, 0.92, -0.02), [[0.11, 0], [0.09, 0.06], [0.07, 0.14], [0.0001, 0.17]], GOLD, 8)
    f.ball('head', U(-1.52, 0.9, -0.02), 0.04, '#e23b5a')
    return f
