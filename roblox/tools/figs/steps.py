# The ladder that falls over when its owner is beaten: the one of ladder.py, but as long as a house is high. It stands on the street.
from figs._figsd import *

WOOD, RED, HIGH = '#f0a03c', '#ff4438', 6.2


def make():
    f = Fig('steps', 1500, seed=7)
    f.joints = {'body': (None, A([0, 0, 0]))}
    rail = lambda y: 0.47 - 0.012 * y
    for g in (1, -1):
        f.hard('body', lambda D, g=g: beam([g * rail(0), 0.1, 0], [g * rail(HIGH), HIGH - 0.06, 0], 0.12, 0.17, D), paint(WOOD, (rgb(WOOD) * 0.72, low(0.2, 0.9))))
        f.box('body', [g * rail(0.1), 0.12, 0], [0.18, 0.24, 0.23], RED)
        f.box('body', [g * rail(6.06), 6.1, 0], [0.16, 0.2, 0.21], RED)
    for i in range(12):
        y, tilt = 0.5 + i * 0.46, (0, 0.03, -0.02, 0)[i % 4]
        w = rail(y)
        if i == 7:  # snapped
            f.rod('body', [[-w, y, 0, 0.05], [-0.2, y - 0.05, 0, 0.046], [-0.05, y - 0.14, 0.03, 0.015]], '#c9782a')
            f.rod('body', [[w, y, 0, 0.05], [0.24, y - 0.07, 0, 0.046], [0.13, y - 0.2, 0, 0.015]], '#c9782a')
        else:
            f.rod('body', [[-w, y - tilt, 0, 0.05], [w, y + tilt, 0, 0.05]], '#ffc168', 6)
    for k in (0, 0.07):
        f.ring('body', [rail(3.3), 3.3 + k, 0], 0.115, 0.036, '#fdf8ea', sc=(0.85, 1, 1.1))
    return f
