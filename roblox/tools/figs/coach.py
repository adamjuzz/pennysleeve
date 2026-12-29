# The coach: all chest and jaw, on two thin legs in shorts. Shouts through a megaphone as big as his head.
from figs._figs_b import *

SKIN, RED, WHITE, ORANGE = '#2fd0b4', '#ee2f3f', '#fff6e4', '#ff9a1f'


def make():
    f = Fig('coach', 5240, seed=6)
    f.bones(hip=0.8, knee=0.43, legx=0.13, chest=1.36, neck=(1.46, 0.2), armx=0.46, elbow=(1.0, 1.0), armz=0.09)
    trunk = loft([[0.74, 0, 0.16, 0.14], [0.86, 0, 0.17, 0.15], [1.0, 0.02, 0.22, 0.19], [1.2, 0.06, 0.36, 0.25], [1.38, 0.06, 0.39, 0.24], [1.5, 0.03, 0.22, 0.16]], box=2.6)
    trunk = join(0.06, trunk, *[ell([g * 0.17, 1.25, 0.22], [0.18, 0.14, 0.12]) for g in (1, -1)])
    jacket = grow(trunk, 0.024)
    open_ = lambda p: np.maximum(np.abs(p[:, 0]) - 0.02 - np.clip((p[:, 1] - 0.98) * 0.36, 0, 1), 0.1 - p[:, 2])
    h = rip(2.6, 1.2, 0.45, 0.14, 3)
    chest = ribs(trunk, 1.0, 1.36)
    cloth = pit(torn(jacket, 0.78, 0.07, 6, 2), h, chest)
    f.soft('body', lambda p: np.maximum(smax(cloth(p), -open_(p), 0.012), -trunk(p) - 0.012), paint(RED, (rgb(RED) * 0.72, blots(3, 8)), (rgb(RED) * 0.4, inside(h, 0.03)), (rgb(RED) * 0.65, low(0.8, 0.95))), 640, under=0.82)
    f.soft('body', chest, paint(WHITE, ('#7a3556', lambda V: 0.9 * (V[:, 2] < -0.02) * (1 - step(0.3, 0.75, chest.bone(V)))), ('#cfd9e6', blots(2, 14))), 330)
    f.soft('body', sash(jacket, [0, 1, 0], 0.83, 0.04, 0.012), WHITE, 90)
    f.soft('body', lambda p: np.maximum(sash(jacket, [0.0, 1, 0.12], 1.27, 0.045, 0.012)(p), -open_(p) - 0.01), WHITE, 130)
    for g in (1, -1):  # the collar
        f.soft('body', slab([g * 0.13, 1.5, 0.16], [0.12, 0.07, 0.035], [0.05, 0.03], 0.015, spin(-0.6, g * 0.7, g * 0.5)), WHITE, 50, res=0.014)
    # a whistle on a cord
    s = lambda x, y: surface(jacket, [x, y, 0.2], 0.02)
    f.rod('body', [[*s(0.13, 1.45), 0.013], [*s(0.07, 1.25), 0.013], [*s(0.02, 1.1), 0.013]], '#2a3f9a', 4)
    f.rod('body', [[*s(-0.12, 1.45), 0.013], [*s(-0.05, 1.25), 0.013], [*s(0.0, 1.1), 0.013]], '#2a3f9a', 4)
    w = A(s(0.01, 1.05)) + [0, 0, 0.03]
    turned(f, 'body', w - [0.045, 0, 0], aim([1, 0, 0]), [[0, 0], [0.066, 0.005], [0.066, 0.085], [0, 0.09]], '#ffd92e')
    f.box('body', w + [0, 0.045, 0.065], [0.075, 0.05, 0.12], '#ffd92e')
    # legs: shorts, bare knees, long socks, enormous shoes
    f.soft('body', loft([[0.62, 0, 0.12, 0.12], [0.7, 0, 0.215, 0.175], [0.84, 0, 0.19, 0.165]]), RED, 100)
    for k, g in KIDS:
        f.leg(k, (0.1, 0.07, 0.05), 'boot', 1.18, SKIN, None, shoe=WHITE, sole=ORANGE)
        x = f.at('leg' + k)[0]
        f.soft('leg' + k, torn(cone([x + g * 0.01, 0.8, 0], [x + g * 0.035, 0.5, 0], 0.13, 0.155), 0.52, 0.03, 5, g + 2, (x, 0)), paint(RED, (rgb(RED) * 0.7, blots(1, 12))), 150, tag='limb', under=0.56)
        f.soft('leg' + k, sash(cone([x + g * 0.01, 0.8, 0], [x + g * 0.035, 0.5, 0], 0.13, 0.155), [0, 1, 0], 0.575, 0.024, 0.014), WHITE, 60, tag='limb')
        turned(f, 'shin' + k, [x, 0, -0.005], ZERO, [[0.08, 0.2], [0.096, 0.35], [0.104, 0.355], [0.104, 0.4], [0.07, 0.405]], paint(WHITE, (RED, lambda V: (V[:, 1] > 0.352).astype(float))), 0.8)
        f.arm(k, (0.145, 0.105, 0.075), wrist=0.7, hand=0.155, skin=SKIN, sleeve=RED, to=1.15, flare=1.45, fist=True, muscle=1.35, rag=0.05)
    f.ring('foreL', [f.at('foreL')[0], 0.72, 0.09], 0.082, 0.026, '#ffd92e')
    # the megaphone: along the arm, so that it points ahead when the arm comes up
    hx, hy, hz = f.hold('R', 0.7, 0.155)
    m, R = A([hx - 0.05, hy + 0.12, hz + 0.15]), aim([-0.1, -1, 0.06])
    f.rod('foreR', [[hx, hy, hz - 0.1, 0.03], [hx, hy - 0.01, hz + 0.16, 0.03]], '#2a3f9a')
    turned(f, 'foreR', m, R, [[0, -0.06], [0.07, -0.05], [0.08, 0.0]], '#2a3f9a')
    turned(f, 'foreR', m, R, [[0.075, 0.0], [0.1, 0.16], [0.15, 0.3], [0.25, 0.46]], WHITE)
    turned(f, 'foreR', m, R, [[0.25, 0.44], [0.285, 0.47], [0.27, 0.5], [0.23, 0.495]], RED)
    turned(f, 'foreR', m, R, [[0.24, 0.49], [0.14, 0.33], [0.06, 0.2], [0, 0.2]], paint('#ffb52e', ('#6a2438', near(m + R @ A([0, 0.2, 0]), 0.2, 0.8))))
    C, h = [0, 1.68, 0.36], 0.3
    face, U = f.head(C, h, SKIN, wide=0.9, top=0.76, jaw=(0.92, 0.82), jawy=-0.5, jawh=0.56, out=0.36, chin=1.7, brow=1.7, cheek=0.8, gaunt=0.2, mouth=(-0.66, 0.62, 0.32), curl=-0.14, nose='stub', teeth='pegs', tooth_=1.3, ears=0.85, eye='#fff04a', pupil='#e0354a',
                     eyes=[[-0.34, 0.1, 0.84, 0.23], [0.34, 0.1, 0.84, 0.25]])
    f.soft('head', cone([0, 1.36, 0.12], U(0, -0.35, -0.1), 0.13, 0.13), skinned(rgb(SKIN) * 0.8), 70)
    for g in (1, -1):  # a moustache you could hang a coat on
        f.rod('head', [[*U(g * 0.05, -0.2, 1.16), h * 0.13], [*U(g * 0.42, -0.26, 1.14), h * 0.15], [*U(g * 0.82, -0.24, 0.9), h * 0.1], [*U(g * 1.08, 0.06, 0.82), h * 0.015]], ORANGE, 6)
        f.rod('head', [[*U(g * 0.12, 0.27, 1.08), h * 0.07], [*U(g * 0.45, 0.46, 1.02), h * 0.09], [*U(g * 0.8, 0.62, 0.68), h * 0.03]], ORANGE, 5)
    dome = ell(U(0, 0.36, -0.08), [h * 1.0, h * 0.72, h * 1.04])
    cap = lambda p: smax(dome(p), U(0, 0.46, 0)[1] - p[:, 1] + 0.12 * (p[:, 2] - C[2]), 0.01)
    f.soft('head', cap, paint('#2f55d8', (WHITE, lambda V: 1.0 * (np.linalg.norm((V - U(0, 0.95, 0.62)) * [1, 1, 0.6], axis=1) < h * 0.3))), 240)
    peak = placed(lambda p: smax(smax(np.hypot(p[:, 0] / 1.05, p[:, 2]) - h * 0.92, np.abs(p[:, 1] - 0.9 * p[:, 0] ** 2 * -1) - 0.018, 0.012), -p[:, 2] + h * 0.1, 0.01), U(0, 0.66, 0.45), spin(-0.5, 0, 0))
    f.soft('head', peak, '#ffc92e', 110, res=0.014)
    return f
