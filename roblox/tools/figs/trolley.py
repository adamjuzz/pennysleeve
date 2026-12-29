# The racer: a colander for a helmet, goggles, a scarf that flies behind, and a shopping trolley with a face of its own.
from figure import *

SKIN, HOOD, TIN, SCARF, PANTS = '#7ad3f7', '#8b3fe0', '#cdd7ee', '#ff8a26', '#e8459a'


def make():
    f = Fig('trolley', 5250, seed=6)
    f.bones(hip=0.7, knee=0.37, legx=0.16, chest=1.25, neck=(1.33, 0.22), armx=0.36, elbow=0.95, armz=0.12)
    f.joint('cart', None, [0, 0.24, 1.0])
    f.joint('tail', 'body', [0, 1.31, -0.1])
    # the body: a wedge, small hips and wide shoulders
    trunk = join(0.08, loft([[0.6, 0, 0.16, 0.13], [0.72, 0, 0.2, 0.155], [0.92, 0.01, 0.2, 0.15], [1.12, 0.03, 0.3, 0.2], [1.27, 0.05, 0.32, 0.2], [1.38, 0.09, 0.16, 0.14]], box=2.5), ell([0, 1.2, -0.09], [0.26, 0.2, 0.16]))
    chest = ribs(trunk, 0.84, 1.15, 0.085, 0.03)
    hoodie = folds(grow(trunk, 0.022), 0.024, 7, 2, 0.7, 1.1)
    holes = [rip(0.35, 0.99, 0.55, 0.14, 1), rip(-2.6, 1.0, 0.5, 0.14, 2)]
    cloth = torn(hoodie, 0.64, 0.13, 6, 2)
    for q in holes:
        cloth = pit(cloth, q, chest)
    f.soft('body', cloth, paint(HOOD, (rgb(HOOD) * 0.65, blots(3, 9)), (rgb(HOOD) * 0.6, low(0.66, 0.85)), ('#ffd23c', lambda V: step(0.25, 0.27, np.abs(V[:, 0])) * step(1.0, 1.05, V[:, 1])), *[(rgb(HOOD) * 0.4, inside(q, 0.03)) for q in holes]), 620, under=0.75)
    f.soft('body', chest, paint('#33206a', (BONE, lambda V: step(0.35, 0.8, chest.bone(V)))), 260)
    f.soft('body', loft([[0.55, 0, 0.14, 0.11], [0.64, 0, 0.2, 0.15], [0.76, 0, 0.2, 0.155]]), PANTS, 100)
    ring = lambda p: ell([0, 1.35, 0.1], [0.23, 0.095, 0.2])(p) - 0.022 * crease(np.arctan2(p[:, 0], p[:, 2]) * 9 + p[:, 1] * 35)
    f.soft('body', ring, paint(SCARF, ('#ffe04a', lambda V: bands(0, 0.6)(np.arctan2(V[:, 0], V[:, 2])[:, None] * [[0, 1, 0]]))), 170)
    for g, L in ((1, 0.78), (-1, 0.56)):  # both ends fly
        y = lambda p, g=g: 1.31 + g * 0.045 + 0.05 * np.sin(p[:, 2] * 9 + g) - 0.05 * p[:, 2] * -1
        end = lambda p, g=g, L=L, y=y: smax(smax(np.abs(p[:, 0] - g * (0.045 - 0.13 * p[:, 2])) - 0.06 + 0.07 * p[:, 2], np.abs(p[:, 1] - y(p)) - 0.02, 0.012), np.maximum(p[:, 2] + 0.06, -(p[:, 2] + L + 0.05 * zig(p[:, 0] * 70))), 0.008)
        f.soft('tail', end, paint(SCARF, ('#ffe04a', bands(0.0, 0.12, 0, 2))), 200, res=0.018)
    # legs: short trousers, one sock, big sneakers
    for k, g in KIDS:
        f.leg(k, (0.125, 0.09, 0.06), 'boot' if g > 0 else 'claw', 1.15 if g > 0 else 1.0, SKIN, PANTS, to=0.32 if g > 0 else 0.24, shoe='#ffd23c', sole='#ffffff', wide=0.045, rag=0.07, hole=g < 0)
        # arms: long, and the fists close around the bar, which lies crosswise
        f.arm(k, (0.115, 0.082, 0.062), wrist=0.66, hand=0.14, skin=SKIN, sleeve=HOOD, to=1.02, claws=0, muscle=0.9)
        f.S = [q for q in f.S if not (q.joint == 'fore' + k and getattr(q, 'want', 0) == 560)]
        x, z, y = f.at('fore' + k)[0], 0.12, 0.54
        fore = join(0.03, cone([x, 0.95, z], [x, 0.66, z], 0.075, 0.06), ell([x + g * 0.01, 0.86, z], [0.085, 0.11, 0.09]))
        fing = [path([[x + t * 0.055, y + 0.05, z - 0.07, 0.034], [x + t * 0.06, y - 0.05, z - 0.055, 0.037], [x + t * 0.06, y - 0.07, z + 0.03, 0.035], [x + t * 0.055, y - 0.01, z + 0.075, 0.03]]) for t in (-1.05, 0, 1.05)]
        fist = join(0.03, fore, slab([x, y + 0.06, z - 0.01], [0.075, 0.06, 0.06], [0.095, 0.07], 0.03), join(0.006, *fing), path([[x - g * 0.06, y + 0.08, z + 0.03, 0.035], [x - g * 0.07, y + 0.02, z + 0.08, 0.034], [x - g * 0.03, y - 0.02, z + 0.1, 0.026]]))
        f.soft('fore' + k, fist, paint(skinned(SKIN, 4), (SCARF, lambda V: step(0.56, 0.58, V[:, 1]) * (1 - step(0.68, 0.7, V[:, 1])))), 420, tag='limb', res=0.014)
    # the head
    C, h = [0, 1.5, 0.36], 0.31
    face, U = f.head(C, h, SKIN, wide=0.95, top=0.76, jaw=(0.76, 0.5), jawh=0.48, chin=1.2, brow=0.0, cheek=1.2, gaunt=0.6, mouth=(-0.5, 0.66, 0.26), curl=0.22, slant=0.1, nose='stub', teeth='wild', tooth_=1.1, ears=1.2, earup=0.3,
                     eyes=[[-0.4, 0.12, 0.78, 0.27], [0.4, 0.12, 0.78, 0.23]], eye='#f6ff5a')
    for g, r in ((-1, 0.33), (1, 0.29)):
        f.ring('head', U(g * 0.41, 0.12, 0.95), h * (r + 0.03), h * 0.085, SCARF, rx=math.pi / 2, ry=g * 0.25)
        f.rod('head', [[*U(g * 0.75, 0.14, 0.8), 0.026], [*U(g * 1.02, 0.16, 0.1), 0.026]], '#4a2a6a', 4)
    # the colander, knocked askew
    R = spin(-0.28, 0, 0.16)
    P = lambda x, y, z: U(0.05, 0.5, -0.12) + R @ (h * A([x, y, z], float))
    f.wheel('head', P(0, 0, 0), [[h * 1.18, 0.0], [h * 1.2, h * 0.08], [h * 1.04, h * 0.1], [h * 1.0, h * 0.4], [h * 0.8, h * 0.74], [h * 0.45, h * 0.95], [0.0, h * 1.0]], paint(TIN, ('#e09a5a', blots(5, 12)), ('#8f9ccc', blots(2, 15, 0.6))), rx=-0.28, rz=0.16)
    for g in (1, -1):
        f.rod('head', [[*P(g * 1.1, 0.06, 0.28), 0.018], [*P(g * 1.5, 0.12, 0.2), 0.02], [*P(g * 1.5, 0.12, -0.2), 0.02], [*P(g * 1.1, 0.06, -0.28), 0.018]], '#ff4d5e', 5)
    for a, e in [(t * math.pi / 4 + 0.2, 0.45) for t in range(8)] + [(t * math.pi / 2.5, 0.95) for t in range(5)]:
        d = unit(A([math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)]))
        f.hard('head', lambda D, d=d: disc(P(0, 0.05, 0), h * 1.0, R @ d, 0.1, 0.6, 1.0, 8), '#2f2a5a')
    f.box('head', P(0, 1.0, 0), [0.09, 0.05, 0.09], '#ff4d5e', rx=-0.28, rz=0.16)
    cart(f)
    return f


def prism(a, b, r, n=4):
    d = unit(b - a)
    u = unit(np.cross(d, [0.0, 1.0, 0.0] if abs(d[1]) < 0.9 else [1.0, 0.0, 0.0]))
    v = np.cross(d, u)
    t = np.arange(n) / n * 2 * math.pi + math.pi / 4
    o = np.cos(t)[:, None] * u + np.sin(t)[:, None] * v
    T = [q for i in range(n) for j in [(i + 1) % n] for q in ((i, j, i + n), (j, j + n, i + n))]
    return np.concatenate([a + o * r * 1.25, b + o * r * 1.25]), np.concatenate([o, o]), A(T)


def cart(f):
    def wire(*p, r=0.013, c=TIN):  # square wire, without ends
        for a, b in zip(p, p[1:]):
            f.hard('cart', lambda D, a=A(a, float), b=A(b, float): prism(a, b, r), c)
    # the bar is where Animate.luau brings the hands
    by, bz = 0.79, 0.86
    f.rod('cart', [[-0.47, by, bz, 0.032], [0.47, by, bz, 0.032]], '#ff3f56', 7)
    top, low_ = 0.8, 0.42
    corner = lambda x, z, y: A([x * (0.33 + 0.1 * (y - low_) / (top - low_)), y, z + (0.12 * (y - low_) / (top - low_) if z > 1.2 else 0)])
    zb, zf = 0.98, 1.5
    for y, r in ((top, 0.021), (0.61, 0.012), (low_, 0.018)):
        a, b, c, d = corner(-1, zb, y), corner(-1, zf, y), corner(1, zf, y), corner(1, zb, y)
        for p, q in ((a, b), (b, c), (c, d), (d, a)):
            wire(p, q, r=r)
    for g in (1, -1):
        for t in (0, 0.25, 0.5, 0.75, 1):
            wire(*[corner(g, zb, y) * (1 - t) + corner(g, zf, y) * t for y in (low_, top)], r=0.017 if t in (0, 1) else 0.012)
        wire([g * 0.4, by, bz], [g * 0.42, top, zb], [g * 0.33, low_, zb], [g * 0.33, 0.2, 1.02], [g * 0.34, 0.18, 1.52], r=0.022, c='#8f9ccc')
        for z in (0.98, 1.54):
            f.wheel('cart', [g * 0.36, 0.085, z], [[0.0, -0.03], [0.085, -0.03], [0.085, 0.03], [0.0, 0.03]], paint('#3a2f5a', (TIN, near([g * 0.36, 0.085, z], 0.05))), rz=math.pi / 2)
            wire([g * 0.35, 0.2, z], [g * 0.36, 0.085, z], r=0.02, c='#ff3f56')
    f.box('cart', [0, low_ + 0.01, 1.25], [0.66, 0.03, 0.54], '#6a5aa8')
    # a board in front, with teeth
    F = lambda x, y, z=0.0: A([x, y, 1.585 + (y - 0.42) * 0.3 + z])
    f.box('cart', F(0, 0.56), [0.74, 0.34, 0.035], '#ffd23c', rx=0.29)
    f.box('cart', F(0, 0.475, 0.02), [0.56, 0.14, 0.02], '#4a1030', rx=0.29)
    for i in range(6):
        x = -0.23 + i * 0.092
        up = i % 2
        f.spike('cart', F(x, 0.405 if up else 0.55, 0.035), F(x, 0.51 if up else 0.43, 0.045), 0.045, '#ffffff')
    for g in (1, -1):
        f.wheel('cart', F(g * 0.2, 0.655, 0.01), [[0.0, 0.0], [0.095, 0.0], [0.095, 0.05], [0.07, 0.065], [0.0, 0.07]], paint('#ff3f56', ('#fffbd0', near(F(g * 0.2, 0.655, 0.08), 0.085, 0.2))), rx=math.pi / 2 - 0.29)
    # what he found on the way
    f.wheel('cart', [-0.16, 0.45, 1.2], [[0.16, 0.0], [0.13, 0.05], [0.098, 0.24], [0.096, 0.25], [0.077, 0.39], [0.074, 0.4], [0.045, 0.62], [0.0, 0.65]], paint('#ff7a1f', ('#ffffff', lambda V: step(0.69, 0.7, V[:, 1]) * (1 - step(0.842, 0.852, V[:, 1])))), rz=0.12, rx=-0.1)
    cactus = join(0.02, cone([0.17, 0.5, 1.3], [0.18, 0.98, 1.3], 0.1, 0.08), path([[0.18, 0.72, 1.3, 0.05], [0.33, 0.74, 1.3, 0.052], [0.34, 0.9, 1.3, 0.045]]))
    f.soft('cart', lambda p: cactus(p) + 0.012 * np.sin(np.arctan2(p[:, 0] - 0.175, p[:, 2] - 1.3) * 7), paint('#35c46a', ('#1f8a5a', blots(2, 20))), 190, res=0.016)
    f.ball('cart', [0.18, 1.07, 1.3], 0.05, '#ff6fb0', (1.2, 0.8, 1.2))
    f.box('cart', [0.12, 0.62, 1.08], [0.3, 0.3, 0.12], '#3f8fe0', ry=0.2, rz=-0.25)
