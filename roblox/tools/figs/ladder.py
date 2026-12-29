# The window cleaner: long legs, a back bent by the ladder, a neck like a vulture. The ladder towers over everybody; a bucket of suds hangs on it.
from figs._figsd import *

SKIN, WHITE, BLUE, RED, WOOD, PANTS = '#1fc9ae', '#fdf8ea', '#2f57d8', '#ff4438', '#f0a03c', '#5b52b8'


def make():
    f = Fig('ladder', 5250, seed=7)
    f.bones(hip=0.92, knee=0.48, legx=0.14, chest=1.46, neck=(1.5, 0.36), armx=(0.37, 0.39), elbow=(1.03, 1.0), armz=0.16)
    f.joint('steps', 'body', [0, 1.14, -0.293])
    trunk = loft([[0.76, 0, 0.13, 0.11], [0.9, -0.01, 0.19, 0.14], [1.08, -0.05, 0.15, 0.12], [1.3, 0.0, 0.24, 0.17], [1.48, 0.1, 0.27, 0.17], [1.6, 0.2, 0.12, 0.11]], box=2.3)
    trunk = join(0.07, trunk, ell([0, 1.42, -0.04], [0.21, 0.19, 0.14]), *[cone([g * 0.12, 1.46, 0.13], [g * 0.35, 1.46, 0.16], 0.09, 0.09) for g in (1, -1)])
    chest = ribs(trunk, 1.02, 1.34, 0.09, 0.03)
    shirt = folds(grow(trunk, 0.022), 0.016, 7, 2, 0.95, 1.4)
    hole = rip(-0.55, 1.2, 0.55, 0.13, 2)
    cloth = pit(below(torn(shirt, 0.86, 0.1, 6, 1), 1.57), hole, chest)
    f.soft('body', cloth, paint(WHITE, (rgb(WHITE) * 0.8, blots(2, 9)), (rgb(BLUE) * 0.4, inside(hole, 0.025))), 520, under=0.92)
    for y in (0.97, 1.14, 1.31, 1.48):  # stripes of their own, so that the edges are sharp
        f.soft('body', lambda p, y=y: np.maximum(np.maximum(smax(cloth(p) - 0.014, np.abs(p[:, 1] - y - 0.02 * np.sin(p[:, 0] * 7)) - 0.045, 0.004), -trunk(p) - 0.004), 0.015 - hole(p)), BLUE, 120, res=0.016)
    f.soft('body', lambda p: np.maximum(chest(p), hole(p) - 0.04), paint('#164f66', (BONE, lambda V: step(0.3, 0.75, chest.bone(V)))), 230)
    f.soft('body', loft([[0.72, 0, 0.12, 0.1], [0.84, 0, 0.19, 0.14], [0.97, -0.02, 0.19, 0.15]]), PANTS, 110)
    f.soft('body', join(0.02, cone([0, 1.5, 0.14], [0, 1.6, 0.42], 0.1, 0.085)), skinned(rgb(SKIN) * 0.85), 90)
    # braces, a belt and a cloth
    for g in (1, -1):
        pts = [[*(A([g * x, y, (surface(shirt, [g * x, y, 0.3], 0.012)[2])])), 0.03] for x, y in ((0.12, 0.92), (0.13, 1.1), (0.15, 1.3), (0.17, 1.46))]
        f.rod('body', pts, RED)
    f.ring('body', [0, 0.9, -0.01], 0.205, 0.036, '#7a3f22', sc=(1, 1, 0.8))
    f.box('body', [0, 0.9, 0.17], [0.12, 0.1, 0.04], '#ffd23c')
    f.soft('body', lambda p: smax(np.abs(p[:, 2] - 0.15 - 0.02 * np.sin(p[:, 0] * 45)) - 0.02, np.maximum(np.abs(p[:, 0] + 0.15) - 0.075, np.maximum(p[:, 1] - 0.9, 0.6 + 0.04 * zig(p[:, 0] * 60) - p[:, 1])), 0.01), '#ffd23c', 100, box=([-0.27, 0.55, 0.08], [-0.03, 0.95, 0.22]), res=0.014)
    # the ladder: wide at the foot, narrow at the top, one rung gone, rope where it broke
    zb = lambda y: -0.33
    rail = lambda y: 0.31 - 0.028 * y
    for g in (1, -1):
        for lo_, hi_ in ((0.17, 2.94 - 0.1 * (g < 0)),):
            f.hard('steps', lambda D, g=g, lo_=lo_, hi_=hi_: beam([g * rail(lo_), lo_, zb(0)], [g * rail(hi_), hi_, zb(0)], 0.085, 0.13, D), paint(WOOD, (rgb(WOOD) * 0.72, low(0.2, 0.6))))
        f.box('steps', [g * rail(0.17), 0.17, zb(0)], [0.13, 0.13, 0.17], RED, rz=g * 0.02)
        f.box('steps', [g * rail(2.8), 2.9 - 0.1 * (g < 0), zb(0)], [0.105, 0.09, 0.15], RED)
    for i, y in enumerate((0.42, 0.78, 1.14, 1.5, 1.86, 2.22, 2.58)):
        w = rail(y)
        tilt = (0, 0, 0.0, 0, 0.0, 0.05, 0)[i]
        if i == 5:  # snapped
            f.rod('steps', [[-w, y, zb(0), 0.036], [-0.12, y - 0.03, zb(0), 0.034], [-0.03, y - 0.09, zb(0) + 0.02, 0.012]], '#c9782a')
            f.rod('steps', [[w, y, zb(0), 0.036], [0.15, y - 0.05, zb(0), 0.034], [0.08, y - 0.13, zb(0), 0.012]], '#c9782a')
        else:
            f.rod('steps', [[-w, y - tilt, zb(0), 0.036], [w, y + tilt, zb(0), 0.036]], '#ffc168', 6)
    f.ring('steps', [rail(1.98), 1.98, zb(0)], 0.085, 0.03, WHITE, sc=(0.85, 1, 1.1))
    f.ring('steps', [rail(1.98), 2.04, zb(0)], 0.085, 0.03, WHITE, rx=0.15, sc=(0.85, 1, 1.1))
    # the bucket on the second rung from above
    b = A([-0.02, 2.24, zb(0) - 0.24])
    f.wheel('steps', b, [[0, 0], [0.12, 0], [0.13, 0.03], [0.17, 0.26], [0.185, 0.27], [0.17, 0.29]], paint('#3a86f5', (WHITE, lambda V: ((V[:, 1] > b[1] + 0.1) & (V[:, 1] < b[1] + 0.17)) * 1.0)))
    f.rod('steps', [[b[0] - 0.17, b[1] + 0.27, b[2], 0.014], [b[0] - 0.1, b[1] + 0.35, b[2] + 0.14, 0.014], [b[0], b[1] + 0.37, zb(0) - 0.02, 0.018], [b[0] + 0.1, b[1] + 0.35, b[2] + 0.14, 0.014], [b[0] + 0.17, b[1] + 0.27, b[2], 0.014]], '#4a5068', 4)
    f.soft('steps', join(0.004, *[ell(b + A(o), r) for o, r in (([0, 0.3, 0], 0.13), ([0.09, 0.35, 0.03], 0.085), ([-0.08, 0.34, -0.05], 0.1), ([0.02, 0.41, -0.03], 0.08), ([-0.15, 0.25, 0.08], 0.06))]), paint('#ffffff', ('#bfeaff', blots(2, 25))), 220, res=0.016)
    # legs like stilts, one trouser leg rolled up high
    f.leg('L', (0.11, 0.08, 0.055), 'boot', 1.05, SKIN, PANTS, to=0.26, shoe=RED, sole='#ffd23c', wide=0.02)
    f.leg('R', (0.11, 0.08, 0.055), 'boot', 1.05, SKIN, PANTS, to=0.42, shoe=RED, sole='#ffd23c', wide=0.03, rag=0.05)
    f.arm('L', (0.1, 0.08, 0.06), wrist=0.62, hand=0.155, skin=SKIN, sleeve=WHITE, to=1.24, fist=True)
    f.arm('R', (0.1, 0.085, 0.065), wrist=0.6, hand=0.18, skin=SKIN, sleeve=WHITE, to=1.18, rag=0.07, bone=True)
    # the squeegee, as wide as he is
    q = f.hold('L', 0.62, 0.155)
    f.rod('foreL', [[q[0], q[1], q[2] - 0.12, 0.028], [q[0], q[1], q[2] + 0.42, 0.026]], '#ffd23c', 6)
    f.box('foreL', [q[0], q[1], q[2] + 0.44], [0.52, 0.06, 0.07], '#5a6078')
    f.box('foreL', [q[0], q[1] - 0.015, q[2] + 0.5], [0.56, 0.025, 0.09], '#2f2f48')
    for x, y, z, r in ((-0.13, 0.03, 0.5, 0.06), (-0.02, 0.035, 0.52, 0.08), (0.11, 0.03, 0.5, 0.055)):
        f.ball('foreL', q + A([x, y, z]), r, '#ffffff')
    # the head hangs low and far forward
    C, h = [0, 1.66, 0.62], 0.31
    face, U = f.head(C, h, SKIN, wide=0.88, top=0.8, jaw=(0.6, 0.46), jawy=-0.46, jawh=0.52, chin=1.5, out=0.34, mouth=(-0.55, 0.46, 0.2), curl=0.2, slant=-0.16, nose='hook', teeth='wild', ears=1.25, earup=0.3, brow=1.2, gaunt=0.8, eyes=[[-0.37, 0.08, 0.8, 0.24], [0.37, 0.1, 0.8, 0.31]])
    cap = join(0.04, ell(U(0.12, 0.6, -0.42), [h * 1.04, h * 0.4, h * 0.98], spin(-0.12, 0, -0.2)), ell(U(0, 0.5, -0.1), [h * 0.95, h * 0.5, h * 1.0]))
    cap = lambda p, c=cap: smax(c(p), U(0, 0.4, 0)[1] + (p[:, 2] - U(0, 0, 0)[2]) * 0.55 - p[:, 1], 0.012)
    peak = lambda p: smax(np.abs(p[:, 1] - U(0, 0.68, 0)[1] - 0.6 * (p[:, 2] - U(0, 0, 0.7)[2]) + p[:, 0] ** 2 * 1.2) - 0.02, np.hypot(p[:, 0] / 0.9, p[:, 2] - U(0, 0, 0.32)[2]) - h * 0.7, 0.01)
    gores = lambda V: (np.abs(np.sin(np.arctan2(V[:, 0] - U(0.12, 0, 0)[0], V[:, 2] - U(0, 0, -0.28)[2]) * 2)) > 0.72) * 0.9
    f.soft('head', cap, paint(RED, (rgb(RED) * 0.66, gores)), 300, res=0.016)
    f.soft('head', lambda p: np.maximum(peak(p), U(0, 0, 0.2)[2] - p[:, 2]), rgb(RED) * 0.7, 110, res=0.014)
    f.ball('head', U(0.2, 1.0, -0.45), 0.04, '#ffd23c')
    f.tufts('head', U(-0.75, 0.2, -0.45), '#ffb52e', 3, 0.19, 0.055, 1.0, (-0.9, -0.5, -0.4), 2)
    f.tufts('head', U(0.75, 0.2, -0.45), '#ffb52e', 3, 0.19, 0.055, 1.0, (0.9, -0.5, -0.4), 3)
    return f
