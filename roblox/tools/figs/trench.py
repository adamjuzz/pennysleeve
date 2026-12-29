# Two in one coat: a thin one on top, with a false moustache, and a fat one underneath, who looks out between the buttons.
from figs._figs_b import *

TOP, LOW, COAT, HAT = '#b67cf2', '#93e23c', '#e2a54a', '#7a3b2e'


def make():
    f = Fig('trench', 5240, seed=7)
    f.bones(hip=0.74, knee=0.38, legx=0.17, chest=1.52, neck=(1.62, 0.12), armx=0.32, elbow=(1.12, 1.12), armz=0.06, elbowx=0.48)
    trunk = loft([[0.3, 0, 0.36, 0.31], [0.5, 0, 0.35, 0.31], [0.72, 0.02, 0.33, 0.3], [0.95, 0.05, 0.41, 0.36], [1.12, 0.05, 0.4, 0.34], [1.28, 0.03, 0.29, 0.23], [1.5, 0.02, 0.25, 0.17], [1.62, 0.03, 0.13, 0.12]], box=2.3)
    lowC, lh = A([0.0, 1.0, 0.2]), 0.29
    gap = lambda p: np.maximum(np.minimum(  # the coat gives way around the face below, and has a slit for the legs
        (np.hypot(p[:, 0] / 0.29, (p[:, 1] - 1.0) / 0.27) - 1) * 0.25, np.maximum(np.abs(p[:, 0]) - 0.02 - (0.66 - p[:, 1]) * 0.3, p[:, 1] - 0.66)), 0.05 - p[:, 2])
    coat = torn(folds(trunk, 0.03, 7, 2, 0.4, 0.85), 0.3, 0.09, 8, 3)
    f.soft('body', lambda p: smax(cut(coat, lambda q: gap(q), 0.012)(p), -(trunk(p) + 0.05), 0.01), paint(COAT, (rgb(COAT) * 0.7, blots(3, 6, 0.9)), (rgb(COAT) * 0.55, low(0.32, 0.55)), (np.clip(rgb(COAT) * 1.2, 0, 255), high(1.3, 1.6))), 900, under=0.45, res=0.022)
    f.soft('body', grow(trunk, -0.06), '#4a2a3a', 170)
    f.soft('body', sash(trunk, [0, 1, 0], 0.7, 0.045, 0.05), '#8a4326', 130, res=0.02)
    f.box('body', [0.0, 0.7, 0.35], [0.15, 0.13, 0.05], '#ffd23c')
    for g in (1, -1):  # lapels and a collar that stands up
        f.soft('body', slab([g * 0.13, 1.42, 0.19], [0.1, 0.14, 0.025], [0.03, 0.02], 0.012, spin(-0.25, g * 0.35, g * 0.25)), rgb(COAT) * 0.8, 60, res=0.014)
        f.soft('body', slab([g * 0.15, 1.65, 0.02], [0.035, 0.1, 0.15], [0.03, 0.12], 0.015, spin(0, 0, g * -0.3)), np.clip(rgb(COAT) * 1.15, 0, 255), 60, res=0.014)
    back = lambda x, y, o: [x, y, -surface(lambda p: coat(p * [1, 1, -1]), [x, y, 0.2], o)[2]]
    q = A(back(0.13, 1.12, -0.004))  # a patch on the back
    plate(f, 'body', [[-0.12, -0.1], [0.1, -0.12], [0.12, 0.1], [-0.1, 0.12]], 0.05, q, spin(0.38, math.pi - 0.2, 0.15), '#3fb8c9', 0.85, back=False)
    for x, y in ((0.01, 1.2), (0.25, 1.05), (0.2, 1.25), (0.06, 1.0)):
        f.rod('body', [[*back(x - 0.035, y - 0.02, 0.012), 0.011], [*back(x + 0.035, y + 0.02, 0.012), 0.011]], INK, 4)
    for g in (1, -1):
        f.ball('body', back(g * 0.09, 0.7, 0.05), 0.035, '#ffd23c', (1, 1, 0.6))
    # the one below
    n = len(f.S)
    face, U = f.head(lowC, lh, LOW, wide=0.95, top=0.72, jaw=(0.78, 0.66), jawy=-0.4, jawh=0.4, out=0.3, mouth=(-0.46, 0.6, 0.17), curl=0.26, nose='stub', ears=0, gaunt=0, brow=1.2, want=420, tongue=False,
                     teeth=[(-0.7, 0.09, -1, 1.7), (-0.25, 0.1, -1, 1.5), (0.3, 0.1, -1, 1.8), (-0.45, 0.1, 1, 1.5), (0.5, 0.1, 1, 1.7)], eyes=[[-0.36, 0.12, 0.8, 0.27], [0.36, 0.12, 0.8, 0.23]], eye='#fff36a', pupil='#2b8fe0', gaze=(0, 0.5))
    for q in f.S[n:]:
        q.joint = 'body'
    for g in (1, -1):  # and its hands, that hold the coat open
        p = A([g * 0.3, 0.8 + 0.04 * g, 0.33])
        F = [path([[*(p + [g * 0.05, t * 0.05, -0.02]), 0.042], [*(p + [-g * 0.03, t * 0.09, 0.075]), 0.042], [*(p + [-g * 0.13, t * 0.095, 0.04]), 0.033]]) for t in (-1, 0, 1)]
        f.soft('body', join(0.004, *F, ell(p + [g * 0.05, 0, 0], [0.06, 0.1, 0.05])), skinned(LOW, 3), 300, res=0.012)
        for t in (-1, 0, 1):
            f.spike('body', p + [-g * 0.125, t * 0.095, 0.045], p + [-g * 0.21, t * 0.1, 0.0], 0.028, NAIL)
    for k, g in KIDS:
        f.leg(k, (0.13, 0.1, 0.075), 'boot' if g > 0 else 'claw', 1.2 if g > 0 else 1.05, LOW, '#4b55a8', to=0.19, shoe='#d8433a', wide=0.03)
        f.arm(k, (0.1, 0.078, 0.052), wrist=0.78, hand=0.16, skin=TOP, sleeve=COAT, to=0.84, flare=1.55, muscle=0.5, rag=0.06, claws=0)
    # the one on top
    C, h = [0, 1.94, 0.27], 0.28
    face, U = f.head(C, h, TOP, wide=0.88, top=0.86, jaw=(0.56, 0.36), jawh=0.52, mouth=(-0.62, 0.42, 0.16), curl=0.3, slant=0.12, nose=None, ears=1.25, gaunt=0.8, want=780, gaze=(0.4, 0), eye='#ffe14a', pupil='#c3202f',
                     eyes=[[-0.4, 0.1, 0.78, 0.27], [0.4, 0.1, 0.78, 0.27]])
    f.soft('head', path([[0, 1.52, 0.05, 0.09], [0, 1.66, 0.08, 0.07], [*U(0, -0.4, -0.05), 0.085]]), skinned(rgb(TOP) * 0.82), 90)
    f.ball('head', U(0, -0.1, 1.15), h * 0.21, '#ff7f8f', (0.9, 1.15, 1.2))  # a false nose with a false moustache
    for g in (1, -1):
        f.rod('head', [[*U(g * 0.06, -0.3, 1.12), h * 0.14], [*U(g * 0.4, -0.38, 1.05), h * 0.15], [*U(g * 0.72, -0.24, 0.84), h * 0.02]], '#33243f', 6)
        f.ring('head', U(g * 0.4, 0.1, 1.0), h * 0.33, h * 0.055, '#33243f', rx=math.pi / 2, ry=0)
    R, at = spin(-0.38, 0, 0.2), U(0.02, 0.56, -0.16)
    brim = placed(lambda p: smax(np.hypot(p[:, 0], p[:, 2]) - h * 1.4, np.abs(p[:, 1] - 0.9 * p[:, 0] ** 2 + 0.4 * p[:, 2] ** 2) - 0.02, 0.012), at, R)
    f.soft('head', brim, paint(HAT, (rgb(HAT) * 0.7, blots(3, 12))), 170, res=0.018)
    def pinch(V):  # the fold on top and two dents in front, where he takes it off
        V = V * [0.95, 1, 1.08]
        up_ = step(0.1, 0.27, V[:, 1])
        V[:, 1] -= 0.085 * up_ * np.exp(-(V[:, 0] / 0.07) ** 2)
        V[:, 0] *= 1 - 0.3 * up_ * step(0.0, 0.2, V[:, 2])
        return V @ R.T + at
    tin(f, 'head', [[h * 1.0, -0.01, 0, 1], [h * 1.0, 0.075, 0, 1], [h * 0.97, 0.08, 0, 0], [h * 0.9, 0.16, 0, 0], [h * 0.82, 0.25, 0, 0], [h * 0.66, 0.285, 0, 2], [h * 0.3, 0.285, 0, 2], [0, 0.285, 0, 0]], 8, [HAT, '#ff3f4f', '#9c503b'], pinch)
    return f
