# A puddle of the slime that Old Slobber spits: thick at the rim, with bubbles.
from figs._figsd import *

GOO = '#9be02a'


def make():
    f = Fig('slime', 1300, seed=9)
    f.joints = {'body': (None, A([0, 0, 0]))}
    def edge(a):
        return 1.66 + 0.16 * np.sin(a * 3 + 1) + 0.1 * np.sin(a * 5) + 0.07 * np.sin(a * 8 + 2)
    def pool(p):
        r, a = np.hypot(p[:, 0], p[:, 2]), np.arctan2(p[:, 0], p[:, 2])
        d = (r - edge(a)) * 0.85
        rim = np.sqrt((d + 0.09) ** 2 + (p[:, 1] - 0.0) ** 2) - 0.085
        return np.maximum(smin(np.maximum(d + 0.05, p[:, 1] - 0.045), rim, 0.03), -p[:, 1] - 0.01)
    f.soft('body', pool, paint(GOO, (rgb('#d6ff5a'), lambda V: step(0.05, 0.085, V[:, 1])), (rgb('#74b81c'), blots(3, 4))), 560, res=0.03)
    for x, z, r in ((0.5, 0.35, 0.17), (-0.62, 0.5, 0.12), (-0.3, -0.62, 0.2), (0.72, -0.5, 0.1), (0.05, 0.05, 0.09)):
        f.ball('body', [x, 0.04, z], r, '#d0ff62', sc=(1, 0.7, 1))
        f.ball('body', [x + r * 0.35, 0.04 + r * 0.5, z + r * 0.35], r * 0.24, '#ffffff', sc=(1, 0.8, 1))
    return f
