# Mister Frost: a snowman that somebody built around a camp fire. It still burns. One arm is a branch, the other one is a block of ice.
from figs._figs_g import *

SNOW, SHADE, ICE, HAT, SCARF, WOOD = '#f1f8ff', '#8dbcf2', '#38bdf8', '#2b3f9e', '#ff3b4a', '#8a5230'


def snow(seed=1, y=(0.3, 0.8)):
    return paint(SNOW, (SHADE, blots(seed, 7, 0.75)), (mix(SHADE, '#5a86dc', 0.4), low(*y)))


def make():
    f = Fig('frost', 8200, seed=8)
    f.bones(hip=0.54, knee=0.28, legx=0.28, chest=1.44, neck=(1.6, 0.26), armx=(0.6, 0.66), elbow=(0.96, 0.98), armz=0.08, jaw=(1.7, 0.5))
    # two balls, rolled in a hurry: flat spots, a seam, the upper one not in the middle
    low_ = ell([0, 0.78, 0.0], [0.72, 0.52, 0.64])
    for n, d in (([1, 0.5, 0.3], 0.96), ([-1, 0.2, 0.5], 0.78), ([-0.6, 1, -0.4], 1.02), ([0.8, 0.1, -1], 0.68), ([-0.5, -0.4, -1], 0.36), ([0.3, -1, 0.3], -0.33), ([0, 0.7, 1], 1.02)):
        low_ = plane(low_, n, d, 0.05)
    up_ = ell([0.03, 1.4, -0.02], [0.52, 0.38, 0.45])
    for n, d in (([1, 0.6, 0.4], 1.12), ([-1, 0.8, 0.2], 1.17), ([0.2, 0.5, -1], 0.98), ([-0.4, 0.2, 1], 0.57)):
        up_ = plane(up_, n, d, 0.04)
    ball_ = join(0.05, low_, up_)
    skin = lambda p: ball_(p) - 0.014 * np.sin(p[:, 0] * 13 + p[:, 1] * 6) * np.sin(p[:, 1] * 15) * np.sin(p[:, 2] * 12 + 1)
    # the hole in the belly: a second mouth
    edge = lambda p: (np.hypot((p[:, 0] + 0.02) / 0.37, (p[:, 1] - 0.8 - 0.05 * np.sin(p[:, 0] * 9)) / 0.25) - 1 - 0.2 * zig(np.arctan2(p[:, 1] - 0.8, p[:, 0]) * 9 + 0.7)) * 0.22
    hole = lambda p: np.maximum(edge(p), 0.1 - p[:, 2])
    crack = lambda V: (V[:, 2] > 0) * np.maximum.reduce([step(0.028, 0.008, np.abs((V[:, 0] - a) * math.cos(t) + (V[:, 1] - b) * math.sin(t) + 0.03 * zig(V[:, 1] * 40 + V[:, 0] * 30))) * (np.hypot(V[:, 0] - a, V[:, 1] - b) < L) for a, b, t, L in ((0.18, 1.12, 0.35, 0.2), (-0.34, 1.02, -0.8, 0.17), (-0.36, 0.55, 0.9, 0.14), (0.36, 0.56, -0.7, 0.15))])
    f.soft('body', cut(skin, hole, 0.01), paint(snow(3), ('#ffd27a', lambda V: 0.85 * step(0.13, 0.03, edge(V)) * (V[:, 2] > 0.2)), ('#ff8a1f', lambda V: step(0.035, -0.01, edge(V)) * (V[:, 2] > 0.1)), ('#ff7a1a', crack)), 1300, res=0.017)
    glow = [0, 0.8, 0.3], 0.9  # no shade in a fire
    f.soft('body', lambda p: np.maximum(np.maximum(-(ell([0, 0.8, 0.18], [0.42, 0.315, 0.35])(p)), ell([0, 0.8, 0.16], [0.455, 0.35, 0.39])(p)), p[:, 2] - 0.44), paint('#ff7a14', ('#ffe04a', near([0, 0.72, -0.16], 0.46, 0.9))), 170, box=([-0.5, 0.42, -0.36], [0.5, 1.2, 0.47]), calm=glow)
    for x, y, h_, r, c in ((-0.16, 0.62, 0.32, 0.11, '#ff9a14'), (0.02, 0.6, 0.42, 0.15, '#ffec4a'), (0.2, 0.62, 0.3, 0.11, '#ffb01f')):  # the fire
        f.rod('body', [[x, y, 0.42, r * 1.05], [x - 0.02, y + h_ * 0.35, 0.44, r], [x + 0.03, y + h_ * 0.7, 0.45, r * 0.55], [x, y + h_, 0.46, r * 0.06]], c, 6).calm = glow
    f.rod('body', [[-0.27, 0.6, 0.44, 0.05], [0.2, 0.64, 0.48, 0.05]], WOOD, 6)
    f.rod('body', [[0.27, 0.59, 0.42, 0.05], [-0.16, 0.65, 0.46, 0.045]], rgb(WOOD) * 0.75, 6)
    for x, y, sg, L in ((-0.27, 0.99, -1, 0.17), (-0.08, 1.04, -1, 0.2), (0.15, 1.03, -1, 0.16), (0.31, 0.95, -1, 0.19), (-0.2, 0.57, 1, 0.13), (0.2, 0.56, 1, 0.14)):
        z = surface(skin, [x, y, 0.4], -0.02)[2]
        shard(f, 'body', [x, y + 0.03 * -sg, z], [x * 0.96, y + sg * L, z + 0.07], 0.05, '#8fdcff', 4, 0.8, 1).calm = glow
    for x, y in ((0.02, 1.49), (0.05, 1.3)):  # coal
        plate(f, 'body', star(0.075, 0.86, 3, x * 9), 0.1, '#2c2747', surface(skin, [x, y, 0.4], 0.005), spin(-0.2, 0.1, 0.2), 0.03)
    # a back full of ice
    for i, (x, y, z, dx, dy, dz, r) in enumerate(((0.3, 1.5, -0.24, 0.3, 0.62, -0.3, 0.13), (-0.02, 1.55, -0.3, 0.0, 0.82, -0.36, 0.16), (-0.32, 1.45, -0.26, -0.36, 0.55, -0.3, 0.13), (0.36, 1.1, -0.42, 0.3, 0.3, -0.34, 0.12), (-0.1, 1.14, -0.48, -0.06, 0.4, -0.4, 0.14), (-0.46, 0.98, -0.36, -0.3, 0.24, -0.26, 0.1))):
        shard(f, 'body', A([x, y, z]) - A([dx, dy, dz]) * 0.18, [x + dx, y + dy, z + dz], r, ICE, 5, 0.66, i)
    # the scarf
    P, C = [], []
    for i in range(12):
        for t in (0, 1):
            a = (i + t) / 12 * 2 * math.pi + 0.2
            c = A([math.sin(a) * 0.36, 1.67 - math.cos(a) * 0.07, 0.05 + math.cos(a) * 0.35])
            r = 0.115 + 0.018 * math.sin(a * 5)
            P.append([c + (A([math.sin(a), 0, math.cos(a)]) * math.cos(b) + A([0, 1.15, 0]) * math.sin(b)) * r for b in np.arange(8) / 8 * 2 * math.pi])
            C.append((SCARF, WALL)[i % 2])
    mid = np.repeat(A([np.mean(p, 0) for p in P]), 8, 0)
    put(f, 'body', grid(P, lambda V: V - mid), col=listed(C, 8))
    P, C = [], []  # the end of it flaps
    for i in range(6):
        for t in (0, 1):
            u = (i + t) / 6
            x0, y0, z0, w = -0.33 - 0.08 * math.sin(u * 4), 1.62 - 0.62 * u, 0.42 + 0.13 * math.sin(u * 3.4), 0.1 + 0.035 * u
            P.append([[x0 + s_ * w, y0 - s_ * 0.05, z0 + d * 0.035 + (0.03 if s_ == 0 else 0)] for s_, d in ((-1, 0), (-0.6, 1), (0, 1), (0.6, 1), (1, 0), (0.6, -1), (0, -1.6), (-0.6, -1))])
            C.append((SCARF, WALL)[i % 2])
    mid2 = np.repeat(A([np.mean(p, 0) for p in P]), 8, 0)
    put(f, 'body', grid(P, lambda V: V - mid2), col=listed(C, 8))
    for t in (-0.09, 0.0, 0.09):
        f.rod('body', [[-0.27 + t, 1.0 - t * 0.4, 0.38, 0.035], [-0.27 + t * 1.3, 0.88 - t * 0.4, 0.38, 0.02]], SCARF)
    # legs: lumps of snow in boots
    for k, g in KIDS:
        f.leg(k, (0.24, 0.19, 0.15), 'boot', 1.4, SNOW, None, shoe=HAT, sole='#ffc62b')
        x, _, z = f.at('shin' + k)
        f.soft('shin' + k, lambda p, x=x, z=z: ell([x, 0.3, z], [0.21, 0.075, 0.21])(p) - 0.02 * crease(np.arctan2(p[:, 0] - x, p[:, 2] - z) * 8), snow(2, (0.1, 0.25)), 130, tag='limb')
    # left: a branch with fingers
    x, y, z = f.at('armL')
    ex, ey, _ = f.at('foreL')
    f.soft('armL', plane(plane(ell([x + 0.05, y, z], [0.3, 0.27, 0.28]), [1, 0.4, 0.4], A([x + 0.05, y, z]) @ unit(A([1, 0.4, 0.4])) + 0.15, 0.02), [0.3, 1, 0], A([x + 0.05, y, z]) @ unit(A([0.3, 1, 0])) + 0.15, 0.02), snow(5, (1.1, 1.3)), 190)
    bark = lambda pts, bump=0.02: (lambda q: lambda p: q(p) - bump * 0.6 * crease(np.arctan2(p[:, 2] - z, p[:, 0] - x) * 7 + p[:, 1] * 8))(path(pts))
    wood = paint(WOOD, ('#c98246', lambda V: blots(2, 22, 0.9)(V)), (rgb(WOOD) * 0.6, blots(9, 19, 0.8)))
    f.soft('armL', bark([[x, y, z, 0.1], [x + 0.06, y - 0.24, z - 0.03, 0.085], [ex, ey, z, 0.1]]), wood, 170, tag='limb')
    f.soft('foreL', join(0.03, bark([[ex, ey, z, 0.095], [ex + 0.05, ey - 0.22, z + 0.03, 0.075], [ex, 0.58, z, 0.09]]), path([[ex + 0.04, ey - 0.16, z, 0.05], [ex + 0.2, ey - 0.12, z - 0.05, 0.035], [ex + 0.27, ey + 0.03, z - 0.08, 0.014]])), wood, 250, tag='limb')
    f.soft('foreL', join(0.015, *[path([[ex, 0.62, z, 0.07], [ex + a * 1.05, 0.44, z + b, 0.05], [ex + a * 1.3, 0.26, z + b * 1.35, 0.036], [ex + a * 0.9 - 0.02, 0.08, z + b * 1.5 + 0.06, 0.01]]) for a, b in ((0.12, 0.13), (0.16, -0.08), (-0.1, 0.17), (-0.09, -0.13))]), wood, 380, res=0.014, tag='limb')
    for a, b, c in (([ex + 0.27, ey + 0.0, z - 0.08], [ex + 0.4, ey + 0.1, z - 0.02], '#ff8a1f'), ([x + 0.1, y - 0.3, z + 0.08], [x + 0.26, y - 0.26, z + 0.2], '#ffb52e')):  # the last leaves
        f.ball('foreL' if a[1] < ey + 0.01 else 'armL', (A(a) + A(b)) / 2, 0.09, c, (1, 0.35, 0.65))
    # right: ice, from the shoulder to a fist like an anvil
    x, y, z = f.at('armR')
    ex, ey, _ = f.at('foreR')
    glass = lambda y0, y1: paint(ICE, ('#c9f4ff', high(y1 - 0.15, y1 + 0.05)), ('#1f7fe0', low(y0, y0 + 0.25)), ('#8fe3ff', blots(3, 12, 0.8)))
    def faceted(c, r, sd, n=16, k=0.004):
        rnd, c = np.random.RandomState(sd), A(c, float)
        q = ell(c, r)
        for i in range(n):
            u = 1 - 2 * (i + 0.5) / n
            t = i * 2.4 + sd
            d = A([math.sqrt(1 - u * u) * math.cos(t), u, math.sqrt(1 - u * u) * math.sin(t)])
            q = plane(q, d, c @ d + np.linalg.norm(A(r) * d) * (0.8 + 0.08 * rnd.rand()), k)
        return q
    f.soft('armR', faceted([x - 0.05, y, z], [0.33, 0.34, 0.32], 2), glass(1.1, 1.7), 240)
    f.soft('armR', faceted([(x + ex) / 2 - 0.02, (y + ey) / 2 - 0.05, z], [0.2, 0.3, 0.2], 5, 12), glass(0.8, 1.4), 120)
    shard(f, 'armR', [x - 0.12, y + 0.14, z - 0.02], [x - 0.34, y + 0.62, z - 0.12], 0.13, ICE, 5, 0.66, 3)
    shard(f, 'armR', [x - 0.2, y + 0.02, z + 0.08], [x - 0.46, y + 0.34, z + 0.14], 0.1, ICE, 5, 0.66, 4)
    f.soft('foreR', faceted([ex, ey - 0.16, z], [0.21, 0.28, 0.21], 7, 12), glass(0.6, 1.1), 120)
    f.soft('foreR', faceted([ex - 0.02, 0.42, z + 0.04], [0.33, 0.33, 0.35], 9, 18), glass(0.1, 0.7), 300)
    for i, (a, b, c) in enumerate(((-0.3, 0.0, 0.1), (-0.16, -0.05, 0.36), (0.12, -0.08, 0.38), (-0.22, 0.03, -0.24))):
        shard(f, 'foreR', [ex + a * 0.6, 0.42 + b, z + 0.04 + c * 0.6], [ex + a * 1.5, max(0.1, 0.36 + b * 1.6), z + 0.04 + c * 1.7], 0.09, ICE, 5, 0.7, i + 5)
    # the head
    C, h = [0.02, 1.94, 0.4], 0.38
    face, U = f.head(C, h, SNOW, wide=1.0, top=0.84, jaw=(0.9, 0.72), jawy=-0.42, jawh=0.46, out=0.26, chin=0.9, brow=1.5, cheek=1.1, gaunt=0, mouth=(-0.5, 0.68, 0.23), curl=0.2, slant=0.06, nose=None, ears=0, split=True,
                     teeth=[(-0.75, 0.07, -1, 2.0), (-0.42, 0.095, -1, 2.6), (-0.05, 0.08, -1, 1.9), (0.32, 0.1, -1, 2.7), (0.7, 0.07, -1, 2.0), (-0.55, 0.085, 1, 2.2), (-0.15, 0.08, 1, 1.7), (0.2, 0.085, 1, 2.0), (0.58, 0.09, 1, 2.5)],
                     eye='#ffc22e', pupil='#ff3b1f', eyes=[[-0.4, 0.12, 0.8, 0.24], [0.4, 0.12, 0.8, 0.31]])
    carrot = path([[*U(0, -0.02, 0.8), h * 0.2], [*U(-0.04, 0.0, 1.25), h * 0.17], [*U(0.02, -0.1, 1.75), h * 0.1], [*U(0.12, -0.12, 2.15), h * 0.015]])
    f.soft('head', lambda p: carrot(p) - 0.008 * crease(p[:, 2] * 70 + p[:, 0] * 14), paint('#ff8a1f', ('#d9561a', lambda V: 0.7 * crease(V[:, 2] * 70 + V[:, 0] * 14) ** 3)), 210, res=0.013)
    for g, t in ((1, 0.0), (-1, 0.12)):  # brows of sticks
        f.rod('head', [[*U(g * 0.08, 0.3 + t, 1.02), h * 0.08], [*U(g * 0.45, 0.52 + t, 0.94), h * 0.08], [*U(g * 0.95, 0.78 + t * 2, 0.6), h * 0.05]], rgb(WOOD) * 0.62, 6)
    for x_, L in ((-0.42, 0.24), (-0.14, 0.36), (0.16, 0.28), (0.44, 0.2)):
        shard(f, 'jaw', U(x_, -0.86, 0.72), U(x_, -0.86, 0.76) - A([0, L, 0]), h * 0.13, '#8fdcff', 4, 0.8, 2)
    # a hat that has been sat on
    R = spin(-0.3, 0, 0.16)
    top = U(0.05, 0.62, -0.14)
    def hat(p):
        q = (p - top) @ R
        bend = q[:, 1] ** 2 * 0.35
        r = np.hypot(q[:, 0] - bend, q[:, 2] + bend * 0.4)
        wall = 0.255 + 0.05 * q[:, 1] + 0.05 * step(0.25, 0.5, q[:, 1]) - 0.035 * step(0.12, 0.0, np.abs(q[:, 1] - 0.27)) * (0.6 + 0.4 * np.sin(np.arctan2(q[:, 0], q[:, 2]) * 2))
        tube_ = smax(r - wall, np.maximum(-q[:, 1], q[:, 1] - 0.52 + 0.03 * zig(np.arctan2(q[:, 0], q[:, 2]) * 3)), 0.012)
        hollow = np.maximum(r - wall + 0.04, 0.42 - q[:, 1])
        rim = smax(np.hypot(q[:, 0], q[:, 2]) - 0.42, np.abs(q[:, 1] - 0.02 - 1.0 * q[:, 0] ** 2 * step(0.1, 0.4, np.abs(q[:, 0]))) - 0.022, 0.01)
        return smin(smax(tube_, -hollow, 0.008), rim, 0.02)
    hq = lambda V: ((V - top) @ R)
    f.soft('head', hat, paint(HAT, (np.clip(rgb(HAT) * 1.5 + 20, 0, 255), blots(4, 10, 0.6)), ('#1c2352', lambda V: ((hq(V)[:, 1] > 0.39) & (np.hypot(hq(V)[:, 0] - 0.07, hq(V)[:, 2] + 0.03) < 0.245)) * 1.0)), 760, res=0.016)
    tower(f, 'head', [[0, 0.03, 0, 0.275], [0.002, 0.09, 0, 0.283], [0.006, 0.15, 0, 0.28]], ['#2ee6d0'] * 2, 14, top, R, close=False)
    f.soft('head', join(0.02, ell(top + R @ A([0.12, 0.05, 0.36]), [0.13, 0.045, 0.09], R), ell(top + R @ A([-0.1, 0.05, 0.37]), [0.12, 0.05, 0.08], R)), SNOW, 90)
    return f


WALL = '#fff6e6'
