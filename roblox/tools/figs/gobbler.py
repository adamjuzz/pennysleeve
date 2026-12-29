# The wheelie bin that bites. Closed it is a green bin with somebody in it; the lid (joint head) opens backwards around its back edge.
from figs._figs_e import *

BIN, LID, SKIN, GUM = '#3cc453', '#249a4c', '#a86bf0', '#d8327f'


def make():
    f = Thing('gobbler', 5350, seed=7)
    f.bones(hip=0.54, knee=0.28, legx=0.2, chest=1.12, neck=(1.5, -0.46), armx=0.47, elbow=0.72, armz=0.0)
    outer = slab([0, 0.92, 0], [0.42, 0.58, 0.41], [0.31, 0.29], 0.05)
    rim = slab([0, 1.44, 0], [0.475, 0.05, 0.465], None, 0.02)
    skirt = slab([0, 1.33, 0], [0.445, 0.035, 0.432], None, 0.015)
    grooves = lambda p: 0.022 * (step(0.5, 0.8, np.cos(np.where(np.abs(p[:, 2]) > np.abs(p[:, 0]) * 0.96, p[:, 0], p[:, 2]) * 2 * math.pi / 0.2)) * step(0.46, 0.52, p[:, 1]) * (1 - step(1.2, 1.26, p[:, 1])))
    shell = lambda p: outer(p) + grooves(p)
    gut = slab([0, 1.44, 0], [0.375, 0.34, 0.365], [0.32, 0.31], 0.06)
    holes = [lambda p, g=g: (np.hypot(p[:, 2] / 0.15, (p[:, 1] - 1.12) / 0.14) - 1 - 0.3 * zig(np.arctan2(p[:, 1] - 1.12, p[:, 2]) * 7)) * 0.1 + 9 * (p[:, 0] * g < 0) for g in (1, -1)]
    dent = ell([-0.3, 0.68, 0.46], [0.17, 0.2, 0.12])
    tub = cut(cut(join(0.012, shell, rim, skirt), dent, 0.015), gut, 0.015)
    g0 = rgb(BIN)
    f.soft('body', tub, paint(BIN, (g0 * 0.72, blots(3, 7, 0.6)), (np.clip(g0 * 1.2 + 25, 0, 255), high(1.28, 1.32)), (g0 * 0.5, low(0.34, 0.62)), *[('#2b1440', inside(h, 0.03)) for h in holes], (GUM, inside(grow(gut, 0.008), 0.012)), ('#4a0f3d', lambda V: inside(grow(gut, 0.008), 0.012)(V) * (1 - step(1.12, 1.4, V[:, 1])))), 1150)
    for g in (1, -1):  # gums push through the torn sides
        f.ring('body', [g * 0.405, 1.12, 0], 0.115, 0.04, '#7a2f9a', rz=math.pi / 2 + g * 0.1)
        # yellow strips that shine in the light of cars
        f.box('body', [g * 0.29, 0.86, 0.352], [0.08, 0.36, 0.04], '#ffd62e', rx=0.103)
    # wheels, one bent
    for g in (1, -1):
        f.wheel('body', [g * 0.36, 0.26, -0.36], [[0.03, -0.06], [0.17, -0.06], [0.185, -0.03], [0.185, 0.03], [0.17, 0.06], [0.03, 0.06]], '#39324f', rz=math.pi / 2 + (0.28 if g < 0 else 0))
        f.wheel('body', [g * 0.415, 0.26, -0.36], [[0.01, -0.02], [0.09, -0.02], [0.085, 0.02], [0.01, 0.03]], '#ff9a2e', rz=-g * math.pi / 2 + (0.28 if g < 0 else 0))
    f.rod('body', [[0.36, 0.28, -0.36, 0.03], [-0.36, 0.28, -0.36, 0.03]], '#39324f')
    f.rod('body', [[0.36, 1.42, -0.42, 0.035], [0.36, 1.4, -0.58, 0.035], [-0.36, 1.4, -0.58, 0.035], [-0.36, 1.42, -0.42, 0.035]], LID)
    # slime runs out over the rim
    front = lambda x, y, o=0.0: surface(shell, [x, y, 0.2], o)
    for x, y, r in ((-0.33, 1.1, 0.045), (-0.23, 1.22, 0.035), (0.31, 1.0, 0.05), (0.21, 1.18, 0.035)):
        f.rod('body', [[x, 1.46, 0.47, r], [x, 1.4, 0.475, r], [*front(x, 1.3, 0.03), r * 0.8], [*front(x, y + 0.07, 0.01), r * 0.8], [*front(x, y, 0.01), r * 1.15]], '#c8f03a')
    # the teeth of the bin itself, under the lid when it is shut
    n = 0
    for side in range(3):
        for t in np.linspace(-0.8, 0.8, 5) if side == 0 else np.linspace(-0.55, 0.75, 3):
            if side == 0 and abs(t) < 0.3:
                continue
            p = A([t * 0.42, 1.46, 0.41]) if side == 0 else A([(0.42 if side == 1 else -0.42), 1.46, t * 0.4])
            c = unit(A([0, 1.6, 0]) - p) * [0.03, 0, 0.03]
            fang(f, 'body', p, p + c + [0, 0.14 + 0.02 * (n % 2), 0], 0.05)
            n += 1
    # the tongue: a tip hangs out, as if somebody shut the lid on a cloth
    tongue = join(0.02, *[cone(a[:3], b[:3], a[3], b[3]) for a, b in zip(T_, T_[1:])])
    flat = lambda p: tongue(p * [0.62, 1, 1]) + 0.02 * np.exp(-(p[:, 0] / 0.03) ** 2)
    f.soft('body', flat, paint('#ff5f95', ('#c92c6c', lambda V: 1 - step(0.0, 0.045, np.abs(V[:, 0]))), ('#c92c6c', lambda V: 1 - step(-0.1, 0.3, V[:, 2]))), 260)
    # what it ate: a can, a bone of a fish, a banana, a bag
    f.wheel('body', [-0.2, 1.3, -0.06], [[0.02, -0.12], [0.085, -0.12], [0.085, 0.12], [0.02, 0.115]], paint('#e9eef5', ('#ff7a2e', lambda V: (np.abs((V - [-0.2, 1.3, -0.06]) @ spin(0.5, 0, 0.5)[:, 1]) < 0.09).astype(float))), rx=0.5, rz=0.5)
    f.soft('body', lumps(ell([0.17, 1.2, -0.17], [0.17, 0.17, 0.15]), [[0.17, 1.38, -0.17, 0.04]]), paint('#5b56a8', (rgb('#8f8ae0'), high(1.24, 1.4))), 110)
    for a in (0.2, 2.0, 4.2):
        f.rod('body', [[0.2, 1.4, 0.08, 0.035], [0.2 + 0.1 * math.sin(a), 1.4, 0.08 + 0.1 * math.cos(a), 0.035], [0.2 + 0.17 * math.sin(a), 1.31, 0.08 + 0.17 * math.cos(a), 0.012]], '#ffe03a')
    # legs and arms
    for k, g in KIDS:
        f.leg(k, (0.1, 0.085, 0.07), 'claw', 0.95, SKIN, None, muscle=0.8)
    f.arm('L', (0.085, 0.068, 0.055), wrist=0.42, hand=0.15, skin=SKIN, muscle=0.6)
    f.arm('R', (0.085, 0.068, 0.055), wrist=0.42, hand=0.15, skin=SKIN, muscle=0.6, bone=True)
    # the lid: a deep cap, two hoods with the eyes under them
    cap = join(0.03, slab([0, 1.575, 0.0], [0.51, 0.1, 0.5], [0.525, 0.515], 0.03), ell([0, 1.6, -0.08], [0.4, 0.17, 0.33]))
    edge = slab([0, 1.51, 0.0], [0.55, 0.032, 0.54], None, 0.012)
    hollow = slab([0, 1.5, 0.0], [0.487, 0.13, 0.478], None, 0.03)
    eyes = [(A([g * 0.235, 1.655, 0.42]), r, g) for g, r in ((1, 0.17), (-1, 0.15))]
    lid = join(0.012, cap, edge)
    for c, r, g in eyes:
        lid = cut(lid, ell(c, r * 1.05), 0.01)
    lid = cut(cut(lid, hollow, 0.012), ell([0.55, 1.5, 0.12], [0.1, 0.08, 0.08]), 0.01)
    g1 = rgb(LID)
    under = lambda V: step(0.0, 0.012, 0.016 - np.abs(hollow(V))) * (V[:, 1] < 1.66)
    f.soft('head', lid, paint(LID, (g1 * 0.72, blots(6, 7, 0.7)), (np.clip(g1 * 1.35 + 20, 0, 255), high(1.7, 1.78)), (GUM, under)), 800)
    for c, r, g in eyes:  # heavy lids, angry: low on the inside
        hood(f, 'head', c, r, g, '#33b45c', 200, 1.28, 0.34, 0.5, 0.75)
    for c, r, g in eyes:
        eyeball(f, 'head', c, r, [-g * 0.14, 0.5, 1], '#ffe63d', '#ff5a1f', 0.52, 0.23)
    n = 0
    for side in range(3):  # long teeth, inside the bin when it is shut
        for t in np.linspace(-0.86, 0.86, 6) if side == 0 else np.linspace(-0.4, 0.55, 3):
            p = A([t * 0.34, 1.62, 0.33]) if side == 0 else A([(0.33 if side == 1 else -0.33), 1.62, t * 0.34])
            fang(f, 'head', p, p + [0.02 * (n % 3 - 1), -(0.27 if n % 2 else 0.2), 0], 0.055)
            n += 1
    for g in (1, -1):  # two that never fit in
        fang(f, 'head', [g * 0.43, 1.52, 0.5], [g * 0.41, 1.29, 0.53], 0.05)
    f.box('head', [0.0, 1.76, -0.22], [0.26, 0.05, 0.1], '#1d7a44')  # the grip
    return f


T_ = [[0, 1.17, -0.15, 0.09], [0, 1.26, 0.1, 0.1], [0, 1.42, 0.3, 0.085], [0, 1.475, 0.43, 0.06], [0, 1.44, 0.53, 0.055], [0.0, 1.3, 0.54, 0.06], [0.01, 1.2, 0.55, 0.045]]
