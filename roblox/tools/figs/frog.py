# A zombie in a frog costume: wide and squat, feet like shovels, and his own face looks out of the frog's open mouth. He leaps.
from figure import *

SKIN, SUIT, BELLY, FEET = '#ee74b4', '#38c94a', '#f8ef8e', '#ff9a2a'


def make():
    f = Fig('frog', 5250, seed=3)
    f.bones(hip=0.5, knee=0.27, legx=0.24, chest=0.98, neck=(1.05, 0.14), armx=0.42, elbow=0.7, armz=0.12)
    trunk = join(0.08, loft([[0.3, 0, 0.26, 0.22], [0.44, 0.02, 0.42, 0.34], [0.62, 0.03, 0.46, 0.37], [0.82, 0.02, 0.41, 0.31], [1.0, 0.02, 0.32, 0.23], [1.12, 0.04, 0.2, 0.16]], box=2.3), ell([0, 0.85, -0.12], [0.36, 0.28, 0.24]))
    inner = ribs(grow(trunk, -0.02), 0.6, 0.9, 0.1, 0.03)
    holes = [rip(-0.95, 0.76, 0.42, 0.15, 1), rip(2.5, 0.8, 0.45, 0.14, 3)]
    suit = folds(trunk, 0.02, 9, 1, 0.3, 0.6)
    for q in holes:
        suit = pit(suit, q, inner)
    tummy = lambda V: (1 - step(0.8, 0.95, np.hypot(V[:, 0] / 0.31, (V[:, 1] - 0.62) / 0.33))) * step(0, 0.08, V[:, 2])
    f.soft('body', suit, paint(SUIT, (rgb(SUIT) * 0.6, blots(2, 8)), *[('#d4f23c', near(q, 0.13, 0.3)) for q in ([0.14, 0.9, -0.36], [-0.2, 0.62, -0.32], [0.24, 0.55, -0.28])], (BELLY, tummy), *[(rgb(SUIT) * 0.4, inside(q, 0.03)) for q in holes]), 900)
    f.soft('body', inner, paint('#6a2560', (BONE, lambda V: step(0.35, 0.8, inner.bone(V)))), 300)
    for i, y in enumerate((0.42, 0.56, 0.7, 0.84)):  # a zip that nobody can close any more
        f.rod('body', [[*surface(trunk, [-0.07, y + 0.015, 0.3], 0.014), 0.013], [*surface(trunk, [0.07, y - 0.015, 0.3], 0.014), 0.013]], '#8a4a1c', 4)
    # legs like springs, feet like shovels
    for k, g in KIDS:
        f.leg(k, (0.19, 0.14, 0.08), None, 1.0, SKIN, SUIT, to=0.12, wide=0.03, rag=0.04)
        x = f.at('leg' + k)[0]
        toes = [(-0.62, 0.36), (0.0, 0.45), (0.62, 0.36)]
        tip = [A([x + g * 0.05 + math.sin(a) * r, 0.035, 0.03 + math.cos(a) * r]) for a, r in toes]
        web = lambda p, x=x, g=g: smax(ell([x + g * 0.05, 0.02, 0.1], [0.27, 0.055, 0.29])(p), (p[:, 2] - 0.31 - 0.05 * np.cos((p[:, 0] - x - g * 0.05) * 25)), 0.01)
        foot = join(0.03, web, *[cone([x, 0.08, 0.04], [*t], 0.055, 0.04) for t in tip], *[ell(t, [0.065, 0.05, 0.065]) for t in tip], cone([x, 0.18, 0], [x, 0.08, 0.02], 0.09, 0.1))
        f.soft('shin' + k, above(foot, 0.004), paint(FEET, ('#ffd45a', lambda V, tip=tip: np.max([1 - step(0.05, 0.08, np.linalg.norm(V - t, axis=1)) for t in tip], 0)), ('#c4581a', low(0.0, 0.035))), 330, tag='limb', res=0.016)
    # arms, with big web gloves
    for k, g in KIDS:
        f.arm(k, (0.15, 0.105, 0.07), wrist=0.44, hand=0.12, skin=SKIN, sleeve=SUIT, to=0.62 if k == 'L' else 0.76, muscle=1.1, claws=0, bone=k == 'R')
        f.S = [q for q in f.S if not (q.joint == 'fore' + k and getattr(q, 'want', 0) == 560)]
        x, z = f.at('fore' + k)[0], 0.12
        tip = [A([x, 0.2, z - 0.15]), A([x, 0.14, z]), A([x, 0.19, z + 0.15]), A([x - g * 0.03, 0.31, z + 0.19])]
        palm = A([x, 0.38, z])
        web = lambda p, x=x, z=z: np.maximum(np.linalg.norm((p - [x, 0.36, z]) * [0, 1, 1], axis=1) - 0.17, np.maximum(np.abs(p[:, 0] - x) - 0.02, p[:, 1] - 0.4))
        fore = cone([x, 0.7, z], [x, 0.42, z], 0.1, 0.07)
        hand = join(0.025, join(0.05, fore, ell(palm, [0.06, 0.08, 0.09])), web, *[cone(palm, t, 0.045, 0.034) for t in tip], *[ell(t, 0.056) for t in tip])
        f.soft('fore' + k, hand, paint(skinned(SKIN, 5), (SUIT, lambda V: 1 - step(0.45, 0.49, V[:, 1])), ('#ffd45a', lambda V, tip=tip: np.max([1 - step(0.045, 0.07, np.linalg.norm(V - t, axis=1)) for t in tip], 0))), 400, res=0.014, tag='limb')
    # the head: first his own, then the frog around it
    C, h = [0, 1.2, 0.24], 0.3
    face, U = f.head(C, h, SKIN, wide=1.12, top=0.7, jaw=(0.95, 0.7), jawh=0.42, chin=1.0, brow=1.2, gaunt=0.0, mouth=(-0.45, 0.82, 0.26), curl=0.16, nose='hole', ears=0, teeth='saw', tooth_=1.15,
                     eyes=[[-0.42, 0.14, 0.76, 0.27], [0.42, 0.14, 0.76, 0.22]], want=800)
    hood = join(0.05, ell(U(0, 0.28, -0.12), [h * 1.6, h * 0.98, h * 1.28]), ell(U(0, 0.1, 0.35), [h * 1.45, h * 0.86, h * 1.0]), *[ell(U(g * 0.72, 1.05, 0.1), h * 0.5) for g in (1, -1)])
    open_ = lambda p: (np.linalg.norm((p - U(0, -0.3, 0)) / A([h * 1.34, h * 0.86, 9]), axis=1) - 1 + 0.05 * zig(p[:, 0] * 48)) * h * 0.8
    hood = lambda p, q=hood: smax(smax(q(p), -np.maximum(open_(p), U(0, 0, 0.02)[2] - p[:, 2]), 0.02), U(0, -0.85, 0)[1] - p[:, 1], 0.03)
    f.soft('head', hood, paint(SUIT, (rgb(SUIT) * 0.62, blots(3, 8)), ('#c9343f', lambda V: (1 - step(0.0, 0.05, open_(V))) * step(0.1, 0.25, V[:, 2])), *[('#d4f23c', near(U(*q), 0.13, 0.3)) for q in ((0.1, 1.1, -0.75), (-0.75, 0.6, -1.0), (0.95, 0.65, -0.75))]), 760)
    # one frog eye is fine, the other hangs on its thread
    f.ball('head', U(-0.74, 1.14, 0.42), h * 0.4, '#ffffff')
    f.hard('head', lambda D: disc(U(-0.74, 1.14, 0.42), h * 0.4, [-0.15, 0.25, 1], 0.6, D, 1.03, 11), INK)
    f.rod('head', [[*U(0.72, 1.05, 0.5), 0.014], [*U(0.95, 0.95, 0.95), 0.014], [*U(1.25, 0.62, 1.0), 0.014], [*U(1.3, 0.3, 0.95), 0.014]], '#ff5f6e', 4)
    f.ball('head', U(1.3, 0.1, 0.95), h * 0.33, '#ffffff')
    f.hard('head', lambda D: disc(U(1.3, 0.1, 0.95), h * 0.33, [0.3, 0.2, 1], 0.6, D, 1.03, 11), INK)
    f.soft('head', ell(U(0.72, 1.08, 0.42), [h * 0.3, h * 0.3, h * 0.2]), '#14502a', 50)
    return f
