# The marathon man: all legs and neck, a flame-red crest of hair, a sweatband with flying ends, a torn start sheet, shoes like boats.
from figs._a import *

SKIN, VEST, SHORTS = '#40e8b6', '#ff3d5e', '#ffd02e'


def make():
    f = Fig('runner', 5000, seed=7)
    f.bones(hip=0.79, knee=0.42, legx=0.12, chest=1.33, neck=(1.43, 0.3), armx=0.27, elbow=(0.99, 0.97), armz=0.17)
    trunk = loft([[0.66, 0, 0.13, 0.11], [0.8, 0.0, 0.165, 0.125], [0.98, 0.04, 0.145, 0.11], [1.18, 0.12, 0.215, 0.155], [1.34, 0.18, 0.225, 0.145], [1.45, 0.23, 0.11, 0.1]], box=2.5)
    trunk = join(0.06, trunk, *[cone([g * 0.08, 1.38, 0.2], [g * 0.26, 1.34, 0.17], 0.07, 0.075) for g in (1, -1)])
    chest = ribs(trunk, 0.92, 1.3, gap=0.08)
    neckline = ell([0, 1.44, 0.34], [0.12, 0.14, 0.2])
    vest = torn(grow(trunk, 0.024), 0.84, 0.13, 6, 2)
    sides_ = lambda p: np.maximum(np.hypot((p[:, 1] - 1.32) / 0.17, (p[:, 2] - 0.17) / 0.1) * 0.1 - 0.1, 0.15 - np.abs(p[:, 0]))
    hole = rip(-0.95, 1.06, 0.6, 0.11, 2, (0, 0.06))
    cloth = lambda p: np.maximum(smax(smax(pit(vest, hole, chest)(p), -sides_(p), 0.01), -neckline(p), 0.01), -chest(p) - 0.012)
    f.soft('body', cloth, paint(VEST, (rgb(VEST) * 0.7, blots(3, 11)), (rgb(VEST) * 0.62, low(0.86, 1.0)), ('#7a1d3c', inside(hole, 0.03))), 520, under=0.9)
    f.soft('body', chest, paint(skinned(SKIN, 3), (mix(BONE, SKIN, 0.25), lambda V: step(0.35, 0.8, chest.bone(V)))), 420)
    # the start sheet, torn, held by two pins; a flash instead of a number
    a = A(surface(vest, [0.035, 1.11, 0.4], 0.02))
    R = spin(0.42, 0.12, -0.12)
    f.soft('body', turned(lambda p: slab(a, [0.125, 0.1, 0.012], None, 0.008)(p), a, 0.42, 0.12, -0.12), '#ffffff', 40, res=0.012)
    flash = A([[0.03, 0.085, 0.016], [-0.045, -0.005, 0.016], [0.005, 0.0, 0.016], [-0.02, -0.085, 0.016], [0.055, 0.02, 0.016], [0.008, 0.018, 0.016]]) @ R.T + a
    f.hard('body', lambda D: (flash, np.tile(R @ A([0, 0, 1.0]), (6, 1)), A([[0, 1, 5], [1, 2, 5], [2, 3, 4], [5, 2, 4], [0, 5, 4]])), '#2f6df0')
    f.soft('body', loft([[0.62, 0, 0.12, 0.1], [0.72, 0, 0.17, 0.13], [0.86, 0.01, 0.175, 0.135]]), SHORTS, 90)
    f.soft('body', path([[0, 1.36, 0.2, 0.085], [0, 1.46, 0.31, 0.072], [0, 1.54, 0.42, 0.08]]), skinned(rgb(SKIN) * 0.88), 110)
    for k, g in KIDS:
        f.leg(k, (0.1, 0.068, 0.047), 'boot', 1.18, SKIN, None, shoe='#ffffff', sole='#ff7a1f', muscle=1.25, toes=0.1)
        shorts(f, k, 0.115, 0.56, SHORTS, 0.045, None, 0.04)
        cuff(f, 'shin' + k, 0.245, 0.072, 0.1, '#ffffff', VEST)
    f.arm('L', (0.082, 0.058, 0.046), wrist=0.62, hand=0.13, skin=SKIN, muscle=0.8)
    f.arm('R', (0.082, 0.058, 0.046), wrist=0.62, hand=0.13, skin=SKIN, muscle=0.8, bone=True)
    cuff(f, 'foreL', 0.68, 0.075, 0.1, '#ffd02e', VEST)
    C, h = [0, 1.63, 0.47], 0.29
    face, U = f.head(C, h, SKIN, wide=0.8, top=0.82, jaw=(0.6, 0.38), jawh=0.52, mouth=(-0.5, 0.48, 0.22), curl=-0.05, nose='hook', teeth='wild', ears=1.0, brow=0.9, chin=1.5,
                     eyes=[[-0.37, 0.08, 0.8, 0.25], [0.37, 0.08, 0.8, 0.29]], pupil='#7a1dc3')
    ring = turned(layer(ell(U(0, 0.1, -0.06), [h * 0.83, h * 0.88, h * 1.0]), 0.032, U(0, 0.38, 0)[1], U(0, 0.68, 0)[1]), U(0, 0.5, 0), -0.22)
    f.soft('head', ring, '#ffffff', 170, res=0.014)
    for x, y, z, L in ((0.05, 0.42, -0.95, 0.34), (-0.12, 0.36, -0.95, 0.27)):  # the ends of the band fly behind him
        p = U(x, y, z)
        f.rod('head', [[*p, 0.035], [*(p + [x * 0.5, 0.02, -L * 0.5]), 0.045], [*(p + [x * 1.2, -0.06, -L]), 0.03]], '#ffffff', 4)
    for i, (y, z, L) in enumerate(((0.72, 0.55, 0.2), (0.86, 0.25, 0.27), (0.9, -0.1, 0.33), (0.78, -0.45, 0.34), (0.5, -0.75, 0.3))):  # a crest like a flame
        p = U(0, y, z)
        d = unit(A([0.0, 1.0 - i * 0.16, -0.55 - i * 0.2]))
        f.spike('head', p - d * 0.03, p + d * L, 0.085, '#ff5a1f' if i % 2 else '#ff8a24', bend=(0, 0.03, 0.02), sides=6)
    return f
