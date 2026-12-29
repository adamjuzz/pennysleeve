# One of the giant acorns that Old Crookwood shakes out of his branches: a nut with a grin and a cap of scales.
from figs._figsd import *

NUT, CAP = '#e09a3e', '#8a5236'


def make():
    f = Fig('acorn', 1900, seed=3)
    f.joints = {'body': (None, A([0, 0, 0]))}
    nut = join(0.08, ell([0, 0.5, 0], [0.4, 0.43, 0.4]), cone([0, 0.14, 0], [0, 0.0, 0], 0.09, 0.025))
    f.soft('body', nut, paint(NUT, (rgb('#ffcf7a'), low(0.75, 0.4)), (rgb(NUT) * 0.72, low(0.05, 0.3))), 420)
    top = 0.66
    f.wheel('body', [0, 0, 0], [[0, top + 0.02], [0.44, top - 0.02], [0.5, top + 0.05], [0.47, top + 0.17], [0.34, top + 0.3], [0.1, top + 0.38], [0, top + 0.39]], CAP)
    for ring_, r, y, n in ((0, 0.485, top + 0.07, 10), (1, 0.4, top + 0.2, 6)):  # scales
        for i in range(n):
            a = (i + ring_ * 0.5) / n * 2 * math.pi
            f.box('body', [math.sin(a) * r, y, math.cos(a) * r], [0.2, 0.13, 0.07], '#a8683f' if i % 2 else '#74432c', rx=-0.5 - ring_ * 0.35, ry=a)
    f.rod('body', [[0, top + 0.36, 0, 0.07], [0.03, top + 0.5, 0, 0.055], [0.12, top + 0.6, 0.02, 0.06]], '#6e4034', 6)
    for g in (1, -1):  # angry eyes and a row of teeth
        f.ball('body', [g * 0.15, 0.56, 0.355], 0.075, '#fff3d6', sc=(1, 1, 0.6))
        f.ball('body', [g * 0.135, 0.55, 0.4], 0.032, INK, sc=(1, 1, 0.6))
        f.box('body', [g * 0.16, 0.645, 0.38], [0.2, 0.045, 0.06], '#5a3024', rz=g * 0.4)
    f.box('body', [0, 0.36, 0.37], [0.3, 0.09, 0.05], '#4a1228', rx=0.35)
    for x in (-0.1, 0, 0.1):
        f.box('body', [x, 0.375, 0.395], [0.07, 0.05, 0.04], '#fff3d6', rx=0.35)
    return f
