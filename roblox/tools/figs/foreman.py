# The Foreman: shoulders like a bridge, and one arm that is a digger. He carries his own girders on his back, ready to throw.
from figs._figs_g import *

SKIN, DENIM, STEEL, YELLOW, BELT = '#ee6f3c', '#2f66d0', '#a9bdd2', '#ffc81e', '#7b4526'


def block(c, g):
    """A shoulder with flat sides, not a ball."""
    c = A(c, float)
    q = ell(c, [0.36, 0.35, 0.36])
    for n, d in (([g, 0.5, 0.25], 0.27), ([g * 0.35, 1, 0.1], 0.27), ([g * 0.5, 0.35, 1], 0.27), ([g * 0.5, 0.35, -1], 0.27), ([-g * 0.2, 0.6, 1], 0.28), ([g, -0.6, 0.2], 0.3)):
        q = plane(q, n, c @ unit(A(n, float)) + d, 0.02)
    return q


def shoulder(f, k, g):
    x, y, z = f.at('arm' + k)
    ex, ey, _ = f.at('fore' + k)
    lines = lambda p: 0.022 * crease(np.arctan2(p[:, 2] - z, g * (p[:, 0] - x) + 0.25) * 9) * step(y + 0.12, y - 0.12, p[:, 1])  # the muscle runs down to a point
    arm = join(0.03, block([x + g * 0.05, y, z], g), cone([x, y, z], [ex, ey, z], 0.24, 0.18), plane(ell([ex, (y + ey) / 2 - 0.04, z + 0.1], [0.19, 0.2, 0.17]), [0, 0.1, 1], z + 0.22, 0.02))
    f.soft('arm' + k, lambda p: arm(p) + lines(p), paint(skinned(SKIN, 8 + g), ('#ffa552', high(y + 0.12, y + 0.36)), (rgb(SKIN) * 0.66, lambda V: lines(V) / 0.03 * 0.7)), 420, tag='limb', calm=([ex, ey, z], 0.3))


def make():
    f = Fig('foreman', 8200, seed=5)
    f.bones(hip=0.64, knee=0.34, legx=0.23, chest=1.46, neck=(1.5, 0.34), armx=(0.74, 0.76), elbow=(0.99, 1.04), armz=0.1, jaw=(1.5, 0.52))
    # a wedge: narrow at the belt, as wide as a door on top
    trunk = loft([[0.52, 0, 0.2, 0.17], [0.68, 0.01, 0.31, 0.24], [0.86, 0.03, 0.33, 0.28], [1.12, 0.04, 0.46, 0.33], [1.38, 0.02, 0.6, 0.35], [1.56, -0.03, 0.55, 0.31], [1.72, -0.07, 0.26, 0.2]], box=2.7)
    trunk = join(0.1, trunk, ell([0, 1.5, -0.18], [0.46, 0.26, 0.25]), *[plane(ell([g * 0.27, 1.3, 0.26], [0.29, 0.19, 0.16]), [0, 0.2, 1], 0.62, 0.05) for g in (1, -1)])
    f.soft('body', trunk, paint(skinned(SKIN, 4), ('#ffa94f', near([0, 1.3, 0.45], 0.4, 0.9)), (rgb(SKIN) * 0.62, near([0, 1.16, 0.4], 0.16, 1.0))), 760)
    bib = lambda p: np.where(p[:, 2] > 0, np.minimum(1.2 + 0.02 * zig(p[:, 0] * 30) - p[:, 1], (0.3 - np.abs(p[:, 0])) * 1.0), -1)  # the front of the overalls
    trousers = lambda p: 0.93 + 0.025 * zig(np.arctan2(p[:, 0], p[:, 2]) * 11) - p[:, 1]
    strap = lambda p: np.minimum(0.062 - np.abs(np.abs(p[:, 0]) - 0.24 - 0.1 * np.clip(p[:, 1] - 1.2, 0, 1)), p[:, 1] - 0.85)
    cloth = lambda p: smax(folds(grow(trunk, 0.034), 0.016, 8, 3, 0.6, 1.1)(p), -np.maximum(bib(p), trousers(p)), 0.012)
    cloth_ = lambda p: np.maximum(cloth(p), -trunk(p) - 0.012)
    f.soft('body', cloth_, paint(DENIM, (rgb(DENIM) * 0.68, blots(2, 9)), ('#6f9df0', lambda V: (np.abs(V[:, 1] - 1.165) < 0.018) * (V[:, 2] > 0) * 1.0), (rgb(DENIM) * 0.6, low(0.6, 0.76))), 620, under=0.7)
    f.soft('body', lambda p: np.maximum(smax(grow(trunk, 0.045)(p), -strap(p), 0.01), -trunk(p) - 0.01), rgb(DENIM) * 0.8, 330)
    for g in (1, -1):
        f.wheel('body', surface(trunk, [g * 0.25, 1.18, 0.4], 0.055), [[0.052, -0.02], [0.052, 0.012], [0.03, 0.025]], YELLOW, rx=math.pi / 2)
    # the belt, and what hangs on it
    f.ring('body', [0, 0.76, 0.03], 0.335, 0.05, BELT, sc=(1.02, 1.15, 0.88))
    f.box('body', [0, 0.76, 0.35], [0.2, 0.15, 0.05], YELLOW)
    f.box('body', [0, 0.76, 0.375], [0.1, 0.06, 0.03], '#3a2a35')
    f.box('body', [0.27, 0.68, 0.24], [0.17, 0.2, 0.12], rgb(BELT) * 1.25, ry=0.8, rz=-0.05)
    f.wheel('body', [-0.27, 0.68, 0.28], [[0.0, -0.05], [0.11, -0.05], [0.11, 0.05], [0.0, 0.06]], '#ff4f4f', rx=math.pi / 2, ry=-0.7)
    f.rod('body', [[0.29, 0.6, 0.27, 0.022], [0.33, 0.96, 0.33, 0.022]], '#f0b070')  # a hammer in the pouch
    f.box('body', [0.33, 0.97, 0.33], [0.2, 0.075, 0.075], STEEL, ry=-0.7, rz=0.1)
    # three girders on his back
    for a, b, c, roll in (([0.14, 0.95, -0.42], [0.62, 2.28, -0.56], '#e2394a', 0.2), ([-0.12, 0.8, -0.44], [-0.18, 2.55, -0.62], STEEL, 0.0), ([-0.34, 0.98, -0.42], [-0.86, 2.12, -0.52], '#37b6a5', -0.2)):
        stripe = lambda V, c=c, L=np.linalg.norm(A(b) - A(a)): np.where((V[:, 2] > L / 2 - 0.001)[:, None], np.clip(rgb(c) * 1.2 + 20, 0, 255), rgb(c))
        beam(f, 'body', a, b, 0.19, 0.2, stripe, roll)
    chain(f, 'body', [[0.58, 1.42, -0.3], [0.4, 1.32, -0.62], [0, 1.24, -0.72], [-0.4, 1.32, -0.62], [-0.58, 1.44, -0.3]], 0.2, YELLOW)
    # legs
    f.leg('L', (0.2, 0.15, 0.12), 'boot', 1.35, SKIN, DENIM, to=0.22, shoe='#c98a4a', wide=0.03)
    f.leg('R', (0.2, 0.15, 0.12), 'boot', 1.35, SKIN, DENIM, to=0.22, shoe='#c98a4a', wide=0.03, hole=True)
    # the left arm: all muscle, with a leather cuff
    f.arm('L', (0.29, 0.2, 0.14), wrist=0.665, hand=0.23, skin=SKIN, muscle=1.4, claws=0.6)
    f.S = [q for q in f.S if q.joint != 'armL']
    shoulder(f, 'L', 1)
    x, y, z = f.at('armL')
    dome = block([x + 0.05, y, z], 1)  # a bent road sign for a shoulder plate
    P, C = [], []
    M = spin(0, 0, -0.35)
    for i in range(7):
        for t in (0, 1):
            q = (i + t) / 7 * 2 - 1
            line = []
            for j in range(9):
                w = j / 8 * 2 - 1
                d = M @ unit(A([w * 0.95 + 0.05, 1.0 - 0.25 * w * w - 0.25 * q * q, q * 1.0 + w * 0.22]))
                L = np.linspace(0.1, 0.6, 120)
                p = A([x + 0.05, y, z]) + d * L[:, None]
                L = L[np.argmax(dome(p) > 0)] + (0.05 if 0 < j < 8 else 0.0)
                line.append(A([x + 0.05, y, z]) + d * L)
            P.append(line)
            C.append((YELLOW, '#33294a')[i % 2])
    put(f, 'armL', grid(P, lambda V: V - [x, y, z], False), col=listed(C, 9))
    x, _, z = f.at('foreL')
    f.wheel('foreL', [x, 0.73, z], [[0.185, -0.075], [0.2, 0.0], [0.205, 0.075]], BELT)
    for t in (0.0, 0.8, 1.6):
        f.spike('foreL', [x + math.sin(t) * 0.18, 0.73, z + math.cos(t) * 0.18], [x + math.sin(t) * 0.31, 0.75, z + math.cos(t) * 0.31], 0.035, STEEL)
    # the right arm: skin down to the elbow, a digger below it
    x, y, z = f.at('armR')
    ex, ey, _ = f.at('foreR')
    shoulder(f, 'R', -1)
    f.wheel('armR', [ex, ey + 0.17, z], [[0.22, -0.1], [0.255, -0.06], [0.255, 0.05], [0.23, 0.08]], STEEL)
    for t in (0.2, 1.4, -1.0, -2.2):
        bolt(f, 'armR', [ex + math.sin(t) * 0.25, ey + 0.165, z + math.cos(t) * 0.25], 0.05, '#5a6a86', spin(0, t))
    f.wheel('armR', [x - 0.06, y + 0.25, z], [[0.15, 0.0], [0.15, 0.06], [0.11, 0.07]], '#33294a', rz=0.12)  # a warning light, and he is what it warns of
    f.wheel('armR', [x - 0.06, y + 0.25, z], [[0.1, 0.05], [0.105, 0.16], [0.075, 0.23], [0.0, 0.25]], '#ff3d4f', rz=0.12)
    Y90 = spin(0, math.pi / 2)  # an outline of [forward, up] that is thick from left to right
    side = Y90 @ np.diag([-1, 1, -1])
    Q = 0.88  # how big the digger is
    boom = [[-0.17, 0.12], [0.02, 0.2], [0.17, 0.1], [0.14, -0.2], [0.1, -0.5], [-0.16, -0.5], [-0.22, -0.16]]
    plate(f, 'foreR', A(boom) * Q, 0.27, paint(YELLOW, ('#e79a12', lambda V: step(0.0, -0.4, V[:, 1]) * 0.8)), [ex, ey, z], side, 0.02)
    f.wheel('foreR', [ex, ey + 0.02, z], [[0.11, -0.16], [0.11, 0.16]], '#5a6a86', rz=math.pi / 2)
    f.rod('foreR', [[ex, ey - 0.0, z + 0.2, 0.062], [ex, ey - 0.3, z + 0.23, 0.062]], '#5a6a86', 7)
    f.rod('foreR', [[ex, ey - 0.25, z + 0.23, 0.034], [ex, ey - 0.47, z + 0.2, 0.034]], '#e8f0fa', 6)
    # the bucket opens forward, so that it scoops when the arm swings up
    W = 0.56
    shell = [[0.34, -0.86], [0.06, -0.89], [-0.17, -0.8], [-0.27, -0.62], [-0.22, -0.44], [-0.02, -0.38], [0.14, -0.4], [0.14, -0.455], [-0.0, -0.44], [-0.17, -0.49], [-0.205, -0.62], [-0.13, -0.75], [0.07, -0.83], [0.34, -0.8]]
    plate(f, 'foreR', A(shell) * Q, W, YELLOW, [ex, ey, z], side)
    cheek = [[0.36, -0.87], [0.05, -0.905], [-0.185, -0.815], [-0.29, -0.62], [-0.235, -0.425], [-0.02, -0.365], [0.16, -0.385], [0.2, -0.56]]
    for g in (1, -1):
        plate(f, 'foreR', A(cheek) * Q, 0.05, '#e79a12', [ex + g * W / 2, ey, z], side, 0.012)
        bolt(f, 'foreR', [ex + g * (W / 2 + 0.03), ey - 0.62 * Q, z - 0.05], 0.06, '#5a6a86', spin(0, g * math.pi / 2))
    dark = [[0.3, -0.81], [0.07, -0.835], [-0.135, -0.755], [-0.21, -0.62], [-0.17, -0.485], [0.0, -0.435], [0.02, -0.5], [-0.1, -0.54], [-0.13, -0.62], [-0.08, -0.7], [0.08, -0.77], [0.3, -0.76]]
    plate(f, 'foreR', A(dark) * Q, W - 0.06, '#6b5470', [ex, ey, z], side)
    for i in range(4):
        q = ex + (i - 1.5) * 0.155
        put(f, 'foreR', lambda D: prism([[-0.07, 0.03], [-0.07, -0.05], [0.18, -0.03]], 0.09), [q, ey - 0.82 * Q, z + 0.36 * Q], side, '#eef3fb')
    # the head: small, all jaw and moustache
    C, h = [0, 1.64, 0.52], 0.335
    face, U = f.head(C, h, SKIN, wide=0.88, top=0.74, jaw=(0.96, 0.86), jawy=-0.48, jawh=0.56, out=0.36, chin=1.5, brow=1.7, gaunt=0, mouth=(-0.56, 0.72, 0.2), curl=-0.18, teeth='tusks', tooth_=1.3, nose=None, ears=0.75, split=True,
                     eyes=[[-0.36, 0.1, 0.86, 0.25], [0.36, 0.1, 0.86, 0.29]], more=lambda q, U: join(0.02, q, ell(U(0, -0.12, 1.08), [h1 * 0.24, h1 * 0.2, h1 * 0.2])))
    for g in (1, -1):  # a moustache like a broom
        f.soft('head', join(0.01, *[path([[*U(g * a, -0.3, 1.12 - a * 0.25), h * 0.13], [*U(g * (a + 0.22), -0.42 - a * 0.1, 1.08 - a * 0.35), h * 0.13], [*U(g * (a + 0.42), -0.72 - 0.1 * a, 0.96 - a * 0.4), h * 0.03]]) for a in (0.06, 0.3, 0.52)]), paint('#4a2436', ('#7a3b46', high(U(0, -0.36, 0)[1], U(0, -0.2, 0)[1]))), 130, res=0.012)
    hat = lambda p: smax(join(0.02, ell(U(0, 0.4, -0.14), [h * 1.02, h * 0.84, h * 1.12]), *[path([[*U(q, 0.75, 0.86), h * 0.09], [*U(q * 1.1, 1.24, -0.05), h * 0.1], [*U(q, 0.8, -1.05), h * 0.09]]) for q in (-0.36, 0.0, 0.36)])(p), (U(0, 0.46, 0)[1] - p[:, 1]) + (p[:, 2] - C[2]) * 0.36, 0.01)
    rim = lambda p: smax(ell(U(0, 0.42, 0.02), [h * 1.18, h * 0.94, h * 1.3])(p), np.abs(p[:, 1] - U(0, 0.48, 0)[1] - (p[:, 2] - C[2]) * 0.36) - 0.02, 0.01)
    f.soft('head', join(0.012, hat, rim), paint(YELLOW, ('#e8950f', blots(3, 12)), ('#fff2a0', high(U(0, 1.12, 0)[1], U(0, 1.4, 0)[1]))), 480, res=0.014)
    f.wheel('head', U(0, 1.0, 0.86), [[h * 0.3, -0.05], [h * 0.34, 0.03], [h * 0.27, 0.04]], '#5a6a86', rx=math.pi / 2 - 0.45)
    f.ball('head', U(0, 1.05, 0.95), h * 0.25, '#fffbd0', (1, 1, 0.5))
    return f


h1 = 0.335
