# The tourist: a belly like a barrel that pushes his flowery shirt open, a camera on it, thin legs, a straw hat.
from figs._a import *

SKIN, SHIRT, SHORTS = '#f4e53e', '#f2486e', '#25a7b8'


def make():
    f = Fig('walker2', 5000, seed=2)
    f.bones(hip=0.62, knee=0.34, legx=0.2, chest=1.24, neck=(1.36, 0.16), armx=0.45, elbow=(0.94, 0.9), armz=0.02)
    trunk = loft([[0.52, 0.02, 0.2, 0.17], [0.64, 0.06, 0.36, 0.31], [0.84, 0.12, 0.45, 0.43], [1.04, 0.07, 0.39, 0.35], [1.24, 0.0, 0.31, 0.21], [1.4, 0.04, 0.16, 0.14]], box=2.2)
    navel = [0, 0.8, 0.56]
    belly = cut(trunk, ell(navel, [0.035, 0.05, 0.05]), 0.02)
    f.soft('body', belly, paint(skinned(SKIN, 4), (np.clip(rgb(SKIN) * 1.2 + 25, 0, 255), near([0, 0.86, 0.5], 0.4, 0.9)), (rgb(SKIN) * 0.4, near(navel, 0.07))), 480)
    shirt = folds(grow(trunk, 0.045), 0.024, 9, 3, 0.8, 1.2)
    gape = lambda p: np.minimum((1.13 - p[:, 1]) * 0.62 - np.abs(p[:, 0]) + 0.02 * zig(p[:, 1] * 50), p[:, 2])  # one button holds, the rest have shot off
    whole = torn(shirt, 0.66, 0.13, 7, 2)
    cloth = lambda p: np.maximum(smax(whole(p), gape(p), 0.012), -trunk(p) - 0.01)
    f.soft('body', cloth, paint(SHIRT, (rgb(SHIRT) * 0.72, blots(3, 8)), (rgb(SHIRT) * 0.6, low(0.68, 0.88))), 720, under=0.76)
    for a, y, r, c in ((0.95, 0.98, 0.125, '#fff2c4'), (-0.98, 0.93, 0.13, '#fff2c4'), (2.35, 0.92, 0.12, '#fff2c4'), (-2.5, 0.88, 0.11, '#ffc22e'), (3.1, 1.13, 0.115, '#fff2c4')):
        patch(f, 'body', shirt, flower(a, y, r, 5, a, 0.36, (0, 0.06), 0.4), paint(c, ('#ff9a1f', lambda V, a=a, y=y: 1 - step(0.03, 0.05, np.hypot((np.arctan2(V[:, 0], V[:, 2] - 0.06) - a + math.pi) % (2 * math.pi) * 0.4 - math.pi * 0.4, V[:, 1] - y)))), 95, 0.022)
    f.soft('body', loft([[0.46, 0, 0.16, 0.14], [0.55, 0.02, 0.29, 0.23], [0.68, 0.05, 0.36, 0.31]]), SHORTS, 130)
    # the camera rests on the belly
    c = A([0.05, 1.0, 0.485])
    f.box('body', c, [0.25, 0.16, 0.11], '#3a3550', rx=-0.35, rz=-0.12)
    f.wheel('body', c + [0, 0.02, 0.04], [[0.07, 0], [0.07, 0.07], [0.058, 0.085], [0.05, 0.07]], '#f4efe2', rx=math.pi / 2 - 0.35)
    f.ball('body', c + [0.0, 0.04, 0.1], 0.052, '#46d9ff', (1, 1, 0.6))
    f.box('body', c + [0.02, 0.1, -0.01], [0.09, 0.05, 0.07], '#ffc22e', rx=-0.35, rz=-0.12)
    for g in (1, -1):
        f.rod('body', [[c[0] + g * 0.11, c[1] + 0.05, c[2] - 0.02, 0.016], [*surface(shirt, [g * 0.17, 1.2, 0.2], 0.012), 0.016], [g * 0.15, 1.42, 0.06, 0.016]], '#ffc22e', 4)
        f.soft('body', slab([g * 0.13, 1.37, 0.17], [0.1, 0.055, 0.028], [0.04, 0.02], 0.012, spin(-0.6, g * 0.5, g * 0.6)), '#ff86a0', 50, res=0.012)
        k = 'L' if g > 0 else 'R'
        f.leg(k, (0.125, 0.082, 0.06), 'claw', 0.98, SKIN, None)
        shorts(f, k, 0.15, 0.42, SHORTS, 0.05)
        x = f.at('shin' + k)[0]
        cuff(f, 'shin' + k, 0.2, 0.09, 0.1, '#fff6e4', '#f2486e')  # socks in sandals
        f.soft('shin' + k, path([[x - 0.11, 0.06, 0.08, 0.034], [x + g * 0.02, 0.165, 0.12, 0.034], [x + 0.13, 0.06, 0.08, 0.034]]), '#a5552b', 60, res=0.014, tag='limb').turn = lambda m, x=x, g=g: B.yawed(m, x, 0, g * 0.24)
    f.arm('L', (0.125, 0.085, 0.062), wrist=0.62, hand=0.15, skin=SKIN, sleeve=SHIRT, to=0.99, flare=1.4)
    f.arm('R', (0.125, 0.085, 0.062), wrist=0.56, hand=0.16, skin=SKIN, sleeve=SHIRT, to=0.97, flare=1.4, bone=True)
    # a wide, dumb, sunburnt face
    C, h = [0, 1.54, 0.3], 0.32
    face, U = f.head(C, h, SKIN, wide=1.04, top=0.78, jaw=(0.84, 0.66), mouth=(-0.5, 0.62, 0.2), curl=0.16, nose='stub', teeth='pegs', gaunt=0.2, chin=1.3, ears=0.9,
                     eyes=[[-0.42, 0.06, 0.78, 0.27], [0.4, 0.06, 0.8, 0.2]], tint=[('#f0704a', lambda V: 0.8 * (1 - step(0.1, 0.42, np.abs(((V - A(C)) / 0.32) @ A([0, 1, 0]) + 0.08) + 0.35 * np.abs((V[:, 0]) / 0.32))) * step(0.6, 0.9, (V[:, 2] - 0.3) / 0.32))])
    at = U(0, 0.55, -0.2)
    crown = turned(plane(join(0.03, loft([[at[1] - 0.03, at[2], 0.25, 0.27], [at[1] + 0.1, at[2], 0.225, 0.24], [at[1] + 0.22, at[2], 0.17, 0.19]], box=2.4)), [0, 1, 0], 9), at, -0.32, 0, 0.1)
    crown = cut(crown, ell(U(0.02, 1.32, -0.4), [0.06, 0.09, 0.17]), 0.03)
    def brim_(p):
        q = p - at
        r, a = np.hypot(q[:, 0], q[:, 2] * 0.94), np.arctan2(q[:, 0], q[:, 2])
        edge = 0.4 + 0.022 * zig(a * 9) - 0.13 * np.maximum(0, 1 - np.abs((a - 1.0) / 0.3))  # a bite out of the brim
        return smax(r - edge, np.abs(q[:, 1] - 0.05 * np.cos(a * 2) * (r / 0.35) ** 2) - 0.02, 0.01) * 0.8
    brim = turned(brim_, at, -0.32, 0, 0.1)
    radius = lambda V: np.hypot((V - at)[:, 0], (V - at)[:, 2])
    straw = lambda V: 0.6 * (np.sin(np.arctan2((V - at)[:, 0], (V - at)[:, 2]) * 14) > 0.2) * step(0.27, 0.3, radius(V))
    f.soft('head', join(0.012, crown, brim), paint('#fff0c0', ('#e0a24a', straw)), 420, res=0.014)
    f.soft('head', turned(layer(loft([[at[1] - 0.03, at[2], 0.25, 0.27], [at[1] + 0.1, at[2], 0.225, 0.24], [at[1] + 0.22, at[2], 0.17, 0.19]], box=2.4), 0.03, at[1] + 0.03, at[1] + 0.1), at, -0.32, 0, 0.1), SHORTS, 130, res=0.014)
    return f
