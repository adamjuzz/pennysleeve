# The fisherman who was caught by the sea: a deep-sea head with a jaw like a bucket, a yellow coat, and his rod.
from figs._figs_e import *

SKIN, PALE, COAT, BOOT, FIN = '#22b4da', '#b9f0e0', '#ffd630', '#e8432f', '#ff5fa2'


def make():
    f = Thing('angler', 5220, seed=5)
    f.bones(hip=0.62, knee=0.34, legx=0.17, chest=1.2, neck=(1.24, 0.12), armx=0.42, elbow=0.82, armz=0.05, jaw=(1.36, 0.16))
    # a thin fish body in a wide coat that hangs open
    trunk = loft([[0.5, 0, 0.2, 0.15], [0.66, 0.02, 0.24, 0.2], [0.86, 0.05, 0.25, 0.22], [1.08, 0.03, 0.29, 0.22], [1.24, 0.0, 0.27, 0.2], [1.36, 0.04, 0.16, 0.14]], box=2.2)
    trunk = join(0.1, trunk, ell([0, 1.2, -0.12], [0.29, 0.2, 0.2]))
    belly = lambda p: trunk(p) - 0.014 * crease(p[:, 1] * 2 * math.pi / 0.085) * step(0.05, 0.15, p[:, 2])
    f.soft('body', belly, paint(PALE, ('#6fcfc8', lambda V: step(0.4, 0.9, 1 - crease(V[:, 1] * 2 * math.pi / 0.085))), (SKIN, lambda V: step(0.07, 0.16, np.abs(V[:, 0])))), 260)
    shape = loft([[0.3, 0, 0.42, 0.34], [0.5, 0.0, 0.36, 0.29], [0.72, 0.01, 0.305, 0.25], [0.98, 0.02, 0.32, 0.25], [1.22, -0.02, 0.32, 0.25], [1.36, 0.0, 0.2, 0.19]], box=2.3)
    shape = join(0.08, shape, ell([0, 1.22, -0.14], [0.31, 0.2, 0.21]), *[ell([g * 0.36, 1.23, 0.03], [0.14, 0.12, 0.14]) for g in (1, -1)])
    coat = folds(shape, 0.05, 9, 2, 0.45, 1.05)
    gap = lambda p: np.maximum(np.abs(p[:, 0] - 0.01) - 0.06 - 0.17 * np.clip(1.12 - p[:, 1], 0, 1) - 0.012 * zig(p[:, 1] * 30), 0.02 - p[:, 2])
    coat = torn(coat, 0.34, 0.13, 7, 3)
    skin_ = lambda p: np.maximum(smax(coat(p), -gap(p), 0.012), -grow(shape, -0.05)(p))
    c0 = rgb(COAT)
    f.soft('body', skin_, paint(COAT, (c0 * [1, 0.72, 0.5], blots(2, 8)), ('#fff3a8', high(1.2, 1.42)), ('#d9801a', low(0.34, 0.42)), ('#b3621a', inside(grow(shape, -0.035), 0.01))), 900, under=0.6)
    # collar, and buckles that hang open
    f.ring('body', [0, 1.33, -0.03], 0.2, 0.062, '#e89a12', rx=0.3)
    for y, x in ((1.02, 0.13), (0.86, 0.155), (0.7, 0.18)):
        f.box('body', [x + 0.02, y, surface(shape, [x, y, 0.2], 0.0)[2]], [0.11, 0.055, 0.05], '#4a3560', ry=0.35)
    # the fin that tore the coat
    root = [[0, 1.37 - 0.02 * i - 0.035 * i * i, -0.18 - 0.055 * i] for i in range(5)]
    tips = [[0.02, 1.72, -0.24], [0, 1.68, -0.5], [-0.02, 1.45, -0.66], [0.02, 1.14, -0.68], [0, 0.86, -0.58]]
    fin(f, 'body', root, tips, FIN, '#a3266f', 0.026, 0.28)
    for k, g in KIDS:
        f.leg(k, (0.12, 0.1, 0.09), 'boot', 1.22, SKIN, None, shoe=BOOT, sole='#fff1d0')
        x = f.at('shin' + k)[0]
        f.S = [q for q in f.S if not (q.joint == 'shin' + k and getattr(q, 'want', 0) == 190)]
        shaft = wrinkles(cone([x, 0.4, 0], [x, 0.14, 0.0], 0.15, 0.115), 0.016, 60, 1)
        f.soft('shin' + k, smax_top(shaft, 0.42), paint(BOOT, (rgb(BOOT) * 0.7, blots(4, 12))), 130, tag='limb')
        f.ring('shin' + k, [x, 0.42, 0], 0.142, 0.032, '#fff1d0')
    # arms: a coat sleeve and wet webbed claws; the right hand holds the rod
    f.arm('L', (0.13, 0.095, 0.07), wrist=0.5, hand=0.17, skin=SKIN, sleeve=COAT, to=0.68, flare=1.45, rag=0.08, claws=1.2)
    f.arm('R', (0.13, 0.095, 0.07), wrist=0.52, hand=0.15, skin=SKIN, sleeve=COAT, to=0.7, flare=1.45, rag=0.08, fist=True)
    root = [[0.47, 0.8, -0.03], [0.47, 0.7, -0.03], [0.47, 0.6, -0.02], [0.47, 0.52, 0.0]]
    fin(f, 'foreL', root, [[0.6, 0.92, -0.26], [0.63, 0.74, -0.3], [0.6, 0.57, -0.25], [0.55, 0.44, -0.14]], FIN, '#a3266f', 0.02)
    h = f.hold('R', 0.52, 0.15) + [0, 0, 0.05]
    Q = lambda y, z, x=0.0: h + [x - 0.24 * z, y, z]  # it leans away from the face
    # the rod points forward here; with the arm up it stands over his head, and the line hangs in front of it
    f.bar('foreR', [[*Q(-0.03, -0.36), 0.045], [*Q(-0.012, -0.12), 0.045], [*Q(0.0, 0.0), 0.036], [*Q(0.012, 0.2), 0.045]], '#8a4a2a', 6)
    f.bar('foreR', [[*Q(0.01, 0.16), 0.036], [*Q(0.05, 0.5), 0.034], [*Q(0.07, 0.85), 0.03], [*Q(0.02, 1.15), 0.02], [*Q(-0.12, 1.36), 0.016], [*Q(-0.26, 1.42), 0.012]], paint('#ff8a3a', ('#8a3a2a', bands(0.05, 0.12, axis=2))), 5)
    f.wheel('foreR', Q(-0.075, 0.14), [[0.02, -0.055], [0.085, -0.055], [0.085, -0.035], [0.05, -0.03], [0.05, 0.03], [0.085, 0.035], [0.085, 0.055], [0.02, 0.055]], '#c9d6ea', rz=math.pi / 2, D0=0.8)
    f.bar('foreR', [[*Q(-0.075, 0.14, -0.06), 0.014], [*Q(-0.12, 0.14, -0.1), 0.014], [*Q(-0.12, 0.14, -0.17), 0.022]], '#4a3560', 4)
    f.bar('foreR', [[*Q(-0.26, 1.42), 0.008], [*Q(-0.27, 1.1), 0.008], [*Q(-0.25, 0.86), 0.008]], '#f4fbff', 3)
    f.bar('foreR', [[*Q(-0.25, 0.88), 0.02], [*Q(-0.25, 0.74), 0.022], [*Q(-0.2, 0.66), 0.022], [*Q(-0.13, 0.69), 0.02], [*Q(-0.12, 0.77), 0.004]], '#e6eef8', 5)
    f.ball('foreR', Q(-0.262, 0.98), 0.05, paint('#ffffff', (BOOT, lambda V: (V[:, 2] < h[2] + 0.98).astype(float))))
    # the head: wide and flat, eyes that look past each other, the lower jaw longer than the upper one
    C = A([0, 1.55, 0.32])
    eyes = [(C + [0.235, 0.15, 0.24], 0.16), (C + [-0.23, 0.16, 0.25], 0.13)]
    skull = join(0.08, ell(C + [0, 0.02, -0.04], [0.42, 0.25, 0.42]), slab(C + [0, -0.03, 0.2], [0.33, 0.09, 0.22], [0.36, 0.24], 0.06), ell(C + [0, -0.06, -0.24], [0.33, 0.22, 0.22]))
    for (c, r), g in zip(eyes, (1, -1)):
        skull = join(0.06, skull, ell(c + [0, 0.02, -0.05], r * 1.28))
    for c, r in eyes:
        skull = cut(skull, ell(c + [0, 0.02, r * 0.35], [r * 1.12, r * 1.1, r * 1.0]), 0.015)
    lip = lambda p: C[1] - 0.12 + 0.5 * np.clip(p[:, 2] - C[2], 0, 0.6) ** 2 - 0.25 * p[:, 0] ** 2
    palate = ell(C + [0, -0.17, 0.12], [0.33, 0.14, 0.36])
    skull = cut((lambda s0: lambda p: smax(s0(p), lip(p) - p[:, 1], 0.02))(skull), palate, 0.02)
    s0 = rgb(SKIN)
    f.soft('head', skull, paint(SKIN, (s0 * 0.7, blots(5, 13, 0.7)), ('#1688c4', high(1.68, 1.8)), ('#b8f26a', lambda V: step(0.35, 0.55, np.sin(V[:, 0] * 24) * np.sin(V[:, 2] * 22 + 1)) * step(1.62, 1.7, V[:, 1])), ('#0c3560', lambda V: np.max([1 - step(r * 1.1, r * 1.5, np.linalg.norm(V - c, axis=1)) for c, r in eyes], 0)), ('#6b1548', inside(grow(palate, 0.006), 0.012))), 720, res=0.014)
    for (c, r), g, way in zip(eyes, (1, -1), ((0.05, 0.42, 1), (-0.12, 0.5, 1))):
        eyeball(f, 'head', c, r, way, '#f6ff8a', '#ff7a1c', 0.5, 0.26)
    for (c, r), g in zip(eyes, (1, -1)):
        hood(f, 'head', c, r, g, '#1a94c8', 130, 1.24, 0.4, 0.45, 0.7)
    # the jaw, a bucket full of needles
    J = A([0, 1.33, 0.42])
    bowl = join(0.06, ell(J + [0, -0.04, 0.0], [0.48, 0.24, 0.48]), slab(J + [0, -0.12, 0.3], [0.2, 0.08, 0.16], [0.13, 0.12], 0.05), ell(J + [0, 0.06, 0.36], [0.3, 0.09, 0.14]))
    line = lambda x, z: J[1] + 0.0 + 0.24 * np.clip(z - J[2], 0, 1)
    inner = ell(J + [0, 0.05, 0.02], [0.4, 0.21, 0.41])
    jaw = cut(lambda p: smax(bowl(p), p[:, 1] - line(p[:, 0], p[:, 2]), 0.03), inner, 0.02)
    f.soft('jaw', jaw, paint(SKIN, (PALE, lambda V: 0.9 * (1 - step(1.14, 1.3, V[:, 1])) * step(0.3, 0.6, V[:, 2])), (s0 * 0.7, blots(8, 12, 0.6)), ('#8a1c55', inside(grow(inner, 0.006), 0.012))), 480, res=0.015)
    f.ball('jaw', J + [0, -0.02, 0.1], 0.2, '#ff6f9f', (0.9, 0.4, 1.1))
    rnd = np.random.RandomState(4)
    for i, a in enumerate(np.linspace(-1.75, 1.75, 10)):
        p = J + [math.sin(a) * 0.435, 0, math.cos(a) * 0.45 + 0.0]
        p[1] = line(0, p[2]) - 0.03
        tall = (0.3 if i % 2 else 0.19) * (1 - 0.13 * abs(a)) + 0.05 * rnd.rand()
        fang(f, 'jaw', p, p + [-math.sin(a) * 0.03 + 0.02 * (rnd.rand() - 0.5), tall, -math.cos(a) * 0.0 + 0.03], 0.034, '#fff6cf')
    for i, a in enumerate(np.linspace(-1.1, 1.1, 6)):
        p = C + [math.sin(a) * 0.33, 0, 0.0 + math.cos(a) * 0.37]
        p[1] = float(lip(p[None])[0]) + 0.03
        fang(f, 'head', p, p + [0, -0.15 - 0.05 * (i % 2), 0.0], 0.034, '#fff6cf')
    # gill fins at both sides
    for g in (1, -1):
        root = [C + [g * 0.38, 0.12, -0.12], C + [g * 0.4, 0.03, -0.14], C + [g * 0.4, -0.06, -0.15], C + [g * 0.36, -0.14, -0.16]]
        tips = [C + [g * 0.62, 0.36, -0.3], C + [g * 0.76, 0.14, -0.36], C + [g * 0.74, -0.08, -0.36], C + [g * 0.58, -0.24, -0.32]]
        fin(f, 'head', root, tips, FIN, '#a3266f', 0.024, 0.32)
    # the lure
    f.hard('head', lambda D: tube([[*(C + [0, 0.2, -0.06]), 0.055], [*(C + [0, 0.36, -0.22]), 0.036], [*(C + [0.02, 0.56, -0.26]), 0.03], [*(C + [0.04, 0.68, -0.1]), 0.026], [*(C + [0.05, 0.6, 0.06]), 0.022]], min(D, 0.8), 1, 5), '#1688c4')
    L = C + [0.05, 0.5, 0.09]
    glow(f.ball('head', L, 0.13, paint('#8dffe4', ('#ffffff', near(L + [0.02, 0.05, 0.09], 0.13, 0.8)))))
    for a in range(5):
        t = a * 2 * math.pi / 5 + 0.3
        f.spike('head', L + [0.07 * math.sin(t), 0.06 * math.cos(t), 0], L + [0.23 * math.sin(t), 0.23 * math.cos(t), -0.03], 0.03, '#d8fff4')
    return f


def smax_top(f, y):
    return below(f, y)
