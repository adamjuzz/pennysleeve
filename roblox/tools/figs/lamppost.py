# The street lamp that pulled itself out of the pavement. Iron all over, a face that burns behind the glass.
from figs._figs_e import *

IRON, DARK, RUST, GLOW = '#2fa39a', '#1f5f70', '#e8712a', '#ffd21f'


def make():
    f = Thing('lamppost', 5220, seed=2)
    f.bones(hip=0.98, knee=0.52, legx=0.17, chest=1.74, neck=(2.52, 0.5), armx=0.46, elbow=1.18, armz=0.0)
    rust = lambda s: paint(IRON, (DARK, blots(s, 8, 0.6)), (RUST, blots(s + 2, 10, 0.95)))
    # the pole, with collars, and the neck like a crook
    f.wheel('body', [0, 0, 0], [[0.02, 1.14], [0.16, 1.14], [0.17, 1.18], [0.1, 1.24], [0.082, 1.4], [0.075, 1.6], [0.125, 1.63], [0.125, 1.68], [0.09, 1.71], [0.09, 1.77], [0.14, 1.8], [0.14, 1.85], [0.075, 1.9], [0.02, 1.92]], rust(1))
    neck = [[0, 1.85, 0, 0.078], [0, 2.12, -0.13, 0.072], [0, 2.4, -0.13, 0.068], [0, 2.62, 0.02, 0.064], [0, 2.7, 0.22, 0.06], [0, 2.66, 0.4, 0.056], [0, 2.52, 0.5, 0.05]]
    f.hard('body', lambda D: tube(neck, D, 1, 6), rust(2))
    for i in (1, 2, 3):
        a, b = A(neck[i][:3]), A(neck[i + 1][:3])
        f.spike('body', a - [0, 0, 0.03], a + [0, 0.1 + 0.04 * i, -0.24 + 0.05 * i], 0.045, DARK)
    # the iron scroll in the crook of the neck
    f.rod('body', [[0, 2.02, -0.06, 0.03], [0, 2.1, 0.16, 0.03], [0, 2.28, 0.24, 0.028], [0, 2.42, 0.14, 0.026], [0, 2.36, 0.02, 0.024], [0, 2.26, 0.07, 0.022]], RUST)
    # the bar for the ladder of the lamplighter is now a pair of shoulders
    f.rod('body', [[0.46, 1.74, 0, 0.05], [0, 1.78, 0, 0.06], [-0.46, 1.74, 0, 0.05]], rust(3), 7)
    for g in (1, -1):
        f.ball('body', [g * 0.46, 1.74, 0], 0.1, DARK)
        f.spike('body', [g * 0.46, 1.8, 0], [g * 0.6, 2.02, -0.03], 0.055, RUST)
    # ribs of bent iron
    for i, (y, w) in enumerate(((1.56, 0.27), (1.43, 0.24), (1.31, 0.19))):
        for g in (1, -1):
            f.rod('body', [[g * 0.05, y + 0.04, -0.07, 0.03], [g * w, y + 0.02, -0.02, 0.034], [g * w * 0.92, y - 0.03, 0.15, 0.032], [g * 0.06, y - 0.07, 0.23, 0.02]], IRON if i != 1 else RUST)
    # the hips: a fuse box with a burnt door
    f.soft('body', slab([0, 1.04, 0], [0.23, 0.13, 0.16], [0.19, 0.13], 0.025), rust(5), 170)
    to = lambda x, y, z: A([x, 1.05 + y, 0.155 + z + y * 0.2])
    plate(f, 'body', [[-0.13, -0.08], [0.13, -0.08], [0.13, 0.09], [-0.13, 0.09]], to, '#243a55', 0.014)
    plate(f, 'body', [[0.0, 0.08], [-0.075, -0.01], [-0.015, -0.01], [-0.03, -0.075], [0.075, 0.02], [0.012, 0.02], [0.045, 0.08]][::1], lambda x, y, z: to(x * 1.15, y, z + 0.012), GLOW, 0.012)
    # a cable for a tail, torn off; it still sparks
    tail = [[0.0, 1.0, -0.12, 0.05], [0.03, 0.86, -0.38, 0.048], [0.08, 0.6, -0.55, 0.045], [0.12, 0.34, -0.75, 0.043], [0.1, 0.3, -1.0, 0.04], [0.03, 0.5, -1.16, 0.038]]
    f.hard('body', lambda D: tube(tail, D, 1, 6), paint('#ff5a3c', ('#ffd9b0', lambda V: ((V[:, 2] * 9) % 1 < 0.22).astype(float))))
    for d in ((0.1, 0.16, -0.04), (-0.1, 0.17, 0.02), (0.0, 0.16, -0.13)):
        f.bar('body', [[0.03, 0.48, -1.15, 0.016], [0.03 + d[0] * 0.5, 0.58, -1.17 + d[2] * 0.5, 0.016], [0.03 + d[0], 0.5 + d[1], -1.17 + d[2], 0.01]], '#ffb347', 3)
        f.ball('body', [0.03 + d[0], 0.5 + d[1], -1.17 + d[2]], 0.035, '#fff3a0')
    # legs: a claw, and a foot that still stands in its lump of street
    for k, g in KIDS:
        f.leg(k, (0.075, 0.06, 0.055), 'claw' if k == 'L' else None, 1.02, IRON, None, muscle=0.7)
        f.ball('shin' + k, [g * 0.17, 0.52, 0.01], 0.092, RUST)
        f.spike('shin' + k, [g * 0.17, 0.53, 0.06], [g * 0.18, 0.62, 0.22], 0.045, DARK)
        f.ring('leg' + k, [g * 0.17, 0.78, 0], 0.075, 0.026, DARK)
    x = -0.17
    lump = plane(plane(plane(slab([x - 0.02, 0.135, 0.05], [0.17, 0.135, 0.21], [0.22, 0.26], 0.02), [-1, 0.9, 0.2], 0.33), [0.4, 1, 0.9], 0.36), [0.7, 0.6, -0.8], 0.2)
    f.soft('shinR', above(lump, 0.004), paint('#c9c2d6', ('#8d84a8', blots(3, 14, 0.8)), ('#6d6488', low(0.01, 0.08)), ('#8ed04a', lambda V: step(0.2, 0.235, V[:, 1]))), 150)
    f.rod('shinR', [[x - 0.1, 0.2, 0.0, 0.022], [x - 0.24, 0.3, -0.04, 0.022], [x - 0.34, 0.24, -0.05, 0.02]], RUST)
    for t in (-1, 0, 1):
        f.spike('shinR', [x - 0.02 + t * 0.11, 0.07, 0.28], [x - 0.02 + t * 0.14, 0.03, 0.44], 0.045, DARK)
    # arms: long and thin, hands of hooks
    for k, g in KIDS:
        f.arm(k, (0.062, 0.055, 0.05), wrist=0.74, hand=0.175, skin=IRON, muscle=0.35, claws=1.3)
        f.ball('fore' + k, [g * 0.48, 1.18, 0], 0.085, RUST)
        f.ring('arm' + k, [g * 0.465, 1.48, 0], 0.07, 0.026, DARK)
    # the chain that did not hold it
    f.ring('foreR', [-0.48, 0.79, 0], 0.085, 0.034, '#ffb12e')
    for i in range(3):
        f.ring('foreR', [-0.57 - 0.01 * i, 0.74 - i * 0.115, 0.0], 0.055, 0.021, '#ffb12e', rx=math.pi / 2 * (i % 2), rz=math.pi / 2, sc=(1, 1, 1))
    # the lantern: everything is turned back a little, so that the face looks up
    P, R = A([0, 2.52, 0.5]), spin(-0.36)
    W = lambda x, y, z: P + R @ (A([x, y, z], float) * 1.2)
    loc = lambda p: ((p - P) @ R) / 1.2
    top, bot = -0.3, -0.83   # the glass
    ht, hb = 0.33, 0.215
    half = lambda y: hb + (ht - hb) * (y - bot) / (top - bot)
    # four panes of fire; the front one has the finest net, for the glow around the face
    for i, n in enumerate((5, 3, 2, 3)):
        c, d = [(0, 1), (1, 0), (0, -1), (-1, 0)][i], [(1, 0), (0, -1), (-1, 0), (0, 1)][i]
        def pane(D, n=n, c=c, d=d):
            P = []
            for v in np.linspace(bot, top, n):
                for u in np.linspace(-1, 1, n):
                    h = half(v) - 0.012
                    P.append(W(c[0] * h + d[0] * h * u, v, c[1] * h + d[1] * h * u))
            T = [t for j in range(n - 1) for k in range(n - 1) for m in [j * n + k] for t in ((m, m + 1, m + n + 1), (m, m + n + 1, m + n))]
            return A(P), np.repeat((R @ A([c[0], 0, c[1]], float))[None], len(P), 0), A(T)
        glow(f.hard('head', pane, paint('#ffc812', ('#fff07a', lambda V: 1 - step(0.06, 0.34, np.linalg.norm((loc(V) - [0, -0.56, 0]) * [1, 1, 0] if n == 5 else (loc(V) - [0, -0.6, 0]) * [0, 1, 0], axis=1))), ('#ff9a1c', lambda V: 0.7 * (1 - step(bot, bot + 0.16, loc(V)[:, 1]))))))
    # the roof: four burning panes between iron ribs, and a chimney
    pane = [[(sx * ht, top + 0.03, sz * ht) for sx, sz in q] + [(q[1][0] * 0.1, -0.07, q[1][1] * 0.1), (q[0][0] * 0.1, -0.07, q[0][1] * 0.1)] for q in (((-1, 1), (1, 1)), ((1, 1), (1, -1)), ((1, -1), (-1, -1)), ((-1, -1), (-1, 1)))]
    for q in pane:
        a, b, c, d = (W(*v) for v in q)
        glow(f.hard('head', lambda D, a=a, b=b, c=c, d=d: facets([(a, b, c), (a, c, d)]), '#ffc62a'))
    for sx, sz in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        f.bar('head', [[*W(sx * 0.09, -0.06, sz * 0.09), 0.036], [*W(sx * ht, top + 0.03, sz * ht), 0.04], [*W(sx * (ht + 0.1), top + 0.13, sz * (ht + 0.1)), 0.008]], DARK)
        f.bar('head', [[*W(sx * ht * 1.0, top, sz * ht * 1.0), 0.036], [*W(sx * hb, bot, sz * hb), 0.034]], IRON)
    for y, h, r in ((top, ht, 0.045), (bot, hb, 0.045)):
        c = [(h, h), (-h, h), (-h, -h), (h, -h)]
        for i in range(4):
            (x0, z0), (x1, z1) = c[i], c[(i + 1) % 4]
            f.bar('head', [[*W(x0, y, z0), r], [*W(x1, y, z1), r]], IRON if y == top else DARK)
    f.wheel('head', W(0, -0.05, 0), [[0.02, -0.06], [0.14, -0.05], [0.15, -0.01], [0.09, 0.04], [0.06, 0.09], [0.02, 0.1]], RUST, rx=-0.36)
    f.wheel('head', W(0, bot - 0.06, 0), [[0.01, -0.16], [0.05, -0.12], [0.04, -0.07], [0.13, -0.02], [0.17, 0.05], [0.02, 0.05]], DARK, rx=-0.36)
    # the face
    slope_ = (ht - hb) / (top - bot)
    def on(x, y, z):
        yy = (top + bot) / 2 + y
        return W(x, yy, half(yy) - 0.02 + z)
    for g, s in ((1, 1.0), (-1, 0.88)):
        e = [[0.03, 0.055], [0.245, 0.185], [0.24, 0.05], [0.16, -0.02], [0.07, -0.01]]
        e = [[g * x, 0.02 + y * s] for x, y in e]
        if g < 0:
            e = e[::-1]
        plate(f, 'head', e[::-1], on, '#7a1420', 0.022)
        c = on(g * 0.15, 0.065, 0.0)
        eyeball(f, 'head', c, 0.062 * s, R @ A([-g * 0.1, 0.1, 1]), '#fffbe0', '#ff5a1c', 0.6, 0.3)
    # a mouth like a saw
    up, lo = [], []
    for i in range(9):
        x = -0.185 + 0.37 * i / 8
        bow = 0.7 * x * x
        up.append([x, -0.045 - bow * 1.6 - (0.055 if i % 2 else 0) - (0.0 if 0 < i < 8 else 0.05)])
        lo.append([x * 0.92, -0.2 - bow * 0.4 + (0.05 if i % 2 == 0 else 0) + (0.07 if i in (0, 8) else 0)])
    plate(f, 'head', lo + up[::-1], on, '#7a1420', 0.022)
    f.rod('head', [[*on(0.13, 0.235, 0.012), 0.012], [*on(0.03, 0.2, 0.012), 0.012]], DARK, 4)
    return f
