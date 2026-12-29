# A sapling of Old Crookwood: a crooked little trunk with eyes and three big leaves. Step on it before it is grown.
from figs._figsd import *

BARK, LEAF = '#a8683f', '#9ed62e'


def make():
    f = Fig('sapling', 1500, seed=5)
    f.joints = {'body': (None, A([0, 0, 0]))}
    f.soft('body', lambda p: np.maximum(ell([0, -0.02, 0], [0.38, 0.17, 0.36])(p), -p[:, 1]), '#6e4034', 130)  # a bump of earth
    stem = join(0.05, cone([0, 0, 0], [0.04, 0.4, 0.03], 0.13, 0.1), cone([0.04, 0.4, 0.03], [-0.02, 0.72, 0], 0.115, 0.07))
    f.soft('body', stem, paint(BARK, (rgb(BARK) * 0.65, low(0.1, 0.4))), 260)
    for i, a in enumerate((0.5, 2.4, 4.3)):  # roots
        f.rod('body', [[math.sin(a) * 0.06, 0.16, math.cos(a) * 0.06, 0.05], [math.sin(a) * 0.24, 0.13, math.cos(a) * 0.24, 0.04], [math.sin(a) * 0.42, 0.02, math.cos(a) * 0.42, 0.012]], '#8a5236')
    for x, y, r in ((0.1, 0.45, 0.075), (-0.055, 0.44, 0.06)):
        f.ball('body', [x, y, 0.115], r, '#ffe14a', sc=(1, 1, 0.7))
        f.ball('body', [x * 0.9, y - 0.005, 0.165], r * 0.42, INK, sc=(1, 1, 0.6))
    f.box('body', [0.025, 0.3, 0.135], [0.17, 0.05, 0.04], '#4a1228', rz=0.12)
    for a, up, s, c in ((1.45, 0.35, 1.0, LEAF), (-1.5, 0.5, 0.9, '#7cc63e'), (3.0, 0.9, 0.85, '#c8f04a')):  # leaves: two bent halves each
        d, side = A([math.sin(a) * math.cos(up), math.sin(up), math.cos(a) * math.cos(up)]), A([math.cos(a), 0, -math.sin(a)])
        at = A([-0.02, 0.7, 0])
        f.rod('body', [[*at, 0.035], [*(at + d * 0.2), 0.025], [*(at + d * 0.62 * s), 0.014]], '#5f9a2a')
        for g in (1, -1):
            f.soft('body', ell(at + d * 0.36 * s + side * g * 0.085 * s + [0, 0.02, 0], [0.12 * s, 0.035, 0.27 * s], spin(0, a, 0) @ spin(-up, 0, g * 0.3)), rgb(c) * (1 if g > 0 else 0.86), 70, res=0.016)
    return f
