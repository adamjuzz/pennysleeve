# The bomber: a scrawny one in a panic, with a rocket on his back that is bigger than he is, a skirt of fireworks and a lit pot on his head.
from figs._figs_b import *

SKIN, VEST, PANTS = '#ffc42b', '#2f3f8f', '#7a3fa0'
RED, WHITE, BLUE = '#f0353f', '#fff3dc', '#25b4e8'


def make():
    f = Fig('bomber', 5240, seed=3)
    f.bones(hip=0.6, knee=0.33, legx=0.17, chest=1.12, neck=(1.2, 0.17), armx=0.36, elbow=(0.84, 0.84), armz=0.06)
    trunk = loft([[0.5, 0, 0.15, 0.13], [0.62, 0, 0.215, 0.18], [0.8, 0.02, 0.24, 0.2], [1.0, 0.03, 0.25, 0.18], [1.14, 0.05, 0.24, 0.16], [1.24, 0.08, 0.13, 0.12]], box=2.4)
    vest = folds(grow(trunk, 0.022), 0.014, 7, 2, 0.6, 1.1)
    f.soft('body', torn(vest, 0.58, 0.08, 6, 1), paint(VEST, (rgb(VEST) * 0.7, blots(1, 9))), 330, under=0.65)
    f.soft('body', loft([[0.46, 0, 0.13, 0.12], [0.55, 0, 0.21, 0.17], [0.7, 0, 0.225, 0.19]]), PANTS, 90)
    f.soft('body', cone([0, 1.16, 0.08], [0, 1.27, 0.2], 0.1, 0.09), skinned(rgb(SKIN) * 0.85), 60)
    # the skirt of fireworks: all of them point up and out
    belt = sash(trunk, [0.05, 1, 0], 0.77, 0.045, 0.05)
    f.soft('body', belt, '#8a4a26', 130, res=0.02)
    cols = [(RED, WHITE), (BLUE, WHITE), ('#ffd21f', RED), ('#b04ae0', '#ffd21f'), ('#43c94f', WHITE)]
    for i, a in enumerate((0.0, 0.95, -0.95, 1.95, -1.95)):
        d = A([math.sin(a), 0, math.cos(a)])
        q = [1.0, 0.86, 0.94, 0.8, 0.88][i]
        rocket(f, 'body', A([0, 0.62, 0.02]) + d * [0.24, 1, 0.21], d * 0.62 + A([0, 1, 0]), 0.27 * q, 0.068, cols[i][:1], cols[i][1] if i != 0 else '#ffd21f', stripes=1, tall=2.4)
    # the big one on his back
    rocket(f, 'body', [0.08, 0.62, -0.25], [0.28, 1, -0.13], 0.98, 0.165, (RED, WHITE), '#ffc21f', BLUE, stripes=4, tall=2.3)
    for n, d in (([0.55, 1, 0.1], 0.95), ([-0.75, 1, 0.1], 1.0)):
        f.soft('body', sash(trunk, n, d / np.linalg.norm(n) * 1.0, 0.032, 0.045), '#8a4a26', 90, res=0.02)
    for k, g in KIDS:
        f.leg(k, (0.105, 0.075, 0.055), 'boot', 1.12, SKIN, PANTS, to=0.24, shoe='#e8433a' if g > 0 else '#25b4e8', sole=WHITE, wide=0.045, hole=k == 'R')
        f.arm(k, (0.085, 0.066, 0.052), wrist=0.56, hand=0.15, skin=SKIN, sleeve=VEST, to=1.0, muscle=0.6, flare=1.4)
    C, h = [0, 1.47, 0.29], 0.335
    face, U = f.head(C, h, SKIN, wide=0.96, top=0.8, jaw=(0.62, 0.42), jawy=-0.46, jawh=0.5, mouth=(-0.58, 0.5, 0.3), curl=-0.12, nose='stub', teeth='wild', gaunt=0.25, ears=1.15, earup=0.3, brow=0.6,
                     eyes=[[-0.4, 0.1, 0.8, 0.33], [0.4, 0.13, 0.8, 0.27]], eye='#fffbe6', pupil='#2a8fd0', gaze=(0.0, 0.25))
    # the pot, far on the back of his head, with ears of its own and a fuse
    R, at = spin(-0.42, 0, 0.1), U(0, 0.44, -0.22)
    turned(f, 'head', at, R, [[h * 1.12, 0], [h * 1.09, 0.035], [h * 0.99, 0.05], [h * 0.96, 0.25], [h * 0.84, 0.31], [0, 0.325]], paint('#3d5a78', ('#7fa6c4', near(at + R @ A([0.2, 0.25, 0.25]), 0.24, 0.9))))
    for g in (1, -1):
        f.rod('head', [[*(at + R @ A([g * h * 1.0, 0.2, 0.09])), 0.024], [*(at + R @ A([g * h * 1.32, 0.21, 0.07])), 0.024], [*(at + R @ A([g * h * 1.32, 0.21, -0.07])), 0.024], [*(at + R @ A([g * h * 1.0, 0.2, -0.09])), 0.024]], '#e8433a', 5)
    top = lambda x, y, z: list(at + R @ A([x, y, z]))
    f.rod('head', [[*top(0, 0.32, 0), 0.03], [*top(0.03, 0.42, 0.02), 0.026], [*top(-0.05, 0.49, 0.03), 0.026], [*top(-0.02, 0.58, 0.05), 0.024]], '#e8c98a')
    spark(f, 'head', top(-0.01, 0.62, 0.06), 0.17)
    return f
