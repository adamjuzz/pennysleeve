# The one that drifts: a thin party guest who hangs from six balloons with a bad temper and drops water balloons.
from figure import *
from figs._f import *

SKIN, SHIRT, SHORTS, STRAP = '#7deecb', '#ff4f9a', '#5b45c9', '#ffb52e'


def balloon(f, at, R, col, yaw=0.0, lean=0.0, up=0.3, mood=0, tie=(0, 1.2, -0.17), plaster=False):
    """at: the middle. The face looks along yaw, a little upwards."""
    c = A(at, float)
    M = spin(0, yaw, 0) @ spin(-up * 0.35, 0, lean)
    foot = c - M @ A([0, R * 1.18, 0])
    out = lambda m: ((m[0]) @ M.T + foot, m[1] @ M.T, m[2])
    lit = c + R * A([0.35, 0.75, 0.5])
    f.hard('balloons', lambda D: out(egg(R, D)), paint(col, (rgb(col) * 0.72, low(c[1] - R, c[1] + R * 0.1)), (np.clip(rgb(col) * 1.1 + 55, 0, 255), near(lit, R * 0.75, 0.8))))
    f.spike('balloons', foot + M @ A([0, -R * 0.2, 0]), foot + M @ A([0, R * 0.16, 0]), R * 0.17, rgb(col) * 0.6)
    mid = (foot + A(tie)) / 2 + [0.02, -0.05, -0.05]
    f.rod('balloons', [[*foot, 0.014], [*mid, 0.014], [*tie, 0.014]], '#fff3d6', 3)
    F = spin(0, yaw, 0) @ spin(-up, 0, lean)  # the face
    on = lambda x, y, lift=1.02: c + F @ (unit(A([x, y, 1.0])) * R * lift)
    dark = mix(rgb(col) * 0.3, INK, 0.5)
    for g in (1, -1):
        big = 0.27 if g * (1 if mood % 2 else -1) > 0 else 0.22
        d = unit(A([g * 0.36, 0.1, 1.0]))
        f.hard('balloons', lambda D, d=d, big=big: disc(c, R, F @ d, big, min(D, 0.95), 1.045, 10), '#fffbe8')
        d2 = unit(A([g * 0.27, 0.06, 1.0]))
        f.hard('balloons', lambda D, d2=d2: disc(c, R, F @ d2, 0.115, min(D, 0.8), 1.075, 7), INK)
        patch(f, 'balloons', [on(g * 0.03, 0.06, 1.12), on(g * 0.06, 0.3, 1.1), on(g * 0.38, 0.26, 1.13), on(g * 0.38, 0.5, 1.09), on(g * 0.74, 0.5, 1.05), on(g * 0.8, 0.66, 1.04)], F @ A([0, 0.2, 1]), dark)
    if mood == 2:  # shouts
        f.hard('balloons', lambda D: disc(c, R, F @ unit(A([0, -0.42, 1.0])), 0.24, min(D, 0.95), 1.03, 9), dark)
        for x in (-0.1, 0.12):
            f.spike('balloons', on(x, -0.22, 1.05), on(x, -0.42, 1.06), R * 0.075, BONE)
    else:
        s = 0.1 if mood == 1 else 0
        patch(f, 'balloons', [on(-0.4, -0.62 - s, 1.05), on(-0.32, -0.45 - s, 1.05), on(-0.14, -0.42 - s, 1.07), on(-0.12, -0.24, 1.06), on(0.14, -0.42 + s, 1.07), on(0.12, -0.24, 1.06), on(0.4, -0.62 + s, 1.05), on(0.32, -0.45 + s, 1.05)], F @ A([0, -0.2, 1]), dark)
    if plaster:
        p = c + M @ (unit(A([0.75, 0.55, 0.5])) * R * 1.1)
        for z in (0.8, -0.8):
            f.box('balloons', p, [R * 0.62, R * 0.2, R * 0.12], '#ffe0b0', ry=0.95 + yaw, rx=-0.6, rz=z)


def make():
    f = cheap(Fig('floaty', 5250, seed=2))
    f.bones(hip=0.7, knee=0.41, legx=0.095, chest=1.2, neck=(1.28, 0.08), armx=0.235, elbow=(0.9, 0.88), armz=0.02)
    f.joint('balloons', 'body', [0, 1.2, -0.17])
    # a chest pulled up by the straps, an empty belly under it
    trunk = loft([[0.62, 0, 0.12, 0.09], [0.72, 0, 0.145, 0.1], [0.86, 0.015, 0.115, 0.085], [1.02, 0.0, 0.18, 0.135], [1.2, -0.01, 0.205, 0.15], [1.3, 0.0, 0.11, 0.1]], box=2.4)
    chest = ribs(trunk, 0.84, 1.12, 0.08, 0.024)
    shirt = torn(folds(grow(trunk, 0.024), 0.016, 7, 2, 0.8, 1.1), 0.93, 0.13, 5, 2)
    f.soft('body', chest, paint(skinned(SKIN, 3), (mix(rgb(SKIN) * 0.4, '#2b1f3a', 0.4), lambda V: 0.8 * (1 - step(0.1, 0.5, chest.bone(V))) * step(0.84, 0.88, V[:, 1])), (BONE, lambda V: 0.7 * step(0.5, 0.9, chest.bone(V)))), 300)
    f.soft('body', shirt, paint(SHIRT, (rgb(SHIRT) * 0.72, blots(2, 10)), ('#a82a86', low(0.92, 1.06))), 430, under=1.0)
    f.soft('body', loft([[0.58, 0, 0.13, 0.1], [0.68, 0, 0.17, 0.125], [0.78, 0, 0.16, 0.115]]), SHORTS, 110)
    f.ring('body', [0, 1.1, 0], 0.2, 0.034, STRAP, sc=(1.05, 1, 0.82))  # the harness
    for g in (1, -1):
        f.rod('body', [[g * 0.1, 1.09, 0.165, 0.027], [g * 0.12, 1.24, 0.15, 0.027], [g * 0.11, 1.33, 0.02, 0.027], [g * 0.05, 1.24, -0.16, 0.027]], STRAP)
    f.box('body', [0, 1.09, 0.18], [0.12, 0.1, 0.05], '#fff0a0')
    for g in (1, -1):  # a bow tie
        f.hard('body', lambda D, g=g: pipe([[g * 0.02, 1.235, 0.19, 0.02], [g * 0.13, 1.235 + g * 0.02, 0.2, 0.075]], 4), '#ffe14a')
    f.ring('body', [0, 1.2, -0.18], 0.055, 0.02, '#fff0a0', rx=1.3)
    # legs like string, toes down: they have not felt the ground for weeks
    for k, g in KIDS:
        x = g * 0.095
        s = 0.02 * g
        up = join(0.03, cone([x, 0.7, 0], [x, 0.41, 0], 0.075, 0.045), ell([x, 0.41, 0.015], 0.056))
        f.soft('leg' + k, up, skinned(SKIN, 4 + g), 100, tag='limb', calm=([x, 0.41, 0], 0.08))
        f.soft('leg' + k, torn(wrinkles(cone([x + g * 0.01, 0.7, 0], [x + g * 0.025, 0.44, 0], 0.1, 0.105), 0.012, 60), 0.5 if g > 0 else 0.55, 0.07, 5, g, (x, 0)), paint(SHORTS, (rgb(SHORTS) * 0.65, low(0.5, 0.62)), ('#ffd23c', near([x + g * 0.05, 0.6, 0.08], 0.045, 0.2))), 130, tag='limb', under=0.6)
        shin = join(0.025, cone([x, 0.41, 0], [x + s, 0.22, 0], 0.047, 0.038), ell([x, 0.34, -0.02], [0.046, 0.075, 0.05]))
        foot = join(0.02, path([[x + s, 0.22, 0, 0.045], [x + s, 0.19, 0.03, 0.055], [x + s * 1.6, 0.11, 0.12, 0.062]]), ell([x + s, 0.19, -0.025], [0.045, 0.05, 0.045]))
        toes = [path([[x + s * 1.6, 0.12, 0.11, 0.04], [x + s * 1.6 + t * 0.045, 0.075, 0.17, 0.034], [x + s * 1.6 + t * 0.055, 0.035, 0.2, 0.026]]) for t in (-1, 0, 1)]
        if g > 0:  # one long sock
            f.soft('shin' + k, grow(join(0.02, shin, foot), 0.012), paint('#ff7a2e', ('#fff3e0', high(0.26, 0.31)), ('#fff3e0', lambda V: step(0.09, 0.12, V[:, 2]))), 330, tag='limb', calm=([x, 0.41, 0], 0.08))
            f.ball('shin' + k, [x + s * 1.6, 0.055, 0.17], 0.044, SKIN)
        else:
            f.soft('shin' + k, join(0.014, shin, foot, *toes), skinned(SKIN, 7), 280, res=0.013, tag='limb', calm=([x, 0.41, 0], 0.08))
    f.arm('L', (0.08, 0.05, 0.04), wrist=0.6, hand=0.105, skin=SKIN, sleeve=SHIRT, to=1.04, muscle=0.5, fist=True, rag=0.05)
    f.arm('R', (0.08, 0.05, 0.038), wrist=0.58, hand=0.115, skin=SKIN, sleeve=SHIRT, to=1.0, muscle=0.5, claws=0.9, rag=0.06)
    x, y, z = f.hold('L', 0.6, 0.105)  # the water balloon, full to bursting
    c = A([x + 0.01, y - 0.25, z + 0.01])
    drop = lambda p: smin(ell(c, [0.165, 0.175, 0.165])(p), cone(c + [0, 0.1, 0], c + [0, 0.26, 0], 0.09, 0.02)(p), 0.09)
    f.soft('foreL', drop, paint('#2f8dff', (rgb('#1f55d8'), low(c[1] - 0.16, c[1] + 0.02)), ('#c9f4ff', near(c + [0.07, 0.09, 0.13], 0.1, 0.6))), 150, tag='limb')
    f.ring('foreL', c + [0, 0.215, 0], 0.036, 0.02, '#1f55d8')
    for dx, dy, dz, r in ((0.2, -0.06, 0.05, 0.026), (-0.17, -0.12, 0.09, 0.022)):
        f.spike('foreL', c + [dx, dy, dz], c + [dx, dy + 0.09, dz], r, '#9fe6ff')
    # the head: wide eyes, a mouth that never stops screaming
    C, h = [0, 1.47, 0.2], 0.27
    face, U = f.head(C, h, SKIN, wide=0.9, top=0.86, jaw=(0.66, 0.44), mouth=(-0.58, 0.44, 0.33), curl=0.04, nose='hook', teeth='pegs', brow=0.7, cheek=0.8, gaunt=1.0, ears=1.25, earup=0.15, pupil='#7a2fd0', want=1500,
                     eyes=[[-0.4, 0.16, 0.78, 0.33], [0.4, 0.16, 0.78, 0.26]])
    f.tufts('head', U(-0.35, 0.78, -0.2), '#ff7a2e', 6, 0.2, 0.045, 1.4, (-0.2, 0, -0.4), 5)
    H = U(0.3, 0.86, -0.12)  # a paper hat that has seen better parties
    f.wheel('head', H, [[0.125, 0], [0.02, 0.24]], paint('#8a5cf0', ('#ffe14a', bands(H[1], 0.07))), rx=-0.35, rz=-0.45, D0=0.8)
    f.ball('head', H + spin(-0.35, 0, -0.45) @ A([0, 0.25, 0]), 0.045, '#ff4f6d')
    # the bunch: the big one leads
    balloon(f, [0.02, 2.62, -0.5], 0.33, '#ff3b4e', 0.0, 0.05, 0.4, 2)
    balloon(f, [-0.56, 2.38, -0.42], 0.27, '#ffd21f', -0.25, 0.3, 0.35, 0)
    balloon(f, [0.58, 2.3, -0.45], 0.275, '#2fb4ff', 0.25, -0.3, 0.35, 1, plaster=True)
    balloon(f, [-0.36, 2.76, -0.92], 0.25, '#a04df0', -0.2, 0.2, 0.3, 1)
    balloon(f, [0.4, 2.76, -0.95], 0.26, '#ff8a1f', 0.2, -0.2, 0.3, 0)
    balloon(f, [0.03, 2.13, -0.86], 0.25, '#63d62f', math.pi, 0.0, 0.2, 2)
    return f
