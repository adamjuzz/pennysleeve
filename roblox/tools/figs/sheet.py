# The one under the bedsheet. A real ghost shape: a drop with a bent tip, black holes for eyes, long sleeves of cloth that hang from the arms,
# and under the hem two red shoes that give it away.
from figure import *

SHEET, STRIPE, SHADE, SKIN, SHOE, NIGHT = '#fcfbff', '#59b4ff', '#9db4f6', '#a5ea3c', '#ff3f56', '#1d1238'


def make():
    f = Fig('sheet', 5200, seed=4)
    f.bones(hip=0.6, knee=0.32, legx=0.15, chest=1.15, neck=(1.22, 0.12), armx=0.34, elbow=0.86, armz=0.12)
    turn = lambda p: np.arctan2(p[:, 0], p[:, 2])
    wave = lambda p: 0.5 + 0.5 * np.cos(turn(p) * 7 + 0.7 * np.sin(p[:, 1] * 5))  # 1 on a ridge
    bell = loft([[0.05, -0.03, 0.56, 0.54], [0.3, -0.03, 0.47, 0.44], [0.6, -0.01, 0.35, 0.31], [0.9, 0.0, 0.3, 0.24], [1.14, 0.02, 0.32, 0.23], [1.3, 0.04, 0.2, 0.17]])
    body = lambda p: bell(p) + 0.075 * (0.6 - wave(p)) * (1 - step(0.25, 0.95, p[:, 1]))
    hem = lambda p: 0.31 - 0.1 * wave(p) - 0.15 * step(0.0, 0.35, -p[:, 2])
    cloth = lambda p: smax(body(p), (hem(p) - p[:, 1]) * 0.7, 0.01)
    lift = lambda V: V[:, 1] - hem(V)
    f.soft('body', cloth, paint(SHEET, (SHADE, lambda V: 0.8 * (1 - step(0.1, 0.55, wave(V))) * (1 - step(0.7, 1.0, V[:, 1]))), (STRIPE, lambda V: step(0.05, 0.08, lift(V)) * (1 - step(0.2, 0.23, lift(V))))), 1150, under=0.6)
    q = surface(cloth, [0.13, 0.66, 0.2], 0.012)  # a heart sewn on
    f.soft('body', join(0.012, *[cone([q[0] + g * 0.045, q[1] + 0.04, q[2] - 0.004], [q[0], q[1] - 0.07, q[2] + 0.02], 0.052, 0.014) for g in (1, -1)]), '#ff5f9e', 80, res=0.012)
    # thin green legs in shoes that are much too big
    for k, g in KIDS:
        f.leg(k, (0.1, 0.075, 0.055), 'boot', 1.25, SKIN, None, shoe=SHOE, sole='#ffffff', toes=0.35)
        f.ring('shin' + k, [f.at('leg' + k)[0], 0.27, 0], 0.075, 0.028, '#ffffff')
    # arms: the cloth hangs behind them, so that it hangs down when they are lifted
    for k, g in KIDS:
        f.arm(k, (0.12, 0.075, 0.055), wrist=0.58, hand=0.16, skin=SKIN, muscle=0.8, claws=1.25)
        f.S = [q for q in f.S if not (q.joint == 'arm' + k)]
        x, z = f.at('arm' + k)[0] + g * 0.02, 0.12
        c1 = join(0.03, cone([x, 1.14, z], [x, 0.82, z], 0.135, 0.12), slab([x, 1.0, z - 0.12], [0.05, 0.18, 0.09], [0.03, 0.2], 0.03))
        f.soft('arm' + k, c1, paint(SHEET, (SHADE, lambda V, z=z: 0.8 * (1 - step(z - 0.3, z - 0.05, V[:, 2])))), 220, tag='limb')
        c2 = join(0.03, cone([x, 0.86, z], [x, 0.6, z], 0.115, 0.125), slab([x, 0.74, z - 0.2], [0.035, 0.2, 0.16], [0.024, 0.22], 0.025))
        rag = lambda p, z=z, g=g: np.maximum(0.63 - 0.045 * zig((p[:, 2] - z) * 36 + g) - p[:, 1], (z - 0.33 - 0.07 * zig(p[:, 1] * 30 + g)) - p[:, 2])
        f.soft('fore' + k, lambda p, c=c2, r=rag: smax(c(p), r(p) * 0.7, 0.008), paint(SHEET, (SHADE, blots(3, 12)), (STRIPE, lambda V, z=z: 1 - step(z - 0.25, z - 0.18, V[:, 2]))), 330, tag='limb', under=0.68)
    # the head is the top of the drop: the cloth falls from it over the shoulders
    C, h = [0, 1.4, 0.24], 0.33
    U = lambda x, y, z: A(C) + h * A([x, y, z], float)
    fold = lambda p: 0.5 + 0.5 * np.cos(np.arctan2(p[:, 0], p[:, 2] - 0.1) * 6)
    fall = lambda p: loft([[0.86, 0.06, 0.52, 0.4], [1.0, 0.07, 0.46, 0.37], [1.18, 0.12, 0.35, 0.34], [1.45, 0.2, 0.29, 0.3]])(p) + 0.05 * (0.5 - fold(p)) * (1 - step(0.95, 1.3, p[:, 1]))
    end = lambda p: 0.99 - 0.1 * fold(p) + 0.1 * step(0.05, 0.3, p[:, 2])
    veil = lambda p: smax(fall(p), (end(p) - p[:, 1]) * 0.7, 0.008)
    drape = lambda q, U: join(h * 0.2, q, veil, path([[*U(0, 0.55, -0.15), h * 0.6], [*U(0.08, 1.0, -0.3), h * 0.32], [*U(0.34, 1.28, -0.62), h * 0.16], [*U(0.5, 1.12, -1.0), h * 0.05]]))
    eyes = [[-0.42, 0.14, 0.74, 0.25], [0.42, 0.14, 0.74, 0.3]]
    def dark(V):  # the holes in the cloth
        q = (V - C) / h
        e = np.min([np.hypot((q[:, 0] - a) / 1.0, (q[:, 1] - b + 0.02) / 1.25) - r * 1.16 for a, b, _, r in eyes], 0)
        m = np.hypot(q[:, 0] / 0.52, (q[:, 1] + 0.58) / 0.42) * 0.42 - 0.4
        return (1 - step(0.0, 0.045, np.minimum(e, m))) * step(0.3, 0.45, q[:, 2])
    white = paint(SHEET, (SHADE, lambda V: 0.8 * (1 - step(0.1, 0.6, fold(V))) * (1 - step(1.0, 1.2, V[:, 1]))), (STRIPE, lambda V: 1 - step(0.05, 0.09, V[:, 1] - end(V))), (SHADE, near(U(0.45, 1.15, -0.9), 0.14)), (NIGHT, dark))
    f.head(C, h, SHEET, wide=0.92, top=0.9, jaw=(0.76, 0.8), jawy=-0.4, chin=0.0, cheek=0, brow=0.75, gaunt=0.0, mouth=(-0.58, 0.46, 0.36), curl=-0.08, nose=None, ears=0, tooth_=1.2, eye='#fff04a', pupil='#ff5a2a',
           teeth=[(-0.55, 0.09, -1, 2.4), (-0.1, 0.075, -1, 1.5), (0.5, 0.09, -1, 2.6), (-0.4, 0.08, 1, 1.8), (0.15, 0.08, 1, 1.5), (0.6, 0.075, 1, 1.9)], eyes=eyes, more=drape, want=1500, tint=[(white, lambda V: np.ones(len(V)))])
    return f
