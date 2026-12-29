# Mayor Mould, the last boss: a swollen toadstool of a man. The belly has burst the shirt, one arm is all mould, and a forest grows out of his top hat.
from figs._figs_i import *

SKIN, COAT, GOLD, CAP, SHIRT = '#b6f03c', '#8a3bd0', '#ffc62e', '#ff5a36', '#fff1d6'


def make():
    f = Fig('mayor', 8200, seed=2)
    f.bones(hip=0.62, knee=0.33, legx=0.27, chest=1.5, neck=(1.6, 0.24), armx=(0.78, 0.74), elbow=(1.1, 1.13), armz=0.08, jaw=(1.76, 0.42))
    trunk = loft([[0.4, 0.02, 0.26, 0.24], [0.56, 0.1, 0.5, 0.46], [0.86, 0.2, 0.62, 0.62], [1.18, 0.14, 0.56, 0.53], [1.46, 0.0, 0.5, 0.36], [1.68, -0.03, 0.34, 0.27], [1.78, 0, 0.2, 0.18]], box=2.2)
    trunk = join(0.12, trunk, ell([0, 1.5, -0.16], [0.42, 0.3, 0.28]))
    gap = rip(0.05, 0.88, 0.5, 0.27, 2, at=(0, 0.15))
    shirt = folds(grow(trunk, 0.022), 0.014, 9, 1, 0.8, 1.6)
    shirt = pit(shirt, gap, trunk)
    f.soft('body', shirt, paint(SHIRT, ('#e0c08a', blots(3, 8)), ('#b88a5a', low(0.5, 0.68)), (rgb(SKIN) * 0.75, inside(gap, 0.035))), 520)
    belly = paint(SKIN, (np.clip(rgb(SKIN) * 1.2 + 25, 0, 255), near([0, 0.95, 0.75], 0.34, 0.9)), (rgb(SKIN) * 0.62, blots(4, 12)))
    f.soft('body', lambda p: np.maximum(trunk(p), 0.3 - p[:, 2]), belly, 260)
    # the tailcoat: stands wide open, long at the back, ragged below
    coat_ = loft([[0.2, -0.1, 0.5, 0.46], [0.5, 0.05, 0.58, 0.54], [0.86, 0.19, 0.7, 0.68], [1.18, 0.14, 0.635, 0.6], [1.46, 0.0, 0.55, 0.4], [1.68, -0.03, 0.39, 0.31], [1.84, -0.04, 0.27, 0.24]], box=2.2)
    coat_ = join(0.12, coat_, ell([0, 1.5, -0.16], [0.46, 0.34, 0.32]))
    coat_ = folds(coat_, 0.034, 9, 2, 0.35, 1.35)
    edge = lambda p: np.interp(p[:, 1], [0.2, 0.5, 0.8, 1.1, 1.4, 1.75], [0.9, 0.62, 0.43, 0.36, 0.27, 0.13]) + 0.012 * zig(p[:, 1] * 40)
    wide_open = lambda p: np.minimum(edge(p) - np.abs(p[:, 0]), p[:, 2] - 0.02)
    tail = lambda p: 0.36 + 0.3 * step(-0.1, 0.3, p[:, 2]) + 0.09 * zig(np.arctan2(p[:, 0], p[:, 2]) * 9) + 0.22 * np.clip(1 - np.abs(p[:, 0]) / 0.1, 0, 1)
    hollow = loft([[0.0, 0.0, 0.56, 0.42], [0.4, 0.0, 0.53, 0.42], [0.62, 0.02, 0.36, 0.34]], box=2.2)  # room for the legs
    coat = lambda p: smax(smax(smax(coat_(p), wide_open(p), 0.012), (tail(p) - p[:, 1]) * 0.7, 0.01), -hollow(p), 0.02)
    hem = lambda V: 1 - step(0.0, 0.05, (V[:, 1] - tail(V)))
    trim = lambda V: (1 - step(0.04, 0.065, np.abs(V[:, 0]) - edge(V))) * step(0.0, 0.05, V[:, 2])
    f.soft('body', coat, paint(COAT, (rgb(COAT) * 0.7, blots(2, 7)), ('#53d6a4', lambda V: 0.85 * blots(7, 10, 1)(V) * low(0.9, 1.5)(V)), (rgb(COAT) * 0.55, low(0.4, 0.75)), (GOLD, hem), (GOLD, trim)), 1150, under=0.7)
    for g in (1, -1):  # lapels like the wings of a bat
        f.soft('body', slab(surface(coat_, [g * 0.27, 1.47, 0.2], 0.03), [0.12, 0.17, 0.028], [0.03, 0.02], 0.012, spin(-0.42, g * 0.3, g * -0.42)), '#5a1f96', 70)
        f.soft('body', slab([g * 0.27, 1.78, 0.02], [0.07, 0.16, 0.15], [0.05, 0.14], 0.02, spin(-0.1, g * 0.35, g * -0.35)), '#5a1f96', 80)  # a high collar
    # the chain of office
    links = [(-0.42, 1.52), (-0.38, 1.37), (-0.29, 1.24), (-0.16, 1.15), (0.16, 1.15), (0.29, 1.24), (0.38, 1.37), (0.42, 1.52)]
    for i, (x, y) in enumerate(links):
        p = A(surface(coat_, [x, y, 0.3], 0.03))
        dot(f, 'body', p, [x * 1.6, 0.1, 1], 0.085, 0.05, GOLD if i % 2 else '#ff9d2e', 7)
    m = A(surface(grow(trunk, 0.03), [0, 1.08, 0.4], 0.035))
    turned(f, 'body', m, [[0.17, -0.05], [0.18, 0.0], [0.15, 0.03], [0.0001, 0.034]], GOLD, 12, [0, 0.12, 1])
    f.soft('body', star(m + [0, 0.004, 0.04], 0.12, 0.018, rot=spin(-0.12)), '#e0304a', 60, res=0.012)
    for x, y in ((0.02, 1.33), (-0.03, 0.6)):  # the buttons that are left
        f.ball('body', surface(shirt, [x, y, 0.4], 0.0), 0.045, GOLD, (1, 1, 0.6))
    # shelf fungus up his back, a toadstool on the shoulder
    for a, y, r in ((2.55, 0.9, 0.22), (3.0, 1.1, 0.29), (3.65, 0.86, 0.22), (3.35, 1.42, 0.27), (2.65, 1.6, 0.22)):
        d = A([math.sin(a), 0, math.cos(a)])
        t = next(t for t in np.linspace(1.2, 0, 200) if coat_((d * t + [0, y, 0])[None])[0] < 0)
        shelf(f, 'body', d * t + [0, y, 0], d, r, '#ff8a2e' if r > 0.225 else '#ffb52e')
    shroom(f, 'body', [-0.4, 1.6, -0.12], [-0.52, 1.95, -0.2], 0.2, '#4fc9e8', spots=4, seed=2)
    shroom(f, 'body', [-0.24, 1.68, -0.24], [-0.24, 1.9, -0.36], 0.12, '#4fc9e8', spots=0, seed=4)
    # short legs in striped trousers, gold shoes
    for k, g in KIDS:
        f.leg(k, (0.2, 0.15, 0.1), 'boot', 1.35, SKIN, '#53307e', to=0.14, shoe='#ffb21e', sole='#6b2a1c', wide=0.03, toes=0.42)
    # the arm of mould: it has torn the sleeve
    f.arm('L', (0.27, 0.2, 0.15), wrist=0.73, hand=0.26, skin=SKIN, sleeve=COAT, to=1.32, muscle=1.35, claws=0.8, rag=0.12, flare=1.2)
    x = f.at('foreL')[0]
    shroom(f, 'armL', [x + 0.1, 1.7, 0.06], [x + 0.2, 1.93, 0.08], 0.19, CAP, spots=4, seed=1)
    shroom(f, 'foreL', [x + 0.14, 1.0, 0.1], [x + 0.36, 1.12, 0.12], 0.15, CAP, spots=3, seed=3)
    shroom(f, 'foreL', [x + 0.12, 0.8, 0.0], [x + 0.29, 0.84, -0.06], 0.1, '#ffb347', spots=0, seed=5)
    # the other one still wears the coat, and holds the stamp that says no
    f.arm('R', (0.2, 0.15, 0.1), wrist=0.86, hand=0.18, skin=SKIN, sleeve=COAT, to=0.93, muscle=1.0, fist=True, glove=None, rag=0.03, flare=1.2)
    x, _, z = f.at('foreR')
    z += 0.02
    f.ring('foreR', [x, 0.94, 0.08], 0.175, 0.045, GOLD)
    wood = paint('#e08a3c', ('#a8542a', lambda V: 0.6 * bands(0, 0.04, axis=0)(V)))
    f.rod('foreR', [[x, 0.42, z, 0.08], [x, 0.7, z, 0.055], [x, 0.84, z, 0.055]], '#a8542a', 6)
    turned(f, 'foreR', [x, 0, z], [[0.36, 0.19], [0.36, 0.33], [0.3, 0.36], [0.17, 0.4], [0.1, 0.48], [0.0001, 0.49]], wood, 16)
    f.ring('foreR', [x, 0.21, z], 0.355, 0.035, GOLD)
    turned(f, 'foreR', [x, 0, z], [[0.0001, 0.1], [0.3, 0.1], [0.335, 0.12], [0.335, 0.2], [0.0001, 0.21]], paint('#e0304a', ('#8f1838', low(0.09, 0.16))), 16)
    f.soft('foreR', star([x, 0.095, z], 0.25, 0.035, rot=spin(math.pi / 2)), SHIRT, 70, res=0.02)
    # the head: jowls, a mouldy moustache, a monocle
    C, h = [0, 2.02, 0.5], 0.43
    face, U = f.head(C, h, SKIN, wide=0.92, top=0.74, jaw=(0.92, 0.8), jawy=-0.42, jawh=0.5, out=0.3, chin=1.5, brow=1.5, gaunt=0.0, mouth=(-0.56, 0.62, 0.21), curl=0.13, teeth='pegs', tooth_=1.35, nose='hook', ears=0.9,
                     eyes=[[-0.36, 0.1, 0.82, 0.25], [0.38, 0.1, 0.82, 0.31]], split=True, want=950, eye='#fff04a')
    f.ring('head', U(0.39, 0.09, 1.04), h * 0.33, h * 0.055, GOLD, rx=math.pi / 2 - 0.1, ry=0.0)
    for g in (1, -1):
        hair = path([[*U(g * 0.02, -0.24, 1.14), h * 0.1], [*U(g * 0.3, -0.27, 1.12), h * 0.15], [*U(g * 0.62, -0.32, 0.98), h * 0.13], [*U(g * 0.92, -0.14, 0.86), h * 0.08], [*U(g * 1.02, 0.12, 0.82), h * 0.02]])
        f.soft('head', lambda p, q=hair: q(p) - 0.01 * zig(p[:, 0] * 60), paint('#eafff2', ('#7fe0c0', blots(3, 13))), 130, res=0.014)
        burns = lambda p, g=g: ell(U(g * 0.88, -0.12, 0.16), [h * 0.2, h * 0.5, h * 0.3])(p) - 0.02 * zig(p[:, 1] * 40)
        f.soft('head', burns, paint('#eafff2', ('#7fe0c0', low(U(0, -0.6, 0)[1], U(0, 0.1, 0)[1]))), 80)
    # the top hat: tilted back, blown open like a tin, and what grew in it
    d = unit(A([-0.1, 1.0, -0.3]))
    t = along(d)
    R = spin(t['rx'], 0, t['rz'])
    at = lambda x, y, z: U(0, 0.52, -0.12) + R @ A([x, y, z])
    base = at(0, 0, 0)
    loc = lambda p: (p - base) @ R
    def hat(p):
        q = loc(p)
        a, r, y = np.arctan2(q[:, 0], q[:, 2]), np.hypot(q[:, 0], q[:, 2]), q[:, 1]
        R0 = 0.3 + 0.1 * np.clip(y / 0.5, 0, 1.3) ** 2 + 0.09 * np.clip((y - 0.42) / 0.25, 0, 1) ** 2
        wall = np.abs(r - R0) - 0.022
        top = 0.5 + 0.19 * zig(a * 6 + 0.7)
        return smax(smax(wall, (y - top) * 0.6, 0.008), -y, 0.01) * 0.85
    def brim(p):
        q = loc(p)
        a, r = np.arctan2(q[:, 0], q[:, 2]), np.hypot(q[:, 0], q[:, 2])
        up = 0.1 * np.sin(a) ** 2 - 0.02
        return smax(np.abs(q[:, 1] - up * step(0.3, 0.5, r)) - 0.026, np.maximum(r - 0.5 - 0.03 * np.sin(a) ** 2, 0.2 - r), 0.012) * 0.85
    hy = lambda V: loc(V)[:, 1]
    f.soft('head', hat, paint(COAT, (rgb(COAT) * 0.68, lambda V: blots(5, 9)(V)), ('#3a1466', lambda V: (np.hypot(loc(V)[:, 0], loc(V)[:, 2]) < 0.3 + 0.1 * np.clip(hy(V) / 0.5, 0, 1.3) ** 2 - 0.0 + 0.09 * np.clip((hy(V) - 0.42) / 0.25, 0, 1) ** 2).astype(float)), (GOLD, lambda V: 1 - step(0.1, 0.13, hy(V)))), 520, res=0.018)
    f.soft('head', brim, paint(rgb(COAT) * 0.85, (GOLD, lambda V: step(0.455, 0.48, np.hypot(loc(V)[:, 0], loc(V)[:, 2])))), 260)
    shroom(f, 'head', at(0.02, 0.2, 0), at(0.03, 0.72, 0.0), 0.44, CAP, spots=7, d=R @ unit(A([0.1, 1, 0.22])), seed=1.4, soft=330, thick=0.26)
    shroom(f, 'head', at(0.2, 0.3, 0.12), at(0.5, 0.62, 0.14), 0.18, '#ffb347', spots=3, seed=2)
    shroom(f, 'head', at(-0.2, 0.3, 0.1), at(-0.5, 0.56, 0.12), 0.2, '#4fc9e8', spots=4, seed=3)
    return f
