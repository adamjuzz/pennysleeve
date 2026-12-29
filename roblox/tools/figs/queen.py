# Madame Honeywax: a real bee, far too big. A wasp waist, a striped belly that trails behind her with the sting up, four wings, and a crown that sits on a dripping hive.
from figs._h import *

SKIN, GOLD, DARK, HONEY, EYE = '#c493ff', '#ffc21f', '#35234f', '#ff9a1a', '#ff3d94'


def make():
    f = Fig('queen', 8200, seed=7)
    f.bones(hip=0.86, knee=0.46, legx=0.19, chest=1.46, neck=(1.62, 0.16), armx=0.42, elbow=1.04, armz=0.06, jaw=(1.78, 0.5))
    # chest, waist, hips
    chest = join(0.06, ell([0, 1.42, 0.0], [0.33, 0.3, 0.27]), loft([[0.92, -0.06, 0.13, 0.12], [1.06, -0.04, 0.1, 0.1], [1.2, -0.01, 0.2, 0.17], [1.34, 0, 0.28, 0.22]]))
    f.soft('body', join(0.05, chest, ell([0, 0.9, -0.08], [0.25, 0.15, 0.2])), paint(DARK, ('#5b3d86', lambda V: 0.8 * step(0.05, 0.2, V[:, 2])), (GOLD, lambda V: ((V[:, 1] > 0.86) & (V[:, 1] < 0.95)).astype(float))), 420)
    fur = lambda p: ell([0, 1.55, 0.02], [0.38, 0.19, 0.31])(p) - 0.055 * (0.5 + 0.5 * zig(np.arctan2(p[:, 0], p[:, 2]) * 13 + p[:, 1] * 16)) * step(-0.18, 0.1, 1.6 - p[:, 1])
    f.soft('body', fur, paint(GOLD, ('#fff0a0', high(1.56, 1.7)), ('#d98312', low(1.4, 1.52))), 560)
    # the big belly behind: rings that slide over each other
    line = A([[0, 0.93, -0.16, 0.13], [0, 1.0, -0.34, 0.38], [0, 1.09, -0.56, 0.52], [0, 1.16, -0.8, 0.55], [0, 1.26, -1.03, 0.45], [0, 1.42, -1.2, 0.3], [0, 1.6, -1.28, 0.14]])
    t_ = np.linspace(0, len(line) - 1, 60)
    L = np.stack([smooth(np.arange(len(line)), line[:, i], t_) for i in range(4)], 1)
    def along(p):
        """Where on the belly a point is, 0 to 6, and how far out."""
        d = np.linalg.norm(p[:, None, :] - L[None, :, :3], axis=2) - L[None, :, 3]
        k = d.argmin(1)
        return t_[k], d[np.arange(len(p)), k]
    def belly(p):
        t, d = along(p)
        return d - 0.045 * ((t * 1.6 + 0.5) % 1) * step(0.2, 0.8, t)
    f.soft('body', belly, lambda V: np.where((np.floor(along(V)[0] * 1.6 + 0.5) % 2 == 0)[:, None], rgb(DARK), np.where((V[:, 1] > 1.0)[:, None], rgb('#ffd23a'), rgb('#f09a14'))), 1150, res=0.026)
    f.spike('body', [0, 1.6, -1.27], [0, 2.06, -1.12], 0.12, '#ff4fa0', bend=[0, 0.03, -0.12])
    # wings: two pairs, torn at the ends
    for g in (1, -1):
        for base, tip, W, bend in (([g * 0.12, 1.52, -0.24], [g * 0.92, 2.32, -0.62], 0.31, 0.1), ([g * 0.12, 1.4, -0.26], [g * 0.94, 1.6, -0.72], 0.22, -0.06)):
            b, t = A(base), A(tip)
            d = t - b
            up = unit(np.cross(unit(d), [0, 0.35, 1.0])) * -g
            def wing(u, v, b=b, d=d, up=up, W=W, bend=bend):
                w = W * (0.12 + 1.25 * math.sin(math.pi * min(1, u ** 0.8 * 0.93)) ** 0.8) * (1 - 0.12 * (round(u * 9) % 2) * (v < 0.1))
                return b + d * u + up * (v - 0.42) * 2 * w + A([0, 0, -bend * math.sin(u * 3)])
            def tint(V, b=b, d=d, up=up, W=W):
                u = (V - b) @ d / (d @ d)
                v = (V - b) @ up / W
                vein = np.minimum(np.abs(v + 0.25 * u), np.abs(v - 0.65 * u)) < 0.1
                return np.where(vein[:, None], rgb('#4f9fe0'), mix('#c9f4ff', '#79d3ff', 0.35) * np.clip(1.08 - 0.25 * u, 0, 1)[:, None])
            sheet(f, 'body', wing, 9, 5, 0.03, tint)
            pts = [[*wing(u, 0.97), 0.03 - 0.018 * u] for u in np.linspace(0, 1, 6)]
            f.rod('body', pts, DARK)
    # small extra hands that hold a pot of honey
    pot = A([0, 1.06, 0.36])
    f.wheel('body', pot - A([0, 0.13, 0]), [[0.08, 0], [0.15, 0.05], [0.16, 0.15], [0.12, 0.22], [0.135, 0.26]], '#ff6f91')
    f.soft('body', join(0.03, ell(pot + [0, 0.13, 0], [0.12, 0.05, 0.12]), cone(pot + [0.1, 0.12, 0.09], pot + [0.12, -0.06, 0.13], 0.04, 0.03)), HONEY, 90, res=0.018)
    for g in (1, -1):
        f.rod('body', [[g * 0.2, 1.28, 0.1, 0.055], [g * 0.36, 1.12, 0.24, 0.045], [*(pot + A([g * 0.17, 0.02, 0.03])), 0.05]], SKIN)
    # legs: thin, dark, with a gold cuff
    for k, g in KIDS:
        f.leg(k, (0.13, 0.085, 0.06), 'claw', 0.95, DARK, None, muscle=1.1)
        x = f.at('leg' + k)[0]
        f.soft('shin' + k, lambda p, x=x: cone([x, 0.5, 0], [x, 0.36, 0], 0.115, 0.13)(p) - 0.02 * zig(np.arctan2(p[:, 0] - x, p[:, 2]) * 7), paint(GOLD, ('#d98312', low(0.3, 0.42))), 130, tag='limb')
        f.arm(k, (0.12, 0.08, 0.055), wrist=0.7, hand=0.16, skin=SKIN, muscle=0.8, claws=1.4)
        ax = f.at('fore' + k)[0]
        f.soft('fore' + k, lambda p, ax=ax: cone([ax, 0.94, 0.06], [ax, 0.8, 0.06], 0.1, 0.13)(p) - 0.025 * zig(np.arctan2(p[:, 0] - ax, p[:, 2] - 0.06) * 7), paint(GOLD, ('#d98312', low(0.72, 0.84))), 130, tag='limb')
        for i, (y, z) in enumerate(((1.6, 0.04), (1.5, 0.16), (1.47, -0.08))):  # shoulders of comb
            cell(f, 'arm' + k, [g * (0.5 + 0.03 * i), y, 0.06 + (z - 0.04) * 1.2], [g * (0.7 if i else 0.35), 0.75 if not i else 0.35, (z - 0.04) * 3], 0.125, 0.06, GOLD, HONEY, 0.3)
    # the head
    C, h = [0, 1.92, 0.4], 0.35
    face, U = f.head(C, h, SKIN, wide=0.92, top=0.84, jaw=(0.62, 0.4), jawy=-0.42, jawh=0.44, out=0.26, chin=1.1, brow=0, cheek=0.9, gaunt=0, mouth=(-0.52, 0.5, 0.2), curl=0.14, teeth='fangs', tooth_=1.05, nose='stub', ears=0, split=True, eyes=[])
    for g in (1, -1):  # eyes as big as plates, with angry lids
        n = [g * 0.55, 0.12, 0.85]
        c = U(g * 0.56, 0.16, 0.56)
        f.ball('head', c, h * 0.5, paint(EYE, ('#ffd0e6', lambda V, c=c: step(0.05, 0.12, V[:, 1] - c[1]))), (0.9, 1.12, 0.9))
        f.ball('head', A(c) + unit(A([g * 0.2, -0.05, 1.0])) * h * 0.38, h * 0.16, INK, (0.6, 1.5, 0.9))
        f.rod('head', [[*U(g * 0.1, 0.34, 1.0), h * 0.06], [*U(g * 0.5, 0.72, 0.94), h * 0.09], [*U(g * 1.02, 1.0, 0.55), h * 0.04]], DARK)
        f.rod('jaw', [[*U(g * 0.44, -0.72, 0.66), h * 0.13], [*U(g * 0.56, -0.86, 0.98), h * 0.11], [*U(g * 0.2, -0.98, 1.2), h * 0.02]], DARK)  # pincers
        q = U(g * 0.45, 0.85, 0.5)
        f.rod('head', [[*q, 0.03], [*(q + A([g * 0.18, 0.28, 0.16])), 0.025], [*(q + A([g * 0.36, 0.2, 0.4])), 0.022]], DARK)
        f.ball('head', q + A([g * 0.37, 0.2, 0.42]), 0.065, GOLD)
    # the hive on her head
    R = spin(-0.62)
    W = lambda x, y, z: U(0, 0.46, -0.6) + R @ A([x, y, z])
    up = R @ A([0, 1.0, 0])
    prof = []
    for i, r in enumerate((0.32, 0.35, 0.32, 0.25)):
        prof += [[r - 0.05, i * 0.14], [r, i * 0.14 + 0.07]]
    dial(f, 'head', W(0, -0.05, 0), up, prof + [[0.17, 0.56], [0.12, 0.6], [0, 0.6]], paint('#f0a93c', ('#a8621c', lambda V: (np.abs((((V - W(0, -0.05, 0)) @ up) / 0.14 + 0.5) % 1 - 0.5) < 0.17).astype(float))))
    drip = [cone(W(0, 0.5, 0), W(0, 0.5, 0.01), 0.21, 0.21)] + [path([[*W(math.sin(a) * 0.17, 0.52, math.cos(a) * 0.17), 0.07], [*W(math.sin(a) * 0.35, 0.33, math.cos(a) * 0.35), 0.06], [*W(math.sin(a) * 0.4, 0.33 - l, math.cos(a) * 0.4), 0.065]]) for a, l in ((0.35, 0.22), (-0.6, 0.12), (1.5, 0.2), (2.6, 0.25), (-1.7, 0.24), (-2.7, 0.14))]
    f.soft('head', join(0.04, *drip), paint(HONEY, ('#ffd76a', lambda V: step(0.4, 0.62, (V - W(0, 0, 0)) @ up))), 330, res=0.018)
    top = W(0, 0.56, 0)
    f.hard('head', lambda D: crown(D, R, top), '#ffe04a')
    for i in range(7):
        a = i / 7 * 2 * math.pi
        f.ball('head', top + R @ A([math.sin(a) * 0.235, 0.28, math.cos(a) * 0.235]), 0.034, EYE)
    return f


def crown(D, R, at):
    n, P, N = 14, [], []
    a = np.arange(n) / n * 2 * math.pi
    tall = np.where(np.arange(n) % 2, 0.1, 0.27)
    for r0, r1, inn in ((0.18, 0.18, 1), (0.18, 0.235, 1), (0.16, 0.215, -1), (0.16, 0.16, -1)):
        flat_ = r1 == r0
        r = r0 if flat_ else r0 + (r1 - r0) * tall / 0.27
        y = 0 * tall if flat_ else tall
        P.append(np.stack([np.sin(a) * r, y, np.cos(a) * r], 1))
        N.append(np.stack([np.sin(a) * inn, 0 * a + 0.1, np.cos(a) * inn], 1))
    V, N, T = np.concatenate(P), unit(np.concatenate(N)), []
    for i in range(3):
        for j in range(n):
            p, q, u, v = i * n + j, i * n + (j + 1) % n, i * n + n + j, i * n + n + (j + 1) % n
            T += [(p, q, u), (q, v, u)]
    return B.face(V @ R.T + at, N @ R.T, A(T))
