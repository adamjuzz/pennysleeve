# Duchess Suds: a washing machine with a taste for people. The drum is a mouth that grinds and hangs its tongue out, the arms are hoses, the wig is all foam.
from figs._figs_i import *

SKIN, TIN, AQUA, PINK, GLOVE, FOAM = '#ff9aae', '#f4fbff', '#19bfd8', '#ff4f9a', '#ffe14a', '#ffffff'


def froth(spots, k=0.05):
    return join(k, *[ell(s[:3], s[3]) for s in spots])


def make():
    f = Fig('suds', 8200, seed=6)
    f.bones(hip=0.57, knee=0.31, legx=0.29, chest=1.42, neck=(1.6, 0.16), armx=0.74, elbow=1.04, armz=0.06, jaw=(1.74, 0.38))
    f.joint('drum', 'body', [0, 1.0, 0.44])
    f.joint('foam', 'head', [0, 2.1, 0.24])
    M = A([0, 1.0, 0.44])
    # the machine: bent out of shape, wider above than below
    tub = slab([0, 1.06, -0.02], [0.63, 0.54, 0.46], [0.54, 0.42], 0.09)
    tub = cut(join(0.08, tub, ell([0.1, 1.0, 0.2], [0.55, 0.46, 0.32])), ell([0.74, 0.9, -0.12], [0.16, 0.24, 0.24]), 0.04)
    hole = lambda p: np.maximum(np.hypot(p[:, 0], p[:, 1] - 1.0) - 0.37, 0.16 - p[:, 2])
    rust = lambda V: 0.85 * step(0.15, 0.6, np.sin(V[:, 0] * 13 + 1) * np.sin(V[:, 1] * 7 + 2) + 0.9 * low(0.55, 0.9)(V) - 0.35)
    f.soft('body', cut(tub, hole, 0.015), paint(TIN, ('#a8d8ea', blots(2, 5)), ('#e8853a', rust), ('#2b0f33', inside(grow(hole, 0.004), 0.01)), (AQUA, lambda V: step(1.36, 1.385, V[:, 1]))), 760)
    # the lips of the drum, with teeth
    f.ring('body', M + [0, 0, 0.06], 0.4, 0.07, '#8fa6d8', rx=math.pi / 2)
    f.ring('body', M + [0, 0, 0.1], 0.355, 0.035, PINK, rx=math.pi / 2)
    for i in range(11):
        a = i / 11 * 2 * math.pi + 0.28
        d = A([math.sin(a), math.cos(a), 0])
        L = 0.2 if i % 2 else 0.14
        if math.cos(a) < -0.85:
            continue
        thorn(f, 'body', M + d * 0.37 + [0, 0, 0.11], M + d * (0.37 - L) + [0, 0, 0.16], 0.055, BONE)
    # its tongue is a striped towel
    run = A([[0.0, 0.8, 0.34], [0.02, 0.78, 0.52], [0.04, 0.66, 0.64], [0.07, 0.52, 0.67], [0.1, 0.38, 0.655], [0.14, 0.24, 0.68], [0.17, 0.13, 0.74]])
    ribbon(f, 'body', run, 0.34, 0.05, [PINK, PINK, '#ffd0e4'], (0, 0.4, 1))
    for i in range(4):
        thorn(f, 'body', run[-1] + [-0.13 + i * 0.09, 0.02, -0.01], run[-1] + [-0.12 + i * 0.1, -0.09, 0.05], 0.03, '#ffd0e4', 4)
    # the drum turns: paddles, socks, a second row of teeth
    turned(f, 'drum', M - [0, 0, 0.2], [[0.35, 0.02], [0.2, 0.0], [0.0001, -0.01]], paint('#5a2470', ('#ff4f9a', lambda V: (np.sin(np.arctan2(V[:, 0], V[:, 1] - 1) * 3 + np.hypot(V[:, 0], V[:, 1] - 1) * 14) > 0.2) * 1.0)), 18, [0, 0, 1])
    for i in range(6):
        a = i / 6 * 2 * math.pi
        d, t = A([math.sin(a), math.cos(a), 0]), A([math.cos(a), -math.sin(a), 0])
        thorn(f, 'drum', M + d * 0.31 - [0, 0, 0.12], M + d * 0.12 + t * 0.07 - [0, 0, 0.05], 0.06, '#cfe4ff')
    for a, c1 in ((0.5, '#ffe14a'), (2.7, '#4fe08a'), (4.7, AQUA)):
        d, t = A([math.sin(a), math.cos(a), 0]), A([math.cos(a), -math.sin(a), 0])
        f.rod('drum', [[*(M + d * 0.05 - [0, 0, 0.12]), 0.05], [*(M + d * 0.2 + t * 0.04 - [0, 0, 0.09]), 0.05], [*(M + d * 0.24 + t * 0.18 - [0, 0, 0.09]), 0.055]], c1, 5)
    # the panel: a knob, a row of lights, a dent with a plaster
    turned(f, 'body', [-0.4, 1.49, 0.42], [[0.1, 0], [0.09, 0.06], [0.0001, 0.07]], GLOVE, 10, [0, 0.12, 1])
    f.box('body', [-0.4, 1.5, 0.5], [0.03, 0.15, 0.03], PINK, rz=0.6)
    for i in range(3):
        dot(f, 'body', [0.3 + i * 0.105, 1.49, 0.435], [0, 0.12, 1], 0.04, 0.035, ('#ff4f5e', '#ffe14a', '#4fe08a')[i], 6)
    for rz in (0.7, -0.7):
        f.box('body', [0.44, 0.74, 0.405], [0.2, 0.06, 0.03], '#ffd9a0', rz=rz)
    # behind: ribs of the cooler, a tap, and the lead with its plug
    for i in range(4):
        f.box('body', [0, 0.86 + i * 0.13, -0.45], [0.74 - i * 0.02, 0.055, 0.05], '#4f7fc0')
    f.rod('body', [[0.35, 0.7, -0.4, 0.035], [0.45, 0.62, -0.62, 0.035], [0.25, 0.4, -0.74, 0.035], [0.0, 0.24, -0.72, 0.035], [-0.2, 0.2, -0.82, 0.035]], '#6a4fc8', 5)
    f.box('body', [-0.28, 0.2, -0.85], [0.16, 0.12, 0.12], PINK, ry=0.3)
    for y in (0.17, 0.23):
        thorn(f, 'body', [-0.34, y, -0.87], [-0.47, y, -0.92], 0.02, '#c8d4ea')
    # foam runs out below and stands around her like a skirt
    rnd = np.random.RandomState(4)
    skirt = []
    for i in range(15):
        a = i / 15 * 2 * math.pi
        if abs(math.sin(a)) < 0.32 and math.cos(a) > 0:
            continue
        skirt.append([math.sin(a) * 0.55, 0.52 + 0.07 * rnd.rand(), math.cos(a) * 0.42 - 0.01, 0.13 + 0.06 * rnd.rand()])
    white = paint(FOAM, ('#7fd8f4', low(0.38, 0.6)), ('#d8c4ff', blots(3, 8, 0.6)))
    f.soft('body', froth(skirt, 0.04), white, 420)
    for k, g in KIDS:
        f.leg(k, (0.17, 0.13, 0.1), 'boot', 1.35, SKIN, None, shoe=AQUA, sole=GLOVE, toes=0.42)
    # arms: grey hose, then rubber gloves far too big
    for k, g in KIDS:
        (x, y, z), (ex, ey, _) = f.at('arm' + k), f.at('fore' + k)
        n = len(f.S)
        f.arm(k, (0.13, 0.11, 0.1), wrist=0.75, hand=0.26, skin=SKIN, glove=GLOVE, claws=0.9, muscle=0.6)
        keep = [q for q in f.S[n:] if not (q.joint == 'arm' + k or isinstance(q, Soft) and q.want == 130)]
        f.S = f.S[:n] + keep
        def hose(joint, a, b, r0, r1, m):
            L = b - a
            prof = [[r0 * 0.8, 0]] + [[(r0 + (r1 - r0) * i / m) * (1.12 if i % 2 else 0.84), L * (i + 0.5) / (m + 1)] for i in range(m)] + [[r1 * 0.8, L]]
            turned(f, joint, [ex, a, z], prof, paint('#7f8fe0', ('#4b4fae', lambda V: 1 - step(0.9, 1.1, np.hypot(V[:, 0] - ex, V[:, 2] - z) / 0.115))), 8)
        hose('arm' + k, ey - 0.03, y + 0.04, 0.12, 0.14, 7)
        hose('fore' + k, 0.93, ey + 0.05, 0.12, 0.12, 4)
        f.ring('fore' + k, [ex, 0.96, z], 0.17, 0.04, PINK)
        f.soft('arm' + k, froth([[x + g * 0.02, y + 0.06, z, 0.19], [x + g * 0.13, y + 0.0, z + 0.1, 0.12], [x + g * 0.12, y + 0.03, z - 0.12, 0.13], [x - g * 0.03, y + 0.17, z + 0.03, 0.13]], 0.03), paint(FOAM, ('#7fd8f4', low(y - 0.12, y + 0.06)), ('#d8c4ff', blots(3, 8, 0.6))), 150)  # puffed sleeves of foam
    # her face: nose in the air, painted
    f.soft('body', cone([0, 1.52, 0.1], [0, 1.72, 0.24], 0.2, 0.15), skinned(rgb(SKIN) * 0.85), 70)
    C, h = [0, 1.94, 0.44], 0.385
    face, U = f.head(C, h, SKIN, wide=0.98, top=0.76, jaw=(0.84, 0.62), jawy=-0.42, jawh=0.46, out=0.28, chin=1.5, brow=0.8, cheek=1.5, gaunt=0.0, mouth=(-0.52, 0.6, 0.23), curl=0.16, teeth='saw', tooth_=1.35, nose='stub', ears=0.75,
                     eyes=[[-0.4, 0.08, 0.8, 0.25], [0.4, 0.08, 0.8, 0.31]], split=True, want=950, eye='#eaff5a', pupil='#7a2fd0',
                     tint=[('#f0306a', lambda V: 0.8 * (1 - step(0.14, 0.26, np.linalg.norm((np.abs((V - A([0, 1.94, 0.44])) / 0.385) - [0.74, 0.22, 0.6]) * [1, 1, 0.7], axis=1)))),
                           (AQUA, lambda V: 0.9 * (1 - step(0.3, 0.42, np.linalg.norm((np.abs((V - A([0, 1.94, 0.44])) / 0.385) * [1, 1, 1] - [0.4, 0.26, 0.85]) * [1, 1.3, 0.6], axis=1))) * step(1.98, 2.01, V[:, 1]))])
    for g in (1, -1):
        for t in (0.35, 0.6, 0.85):  # lashes like rakes
            thorn(f, 'head', U(g * (0.14 + t * 0.6), 0.33, 0.98 - t * 0.12), U(g * (0.1 + t * 0.95), 0.62, 1.14 - t * 0.2), h * 0.05, '#4b1f6e')
        f.ball('head', U(g * 1.08, -0.42, 0.05), 0.075, '#fff4d8')
    dot(f, 'head', U(0.52, -0.42, 0.88), [0.5, 0, 1], 0.03, 0.02, '#4b1f6e', 5)
    # the wig: a tower of foam with curls, and somebody lives on it
    R = 0.385
    P = [[0, 2.24, 0.2, 0.36], [0.24, 2.2, 0.24, 0.23], [-0.24, 2.2, 0.24, 0.23], [0, 2.2, -0.02, 0.33], [0.05, 2.5, 0.14, 0.3], [-0.17, 2.46, 0.2, 0.2], [0.24, 2.45, 0.08, 0.18], [-0.04, 2.74, 0.1, 0.23], [0.14, 2.68, 0.16, 0.16], [-0.18, 2.68, 0.02, 0.14],
         [0.42, 2.02, 0.14, 0.17], [-0.42, 2.02, 0.14, 0.17], [0.46, 1.8, 0.1, 0.14], [-0.46, 1.8, 0.1, 0.14], [0, 1.96, -0.1, 0.27], [0.14, 2.38, -0.12, 0.2], [-0.14, 2.3, -0.14, 0.21], [0.45, 1.62, 0.13, 0.1], [-0.45, 1.62, 0.13, 0.1]]
    wig = froth(P, 0.03)
    shade = paint(FOAM, ('#7fd8f4', lambda V: step(0.002, 0.022, froth(P, 0.001)(V))), ('#d8c4ff', blots(3, 7, 0.7)))
    f.soft('foam', wig, shade, 900)
    for i, (x, y, z, r) in enumerate(((0.36, 2.52, 0.26, 0.075), (-0.4, 2.36, 0.3, 0.09), (0.3, 2.3, 0.44, 0.06), (-0.12, 2.52, 0.4, 0.055), (0.16, 2.92, 0.2, 0.06), (-0.3, 2.62, -0.1, 0.08), (0.3, 2.2, -0.25, 0.08))):
        f.ball('foam', [x, y, z], r, (AQUA, '#ff9ad0', '#8fe8ff')[i % 3])
    q = A([-0.05, 3.0, 0.12])  # a rubber duck
    f.soft('foam', join(0.025, ell(q, [0.12, 0.09, 0.15]), ell(q + [0, 0.13, 0.08], 0.085), cone(q + [0, 0.02, -0.1], q + [0, 0.09, -0.19], 0.05, 0.02)), '#ffd21e', 130, res=0.015)
    f.soft('foam', ell(q + [0, 0.12, 0.17], [0.05, 0.02, 0.055]), '#ff6a2e', 30, res=0.01)
    for g in (1, -1):
        dot(f, 'foam', q + [g * 0.045, 0.16, 0.14], [g * 0.6, 0.2, 1], 0.02, 0.012, INK, 5)
    return f
