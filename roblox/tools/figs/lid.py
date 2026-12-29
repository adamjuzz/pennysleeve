# The bin man: lives in his bin, short legs under it, rubbish coming out at the top, and in front of him the biggest lid of the street.
from figs._figs_b import *

SKIN, BIN, PANTS = '#c4e23c', '#2a78cf', '#ff7a2a'


def make():
    f = Fig('lid', 5240, seed=2)
    f.bones(hip=0.62, knee=0.34, legx=0.19, chest=1.18, neck=(1.28, 0.24), armx=(0.47, 0.47), elbow=(0.88, 0.88), armz=0.1)
    # the bin: ribbed tin, a wide rim, one side kicked in
    def oval(V):
        V = V * [1, 1, 0.91] + [0, 0, 0.0]
        V[:, 2] += 0.03 * step(0.5, 1.2, V[:, 1])
        for c, r, deep in (([-0.3, 0.7, 0.24], 0.2, 0.09), ([0.36, 1.1, -0.1], 0.18, 0.06)):
            q = np.exp(-(np.linalg.norm(V - A(c), axis=1) / r) ** 2 * 1.6)[:, None]
            V = V - unit(V * [1, 0, 1] + 1e-6) * q * deep
        return V
    low_, hi, fl = '#1b4f9c', '#e9f53c', 0.034
    tin(f, 'body', [[0, 0.5, 0, 1], [0.25, 0.5, 0, 1], [0.3, 0.54, 0, 1], [0.315, 0.6, 0, 0], [0.34, 0.63, fl, 0], [0.365, 0.79, fl, 0], [0.365, 0.8, 0, 0], [0.365, 0.8, 0, 2], [0.38, 0.93, 0, 2], [0.38, 0.93, 0, 0], [0.38, 0.945, fl, 0],
                    [0.4, 1.1, fl, 0], [0.4, 1.12, 0, 0], [0.41, 1.17, 0, 0], [0.45, 1.18, 0, 1], [0.455, 1.215, 0, 1], [0.41, 1.225, 0, 1], [0.39, 1.12, 0, 3], [0, 1.1, 0, 3]], 13, [BIN, low_, hi, '#14264a'], oval)
    # what comes out of it
    f.soft('body', join(0.05, ell([0.14, 1.24, -0.16], [0.2, 0.2, 0.17]), ell([-0.16, 1.22, -0.12], [0.19, 0.16, 0.18]), ell([0, 1.2, 0.08], [0.26, 0.12, 0.2])), paint('#5a4a86', ('#7d69b5', high(1.26, 1.42))), 170)
    for q in ([0.36, 1.3, 0.02], [0.24, 1.27, 0.24], [0.42, 1.13, 0.16]):  # a banana skin over the edge
        f.rod('body', [[0.27, 1.38, 0.04, 0.026], [*(A(q) + [0.02, 0.06, 0]), 0.045], [q[0] + 0.07, q[1] - 0.12, q[2] + 0.02, 0.012]], '#ffd92e')
    f.rod('body', [[-0.2, 1.3, -0.16, 0.022], [-0.3, 1.66, -0.24, 0.02]], BONE)  # a fish, eaten
    for i, w in enumerate((0.1, 0.085, 0.065)):
        y = 1.42 + i * 0.08
        f.rod('body', [[-0.235 - i * 0.024 - w, y + 0.04, -0.2 - i * 0.02, 0.012], [-0.235 - i * 0.024, y, -0.19 - i * 0.02, 0.018], [-0.235 - i * 0.024 + w, y + 0.04, -0.18 - i * 0.02, 0.012]], BONE, 4)
    plate(f, 'body', [[0.12, 0.09], [0.0, 0.03], [-0.12, 0.09], [-0.03, -0.09], [0.03, -0.09]], 0.04, [-0.32, 1.72, -0.25], spin(0, 0.3, 0.2), BONE)
    for k, g in KIDS:
        f.leg(k, (0.14, 0.11, 0.085), 'boot', 1.22, SKIN, PANTS, to=0.2, shoe='#5b4a78', wide=0.04, hole=k == 'L')
        x = f.at('shin' + k)[0]
        f.soft('shin' + k, sash(cone([x, 0.34, 0], [x, 0.12, 0], 0.13, 0.145), [0, 1, 0], 0.27, 0.025, 0.006), '#e6f23a', 60, tag='limb')
    f.arm('L', (0.125, 0.092, 0.075), wrist=0.6, hand=0.16, skin=SKIN, sleeve=PANTS, to=1.0, fist=True, muscle=1.0)
    f.arm('R', (0.12, 0.088, 0.07), wrist=0.58, hand=0.16, skin=SKIN, sleeve=PANTS, to=0.94, fist=True, muscle=0.9)
    # the lid. The arm goes up in front, so what looks down here looks at you there
    hx, hy, hz = f.hold('L', 0.6, 0.16)
    f.joint('lid', 'foreL', [hx, 0.6, hz])
    c, r0 = A([hx - 0.27, hy - 0.12, hz - 0.26]), 0.57
    turn = spin(math.pi, 0.4, 0)
    def dents(V):
        V = V.copy()
        for x, z, r, deep in ((0.26, 0.22, 0.2, 0.1), (-0.36, -0.1, 0.17, 0.08)):
            V[:, 1] -= deep * np.exp(-((V[:, 0] - x) ** 2 + (V[:, 2] - z) ** 2) / r ** 2 * 1.8)
        t = np.arctan2(V[:, 0], V[:, 2])
        k = 1 + 0.025 * np.sin(t * 3 + 1)
        return (V * np.stack([k, 1 + 0 * k, k], 1)) @ turn.T + c
    tin(f, 'lid', [[0, -0.02, 0, 3], [0.48, -0.05, 0, 3], [r0, -0.045, 0, 1], [r0 + 0.03, -0.01, 0, 1], [r0, 0.03, 0, 1], [0.485, 0.035, 0, 1], [0.485, 0.035, 0, 2], [0.46, 0.045, 0, 2], [0.43, 0.085, 0, 0], [0.24, 0.115, 0.05, 0], [0.225, 0.12, 0, 2], [0.2, 0.17, 0, 0], [0, 0.18, 0, 0]],
        13, ['#d5e0ee', '#ff5a2e', '#93a4c0', '#5e6d8c'], dents)
    f.rod('lid', [[c[0] - 0.13, c[1] - 0.13, c[2], 0.035], [c[0] - 0.11, c[1] - 0.24, c[2], 0.035], [c[0] + 0.11, c[1] - 0.24, c[2], 0.035], [c[0] + 0.13, c[1] - 0.13, c[2], 0.035]], '#ff5a2e', 6)
    # a litter fork, upright when the arm is bent, with a boot on it
    hR, up = f.hold('R', 0.58, 0.16), A([0, 0.36, 0.93])
    at = lambda t, x=0.0, o=0.0: [hR[0] + x, *(hR[1:] + up[1:] * t + A([0.93, -0.36]) * o)]
    f.rod('foreR', [[*at(-0.42), 0.026], [*at(0.62), 0.026]], '#b8743a')
    f.rod('foreR', [[*at(0.62, -0.14), 0.024], [*at(0.62, 0.14), 0.024]], '#e0354a')
    for x in (-0.13, 0, 0.13):
        f.spike('foreR', at(0.62, x), at(0.92, x * 1.1), 0.024, '#dfe6f2')
    C, h = [0, 1.52, 0.44], 0.3
    face, U = f.head(C, h, SKIN, wide=0.95, top=0.8, jaw=(0.74, 0.56), mouth=(-0.5, 0.56, 0.2), curl=0.22, slant=0.1, nose='hook', teeth='pegs', ears=1.1, gaunt=0.4, gaze=(0.5, 0.1), eye='#fff9a0', pupil='#e0354a',
                     eyes=[[-0.36, 0.1, 0.8, 0.24], [0.38, 0.1, 0.8, 0.28]])
    f.soft('head', cone([0, 1.18, 0.2], U(0, -0.3, -0.1), 0.11, 0.11), skinned(rgb(SKIN) * 0.8), 60)
    # a bucket for a hat, far back
    R, at_ = spin(-0.55, 0, -0.16), U(0.0, 0.46, -0.36)
    turned(f, 'head', at_, R, [[h * 0.98, 0], [h * 1.0, 0.035], [h * 0.9, 0.04], [h * 0.74, 0.31], [0, 0.315]], paint('#ffcf26', ('#fff08a', near(at_ + R @ A([0.15, 0.2, 0.25]), 0.22, 0.9))))
    f.rod('head', [[*(at_ + R @ A([h * 0.95, 0.03, 0])), 0.015], [*(at_ + R @ A([h * 1.2, 0.05, -0.3])), 0.015], [*(at_ + R @ A([0, 0.09, -0.55])), 0.018], [*(at_ + R @ A([-h * 1.2, 0.05, -0.3])), 0.015], [*(at_ + R @ A([-h * 0.95, 0.03, 0])), 0.015]], '#dfe6f2', 4)
    return f
